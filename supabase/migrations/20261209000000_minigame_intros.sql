-- Jetang Jetong: each minigame's short description for its intro.
--
-- The intro before a round (between "Pilih minigame" and GET READY!) slams
-- in a short description of the minigame under its name; the game reads it
-- from these columns (src/minigames/intro/minigame_intro_texts.gd) and keeps
-- a copy on the phone. A minigame left empty shows its name instead, so the
-- others can be filled in here later, one update at a time. Each line is
-- at most 3 words (by agreement, not checked anywhere): it is shown one word
-- per line, the last word shouting ("!" is added by the game, so leave it
-- off). Safe to run again.
--
-- Reading needs nothing new: minigames is already readable by everyone
-- (20261203050000_rooms_and_scores.sql).

alter table public.minigames add column if not exists intro_id text;
alter table public.minigames add column if not exists intro_en text;

update public.minigames
   set intro_id = 'Kartu terbesar menang',
       intro_en = 'Highest card wins'
 where id = 'cekih';
