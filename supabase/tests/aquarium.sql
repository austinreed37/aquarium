-- Run as postgres on a disposable project after the migration. No pgTAP
-- dependency. Simulate Auth claims, but run all client calls as authenticated.
begin;
insert into auth.users(id) values
    ('00000000-0000-4000-8000-000000000001'),
    ('00000000-0000-4000-8000-000000000002'),
    ('00000000-0000-4000-8000-000000000003');
insert into auth.sessions(id,user_id,created_at) values
    ('00000000-0000-4000-8000-000000000011','00000000-0000-4000-8000-000000000001', now() - interval '1 hour'),
    ('00000000-0000-4000-8000-000000000012','00000000-0000-4000-8000-000000000002', now()),
    ('00000000-0000-4000-8000-000000000013','00000000-0000-4000-8000-000000000003', now()),
    ('00000000-0000-4000-8000-000000000014','00000000-0000-4000-8000-000000000001', now());

create function pg_temp.phone(player integer, phone integer) returns void language sql as $$
    select set_config('request.jwt.claims', jsonb_build_object(
        'sub','00000000-0000-4000-8000-00000000000'||player,
        'session_id','00000000-0000-4000-8000-0000000000'||phone,
        'role','authenticated'
    )::text,true);
$$;
create function pg_temp.reject(op text, body jsonb, expected text) returns void language plpgsql as $$
begin
    begin
        perform public.aquarium(op,body);
    exception when raise_exception then
        if sqlerrm = expected then return; end if;
        raise;
    end;
    raise exception 'unexpected success for %, expected %', op, expected;
end;
$$;

set local role authenticated;
do $$
declare
    sam text := '00000000-0000-4000-8000-000000000001';
    bea text := '00000000-0000-4000-8000-000000000002';
    visit jsonb := jsonb_build_object('player',sam,'known',0);
    cached jsonb := jsonb_build_object('player',sam,'known',1);
    layout text := '{
        "format":1,"art":1,"seed":42,
        "plan":{"homes":[],"sections":[{"u":0,"v":0},{"u":0,"v":0,"side":8,"level":0}],"floors":[]},
        "glass":{"front":0.15,"back":0.55,"floor":0.34,"ceiling":0.12},
        "items":[
            {"kind":"table","site":{"u":0,"v":0},"point":{"x":0,"depth":0.7,"height":0},"flipped":true},
            {"kind":"lamp","site":{"u":0,"v":0},"point":{"x":0,"depth":0.7,"height":0.2},"flipped":true,"host":"table","slot":1}
        ]
    }';
    first_save jsonb := jsonb_build_object(
        'request','00000000-0000-4000-8000-000000000021','expected',0,'layout',layout,
        'backup',jsonb_build_object('data','YWJj','sha256',encode(sha256(convert_to('abc','UTF8')),'hex'))
    );
    second_save jsonb := jsonb_build_object(
        'request','00000000-0000-4000-8000-000000000022','expected',1,
        'backup',jsonb_build_object('data','ZGVm','sha256',encode(sha256(convert_to('def','UTF8')),'hex'))
    );
    result jsonb;
    invitation jsonb;
    receipt jsonb;
begin
    if has_function_privilege('anon','public.aquarium(text,jsonb)','execute')
        or has_schema_privilege('authenticated','aquarium_private','usage')
        or has_schema_privilege('anon','aquarium_private','usage')
    then raise exception 'unexpected privileges'; end if;
    perform pg_temp.phone(1,11);
    perform pg_temp.reject('status','{}','session_replaced');
    if public.aquarium('claim','{}')->>'revision' is distinct from '0' then raise exception 'new account'; end if;
    perform pg_temp.reject('save',jsonb_set(first_save,'{backup,data}','"ZGVm"'),'invalid_backup');
    perform pg_temp.reject('save',first_save - 'layout','invalid_layout');
    perform pg_temp.reject('save',jsonb_set(first_save,'{layout}',to_jsonb(replace(layout,'"slot":1','"slot":-1'))),'invalid_layout');
    perform pg_temp.reject('save',jsonb_set(first_save,'{layout}',to_jsonb((layout::jsonb || '{"cameras":[]}')::text)),'invalid_layout');
    if public.aquarium('status','{}')->>'revision' <> '0' then raise exception 'bad upload advanced revision'; end if;
    receipt := public.aquarium('save',first_save);
    if receipt->>'revision' is distinct from '1' or receipt->>'layoutRevision' is distinct from '1'
       or receipt->>'updatedAt' is null then raise exception 'first publish'; end if;
    if public.aquarium('save',first_save) <> receipt then raise exception 'duplicate save'; end if;
    perform pg_temp.reject('save', first_save - 'layout', 'request_reused');
    -- Two writes both based on revision 1. Only the first can win.
    result := public.aquarium('save',second_save);
    if result->>'revision' <> '2' or result->>'layoutRevision' <> '1' then raise exception 'private update'; end if;
    perform pg_temp.reject('save',second_save || '{"request":"00000000-0000-4000-8000-000000000023"}','conflict');
    if public.aquarium('save',first_save) <> receipt then raise exception 'late retry advanced revision'; end if;
    if public.aquarium('load','{"previous":true}')->>'data' <> 'YWJj' then raise exception 'previous backup'; end if;
    invitation := public.aquarium('invite','{}');
    perform pg_temp.reject('accept',invitation,'invalid_invite');
    perform pg_temp.phone(2,12);
    perform public.aquarium('claim','{}');
    perform pg_temp.reject('visit',visit,'not_friends');
    perform public.aquarium('accept',invitation);
    perform pg_temp.reject('accept',invitation,'invalid_invite');
    if public.aquarium('friends','{}') <> jsonb_build_object('friends',jsonb_build_array(sam)) then
        raise exception 'missing friendship';
    end if;
    perform pg_temp.reject('load',visit,'not_found');
    result := public.aquarium('visit',visit);
    if result is distinct from jsonb_build_object('layout',layout,'revision',1,'sha256',encode(sha256(convert_to(layout,'UTF8')),'hex'))
        then raise exception 'visitor received wrong projection'; end if;
    if public.aquarium('visit',cached) <> '{"revision":1}'::jsonb then raise exception 'cache hit'; end if;
    perform pg_temp.phone(3,13);
    perform public.aquarium('claim','{}');
    perform pg_temp.reject('visit',cached,'not_friends');
    perform pg_temp.phone(1,14);
    perform pg_temp.reject('load','{}','session_replaced');
    perform public.aquarium('claim','{}');
    if public.aquarium('load','{}')->>'data' <> 'ZGVm' then raise exception 'transfer restore'; end if;
    if public.aquarium('friends','{}') <> jsonb_build_object('friends',jsonb_build_array(bea)) then
        raise exception 'friendship failed to survive transfer';
    end if;
    perform pg_temp.phone(1,11);
    perform pg_temp.reject('claim','{}','session_replaced');
    perform pg_temp.reject('save',first_save,'session_replaced');
    perform pg_temp.reject('save',first_save || '{"expected":2,"request":"00000000-0000-4000-8000-000000000023"}','session_replaced');
    perform pg_temp.reject('invite','{}','session_replaced');
    perform pg_temp.reject('visit',jsonb_build_object('player',bea),'session_replaced');
    perform pg_temp.phone(1,14);
    result := public.aquarium('save',first_save || '{"expected":2,"request":"00000000-0000-4000-8000-000000000023"}');
    if result->>'revision' <> '3' or result->>'layoutRevision' <> '1' then raise exception 'duplicate layout'; end if;
    if public.aquarium('load','{"previous":true}')->>'data' <> 'ZGVm' then raise exception 'retention'; end if;
    perform public.aquarium('remove',jsonb_build_object('player',bea));
    perform pg_temp.phone(2,12);
    perform pg_temp.reject('visit',cached,'not_friends');
    perform pg_temp.reject('visit',visit,'not_friends');
    perform pg_temp.phone(1,14);
    perform set_config('aquarium_test.invitation',public.aquarium('invite','{}')::text,true);
end;
$$;
reset role;
do $$
begin
    if (select count(*) from aquarium_private.backups) <> 2 then raise exception 'old backup not retired'; end if;
end;
$$;
update aquarium_private.invites set expires_at = now() - interval '1 minute';
delete from auth.sessions where id = '00000000-0000-4000-8000-000000000014';
-- Exercise RLS with deliberate grants inside this rollback-only transaction.
grant usage on schema aquarium_private to authenticated;
grant select on all tables in schema aquarium_private to authenticated;
set local role authenticated;
do $$
begin
    perform pg_temp.phone(1,14);
    perform pg_temp.reject('status','{}','session_replaced');
    perform pg_temp.phone(2,12);
    perform pg_temp.reject('accept', current_setting('aquarium_test.invitation')::jsonb, 'invalid_invite');
    if exists (select from aquarium_private.backups) or exists (select from aquarium_private.layouts)
        or exists (select from aquarium_private.players) or exists (select from aquarium_private.receipts)
        or exists (select from aquarium_private.invites)
    then raise exception 'RLS failure'; end if;
end;
$$;
rollback;
