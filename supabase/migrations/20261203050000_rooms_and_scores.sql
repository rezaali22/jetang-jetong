-- Jetang Jetong: Main Bareng rooms, invites, and points for the rankings.
--
--   minigames      the catalog (ids match assets/data/minigames.tres)
--   game_rules     every tunable number (room limits, points, caps), editable
--                  in Table Editor without a new build
--   rooms          one row per room; the 4-letter code is unique among rooms
--                  that are not closed, so codes are reused once a room ends
--   room_players   who is in which room now (a player is in one room at most)
--   room_invites   "Undang" to a real account by @username
--   matches        one row per game started in a room (who was in it)
--   score_entries  every finished minigame: raw score + ranking points
--   player_points  running totals per player (all time and this week)
--
-- The app never writes these tables directly. Every change goes through the
-- functions below (security definer), which check who is calling and keep
-- the rules; row-level security lets a player read only rooms they are in
-- and invites they sent or received. Rankings are read through
-- leaderboard() / my_rank(), which show only public profile fields.
--
-- Run once in Supabase: Dashboard > SQL Editor > New query > paste > Run,
-- after 20261203040000_support_pages_design.sql. Safe to run again (rules
-- and catalog rows are upserted; tables and data are kept).

-- ---------------------------------------------------------------------------
-- Minigame catalog
-- ---------------------------------------------------------------------------

create table if not exists public.minigames (
  id         text primary key check (id ~ '^[a-z0-9_]{2,32}$'),
  name_id    text not null check (char_length(name_id) between 1 and 40),
  name_en    text not null check (char_length(name_en) between 1 and 40),
  sort       int  not null default 0,
  -- False hides it from scores (a minigame pulled from the game).
  enabled    boolean not null default true,
  created_at timestamptz not null default now()
);

alter table public.minigames enable row level security;
revoke all on public.minigames from anon, authenticated;
grant select on public.minigames to anon, authenticated;
drop policy if exists "minigames: read" on public.minigames;
create policy "minigames: read" on public.minigames for select to anon, authenticated using (true);

insert into public.minigames (id, name_id, name_en, sort) values
  ('balap_bakiak',  'Balap Bakiak',  'Clog Race',          1),
  ('panjat_pinang', 'Panjat Pinang', 'Greasy Pole',        2),
  ('tarik_tambang', 'Tarik Tambang', 'Tug of War',         3),
  ('makan_kerupuk', 'Makan Kerupuk', 'Cracker Munch',      4),
  ('balap_karung',  'Balap Karung',  'Sack Race',          5),
  ('egrang',        'Egrang',        'Stilts',             6),
  ('gobak_sodor',   'Gobak Sodor',   'Gate Guards',        7),
  ('bawa_kelereng', 'Bawa Kelereng', 'Marble Spoon',       8),
  ('petak_umpet',   'Petak Umpet',   'Hide and Seek',      9),
  ('rebutan_kursi', 'Rebutan Kursi', 'Musical Chairs',    10),
  ('lempar_sandal', 'Lempar Sandal', 'Sandal Toss',       11),
  ('ojek_ngebut',   'Ojek Ngebut',   'Speedy Ojek',       12),
  ('kucing_kabur',  'Kucing Kabur',  'Runaway Cat',       13),
  ('sambal_pedas',  'Sambal Pedas',  'Spicy Sambal',      14),
  ('gotong_royong', 'Gotong Royong', 'All Hands',         15)
on conflict (id) do update
  set name_id = excluded.name_id, name_en = excluded.name_en, sort = excluded.sort;

-- ---------------------------------------------------------------------------
-- Tunable numbers
-- ---------------------------------------------------------------------------

create table if not exists public.game_rules (
  key   text primary key check (key ~ '^[a-z0-9_]{2,48}$'),
  value int  not null,
  note  text
);

alter table public.game_rules enable row level security;
revoke all on public.game_rules from anon, authenticated;
grant select on public.game_rules to anon, authenticated;
drop policy if exists "game_rules: read" on public.game_rules;
create policy "game_rules: read" on public.game_rules for select to anon, authenticated using (true);

-- Insert missing keys only: a value changed in Table Editor survives a re-run.
insert into public.game_rules (key, value, note) values
  ('room_code_length',        4, 'Letters in a new room code (grows by one when codes run short).'),
  ('room_max_players',        8, 'Seats in a room, host included. Keep in step with lobby_config.tres.'),
  ('room_min_players',        2, 'Players needed before the host can start.'),
  ('room_stale_seconds',     45, 'A player not heard from for this long is dropped from the room.'),
  ('rooms_per_hour',         20, 'Rooms one player may open in an hour.'),
  ('invite_minutes',         30, 'An invite expires after this many minutes.'),
  ('invites_per_hour',       40, 'Invites one player may send in an hour.'),
  ('scores_per_hour',       240, 'Results one player may send in an hour.'),
  ('points_per_day',        400, 'Most ranking points one player can earn in a day (Asia/Jakarta).'),
  ('pts_solo_finish',         1, 'Main Sendiri: each minigame finished.'),
  ('pts_solo_best',           2, 'Main Sendiri: extra when beating your own best on that minigame.'),
  ('pts_bot_play',            1, 'Lawan Bot: finished without winning.'),
  ('pts_bot_win_santai',      2, 'Lawan Bot: a win on Santai.'),
  ('pts_bot_win_sedang',      4, 'Lawan Bot: a win on Sedang.'),
  ('pts_bot_win_jago',        6, 'Lawan Bot: a win on Jago.'),
  ('pts_group_place_1',      10, 'Main Bareng: 1st place in a round.'),
  ('pts_group_place_2',       6, 'Main Bareng: 2nd place.'),
  ('pts_group_place_3',       4, 'Main Bareng: 3rd place.'),
  ('pts_group_play',          2, 'Main Bareng: any other place.')
on conflict (key) do nothing;

-- A rule's value, or p_default when the row is missing.
create or replace function public.rule(p_key text, p_default int)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select value from public.game_rules where key = p_key), p_default);
$$;

revoke all on function public.rule(text, int) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Rooms
-- ---------------------------------------------------------------------------

create table if not exists public.rooms (
  id          uuid primary key default gen_random_uuid(),
  -- No 0/O or 1/I, so a code reads aloud cleanly (lobby_config.tres).
  code        text not null check (code ~ '^[A-HJ-NP-Z2-9]{4,8}$'),
  host_id     uuid not null references auth.users (id) on delete cascade,
  status      text not null default 'open' check (status in ('open', 'playing', 'closed')),
  rounds      int  not null default 5 check (rounds between 1 and 20),
  mode        text not null default 'random' check (mode in ('random', 'host')),
  privacy     text not null default 'private' check (privacy in ('private', 'public')),
  max_players int  not null default 8 check (max_players between 2 and 16),
  -- Goes up on every change a lobby shows, so a phone can tell an old
  -- answer from a newer one.
  version     bigint not null default 1,
  match_id    uuid,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  closed_at   timestamptz
);

-- The code is unique among rooms still in use; a closed room frees it.
create unique index if not exists rooms_code_live on public.rooms (code) where status <> 'closed';
create index if not exists rooms_host_created on public.rooms (host_id, created_at desc);

create table if not exists public.room_players (
  room_id      uuid not null references public.rooms (id) on delete cascade,
  user_id      uuid not null references auth.users (id) on delete cascade,
  -- Copied from the profile when joining, so the lobby needs no profile read.
  nickname     text not null check (char_length(nickname) between 1 and 32),
  username     text,
  character_id text,
  color_index  int  not null default 0 check (color_index between 0 and 31),
  ready        boolean not null default false,
  joined_at    timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  primary key (room_id, user_id)
);

-- One room at a time: the row goes when the player leaves or the room closes.
create unique index if not exists room_players_one_room on public.room_players (user_id);
create index if not exists room_players_seen on public.room_players (room_id, last_seen_at);

create table if not exists public.room_invites (
  id           uuid primary key default gen_random_uuid(),
  room_id      uuid not null references public.rooms (id) on delete cascade,
  from_user    uuid not null references auth.users (id) on delete cascade,
  to_user      uuid not null references auth.users (id) on delete cascade,
  status       text not null default 'pending' check (status in ('pending', 'accepted', 'declined', 'expired')),
  created_at   timestamptz not null default now(),
  responded_at timestamptz,
  unique (room_id, to_user)
);

create index if not exists room_invites_to on public.room_invites (to_user, status, created_at desc);
create index if not exists room_invites_from on public.room_invites (from_user, created_at desc);

create table if not exists public.matches (
  id         uuid primary key default gen_random_uuid(),
  room_id    uuid references public.rooms (id) on delete set null,
  -- Everyone in the room when the host pressed "Mulai main!".
  players    uuid[] not null,
  rounds     int not null,
  started_at timestamptz not null default now(),
  ended_at   timestamptz
);

alter table public.rooms drop constraint if exists rooms_match_fk;
alter table public.rooms add constraint rooms_match_fk
  foreign key (match_id) references public.matches (id) on delete set null;

-- Lobby changes bump the room's version (last_seen_at alone does not).
create or replace function public.rooms_bump()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.version = old.version + 1;
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists rooms_bump on public.rooms;
create trigger rooms_bump
  before update of host_id, status, rounds, mode, privacy, max_players, match_id on public.rooms
  for each row execute function public.rooms_bump();

create or replace function public.room_players_bump()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.rooms set version = version + 1, updated_at = now()
  where id = coalesce(new.room_id, old.room_id);
  return null;
end;
$$;

drop trigger if exists room_players_bump on public.room_players;
create trigger room_players_bump
  after insert or delete or update of ready, color_index, nickname, character_id on public.room_players
  for each row execute function public.room_players_bump();

-- Row-level security: read-only, and only what the player is part of.
alter table public.rooms enable row level security;
alter table public.room_players enable row level security;
alter table public.room_invites enable row level security;
alter table public.matches enable row level security;
revoke all on public.rooms, public.room_players, public.room_invites, public.matches from anon, authenticated;
grant select on public.rooms, public.room_players, public.room_invites, public.matches to authenticated;

-- Membership without tripping over room_players' own policy.
create or replace function public.in_room(p_room uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.room_players
    where room_id = p_room and user_id = (select auth.uid())
  );
$$;

revoke all on function public.in_room(uuid) from public, anon;
grant execute on function public.in_room(uuid) to authenticated;

drop policy if exists "rooms: members read" on public.rooms;
create policy "rooms: members read" on public.rooms
  for select to authenticated using (public.in_room(id));

drop policy if exists "room_players: members read" on public.room_players;
create policy "room_players: members read" on public.room_players
  for select to authenticated using (public.in_room(room_id));

drop policy if exists "room_invites: own read" on public.room_invites;
create policy "room_invites: own read" on public.room_invites
  for select to authenticated
  using ((select auth.uid()) in (from_user, to_user));

drop policy if exists "matches: players read" on public.matches;
create policy "matches: players read" on public.matches
  for select to authenticated using ((select auth.uid()) = any (players));

-- ---------------------------------------------------------------------------
-- Room helpers (not callable from the app)
-- ---------------------------------------------------------------------------

-- The signed-in caller, or an error. Made only when missing:
-- 20261203060000_single_device.sql replaces it with one that also checks
-- the device, and running this file again must not undo that.
do $do$
begin
  if to_regprocedure('public.require_uid()') is null then
    execute $f$
      create function public.require_uid()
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
      $$
    $f$;
  end if;
end;
$do$;

-- Closes a room: players and pending invites go, the code is free again.
create or replace function public.close_room(p_room uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.room_players where room_id = p_room;
  update public.room_invites set status = 'expired', responded_at = now()
  where room_id = p_room and status = 'pending';
  update public.matches set ended_at = now()
  where room_id = p_room and ended_at is null;
  update public.rooms set status = 'closed', closed_at = now(), match_id = null
  where id = p_room and status <> 'closed';
end;
$$;

-- Drops players not heard from lately, then closes an empty room or hands
-- the host role to whoever joined first.
create or replace function public.tidy_room(p_room uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_host uuid;
  v_next uuid;
begin
  delete from public.room_players
  where room_id = p_room
    and last_seen_at < now() - make_interval(secs => public.rule('room_stale_seconds', 45));

  select host_id into v_host from public.rooms where id = p_room and status <> 'closed';
  if not found then
    return;
  end if;
  if not exists (select 1 from public.room_players where room_id = p_room) then
    perform public.close_room(p_room);
    return;
  end if;
  if not exists (select 1 from public.room_players where room_id = p_room and user_id = v_host) then
    select user_id into v_next from public.room_players
    where room_id = p_room order by joined_at, user_id limit 1;
    update public.rooms set host_id = v_next where id = p_room;
    -- The new host's "ready" is the start button.
    update public.room_players set ready = true where room_id = p_room and user_id = v_next;
  end if;
end;
$$;

-- Rooms whose every player has gone quiet (phones closed mid-lobby).
create or replace function public.tidy_stale_rooms()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  r record;
begin
  for r in
    select rm.id from public.rooms rm
    where rm.status <> 'closed'
      and not exists (
        select 1 from public.room_players p
        where p.room_id = rm.id
          and p.last_seen_at >= now() - make_interval(secs => public.rule('room_stale_seconds', 45)))
    limit 50
  loop
    perform public.close_room(r.id);
  end loop;
end;
$$;

-- Takes the caller out of whatever room they are in.
create or replace function public.leave_current_room(p_uid uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_room uuid;
begin
  select room_id into v_room from public.room_players where user_id = p_uid;
  if found then
    delete from public.room_players where room_id = v_room and user_id = p_uid;
    perform public.tidy_room(v_room);
  end if;
end;
$$;

-- Adds the caller to a room with their profile's name and a free colour.
create or replace function public.seat_player(p_room uuid, p_uid uuid, p_host boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_prof  record;
  v_color int;
begin
  select nickname, username, character_id into v_prof from public.profiles where id = p_uid;
  select min(c) into v_color
  from generate_series(0, 7) c
  where c not in (select color_index from public.room_players where room_id = p_room);
  insert into public.room_players (room_id, user_id, nickname, username, character_id, color_index, ready)
  values (p_room, p_uid, coalesce(v_prof.nickname, 'Pemain'), v_prof.username, v_prof.character_id,
          coalesce(v_color, 0), p_host);
end;
$$;

-- What a lobby shows: the room, its players, and who is asking.
create or replace function public.room_snapshot(p_room uuid, p_uid uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'room', jsonb_build_object(
      'id', r.id, 'code', r.code, 'status', r.status, 'host_id', r.host_id,
      'rounds', r.rounds, 'mode', r.mode, 'privacy', r.privacy,
      'max_players', r.max_players, 'version', r.version, 'match_id', r.match_id),
    'players', coalesce((
      select jsonb_agg(jsonb_build_object(
        'user_id', p.user_id, 'nickname', p.nickname, 'username', p.username,
        'character_id', p.character_id, 'color_index', p.color_index,
        'ready', p.ready, 'is_host', p.user_id = r.host_id)
        order by p.joined_at, p.user_id)
      from public.room_players p where p.room_id = r.id), '[]'::jsonb),
    'me', p_uid,
    'in_room', exists (select 1 from public.room_players where room_id = r.id and user_id = p_uid))
  from public.rooms r where r.id = p_room;
$$;

-- The room locked for a change by its host, else an error.
create or replace function public.host_room(p_room uuid, p_uid uuid)
returns public.rooms
language plpgsql
security definer
set search_path = ''
as $$
declare
  v public.rooms;
begin
  select * into v from public.rooms where id = p_room for update;
  if not found or v.status = 'closed' then
    raise exception 'room_closed' using errcode = 'P0001';
  end if;
  if v.host_id <> p_uid then
    raise exception 'not_host' using errcode = 'P0001';
  end if;
  return v;
end;
$$;

revoke all on function public.require_uid() from public, anon, authenticated;
revoke all on function public.close_room(uuid) from public, anon, authenticated;
revoke all on function public.tidy_room(uuid) from public, anon, authenticated;
revoke all on function public.tidy_stale_rooms() from public, anon, authenticated;
revoke all on function public.leave_current_room(uuid) from public, anon, authenticated;
revoke all on function public.seat_player(uuid, uuid, boolean) from public, anon, authenticated;
revoke all on function public.room_snapshot(uuid, uuid) from public, anon, authenticated;
revoke all on function public.host_room(uuid, uuid) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Room calls (the app's RoomService)
-- Errors are raised as their message: not_signed_in, room_not_found,
-- room_full, room_started, room_closed, not_host, not_ready, too_few_players,
-- user_not_found, invite_self, invite_not_found, rate_limited, bad_value.
-- ---------------------------------------------------------------------------

-- Opens a room with a fresh code and the caller as host.
create or replace function public.create_room(p_rounds int default 5, p_mode text default 'random')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := public.require_uid();
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_len      int  := greatest(4, least(8, public.rule('room_code_length', 4)));
  v_code     text;
  v_room     uuid;
  v_try      int  := 0;
begin
  if p_rounds is null or p_rounds not between 1 and 20 or p_mode not in ('random', 'host') then
    raise exception 'bad_value' using errcode = 'P0001';
  end if;
  if (select count(*) from public.rooms
      where host_id = v_uid and created_at > now() - interval '1 hour') >= public.rule('rooms_per_hour', 20) then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;

  perform public.tidy_stale_rooms();
  perform public.leave_current_room(v_uid);

  loop
    v_try := v_try + 1;
    -- Codes running short: one letter longer after 10 misses.
    if v_try > 10 and v_len < 8 then
      v_len := v_len + 1;
      v_try := 1;
    end if;
    select string_agg(substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1), '')
      into v_code from generate_series(1, v_len);
    begin
      insert into public.rooms (code, host_id, rounds, mode, max_players)
      values (v_code, v_uid, p_rounds, p_mode, public.rule('room_max_players', 8))
      returning id into v_room;
      exit;
    exception when unique_violation then
      if v_len >= 8 and v_try >= 10 then
        raise;
      end if;
    end;
  end loop;

  perform public.seat_player(v_room, v_uid, true);
  return public.room_snapshot(v_room, v_uid);
end;
$$;

-- Joins the open room with this code (spaces and case ignored).
create or replace function public.join_room(p_code text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := public.require_uid();
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '\s', '', 'g'));
  v      public.rooms;
begin
  select * into v from public.rooms where code = v_code and status <> 'closed' for update;
  if not found then
    raise exception 'room_not_found' using errcode = 'P0001';
  end if;
  perform public.tidy_room(v.id);
  select * into v from public.rooms where id = v.id;
  if v.status = 'closed' then
    raise exception 'room_not_found' using errcode = 'P0001';
  end if;
  -- Already here (a second tap, or back after a lost connection).
  if exists (select 1 from public.room_players where room_id = v.id and user_id = v_uid) then
    update public.room_players set last_seen_at = now() where room_id = v.id and user_id = v_uid;
    return public.room_snapshot(v.id, v_uid);
  end if;
  if v.status = 'playing' then
    raise exception 'room_started' using errcode = 'P0001';
  end if;
  if (select count(*) from public.room_players where room_id = v.id) >= v.max_players then
    raise exception 'room_full' using errcode = 'P0001';
  end if;

  perform public.leave_current_room(v_uid);
  perform public.seat_player(v.id, v_uid, false);
  update public.room_invites set status = 'accepted', responded_at = now()
  where room_id = v.id and to_user = v_uid and status = 'pending';
  return public.room_snapshot(v.id, v_uid);
end;
$$;

-- The lobby's heartbeat: marks the caller as still here, drops players who
-- went quiet, and answers the room as it is now. in_room false means the
-- caller is no longer in it (left on another phone, kicked, or room closed).
create or replace function public.room_poll(p_room uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_uid();
begin
  update public.room_players set last_seen_at = now() where room_id = p_room and user_id = v_uid;
  perform public.tidy_room(p_room);
  if not exists (select 1 from public.rooms where id = p_room) then
    raise exception 'room_not_found' using errcode = 'P0001';
  end if;
  return public.room_snapshot(p_room, v_uid);
end;
$$;

create or replace function public.leave_room(p_room uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_uid();
begin
  delete from public.room_players where room_id = p_room and user_id = v_uid;
  perform public.tidy_room(p_room);
end;
$$;

create or replace function public.set_ready(p_room uuid, p_ready boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_uid();
begin
  update public.room_players set ready = coalesce(p_ready, false), last_seen_at = now()
  where room_id = p_room and user_id = v_uid
    and user_id <> (select host_id from public.rooms where id = p_room);
  if not exists (select 1 from public.room_players where room_id = p_room and user_id = v_uid) then
    raise exception 'room_closed' using errcode = 'P0001';
  end if;
  return public.room_snapshot(p_room, v_uid);
end;
$$;

-- The host changes rounds and/or mode (null keeps the current value).
create or replace function public.update_room(p_room uuid, p_rounds int default null, p_mode text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_uid();
  v     public.rooms := public.host_room(p_room, v_uid);
begin
  if v.status <> 'open' then
    raise exception 'room_started' using errcode = 'P0001';
  end if;
  if (p_rounds is not null and p_rounds not between 1 and 20)
     or (p_mode is not null and p_mode not in ('random', 'host')) then
    raise exception 'bad_value' using errcode = 'P0001';
  end if;
  update public.rooms
  set rounds = coalesce(p_rounds, rounds), mode = coalesce(p_mode, mode)
  where id = p_room;
  return public.room_snapshot(p_room, v_uid);
end;
$$;

-- "Mulai main!": everyone ready and enough players, then a match begins.
create or replace function public.start_room(p_room uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := public.require_uid();
  v       public.rooms;
  v_match uuid;
begin
  perform public.tidy_room(p_room);
  v := public.host_room(p_room, v_uid);
  if v.status <> 'open' then
    raise exception 'room_started' using errcode = 'P0001';
  end if;
  if (select count(*) from public.room_players where room_id = p_room) < public.rule('room_min_players', 2) then
    raise exception 'too_few_players' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.room_players where room_id = p_room and user_id <> v_uid and not ready) then
    raise exception 'not_ready' using errcode = 'P0001';
  end if;
  insert into public.matches (room_id, players, rounds)
  values (p_room, (select array_agg(user_id) from public.room_players where room_id = p_room), v.rounds)
  returning id into v_match;
  update public.rooms set status = 'playing', match_id = v_match where id = p_room;
  return public.room_snapshot(p_room, v_uid);
end;
$$;

-- The match is over: back to the lobby, guests un-ready for the next one.
create or replace function public.end_match(p_room uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_uid();
  v     public.rooms := public.host_room(p_room, v_uid);
begin
  update public.matches set ended_at = now() where id = v.match_id and ended_at is null;
  update public.room_players set ready = (user_id = v.host_id) where room_id = p_room;
  update public.rooms set status = 'open', match_id = null where id = p_room;
  return public.room_snapshot(p_room, v_uid);
end;
$$;

create or replace function public.kick_player(p_room uuid, p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_uid();
begin
  perform public.host_room(p_room, v_uid);
  if p_user <> v_uid then
    delete from public.room_players where room_id = p_room and user_id = p_user;
    update public.room_invites set status = 'expired', responded_at = now()
    where room_id = p_room and to_user = p_user and status = 'pending';
  end if;
  return public.room_snapshot(p_room, v_uid);
end;
$$;

-- "Undang": invites the account with this @username to the caller's room.
-- Answers the invitee's public name.
create or replace function public.invite_to_room(p_room uuid, p_username text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := public.require_uid();
  v_to   record;
  v_room public.rooms;
begin
  if not exists (select 1 from public.room_players where room_id = p_room and user_id = v_uid) then
    raise exception 'room_closed' using errcode = 'P0001';
  end if;
  select * into v_room from public.rooms where id = p_room;
  if v_room.status = 'closed' then
    raise exception 'room_closed' using errcode = 'P0001';
  end if;
  if (select count(*) from public.room_invites
      where from_user = v_uid and created_at > now() - interval '1 hour') >= public.rule('invites_per_hour', 40) then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;
  select id, nickname, username into v_to from public.profiles
  where username = lower(trim(both from ltrim(coalesce(p_username, ''), '@')));
  if not found then
    raise exception 'user_not_found' using errcode = 'P0001';
  end if;
  if v_to.id = v_uid then
    raise exception 'invite_self' using errcode = 'P0001';
  end if;
  insert into public.room_invites (room_id, from_user, to_user)
  values (p_room, v_uid, v_to.id)
  on conflict (room_id, to_user) do update
    set status = 'pending', from_user = excluded.from_user, created_at = now(), responded_at = null;
  return jsonb_build_object('nickname', v_to.nickname, 'username', v_to.username,
                            'in_room', exists (select 1 from public.room_players
                                               where room_id = p_room and user_id = v_to.id));
end;
$$;

-- Invites waiting for the caller, newest first: who asked, and the room code.
create or replace function public.my_invites()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := public.require_uid();
begin
  update public.room_invites set status = 'expired', responded_at = now()
  where to_user = v_uid and status = 'pending'
    and created_at < now() - make_interval(mins => public.rule('invite_minutes', 30));
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', i.id, 'room_id', i.room_id, 'code', r.code,
      'from_nickname', coalesce(fp.nickname, 'Pemain'), 'from_username', fp.username,
      'created_at', i.created_at)
      order by i.created_at desc)
    from public.room_invites i
    join public.rooms r on r.id = i.room_id and r.status = 'open'
    left join public.profiles fp on fp.id = i.from_user
    where i.to_user = v_uid and i.status = 'pending'
      and not exists (select 1 from public.room_players where room_id = i.room_id and user_id = v_uid)
  ), '[]'::jsonb);
end;
$$;

-- Accept (joins the room, answers its snapshot) or decline (answers null).
create or replace function public.respond_invite(p_invite uuid, p_accept boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := public.require_uid();
  v_code text;
begin
  select r.code into v_code
  from public.room_invites i join public.rooms r on r.id = i.room_id
  where i.id = p_invite and i.to_user = v_uid and i.status = 'pending' and r.status <> 'closed';
  if not found then
    raise exception 'invite_not_found' using errcode = 'P0001';
  end if;
  if not coalesce(p_accept, false) then
    update public.room_invites set status = 'declined', responded_at = now() where id = p_invite;
    return null;
  end if;
  return public.join_room(v_code);
end;
$$;

do $$
declare
  f text;
begin
  foreach f in array array[
    'public.create_room(int, text)', 'public.join_room(text)', 'public.room_poll(uuid)',
    'public.leave_room(uuid)', 'public.set_ready(uuid, boolean)', 'public.update_room(uuid, int, text)',
    'public.start_room(uuid)', 'public.end_match(uuid)', 'public.kick_player(uuid, uuid)',
    'public.invite_to_room(uuid, text)', 'public.my_invites()', 'public.respond_invite(uuid, boolean)']
  loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end;
$$;

-- ---------------------------------------------------------------------------
-- Scores and ranking points
-- ---------------------------------------------------------------------------

create table if not exists public.score_entries (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references auth.users (id) on delete cascade,
  minigame_id text not null references public.minigames (id),
  mode        text not null check (mode in ('solo', 'bot', 'group')),
  difficulty  text check (difficulty is null or difficulty in ('santai', 'sedang', 'jago')),
  -- The minigame's own score (higher is better).
  score       int  not null check (score between 0 and 1000000),
  -- Finishing place among players (bot and group; 1 = winner).
  place       smallint check (place is null or place between 1 and 16),
  players     smallint check (players is null or players between 1 and 16),
  -- Ranking points this result earned (from game_rules, capped per day).
  points      int  not null default 0 check (points >= 0),
  match_id    uuid references public.matches (id) on delete set null,
  round_no    smallint check (round_no is null or round_no between 1 and 20),
  created_at  timestamptz not null default now(),
  -- One result per player per round of a room match.
  unique (match_id, round_no, user_id)
);

create index if not exists score_entries_user on public.score_entries (user_id, created_at desc);
create index if not exists score_entries_board on public.score_entries (minigame_id, mode, score desc);

create table if not exists public.player_points (
  user_id      uuid primary key references auth.users (id) on delete cascade,
  total_points bigint not null default 0,
  -- Points since week_start (Monday, Asia/Jakarta); reset when a new week
  -- begins. Weekly rankings count only rows of the current week.
  week_points  int  not null default 0,
  week_start   date not null default (date_trunc('week', now() at time zone 'Asia/Jakarta'))::date,
  games_played int  not null default 0,
  wins         int  not null default 0,
  updated_at   timestamptz not null default now()
);

create index if not exists player_points_total on public.player_points (total_points desc);
create index if not exists player_points_week on public.player_points (week_start, week_points desc);

alter table public.score_entries enable row level security;
alter table public.player_points enable row level security;
revoke all on public.score_entries, public.player_points from anon, authenticated;
grant select on public.score_entries, public.player_points to authenticated;

drop policy if exists "score_entries: read own" on public.score_entries;
create policy "score_entries: read own" on public.score_entries
  for select to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "player_points: read own" on public.player_points;
create policy "player_points: read own" on public.player_points
  for select to authenticated using ((select auth.uid()) = user_id);

-- Records one finished minigame and awards its ranking points.
--   solo   pts_solo_finish, + pts_solo_best when it beats the player's best
--   bot    place 1 = pts_bot_win_<difficulty>, else pts_bot_play
--   group  needs p_match and p_round from a match the caller started in;
--          place 1..3 = pts_group_place_N, else pts_group_play
-- Points stop at points_per_day. Answers {points, total_points,
-- week_points, best, new_best}.
create or replace function public.submit_score(
  p_minigame   text,
  p_mode       text,
  p_score      int,
  p_difficulty text default null,
  p_place      int  default null,
  p_players    int  default null,
  p_match      uuid default null,
  p_round      int  default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := public.require_uid();
  v_today    date := (now() at time zone 'Asia/Jakarta')::date;
  v_week     date := (date_trunc('week', now() at time zone 'Asia/Jakarta'))::date;
  v_best     int;
  v_points   int  := 0;
  v_earned   int;
  v_match    public.matches;
  v_win      boolean := coalesce(p_place, 0) = 1;
  v_row      public.player_points;
begin
  if not exists (select 1 from public.minigames where id = p_minigame and enabled) then
    raise exception 'bad_value' using errcode = 'P0001';
  end if;
  if p_mode not in ('solo', 'bot', 'group') or p_score is null or p_score not between 0 and 1000000
     or (p_players is not null and p_players not between 1 and 16)
     or (p_place is not null and (p_place < 1 or p_place > coalesce(p_players, 16))) then
    raise exception 'bad_value' using errcode = 'P0001';
  end if;
  if (select count(*) from public.score_entries
      where user_id = v_uid and created_at > now() - interval '1 hour') >= public.rule('scores_per_hour', 240) then
    raise exception 'rate_limited' using errcode = 'P0001';
  end if;

  select max(score) into v_best from public.score_entries
  where user_id = v_uid and minigame_id = p_minigame and mode = p_mode;

  if p_mode = 'solo' then
    v_points := public.rule('pts_solo_finish', 1);
    if v_best is not null and p_score > v_best then
      v_points := v_points + public.rule('pts_solo_best', 2);
    end if;
  elsif p_mode = 'bot' then
    if p_difficulty is null or p_place is null or p_players is null or p_players not between 2 and 8 then
      raise exception 'bad_value' using errcode = 'P0001';
    end if;
    v_points := case when v_win then public.rule('pts_bot_win_' || p_difficulty, 2)
                     else public.rule('pts_bot_play', 1) end;
  else
    select * into v_match from public.matches where id = p_match;
    if not found or not (v_uid = any (v_match.players)) or p_round is null
       or p_round not between 1 and v_match.rounds or p_place is null then
      raise exception 'bad_value' using errcode = 'P0001';
    end if;
    if v_match.started_at < now() - interval '6 hours' then
      raise exception 'room_closed' using errcode = 'P0001';
    end if;
    if p_place > cardinality(v_match.players) then
      raise exception 'bad_value' using errcode = 'P0001';
    end if;
    v_points := case p_place
      when 1 then public.rule('pts_group_place_1', 10)
      when 2 then public.rule('pts_group_place_2', 6)
      when 3 then public.rule('pts_group_place_3', 4)
      else public.rule('pts_group_play', 2) end;
  end if;

  -- The daily cap.
  select coalesce(sum(points), 0) into v_earned from public.score_entries
  where user_id = v_uid and (created_at at time zone 'Asia/Jakarta')::date = v_today;
  v_points := greatest(0, least(v_points, public.rule('points_per_day', 400) - v_earned));

  begin
    insert into public.score_entries
      (user_id, minigame_id, mode, difficulty, score, place, players, points, match_id, round_no)
    values
      (v_uid, p_minigame, p_mode, p_difficulty, p_score, p_place,
       case when p_mode = 'group' then cardinality(v_match.players) else p_players end,
       v_points, case when p_mode = 'group' then p_match end, case when p_mode = 'group' then p_round end);
  exception when unique_violation then
    raise exception 'already_sent' using errcode = 'P0001';
  end;

  insert into public.player_points (user_id, total_points, week_points, week_start, games_played, wins)
  values (v_uid, v_points, v_points, v_week, 1, case when v_win then 1 else 0 end)
  on conflict (user_id) do update set
    total_points = public.player_points.total_points + excluded.total_points,
    week_points  = case when public.player_points.week_start = v_week
                        then public.player_points.week_points + excluded.week_points
                        else excluded.week_points end,
    week_start   = v_week,
    games_played = public.player_points.games_played + 1,
    wins         = public.player_points.wins + excluded.wins,
    updated_at   = now()
  returning * into v_row;

  return jsonb_build_object(
    'points', v_points, 'total_points', v_row.total_points, 'week_points', v_row.week_points,
    'best', greatest(coalesce(v_best, p_score), p_score),
    'new_best', v_best is null or p_score > v_best);
end;
$$;

-- The ranking: p_period 'all' (total points) or 'week' (this week's).
-- Only public profile fields; is_me marks the caller's row.
create or replace function public.leaderboard(p_period text default 'all', p_limit int default 50)
returns table (
  rank         bigint,
  nickname     text,
  username     text,
  character_id text,
  points       bigint,
  games_played int,
  wins         int,
  is_me        boolean)
language sql
stable
security definer
set search_path = ''
as $$
  with board as (
    select pp.user_id,
           case when p_period = 'week' then
             case when pp.week_start = (date_trunc('week', now() at time zone 'Asia/Jakarta'))::date
                  then pp.week_points else 0 end
           else pp.total_points end::bigint as pts,
           pp.games_played, pp.wins
    from public.player_points pp
  )
  select rank() over (order by b.pts desc) as rank,
         pr.nickname, pr.username, pr.character_id, b.pts, b.games_played, b.wins,
         b.user_id = (select auth.uid())
  from board b join public.profiles pr on pr.id = b.user_id
  where b.pts > 0
  order by b.pts desc, pr.username
  limit greatest(1, least(coalesce(p_limit, 50), 100));
$$;

-- The caller's own place (rank null until they have points).
create or replace function public.my_rank(p_period text default 'all')
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with board as (
    select user_id,
           case when p_period = 'week' then
             case when week_start = (date_trunc('week', now() at time zone 'Asia/Jakarta'))::date
                  then week_points else 0 end
           else total_points end::bigint as pts
    from public.player_points
  ), me as (
    select pts from board where user_id = (select auth.uid())
  )
  select jsonb_build_object(
    'points', coalesce((select pts from me), 0),
    'rank', case when coalesce((select pts from me), 0) > 0
                 then 1 + (select count(*) from board where pts > (select pts from me)) end,
    'players', (select count(*) from board where pts > 0));
$$;

-- Best score per player on one minigame (one mode), highest first.
create or replace function public.minigame_board(p_minigame text, p_mode text default 'solo', p_limit int default 20)
returns table (rank bigint, nickname text, username text, score int, is_me boolean)
language sql
stable
security definer
set search_path = ''
as $$
  with best as (
    select user_id, max(score) as score
    from public.score_entries
    where minigame_id = p_minigame and mode = p_mode
    group by user_id
  )
  select rank() over (order by b.score desc), pr.nickname, pr.username, b.score,
         b.user_id = (select auth.uid())
  from best b join public.profiles pr on pr.id = b.user_id
  order by b.score desc, pr.username
  limit greatest(1, least(coalesce(p_limit, 20), 100));
$$;

do $$
declare
  f text;
begin
  foreach f in array array[
    'public.submit_score(text, text, int, text, int, int, uuid, int)',
    'public.leaderboard(text, int)', 'public.my_rank(text)', 'public.minigame_board(text, text, int)']
  loop
    execute format('revoke all on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end;
$$;

-- Let the API see the new tables and functions straight away.
notify pgrst, 'reload schema';
