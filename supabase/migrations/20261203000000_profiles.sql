-- Jetang Jetong: player profiles.
--
-- Only the public face of a player lives here: the display name, the unique
-- @username and the chosen character. No e-mail (Supabase Auth keeps that in
-- auth.users) and no birth year (it stays on the phone).
--
-- Every account gets its profile from the database itself, the moment it
-- first signs in with Google (trigger on auth.users):
--   nickname  the Google name (whole when it fits 3-16 characters, else the
--             first word, else "Pemain")
--   username  made from the Google name, else the e-mail's first part:
--             "Reza Ali" -> reza_ali, or reza_ali_4821 when taken.
--             Required and unique, always.
-- Accounts that signed in before this ran get theirs at the end of the file.
--
-- Run once in Supabase: Dashboard > SQL Editor > New query > paste > Run.
-- Safe to run again.

create table if not exists public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  nickname     text not null default 'Pemain' check (char_length(nickname) between 1 and 32),
  -- Lower-case letters, digits and _ only; 3 to 16 (matches AuthRules / auth_config.tres).
  username     text not null unique check (username ~ '^[a-z0-9_]{3,16}$'),
  character_id text check (character_id is null or char_length(character_id) <= 64),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now()
);

alter table public.profiles enable row level security;

-- Signed-out visitors get nothing; signed-in players reach their own row only.
-- New Supabase projects grant nothing on new tables by default, so the
-- signed-in role is given its rights here; the policies below then limit
-- them to the player's own row.
revoke all on public.profiles from anon;
grant select, insert, update on public.profiles to authenticated;

drop policy if exists "profiles: read own" on public.profiles;
create policy "profiles: read own" on public.profiles
  for select to authenticated
  using ((select auth.uid()) = id);

drop policy if exists "profiles: insert own" on public.profiles;
create policy "profiles: insert own" on public.profiles
  for insert to authenticated
  with check ((select auth.uid()) = id);

drop policy if exists "profiles: update own" on public.profiles;
create policy "profiles: update own" on public.profiles
  for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- No delete policy: the row goes with the auth user (on delete cascade),
-- which only the delete-account Edge Function can remove.

-- Keep updated_at current.
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch
  before update on public.profiles
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Names made from the Google account
-- ---------------------------------------------------------------------------

-- Text as username characters: lower case, common accents folded, every run
-- of anything else one "_", no "_" at either end. "Ádi Putra-W" -> adi_putra_w
create or replace function public.username_base(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select trim(both '_' from regexp_replace(
    translate(lower(coalesce(p_text, '')),
      'àáâãäåèéêëìíîïòóôõöùúûüñçýÿ',
      'aaaaaaeeeeiiiiooooouuuuncyy'),
    '[^a-z0-9]+', '_', 'g'));
$$;

-- A free @username for this name / e-mail. The plain form first; when it is
-- taken, reserved or unusable, add four random digits until one is free.
create or replace function public.make_username(p_name text, p_email text)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_reserved constant text[] := array[
    'admin', 'moderator', 'jetangjetong', 'jetang_jetong', 'rahcreatives', 'support', 'official'];
  v_base text;
  v_try  text;
begin
  v_base := trim(both '_' from left(public.username_base(p_name), 16));
  if char_length(v_base) < 3 then
    v_base := trim(both '_' from left(public.username_base(split_part(coalesce(p_email, ''), '@', 1)), 16));
  end if;
  if char_length(v_base) < 3 or v_base = any (v_reserved) then
    v_base := 'pemain';
  end if;

  v_try := v_base;
  if v_base = 'pemain' or exists (select 1 from public.profiles where username = v_try) then
    loop
      v_try := trim(both '_' from left(v_base, 11)) || '_' || lpad(floor(random() * 10000)::int::text, 4, '0');
      exit when not exists (select 1 from public.profiles where username = v_try);
    end loop;
  end if;
  return v_try;
end;
$$;

-- The display name from the Google name: whole when it fits and has only
-- letters, digits, spaces, . and _; else the first word; else "Pemain".
create or replace function public.nickname_from_google(p_full text)
returns text
language plpgsql
immutable
set search_path = ''
as $$
declare
  v_full  text := regexp_replace(trim(coalesce(p_full, '')), '\s+', ' ', 'g');
  v_first text;
begin
  if char_length(v_full) between 3 and 16 and v_full ~ '^[[:alnum:] ._]+$' then
    return v_full;
  end if;
  v_first := left(split_part(v_full, ' ', 1), 16);
  if char_length(v_first) >= 3 and v_first ~ '^[[:alnum:]._]+$' then
    return v_first;
  end if;
  return 'Pemain';
end;
$$;

-- Makes the profile of one auth user (no-op when it already has one).
create or replace function public.create_profile_for(p_id uuid, p_meta jsonb, p_email text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name text := coalesce(p_meta ->> 'full_name', p_meta ->> 'name', '');
  v_nick text := public.nickname_from_google(v_name);
begin
  -- Two people can reach the same free name at the same moment; the loser
  -- of that race simply tries another.
  for i in 1..5 loop
    begin
      insert into public.profiles (id, nickname, username)
      values (p_id, v_nick, public.make_username(v_name, p_email))
      on conflict (id) do nothing;
      return;
    exception when unique_violation then
      null;
    end;
  end loop;
  -- Last resort, unique by construction: p_ + 14 hex digits of the user id.
  insert into public.profiles (id, nickname, username)
  values (p_id, v_nick, 'p_' || left(replace(p_id::text, '-', ''), 14))
  on conflict (id) do nothing;
end;
$$;

-- Helpers are for the database itself, not callable from the app.
revoke all on function public.username_base(text) from public, anon, authenticated;
revoke all on function public.make_username(text, text) from public, anon, authenticated;
revoke all on function public.nickname_from_google(text) from public, anon, authenticated;
revoke all on function public.create_profile_for(uuid, jsonb, text) from public, anon, authenticated;

-- Every new auth user (first Google sign-in) gets a complete profile.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform public.create_profile_for(new.id, coalesce(new.raw_user_meta_data, '{}'::jsonb), new.email);
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Players cannot read other rows, so "is this @username free?" goes through
-- this function. True when nobody else has it (the caller's own counts as free).
create or replace function public.username_available(p_username text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (
    select 1 from public.profiles
    where username = lower(p_username)
      and id <> (select auth.uid())
  );
$$;

revoke all on function public.username_available(text) from public, anon;
grant execute on function public.username_available(text) to authenticated;

-- Accounts that signed in before this file ran: one by one, so each new
-- username is seen by the next.
do $$
declare
  u record;
begin
  for u in
    select id, raw_user_meta_data, email from auth.users
    where id not in (select id from public.profiles)
  loop
    perform public.create_profile_for(u.id, coalesce(u.raw_user_meta_data, '{}'::jsonb), u.email);
  end loop;
end;
$$;
