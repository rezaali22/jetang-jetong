-- Jetang Jetong: the TOTEM minigame, shown as Peti Kemas / Container.
--
-- It keeps the id 'totem' (the code's name for it) and joins "Pilih minigame" after Meledak, between Meledak and Sambal
-- Pedas (res://assets/data/minigames.tres), so its scores need a row here
-- (scores.minigame_id references public.minigames). Its name and intro line
-- come from this row (src/minigames/intro/minigame_intro_texts.gd). The
-- intro line leaves the "!" off: the game adds it to the last word. The two
-- cards after it move down one place. Meledak's row was added by hand and is
-- left as it is. Safe to run again.

insert into public.minigames (id, name_id, name_en, intro_id, intro_en, sort) values
  ('totem', 'Peti Kemas', 'Container', 'Habiskan kontainernya', 'Clear the stack', 16)
on conflict (id) do update
  set name_id  = excluded.name_id,
      name_en  = excluded.name_en,
      intro_id = excluded.intro_id,
      intro_en = excluded.intro_en,
      sort     = excluded.sort;

update public.minigames set sort = 17 where id = 'sambal_pedas';
update public.minigames set sort = 18 where id = 'gotong_royong';
