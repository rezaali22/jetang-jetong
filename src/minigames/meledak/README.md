# MELEDAK

An 8-player dynamite arena: P1 is a person, P2–P8 are bots. Whoever catches
the most opponents in 2 minutes wins. The approved prototype is the claude.ai
artifact "Meledak – Jetang Jetong" (`QGTs2bTwXsmKbfzXwrcE8c`). Its rules,
numbers and look are the source of truth.

## Layout

| File | What it does |
|---|---|
| `meledak_config.gd` + `assets/data/meledak_config.tres` | Every balance value, sound and the Koboi model |
| `meledak_arena_state.gd` | The rules as plain data with signals, at a fixed 60 ticks/s with a seeded RNG (no nodes) |
| `meledak_input.gd` | Per-player input struct (direction + drop) |
| `meledak_bot.gd` | Bot brain: danger map, escape, crate hunting, chasing |
| `meledak_view.gd` | Runs a round: fixed-step loop, 3D world, audio, HUD, results |
| `view/` | 3D: arena (`meledak_world`), players (`meledak_actor`), fire and particles (`meledak_fx`), dynamite, items, crates and pillars (`meledak_props`), P1's Koboi (`meledak_koboi`, `meledak_run_modifier`) |
| `ui/` | 2D: HUD, D-pad and button, name plates, how-to-play card, winner screen, the picker's live tile, colours and fonts |

Tests: `tests/unit/meledak/meledak_arena_state_test.gd`.

## Running

- **In the game:** `./dev.sh run`, then Pilih Minigame, then MELEDAK. The flow
  is the same as CEKIH: title intro, how-to-play card (5 s,
  `tutorial_seconds`), Get Ready, then the round.
- **Straight into a screen** (dev views of the menu scene):

  ```sh
  godot --path . res://src/menu/menu_screen.tscn -- --menu-view=meledak --no-session-guard
  ```

  | `--menu-view=` | Shows |
  |---|---|
  | `meledak` | A live round from the start (you play P1) |
  | `meledak-play` | 8 s into a round, bots playing P1 too |
  | `meledak-sudden` | Sudden death (pillars falling) |
  | `meledak-result` | The winner screen |
  | `meledak-how` | The how-to-play card |
  | `pick --menu-pick=meledak` | The picker with the MELEDAK tile selected |

  Add `--menu-seed=N` for a repeatable arena.

- **Keys:** arrows or WASD to move; Space or J to drop dynamite; Esc, Android Back or gamepad Start to quit (asks first).

## Koboi (P1)

P1 uses the rigged `assets/models/meledak/koboi.glb` at `koboi_scale` (1.25).
`MeledakRunModifier` (a `SkeletonModifier3D`) lowers the arms out of the
T-pose and drives a procedural run from the actor's `run_phase`. An
`AnimationPlayer` holds empty `idle`, `run` and `hit` clips. When real clips
are added, play them there and turn the modifier's `influence` down.
Clearing `koboi_model` in the config puts the shape-built chibi back.

**To do before release: decimate the model.** The GLB has about 19,400
triangles. Bring it down to 6–8k (Blender: Decimate modifier, Collapse, ratio
about 0.35, keeping UVs; then re-export the GLB with the same armature). At
about 50 px tall on screen nothing is lost, and the other seven players are
all low-poly.
