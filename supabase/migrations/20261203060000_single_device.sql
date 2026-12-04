-- Jetang Jetong: one device per account.
--
-- Signing in on a phone makes it the account's device (claim_device). Any
-- other phone still holding a session for the account finds out on its
-- next check (device_status, every few seconds while the game is open,
-- and when it comes back to the foreground): it shows "Akunmu dipakai di
-- perangkat lain" and signs itself out. Until it does, every room and
-- score call from it is refused with 'session_replaced' (require_uid).
--
-- A device is told apart by its Supabase session (the session_id in the
-- access token; it stays the same across token refreshes), with an id the
-- app makes once per install as a fallback.
--
-- Accounts already signed in somewhere before this file ran have no row:
-- the first device to check in takes the account, the others are signed
-- out.
--
-- game_rules.single_device: 1 = on, 0 = off (any number of devices).
--
-- Run after 20261203050000_rooms_and_scores.sql. Safe to run again.

create table if not exists public.active_devices (
  user_id     uuid primary key references auth.users (id) on delete cascade,
  -- The Supabase session that holds the account (null when the token had
  -- no session_id; device_id decides then).
  session_id  uuid,
  -- Made by the app once per install (AccountStore.device_id).
  device_id   text not null check (char_length(device_id) between 8 and 64),
  -- Shown to the device that was signed out ("... di 2311DRK48G").
  device_name text check (device_name is null or char_length(device_name) <= 64),
  platform    text check (platform is null or char_length(platform) <= 32),
  claimed_at  timestamptz not null default now(),
  seen_at     timestamptz not null default now()
);

-- Only through the functions below.
alter table public.active_devices enable row level security;
revoke all on public.active_devices from anon, authenticated;

insert into public.game_rules (key, value, note) values
  ('single_device', 1, '1 = one device per account: signing in on another device signs this one out. 0 = off.')
on conflict (key) do nothing;

-- The session id inside the caller's access token, or null.
create or replace function public.current_session_id()
returns uuid
language plpgsql
stable
set search_path = ''
as $$
declare
  v text := (select auth.jwt()) ->> 'session_id';
begin
  if v is null or v !~ '^[0-9a-fA-F-]{36}$' then
    return null;
  end if;
  return v::uuid;
end;
$$;

-- The signed-in caller, or 'not_signed_in'. No device check.
create or replace function public.signed_in_uid()
returns uuid
language plpgsql
stable
set search_path = ''
as $$
declare
  v uuid := (select auth.uid());
begin
  if v is null then
    raise exception 'not_signed_in' using errcode = 'P0001';
  end if;
  return v;
end;
$$;

-- The signed-in caller, or an error: 'not_signed_in', or 'session_replaced'
-- when the account has moved to another device since this session began.
-- Every room and score call starts with this (20261203050000).
create or replace function public.require_uid()
returns uuid
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v     uuid := public.signed_in_uid();
  v_sid uuid;
begin
  if public.rule('single_device', 1) = 1 then
    v_sid := public.current_session_id();
    if v_sid is not null and exists (
        select 1 from public.active_devices d
        where d.user_id = v and d.session_id is not null and d.session_id <> v_sid) then
      raise exception 'session_replaced' using errcode = 'P0001';
    end if;
  end if;
  return v;
end;
$$;

-- Writes the caller's session and device as the account's one device.
create or replace function public.take_device(p_uid uuid, p_device text, p_name text, p_platform text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.active_devices (user_id, session_id, device_id, device_name, platform)
  values (p_uid, public.current_session_id(), p_device, left(nullif(trim(p_name), ''), 64), left(nullif(trim(p_platform), ''), 32))
  on conflict (user_id) do update set
    session_id  = excluded.session_id,
    device_id   = excluded.device_id,
    device_name = excluded.device_name,
    platform    = excluded.platform,
    claimed_at  = now(),
    seen_at     = now();
end;
$$;

revoke all on function public.current_session_id() from public, anon, authenticated;
revoke all on function public.signed_in_uid() from public, anon, authenticated;
revoke all on function public.require_uid() from public, anon, authenticated;
revoke all on function public.take_device(uuid, text, text, text) from public, anon, authenticated;

-- Right after a sign-in: this device takes the account. The seat in a room
-- the old device was in goes with it. Answers {replaced, previous_device}.
create or replace function public.claim_device(p_device text, p_name text default null, p_platform text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := public.signed_in_uid();
  v_sid  uuid := public.current_session_id();
  v_prev public.active_devices;
  v_replaced boolean := false;
begin
  if p_device is null or char_length(p_device) not between 8 and 64 then
    raise exception 'bad_value' using errcode = 'P0001';
  end if;
  select * into v_prev from public.active_devices where user_id = v_uid for update;
  if found then
    v_replaced := (v_sid is not null and v_prev.session_id is distinct from v_sid)
                  or (v_sid is null and v_prev.device_id <> p_device);
  end if;
  if v_replaced then
    perform public.leave_current_room(v_uid);
  end if;
  perform public.take_device(v_uid, p_device, p_name, p_platform);
  return jsonb_build_object(
    'replaced', v_replaced,
    'previous_device', case when v_replaced then v_prev.device_name end);
end;
$$;

-- The app's regular check: is this still the account's device?
-- {active: true}, or {active: false, device_name, since} once the account
-- has signed in elsewhere. An account with no device yet takes this one.
create or replace function public.device_status(p_device text, p_name text default null, p_platform text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.signed_in_uid();
  v_sid uuid := public.current_session_id();
  v     public.active_devices;
begin
  if public.rule('single_device', 1) <> 1 then
    return jsonb_build_object('active', true);
  end if;
  if p_device is null or char_length(p_device) not between 8 and 64 then
    raise exception 'bad_value' using errcode = 'P0001';
  end if;
  select * into v from public.active_devices where user_id = v_uid;
  if not found then
    perform public.take_device(v_uid, p_device, p_name, p_platform);
    return jsonb_build_object('active', true);
  end if;
  if (v_sid is not null and v.session_id = v_sid)
     or ((v_sid is null or v.session_id is null) and v.device_id = p_device) then
    update public.active_devices
    set seen_at = now(), session_id = coalesce(session_id, v_sid)
    where user_id = v_uid;
    return jsonb_build_object('active', true);
  end if;
  return jsonb_build_object('active', false, 'device_name', v.device_name, 'since', v.claimed_at);
end;
$$;

revoke all on function public.claim_device(text, text, text) from public, anon;
grant execute on function public.claim_device(text, text, text) to authenticated;
revoke all on function public.device_status(text, text, text) from public, anon;
grant execute on function public.device_status(text, text, text) to authenticated;

-- Let the API see the new functions straight away.
notify pgrst, 'reload schema';
