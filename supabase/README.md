# Aquarium pilot

Home play works without a connection or account. In Debug builds, open **Friends & backups** beside the zoom controls and choose **Visit a sample aquarium** to try the guest controls locally. This example can teach Pip a favorite. XCTest uses a separate home and disables the network adapter.

The Debug target uses the [Aquarium Pilot](https://supabase.com/dashboard/project/oubbvudslthoynsofnkp) public client configuration. Release builds are offline until configured separately. Use separate game accounts in [Authentication → Users](https://supabase.com/dashboard/project/oubbvudslthoynsofnkp/auth/users). The database password is never needed by the app.

## Connect a fresh Supabase project

1. In the [dashboard](https://supabase.com/dashboard/new), select your free organization and create **Aquarium Pilot** in a nearby region. Save the generated database password in your password manager. Keep it out of the app and chat.
2. In SQL Editor run [the migration](migrations/202612150001_aquarium.sql) once. The Data API should expose the public schema only for these objects. Keep `aquarium_private` unexposed. Run [the rollback test](tests/aquarium.sql) on the disposable database before connecting testers. It creates mock accounts and session records inside one transaction. It expects an empty pilot database.
3. Use [email and password login](https://supabase.com/docs/guides/auth/passwords). For the closed test, use Authentication → Users → Add user → Create new user to provision a separate confirmed **game** account per tester. Do not use a dashboard password or database password in the app. No email is sent by the game. Before public registration, configure [custom SMTP](https://supabase.com/docs/guides/auth/auth-smtp) and recovery.
4. From Connect and Settings → API Keys, use the project URL and [publishable key](https://supabase.com/docs/guides/getting-started/api-keys). Set the app target build settings `AQUARIUM_SUPABASE_URL` and `AQUARIUM_PUBLISHABLE_KEY` or supply them to xcodebuild. Only HTTPS project URLs ending in .supabase.co and sb_publishable_ keys are enabled. Never include a database password, service role or secret key. Rebuild and check the **Friends & backups** panel.
5. Sign in on one phone. Entering the pilot credentials and tapping **Activate this iPhone** takes over the account. The first upload waits for a successful server check. A returning player must explicitly restore an existing backup. The old phone keeps its offline copy.

## Data and failure rules

For 2–10 players both files live in private Postgres tables behind a single authenticated RPC. This pilot replaces the roadmap’s separate Storage objects with one atomic transaction. Keep the Swift interface if files later move to object storage. The server checks [session identity](https://supabase.com/docs/guides/auth/sessions), receipt and expected revision. It keeps two compressed private saves, one current visible room and up to 256 write receipts per player. Private zlib data and visible UTF-8 JSON are each limited to 1 MiB. The private decoder stops at 8 MiB. The visit JSON is sent as text, so measure actual HTTP transfer size before using the roadmap’s compressed estimates.

A local v3 file includes the v2 Tank payload, a home identity and a new change ID for each write. Older files stay in place. Ambiguous roots require a choice. Restoring archives the local file and starts another identity. A local change stays pending until confirmed. Device-only Keychain state tracks the linked account, session, revision, confirmed change and in-flight checksum. The app groups edits for two seconds and retries pending changes every 20 seconds while active and on foregrounding. An interrupted restore or a different local home cannot silently replace the server copy.

Only visible furniture, tabletop links, room geometry, glass, care and scenery leave the private backup path for a visit. Every visit checks access online even when reusing the last room from memory. The guest can return home offline. The visitor’s requested furniture preference is the sole gameplay write. The owner, drawers, cameras, idle behavior and widget location stay private. There is no shared editing, theft, raid system or live presence in this pilot.

## Release checks

- Upgrade a furnished phone with no test override. Exercise both save roots, the wardrobe, and both widget views on a signed build with shared storage.
- Back up two rooms, a lamp on a table, a stored oyster, a favorite and a pinned camera. Move a chair and change Pip’s outfit offline. Relaunch and reconnect. Check the backup time, then activate a second phone and restore. Verify the replaced phone cannot sync.
- Use separate accounts to invite, accept, visit twice, and revoke. Confirm that the second visit reuses the revision, revocation denies entry, and a guest never sees drawer contents. Cancel a tap, then use the TV from a chair. Only the TV should gain one point.
- Before broadening the pilot, check real HTTP payload sizes, concurrent transfers, and 95 out of 100 fresh visit entries under three seconds. Keep room contents and credentials out of logs.
