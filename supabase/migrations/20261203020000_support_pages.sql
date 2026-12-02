-- Jetang Jetong: the Settings > Dukungan pages, kept in the database.
--
-- app_pages   One row per page and language: Kirim masukan, Kebijakan
--             Privasi, Syarat Layanan, Donasi. The game reads them (signed in
--             or not) and keeps a copy for offline use. Edit them in
--             Dashboard > Table Editor > app_pages; the game shows the change
--             the next time the page is opened, no new build needed.
-- feedback    What players send from "Kirim masukan". Signed-in players can
--             only add rows (never read them back). The rows go with the
--             account when it is deleted.
--
-- Page text format (column body), kept simple on purpose:
--   ## Heading         a section heading
--   - item             a bullet
--   (blank line)       a new paragraph
-- Anything else is plain text; [ and ] are shown as typed.
--
-- Per-page settings (column data, JSON):
--   feedback  categories: [{id, label}], min_length, max_length, max_per_hour
--   donate    links: [{label, url}]  (a link with an empty url is not shown)
--
-- Run once in Supabase: Dashboard > SQL Editor > New query > paste > Run.
-- Safe to run again: existing page rows are left as they are (edit them in
-- the Table Editor, not here).

-- ---------------------------------------------------------------------------
-- Pages
-- ---------------------------------------------------------------------------

create table if not exists public.app_pages (
  slug       text not null check (slug ~ '^[a-z0-9_]{2,32}$'),
  locale     text not null check (locale ~ '^[a-z]{2}$'),
  title      text not null check (char_length(title) between 1 and 80),
  body       text not null default '' check (char_length(body) <= 30000),
  data       jsonb not null default '{}'::jsonb check (jsonb_typeof(data) = 'object'),
  -- Unpublished rows stay in the table but the game never sees them.
  published  boolean not null default true,
  updated_at timestamptz not null default now(),
  primary key (slug, locale)
);

alter table public.app_pages enable row level security;

-- Everyone may read published pages (the privacy policy must be readable
-- before signing in). Nobody may write from the game: edit in the dashboard.
revoke all on public.app_pages from anon, authenticated;
grant select on public.app_pages to anon, authenticated;

drop policy if exists "app_pages: read published" on public.app_pages;
create policy "app_pages: read published" on public.app_pages
  for select to anon, authenticated
  using (published);

-- touch_updated_at() comes from 20261203000000_profiles.sql.
drop trigger if exists app_pages_touch on public.app_pages;
create trigger app_pages_touch
  before update on public.app_pages
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Feedback
-- ---------------------------------------------------------------------------

create table if not exists public.feedback (
  id          bigint generated always as identity primary key,
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  category    text not null check (category ~ '^[a-z0-9_]{1,32}$'),
  -- Hard cap; the length the player sees comes from app_pages.data.
  message     text not null check (char_length(btrim(message)) between 1 and 2000),
  app_version text check (char_length(app_version) <= 32),
  platform    text check (char_length(platform) <= 32),
  locale      text check (char_length(locale) <= 8),
  -- For the team: new -> read -> done.
  status      text not null default 'new' check (status in ('new', 'read', 'done')),
  created_at  timestamptz not null default now()
);

create index if not exists feedback_user_created on public.feedback (user_id, created_at desc);

alter table public.feedback enable row level security;

revoke all on public.feedback from anon, authenticated;
grant insert (category, message, app_version, platform, locale) on public.feedback to authenticated;

drop policy if exists "feedback: insert own" on public.feedback;
create policy "feedback: insert own" on public.feedback
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

-- No select, update or delete policy: players cannot read feedback back.

-- Checks a new message against the feedback page's settings: the category
-- must be one of its categories, and a player may send at most max_per_hour
-- messages an hour. Errors carry a short code the game recognises.
create or replace function public.feedback_guard()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_data  jsonb;
  v_limit int;
  v_count int;
begin
  select data into v_data from public.app_pages
  where slug = 'feedback' and published
  order by (locale = 'id') desc
  limit 1;
  v_data := coalesce(v_data, '{}'::jsonb);

  if jsonb_typeof(v_data -> 'categories') = 'array' and not exists (
    select 1 from jsonb_array_elements(v_data -> 'categories') c
    where c ->> 'id' = new.category
  ) then
    raise exception 'feedback_bad_category' using errcode = 'P0001';
  end if;

  v_limit := coalesce((v_data ->> 'max_per_hour')::int, 5);
  select count(*) into v_count from public.feedback
  where user_id = new.user_id and created_at > now() - interval '1 hour';
  if v_count >= v_limit then
    raise exception 'feedback_rate_limited' using errcode = 'P0001';
  end if;

  new.message := btrim(new.message);
  new.status := 'new';
  new.created_at := now();
  return new;
end;
$$;

revoke all on function public.feedback_guard() from public, anon, authenticated;

drop trigger if exists feedback_guard on public.feedback;
create trigger feedback_guard
  before insert on public.feedback
  for each row execute function public.feedback_guard();

-- ---------------------------------------------------------------------------
-- First content (Indonesian and English). DRAFT: the privacy policy and the
-- terms need a legal check before release.
-- ---------------------------------------------------------------------------

insert into public.app_pages (slug, locale, title, body, data) values

('feedback', 'id', 'Kirim masukan',
$t$Ketemu bug, punya ide minigame baru, atau ada yang bikin bingung? Ceritakan di sini. Setiap pesan dibaca tim Jetang Jetong.

Tulis sejelas mungkin: apa yang kamu lakukan, apa yang terjadi, dan apa yang seharusnya terjadi.$t$,
'{"categories": [{"id": "bug", "label": "Ada bug"}, {"id": "idea", "label": "Ide & saran"}, {"id": "other", "label": "Lainnya"}], "min_length": 10, "max_length": 1000, "max_per_hour": 5}'),

('feedback', 'en', 'Send feedback',
$t$Found a bug, have an idea for a new minigame, or got confused somewhere? Tell us here. The Jetang Jetong team reads every message.

Be as clear as you can: what you did, what happened, and what you expected.$t$,
'{"categories": [{"id": "bug", "label": "Bug"}, {"id": "idea", "label": "Idea"}, {"id": "other", "label": "Other"}], "min_length": 10, "max_length": 1000, "max_per_hour": 5}'),

('privacy', 'id', 'Kebijakan Privasi',
$t$Kebijakan ini menjelaskan data apa yang dikumpulkan game Jetang Jetong buatan RAH Creatives, untuk apa, dan bagaimana kamu bisa menghapusnya.

## Data yang kami simpan
- Akun Google: nama, alamat e-mail, dan ID akun Google, untuk login. Kata sandi Google-mu tidak pernah kami terima.
- Profil pemain: nama tampilan, @username, dan karakter pilihanmu. Nama dan @username bisa dilihat pemain lain.
- Masukan: pesan yang kamu kirim lewat "Kirim masukan", beserta versi game, jenis perangkat, dan bahasa.

## Data yang hanya ada di HP-mu
- Tahun lahir, yang dipakai untuk menyesuaikan pengalaman bermain.
- Pengaturan suara, tampilan, dan bahasa.
- Token login, supaya kamu tidak perlu login setiap kali membuka game.

## Untuk apa data itu dipakai
- Supaya kamu bisa login dan progresmu tersimpan.
- Supaya pemain lain bisa mengenalimu di room.
- Untuk memperbaiki bug dan menjawab masukanmu.

Kami tidak menjual data, tidak menampilkan iklan, dan tidak memakai data untuk iklan.

## Pihak lain yang terlibat
- Google, untuk login dengan akun Google.
- Supabase, layanan server tempat akun, profil, dan masukan disimpan.

## Anak-anak
Jetang Jetong bisa dimainkan semua umur. Pemain di bawah 13 tahun login dengan akun Google yang diawasi orang tua (Google Family Link). Orang tua bisa meminta penghapusan data anak kapan saja.

## Menghapus data
Buka Pengaturan > Kelola akun > Hapus akun. Akun, profil, dan semua masukanmu terhapus dari server. Data di HP terhapus saat game di-uninstall.

## Hakmu
Sesuai UU Pelindungan Data Pribadi, kamu berhak melihat, membetulkan, dan menghapus datamu. Hubungi kami lewat Pengaturan > Kirim masukan.

## Perubahan
Kalau kebijakan ini berubah, tanggal "Terakhir diperbarui" di bawah ikut berubah.$t$,
'{}'),

('privacy', 'en', 'Privacy Policy',
$t$This policy explains what data Jetang Jetong, a game by RAH Creatives, collects, why, and how you can delete it.

## What we store
- Your Google account: name, e-mail address and Google account ID, to sign you in. We never receive your Google password.
- Your player profile: display name, @username and chosen character. Other players can see your name and @username.
- Feedback: messages you send through "Send feedback", with the game version, device type and language.

## What stays on your phone
- Your birth year, used to tailor the experience.
- Sound, display and language settings.
- Sign-in tokens, so you don't have to sign in every time.

## What we use it for
- To sign you in and keep your progress.
- So other players can recognise you in a room.
- To fix bugs and reply to your feedback.

We don't sell data, show ads, or use data for advertising.

## Others involved
- Google, for signing in with a Google account.
- Supabase, the server service where accounts, profiles and feedback are stored.

## Children
Jetang Jetong is for all ages. Players under 13 sign in with a parent-supervised Google account (Google Family Link). Parents can ask us to delete a child's data at any time.

## Deleting your data
Open Settings > Manage account > Delete account. Your account, profile and all your feedback are removed from the server. Data on the phone is removed when you uninstall the game.

## Your rights
Under Indonesia's Personal Data Protection Law you may see, correct and delete your data. Contact us through Settings > Send feedback.

## Changes
If this policy changes, the "Last updated" date below changes too.$t$,
'{}'),

('terms', 'id', 'Syarat Layanan',
$t$Dengan memainkan Jetang Jetong, kamu setuju dengan syarat berikut.

## Akun
- Kamu login dengan akun Google dan bertanggung jawab atas aktivitas di akunmu.
- Satu orang, satu akun. Jangan memakai akun orang lain.

## Bermain dengan sopan
- Jangan memakai nama atau @username yang kasar, menghina, atau meniru orang lain.
- Jangan curang, memakai bug dengan sengaja, atau mengganggu pemain lain.
- Kami boleh mengganti nama yang melanggar atau menghentikan akun yang berulang kali melanggar.

## Hak cipta
Game, karakter, musik, dan gambar Jetang Jetong milik RAH Creatives. Kamu boleh membagikan tangkapan layar dan video permainanmu.

## Donasi
Donasi bersifat sukarela, tidak memberi keuntungan di dalam game, dan tidak bisa dikembalikan.

## Layanan apa adanya
Kami berusaha agar game selalu berjalan lancar, tapi tidak bisa menjamin game bebas gangguan. Fitur bisa berubah, ditambah, atau dihapus.

## Hukum yang berlaku
Syarat ini tunduk pada hukum Republik Indonesia.

## Perubahan
Kalau syarat ini berubah, tanggal "Terakhir diperbarui" di bawah ikut berubah. Dengan tetap bermain, kamu menyetujui syarat yang baru.

## Kontak
Pertanyaan tentang syarat ini bisa dikirim lewat Pengaturan > Kirim masukan.$t$,
'{}'),

('terms', 'en', 'Terms of Service',
$t$By playing Jetang Jetong you agree to these terms.

## Your account
- You sign in with a Google account and are responsible for what happens on it.
- One person, one account. Don't use someone else's account.

## Play nicely
- Don't use names or @usernames that are rude, insulting or pretend to be someone else.
- Don't cheat, exploit bugs on purpose, or harass other players.
- We may change a name that breaks these rules, or close an account that keeps breaking them.

## Ownership
The game, its characters, music and art belong to RAH Creatives. You may share screenshots and videos of your play.

## Donations
Donations are voluntary, give no in-game advantage, and are not refundable.

## As is
We try to keep the game running smoothly but cannot promise it will never be interrupted. Features may change, be added or be removed.

## Governing law
These terms are governed by the laws of the Republic of Indonesia.

## Changes
If these terms change, the "Last updated" date below changes too. By continuing to play you accept the new terms.

## Contact
Questions about these terms can be sent through Settings > Send feedback.$t$,
'{}'),

('donate', 'id', 'Dukung Jetang Jetong',
$t$Jetang Jetong dibuat oleh tim kecil di Indonesia dan bisa dimainkan gratis, tanpa iklan.

Kalau kamu suka, donasi membantu kami membuat minigame baru, musik, dan karakter. Donasi sepenuhnya sukarela dan tidak memberi keuntungan di dalam game.

Terima kasih sudah bermain!$t$,
'{"links": [{"label": "Saweria", "url": ""}, {"label": "Trakteer", "url": ""}]}'),

('donate', 'en', 'Support Jetang Jetong',
$t$Jetang Jetong is made by a small team in Indonesia and is free to play, with no ads.

If you enjoy it, a donation helps us make new minigames, music and characters. Donating is entirely voluntary and gives no in-game advantage.

Thank you for playing!$t$,
'{"links": [{"label": "Saweria", "url": ""}, {"label": "Trakteer", "url": ""}]}')

on conflict (slug, locale) do nothing;
