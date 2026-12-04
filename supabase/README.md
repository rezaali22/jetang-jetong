# Supabase setup (Jetang Jetong)

The game signs players in with Google and keeps accounts in Supabase.
The app holds only the project URL, the publishable key and the Google Web
client ID (`assets/data/auth_config.tres`). The service-role / secret key
never goes into the app or this repo.

## One-time setup

1. **Database.** Dashboard → SQL Editor → New query → paste
   `migrations/20261203000000_profiles.sql` → Run.
   This creates `profiles` (nickname, @username, character; no e-mail, no
   birth year), its row-level security and `username_available()`. A trigger
   on `auth.users` gives every new account its profile at its first Google
   sign-in: the display name from the Google name and a required, unique
   @username made from it. Accounts that already exist get theirs when the
   file runs.
   Then run `migrations/20261203010000_username_two_digits.sql`: every
   @username must hold at least 2 digits (`reza_ali_27`; 3 or 4 digits when
   2 are taken), enforced by the table; older usernames are renamed.
   Then run `migrations/20261203020000_support_pages.sql`: the Settings →
   Dukungan pages. `app_pages` holds the text of Kirim masukan, Kebijakan
   Privasi, Syarat Layanan and Donasi (Indonesian and English, readable
   without signing in); `feedback` holds what players send (insert only,
   checked against the page's categories, at most `max_per_hour` an hour).
   **To change a page**, edit its row in Table Editor → `app_pages`: `body`
   is the text (`## heading`, `- bullet`, blank line = new paragraph),
   `data` the page's settings (feedback categories and lengths, donation
   `links` — a link shows only when its `url` starts with `https://`),
   `published` hides a row. The game shows the change the next time the
   page opens. Read feedback in Table Editor → `feedback`.
   Then run `migrations/20261203030000_legal_pages_from_artifact.sql`: it
   replaces the Kebijakan Privasi and Syarat Layanan rows with the text of
   the "Kebijakan Privasi & Syarat Layanan" artifact (numbered sections,
   `**bold**` labels, footer `data.footer`). It overwrites those rows, so
   run it before editing them by hand, not after.
   Then run `migrations/20261203040000_support_pages_design.sql`: the pages
   as drawn on the design canvas. It adds the feedback screenshot bucket
   (Storage → `feedback-screenshots`, private; files sit in
   `<user id>/…jpg`), device info and log columns on `feedback`, the
   `donations` table (Google Play transaction id and amount), and puts the
   design's words, eight feedback categories and ten donation amounts with
   their Play product ids into `app_pages`. **Then redeploy
   `delete-account`** (step 2): it now also removes the player's
   screenshots.
   Then run `migrations/20261203050000_rooms_and_scores.sql`: Main Bareng
   and ranking points. It creates `rooms` (unique 4-letter code among rooms
   that are not closed), `room_players` (one room per account at a time),
   `room_invites` (invite by @username, expires after `invite_minutes`),
   `matches`, `score_entries` (one row per player per round),
   `player_points` (all-time and weekly points, weeks start Monday
   Asia/Jakarta), `minigames` (the 15 ids) and `game_rules`. Players can
   only read rooms they are in; every write goes through the RPCs
   (`create_room`, `join_room`, `room_poll`, `invite_to_room`,
   `submit_score`, `leaderboard`, `my_rank`, …), which check the rules on
   the server. The game polls `room_poll` every `poll_seconds`
   (`lobby_config.tres`); a player who stops polling for
   `room_stale_seconds` is dropped and the host passes to the next player.
   **To tune** points, limits or room size, edit the row in Table Editor →
   `game_rules` (re-running the file keeps your values). Keep
   `room_max_players` and `room_code_length` equal to `max_players` and
   `code_length` in `assets/data/lobby_config.tres`.
   Then run `migrations/20261203060000_single_device.sql`: one device per
   account. Signing in makes that device the account's (`claim_device`,
   kept in `active_devices`); a game open on another device asks
   `device_status` every `device_check_seconds` (`auth_config.tres`) and
   when it comes back to the front, then signs itself out with the alert
   "Akunmu dipakai di perangkat lain". Room and score calls from the old
   session are refused (`session_replaced`) even before that. A device is
   told apart by the `session_id` in its access token. **To turn it off**,
   set `single_device` to 0 in `game_rules` (and `single_device` off in
   `auth_config.tres` to stop the checks).
2. **Delete-account function.** Dashboard → Edge Functions → Deploy a new
   function → Via editor. Name it `delete-account`, paste
   `functions/delete-account/index.ts`, deploy. In its settings, turn
   **Verify JWT** off: the function checks the caller's token itself.
   (With the CLI instead: `supabase functions deploy delete-account --no-verify-jwt`.)
3. **Google provider.** Authentication → Sign In / Providers → Google:
   enabled, Client IDs = the Web client ID, Client Secret = that client's
   secret (needed for the browser sign-in), "Skip nonce checks" off.
4. **Redirect URL for desktop sign-in.** Authentication → URL Configuration →
   Redirect URLs → add `http://localhost:47615/auth/callback`
   (`desktop_oauth_port` in `auth_config.tres`). Without it Supabase sends the
   browser to the Site URL instead and the game never hears back.

## Google Cloud

- OAuth client **Web application**: its ID goes in Supabase and in
  `auth_config.tres` (`google_web_client_id`). Under *Authorized redirect
  URIs* add `https://rtxmovdmmmrzomksplbl.supabase.co/auth/v1/callback`
  (used by the browser sign-in).
- OAuth client **Android**: package `com.rahcreatives.jetangjetong` and the
  SHA-1 of every key that signs the app: the debug keystore now; the upload
  key and the Play App Signing key before release. A missing SHA-1 makes
  sign-in fail on that build only (logcat tag `JJGoogleSignIn`).
- While the consent screen is in *Testing*, only listed test users can sign in.

## Google Play: donations (Donasi)

The Donasi page pays through Google Play Billing (plugin `JJBilling`,
`tools/android-plugins/jj-support`, built by `build_support.sh`). Google Play
only sells to a build it knows, so on a sideloaded `./dev.sh phone` build
the button answers "Donasi belum dibuka" until all of this is done:

1. Play Console → the app → **Monetize → Products → In-app products**:
   create ten **consumable** products, ids exactly as in `app_pages`
   (`donasi_10000`, `donasi_20000`, … `donasi_100000`), price in IDR to
   match, status **Active**. Ids are permanent once made.
2. Upload a build signed with the **upload key** to the **Internal testing**
   track and install it from the Play Store link (not over adb).
3. Settings → **License testing**: add the testers' Google accounts, so
   test purchases are not charged.
4. Each paid donation is consumed at once (so it can be given again) and
   recorded in `donations`. Logcat tag `JJBilling` says why a purchase
   failed; `not_set_up` means a product id or the testing track is missing.

## How a sign-in works

**Android** (Google's account sheet):

1. The game makes a random nonce and asks Credential Manager for a Google
   ID token carrying its SHA-256 (`src/auth/google_sign_in.gd`, plugin in
   `tools/android-plugins/jj-google-sign-in`).
2. It sends the token and the raw nonce to
   `POST /auth/v1/token?grant_type=id_token`; Supabase checks both with
   Google and returns its own session (`src/auth/supabase_auth_service.gd`).
3. Access and refresh tokens are kept in `user://account.cfg` (private to the
   app on Android, not encrypted).

**Desktop and the editor** (Google's page in the browser,
`src/auth/desktop_google_sign_in.gd`): the game opens
`/auth/v1/authorize?provider=google` with a PKCE challenge, Google sends the
browser back through Supabase to `http://localhost:47615/auth/callback?code=…`,
and the game trades that code plus its verifier at
`POST /auth/v1/token?grant_type=pkce`. Under WSL the Windows browser opens.

The mock service is used only when `use_mock = true` in `auth_config.tres`.
