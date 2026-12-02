-- Jetang Jetong: the Dukungan pages as drawn on the design canvas (boards
-- Kirim masukan, Kebijakan privasi, Syarat layanan, Donasi; 2026-12-03).
--
--   feedback   + device info, log tail and an attached screenshot
--   storage    bucket feedback-screenshots: players upload into their own
--              folder (<user id>/<name>.jpg) and can never read them back
--   donations  one row per Google Play donation (transaction id, amount);
--              kept without a name when the account is deleted
--   app_pages  the design's words: feedback and donate labels, the eight
--              feedback categories, the ten amounts and their Play product
--              ids; privacy and terms lose the numbering and footer
--
-- Run once in Supabase: Dashboard > SQL Editor > New query > paste > Run,
-- after 20261203030000_legal_pages_from_artifact.sql. It overwrites the
-- data/title of the feedback and donate rows and the data of the privacy
-- and terms rows; safe to run again.

-- ---------------------------------------------------------------------------
-- Feedback: device info, log and screenshot
-- ---------------------------------------------------------------------------

alter table public.feedback
  add column if not exists device jsonb
    check (device is null or (jsonb_typeof(device) = 'object' and pg_column_size(device) <= 2000)),
  add column if not exists log text
    check (log is null or char_length(log) <= 8000),
  -- Path inside the feedback-screenshots bucket: <user id>/<name>.jpg
  add column if not exists screenshot_path text
    check (screenshot_path is null or screenshot_path ~ '^[0-9a-f-]{36}/[A-Za-z0-9_-]{1,64}\.jpg$');

grant insert (device, log, screenshot_path) on public.feedback to authenticated;

-- As in 20261203020000_support_pages.sql, plus: a screenshot must sit in the
-- sender's own folder.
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

  if new.screenshot_path is not null and split_part(new.screenshot_path, '/', 1) <> new.user_id::text then
    raise exception 'feedback_bad_screenshot' using errcode = 'P0001';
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

-- ---------------------------------------------------------------------------
-- Storage: feedback screenshots
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('feedback-screenshots', 'feedback-screenshots', false, 2097152, array['image/jpeg'])
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Upload only, only into the player's own folder. No read, update or delete
-- policy: the team reads them in the dashboard, and the delete-account
-- function removes them with the service key.
drop policy if exists "feedback screenshots: upload own" on storage.objects;
create policy "feedback screenshots: upload own" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'feedback-screenshots'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- ---------------------------------------------------------------------------
-- Donations (Google Play)
-- ---------------------------------------------------------------------------

create table if not exists public.donations (
  id             bigint generated always as identity primary key,
  -- Null once the account is deleted: the transaction record stays.
  user_id        uuid default auth.uid() references auth.users (id) on delete set null,
  product_id     text not null check (product_id ~ '^[a-z0-9][a-z0-9_.]{0,63}$'),
  order_id       text not null default '' check (char_length(order_id) <= 64),
  purchase_token text not null unique check (char_length(purchase_token) between 1 and 512),
  amount_idr     integer check (amount_idr is null or amount_idr between 0 and 100000000),
  created_at     timestamptz not null default now()
);

alter table public.donations enable row level security;

revoke all on public.donations from anon, authenticated;
grant insert (product_id, order_id, purchase_token, amount_idr) on public.donations to authenticated;

drop policy if exists "donations: insert own" on public.donations;
create policy "donations: insert own" on public.donations
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

-- ---------------------------------------------------------------------------
-- Page words, from the design boards
-- ---------------------------------------------------------------------------

update public.app_pages set title = 'Kirim Masukan', body = '', data = $j${
  "question": "Masukannya soal apa?",
  "message_label": "Ceritakan masalahnya",
  "placeholder": "Apa yang terjadi? Di minigame apa? Langkah apa yang kamu lakukan sebelum error muncul?",
  "attach": "Lampirkan tangkapan layar",
  "attached": "Tangkapan layar terlampir",
  "device_info": "Sertakan info perangkat & log (membantu kami cari bug)",
  "reply_to": "Balasan dikirim ke {email}",
  "send": "Kirim masukan",
  "categories": [
    {"id": "bug", "label": "Bug atau error", "icon": "bug"},
    {"id": "net", "label": "Koneksi & room", "icon": "wifi"},
    {"id": "idea", "label": "Ide & saran", "icon": "bulb"},
    {"id": "pay", "label": "Donasi & pembayaran", "icon": "heart"},
    {"id": "ads", "label": "Iklan", "icon": "megaphone"},
    {"id": "acct", "label": "Akun & login", "icon": "user"},
    {"id": "report", "label": "Laporkan pemain", "icon": "flag"},
    {"id": "other", "label": "Lainnya", "icon": "dots"}
  ],
  "min_length": 10, "max_length": 1000, "max_per_hour": 5, "screenshot_max_side": 1280
}$j$::jsonb
where slug = 'feedback' and locale = 'id';

update public.app_pages set title = 'Send Feedback', body = '', data = $j${
  "question": "What is it about?",
  "message_label": "Tell us what happened",
  "placeholder": "What happened? In which minigame? What did you do just before the error?",
  "attach": "Attach a screenshot",
  "attached": "Screenshot attached",
  "device_info": "Include device info & logs (helps us find bugs)",
  "reply_to": "Reply goes to {email}",
  "send": "Send feedback",
  "categories": [
    {"id": "bug", "label": "Bug or error", "icon": "bug"},
    {"id": "net", "label": "Connection & rooms", "icon": "wifi"},
    {"id": "idea", "label": "Ideas & suggestions", "icon": "bulb"},
    {"id": "pay", "label": "Donations & payments", "icon": "heart"},
    {"id": "ads", "label": "Ads", "icon": "megaphone"},
    {"id": "acct", "label": "Account & sign-in", "icon": "user"},
    {"id": "report", "label": "Report a player", "icon": "flag"},
    {"id": "other", "label": "Other", "icon": "dots"}
  ],
  "min_length": 10, "max_length": 1000, "max_per_hour": 5, "screenshot_max_side": 1280
}$j$::jsonb
where slug = 'feedback' and locale = 'en';

update public.app_pages set title = 'Donasi',
  body = 'Donasimu bantu kami bikin minigame baru dan menjaga server tetap jalan. Donasi tidak mengubah apa pun di dalam game.',
  data = $j${
  "heading": "Dukung RAH Creatives",
  "amount_label": "Pilih nominal",
  "note": "Dibayar memakai saldo Google Play atau metode pembayaran di akun Google Play-mu. Pengembalian dana mengikuti kebijakan Google Play.",
  "button": "Donasi {amount} lewat Google Play",
  "default_index": 1,
  "amounts": [
    {"product_id": "donasi_10000", "label": "Rp10.000", "idr": 10000},
    {"product_id": "donasi_20000", "label": "Rp20.000", "idr": 20000},
    {"product_id": "donasi_30000", "label": "Rp30.000", "idr": 30000},
    {"product_id": "donasi_40000", "label": "Rp40.000", "idr": 40000},
    {"product_id": "donasi_50000", "label": "Rp50.000", "idr": 50000},
    {"product_id": "donasi_60000", "label": "Rp60.000", "idr": 60000},
    {"product_id": "donasi_70000", "label": "Rp70.000", "idr": 70000},
    {"product_id": "donasi_80000", "label": "Rp80.000", "idr": 80000},
    {"product_id": "donasi_90000", "label": "Rp90.000", "idr": 90000},
    {"product_id": "donasi_100000", "label": "Rp100.000", "idr": 100000}
  ]
}$j$::jsonb
where slug = 'donate' and locale = 'id';

update public.app_pages set title = 'Donate',
  body = 'Your donation helps us build new minigames and keep the servers running. Donations do not change anything in the game.',
  data = $j${
  "heading": "Support RAH Creatives",
  "amount_label": "Choose an amount",
  "note": "Paid with your Google Play balance or the payment method on your Google Play account. Refunds follow Google Play policy.",
  "button": "Donate {amount} with Google Play",
  "default_index": 1,
  "amounts": [
    {"product_id": "donasi_10000", "label": "IDR 10,000", "idr": 10000},
    {"product_id": "donasi_20000", "label": "IDR 20,000", "idr": 20000},
    {"product_id": "donasi_30000", "label": "IDR 30,000", "idr": 30000},
    {"product_id": "donasi_40000", "label": "IDR 40,000", "idr": 40000},
    {"product_id": "donasi_50000", "label": "IDR 50,000", "idr": 50000},
    {"product_id": "donasi_60000", "label": "IDR 60,000", "idr": 60000},
    {"product_id": "donasi_70000", "label": "IDR 70,000", "idr": 70000},
    {"product_id": "donasi_80000", "label": "IDR 80,000", "idr": 80000},
    {"product_id": "donasi_90000", "label": "IDR 90,000", "idr": 90000},
    {"product_id": "donasi_100000", "label": "IDR 100,000", "idr": 100000}
  ]
}$j$::jsonb
where slug = 'donate' and locale = 'en';

-- The design shows the documents without section numbers or a footer.
update public.app_pages set data = '{}'::jsonb where slug in ('privacy', 'terms');
