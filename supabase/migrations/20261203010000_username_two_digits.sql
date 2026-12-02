-- Jetang Jetong: every @username holds at least 2 digits (reza_ali_27).
--
-- Runs after 20261203000000_profiles.sql. Run once in Supabase:
-- Dashboard > SQL Editor > New query > paste > Run. Safe to run again.
--
-- 1. make_username() always adds random digits: 2 digits first, 3 after 10
--    tries, then 4, until the name is free.
-- 2. Usernames already made without 2 digits get new ones.
-- 3. The table refuses any username without 2 digits, so the rule also
--    holds for names players type in Kelola Akun (which checks it first).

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
  v_base   text;
  v_try    text;
  v_digits int;
  v_n      int := 0;
begin
  v_base := trim(both '_' from left(public.username_base(p_name), 16));
  if char_length(v_base) < 3 then
    v_base := trim(both '_' from left(public.username_base(split_part(coalesce(p_email, ''), '@', 1)), 16));
  end if;
  if char_length(v_base) < 3 or v_base = any (v_reserved) then
    v_base := 'pemain';
  end if;

  loop
    v_digits := case when v_n < 10 then 2 when v_n < 20 then 3 else 4 end;
    v_try := trim(both '_' from left(v_base, 16 - v_digits - 1)) || '_'
          || lpad(floor(random() * power(10, v_digits))::int::text, v_digits, '0');
    exit when not exists (select 1 from public.profiles where username = v_try);
    v_n := v_n + 1;
  end loop;
  return v_try;
end;
$$;

revoke all on function public.make_username(text, text) from public, anon, authenticated;

-- Same as before, but the last-resort name now ends in digits too.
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
  -- Last resort: p_ + 10 hex digits of the user id + _ + 2 digits.
  insert into public.profiles (id, nickname, username)
  values (p_id, v_nick,
          'p_' || left(replace(p_id::text, '-', ''), 10) || '_' || lpad(floor(random() * 100)::int::text, 2, '0'))
  on conflict (id) do nothing;
end;
$$;

revoke all on function public.create_profile_for(uuid, jsonb, text) from public, anon, authenticated;

-- Existing usernames without 2 digits: a new one from the old one
-- ("reza_ali" -> "reza_ali_27"), one row at a time.
do $$
declare
  r record;
begin
  for r in
    select id, username from public.profiles
    where username !~ '[0-9][^0-9]*[0-9]'
  loop
    update public.profiles
    set username = public.make_username(r.username, '')
    where id = r.id;
  end loop;
end;
$$;

-- The rule, enforced by the table from now on.
alter table public.profiles drop constraint if exists profiles_username_check;
alter table public.profiles drop constraint if exists profiles_username_format;
alter table public.profiles add constraint profiles_username_format
  check (username ~ '^[a-z0-9_]{3,16}$' and username ~ '[0-9][^0-9]*[0-9]');
