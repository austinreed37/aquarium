-- Pilot: only the RPC is exposed. Keep both the private save and the smaller
-- visitor projection in Postgres so a failed publish rolls back the entire save.
create schema aquarium_private;
revoke all on schema aquarium_private from public, anon, authenticated;

create table aquarium_private.players (
    player uuid primary key references auth.users(id) on delete cascade,
    active_session uuid not null,
    session_started timestamptz not null,
    revision bigint not null default 0,
    layout_revision bigint not null default 0,
    updated_at timestamptz
);

create table aquarium_private.backups (
    player uuid references aquarium_private.players on delete cascade,
    revision bigint not null,
    body bytea not null check (octet_length(body) between 1 and 1048576),
    checksum text not null,
    primary key (player, revision)
);

create table aquarium_private.layouts (
    player uuid primary key references aquarium_private.players on delete cascade,
    body text not null check (octet_length(body) between 1 and 1048576),
    checksum text not null
);

create table aquarium_private.receipts (
    player uuid references aquarium_private.players on delete cascade,
    request_id uuid not null,
    revision bigint not null,
    fingerprint bytea not null,
    result jsonb not null,
    unique (player, revision),
    primary key (player, request_id)
);

create table aquarium_private.invites (
    owner_id uuid primary key references aquarium_private.players on delete cascade,
    code_hash bytea not null unique,
    expires_at timestamptz not null
);

create table aquarium_private.friends (
    a uuid references aquarium_private.players on delete cascade,
    b uuid references aquarium_private.players on delete cascade,
    primary key (a,b),
    check (a < b)
);
create index friends_by_b on aquarium_private.friends (b);

-- No permissive policies. Even if a table is granted by a later migration,
-- clients must still use the session and friendship checks in the RPC.
alter table aquarium_private.players enable row level security;
alter table aquarium_private.backups enable row level security;
alter table aquarium_private.layouts enable row level security;
alter table aquarium_private.receipts enable row level security;
alter table aquarium_private.invites enable row level security;
alter table aquarium_private.friends enable row level security;
revoke all on all tables in schema aquarium_private from public, anon, authenticated;

-- This is a visibility boundary. The app also verifies geometry and applies
-- the same tabletop and clearance rules as the home editor before rendering.
create function aquarium_private.check_layout(body text) returns void
language plpgsql immutable set search_path = '' as $$
declare
    doc jsonb;
    item jsonb;
    visible text[] := '{}';
    slots text[] := '{}';
    slot_key text;
begin
    if body is null or octet_length(body) not between 1 and 1048576 then
        raise exception 'invalid_layout';
    end if;
    doc := body::jsonb;
    if not (doc ?& array['format','art','plan','glass','seed','items'])
        or doc - array['format','art','plan','glass','seed','items','layers','care'] <> '{}'
        or doc->'format' <> '1' or doc->'art' <> '1'
        or jsonb_typeof(doc->'seed') <> 'number'
        or jsonb_typeof(doc->'items') <> 'array'
        or jsonb_array_length(doc->'items') not between 1 and 128
        or (doc->'plan') - array['sections','homes','floors'] <> '{}'
        or doc#>'{plan,homes}' is distinct from '[]'::jsonb
        or jsonb_typeof(doc#>'{plan,sections}') is distinct from 'array'
        or jsonb_typeof(doc#>'{plan,floors}') is distinct from 'array'
        or (doc->'glass') - array['front','back','floor','ceiling'] <> '{}'
        or (doc->'care') - array['started','ceilingStarted','floors','walls','wallPlants'] <> '{}'
        or (doc->'layers') - array['front','back'] <> '{}'
    then raise exception 'invalid_layout'; end if;

    for item in select value from jsonb_array_elements(doc->'items') loop
        if not (item ?& array['kind','point','site','flipped'])
            or item - array['kind','point','site','flipped','host','slot'] <> '{}'
            or jsonb_typeof(item->'kind') <> 'string'
            or jsonb_typeof(item->'flipped') <> 'boolean'
            or (item->'point') - array['x','depth','height'] <> '{}'
            or (item->'site') - array['u','v'] <> '{}'
            or item->>'kind' = any(visible)
            or (item ? 'host') <> (item ? 'slot')
        then raise exception 'invalid_layout'; end if;
        visible := array_append(visible, item->>'kind');
    end loop;
    for item in select value from jsonb_array_elements(doc->'items') where value ? 'host' loop
        slot_key := (item->>'host') || '/' || (item->>'slot');
        if jsonb_typeof(item->'host') <> 'string'
            or not (item->>'host' = any(visible))
            or item->>'host' = item->>'kind'
            or item->'slot' not in ('0'::jsonb, '1'::jsonb)
            or slot_key = any(slots)
        then raise exception 'invalid_layout'; end if;
        slots := array_append(slots, slot_key);
    end loop;
    if exists (
        select from jsonb_array_elements_text(
            (doc#>'{layers,front}') || (doc#>'{layers,back}')
        ) as layer(kind) where not (kind = any(visible))
    ) then raise exception 'invalid_layout'; end if;
exception when data_exception then
    raise exception 'invalid_layout';
end;
$$;
revoke all on function aquarium_private.check_layout(text) from public, anon, authenticated;

create function public.aquarium(op text, payload jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
    me uuid := auth.uid();
    sid uuid := (auth.jwt()->>'session_id')::uuid;
    started timestamptz;
    account aquarium_private.players;
    receipt aquarium_private.receipts;
    snapshot aquarium_private.backups;
    result jsonb;
    req uuid;
    fingerprint bytea;
    data bytea;
    layout text;
    checksum text;
    peer uuid;
    code text;
begin
    if jsonb_typeof(payload) is distinct from 'object' or octet_length(payload::text) > 4194304 then
        raise exception 'invalid_request';
    end if;
    select s.created_at into started from auth.sessions s
      where s.id = sid and s.user_id = me
        and coalesce((to_jsonb(s)->>'not_after')::timestamptz, 'infinity') > clock_timestamp();
    if started is null then raise exception 'session_replaced'; end if;

    -- Only explicit activation may take over. Session creation time comes
    -- from Auth, never from a phone clock or the refreshed JWT's issue time.
    if op = 'claim' then
        insert into aquarium_private.players as p (player, active_session, session_started)
        values (me, sid, started)
        on conflict (player) do update set active_session = sid, session_started = started
            where p.session_started < started;
    end if;
    -- Serialize transfers, including the first one, with all writes. A retry
    -- from a displaced phone must fail before reading any previous receipt.
    select * into account from aquarium_private.players where player = me for no key update;
    if account.active_session is distinct from sid then raise exception 'session_replaced'; end if;

    if op = 'save' then
        req := (payload->>'request')::uuid;
        if req is null then raise exception 'invalid_request'; end if;
        fingerprint := sha256(convert_to(payload::text, 'UTF8'));
        select * into receipt from aquarium_private.receipts where player = me and request_id = req;
        if found then
            if receipt.fingerprint <> fingerprint then raise exception 'request_reused'; end if;
            return receipt.result;
        end if;
        if (payload->>'expected')::bigint is distinct from account.revision then
            raise exception 'conflict';
        end if;
        begin
            data := decode(payload#>>'{backup,data}', 'base64');
        exception when data_exception then raise exception 'invalid_backup';
        end;
        if data is null or octet_length(data) not between 1 and 1048576
            or encode(sha256(data), 'hex') is distinct from payload#>>'{backup,sha256}'
        then raise exception 'invalid_backup'; end if;
        if account.layout_revision = 0 or payload ? 'layout' then
            if jsonb_typeof(payload->'layout') is distinct from 'string' then raise exception 'invalid_layout'; end if;
            layout := payload->>'layout';
            perform aquarium_private.check_layout(layout);
            checksum := encode(sha256(convert_to(layout, 'UTF8')), 'hex');
            insert into aquarium_private.layouts as l values (me, layout, checksum)
            on conflict (player) do update set body = excluded.body, checksum = excluded.checksum
                where l.checksum <> excluded.checksum;
            if found then account.layout_revision := account.layout_revision + 1; end if;
        end if;
        update aquarium_private.players
            set revision = revision + 1, layout_revision = account.layout_revision, updated_at = clock_timestamp()
            where player = me returning * into account;
        insert into aquarium_private.backups values (me, account.revision, data, payload#>>'{backup,sha256}');
        delete from aquarium_private.backups where player = me and revision < account.revision - 1;
    end if;
    if op in ('claim', 'status', 'save') then
        result := jsonb_build_object(
            'revision', account.revision, 'layoutRevision', account.layout_revision,
            'updatedAt', to_char(account.updated_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
        );
        if op = 'save' then
            insert into aquarium_private.receipts values (me, req, account.revision, fingerprint, result);
            -- Older retries still have a stale expected revision and fail closed.
            delete from aquarium_private.receipts where player = me and revision <= account.revision - 256;
        end if;
        return result;
    elsif op = 'load' then
        select * into snapshot from aquarium_private.backups
        where player = me and revision = account.revision - case when (payload->>'previous')::boolean then 1 else 0 end;
        if not found then raise exception 'not_found'; end if;
        return jsonb_build_object('revision', snapshot.revision, 'sha256', snapshot.checksum,
                                  'data', replace(encode(snapshot.body, 'base64'), E'\n', ''));
    elsif op = 'invite' then
        code := upper(left(replace(gen_random_uuid()::text, '-', ''), 12));
        insert into aquarium_private.invites values (me, sha256(convert_to(code, 'UTF8')), clock_timestamp() + interval '15 minutes')
        on conflict (owner_id) do update set code_hash = excluded.code_hash, expires_at = excluded.expires_at;
        return jsonb_build_object('code', code);
    elsif op = 'accept' then
        code := upper(trim(payload->>'code'));
        delete from aquarium_private.invites
        where code_hash = sha256(convert_to(code, 'UTF8')) and owner_id <> me and expires_at > clock_timestamp()
        returning owner_id into peer;
        if not found then raise exception 'invalid_invite'; end if;
        insert into aquarium_private.friends values (least(me,peer), greatest(me,peer)) on conflict do nothing;
        return '{}';
    elsif op = 'friends' then
        select jsonb_agg(case when a = me then b else a end order by a,b) into result
        from aquarium_private.friends where a = me or b = me;
        return jsonb_build_object('friends', coalesce(result, '[]'::jsonb));
    elsif op in ('remove','visit') then
        peer := (payload->>'player')::uuid;
        if peer is null then raise exception 'invalid_request'; end if;
        if op = 'remove' then
            delete from aquarium_private.friends where a = least(me,peer) and b = greatest(me,peer);
            return '{}';
        end if;
        -- Lock the relationship even when this will be a cache hit.
        perform from aquarium_private.friends where a = least(me,peer) and b = greatest(me,peer) for share;
        if not found then raise exception 'not_friends'; end if;
        select jsonb_build_object('revision', p.layout_revision) ||
            case when p.layout_revision = (payload->>'known')::bigint then '{}'::jsonb
                 else jsonb_build_object('layout', l.body, 'sha256', l.checksum) end into result
        from aquarium_private.players p join aquarium_private.layouts l on p.player = l.player
        where p.player = peer;
        if not found then raise exception 'not_found'; end if;
        return result;
    end if;
    raise exception 'invalid_request';
exception when data_exception then
    raise exception 'invalid_request';
end;
$$;
revoke all on function public.aquarium(text,jsonb) from public, anon, authenticated;
grant execute on function public.aquarium(text,jsonb) to authenticated;
