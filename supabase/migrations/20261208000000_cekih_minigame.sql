-- Jetang Jetong: the Cekih minigame.
--
-- Cekih joins "Pilih minigame" as the 14th card, between Kucing Kabur and
-- Sambal Pedas (res://assets/data/minigames.tres), so its scores need a row
-- here (scores.minigame_id references public.minigames). The two cards after
-- it move down one place. Safe to run again.

insert into public.minigames (id, name_id, name_en, sort) values
  ('cekih',         'Cekih',         'Cekih',        14),
  ('sambal_pedas',  'Sambal Pedas',  'Spicy Sambal', 15),
  ('gotong_royong', 'Gotong Royong', 'All Hands',    16)
on conflict (id) do update
  set name_id = excluded.name_id, name_en = excluded.name_en, sort = excluded.sort;
