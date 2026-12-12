# MELEDAK

A dynamite arena with two modes, picked by how the player got there:

- **Lawan Bot:** P1 and one bot (P2, `bot_count`) at the level picked on
  the Lawan Bot screen (Santai, Sedang, Jago; Sedang is the prototype), with
  the same four ghosts as Main Sendiri. Blown-up ghosts and caught opponents
  both score; the higher score after 2 minutes wins. The bot starts on a
  spawn no ghost uses (top middle, across from P1).
- **Multiplayer (later):** players only, no ghosts.
- **Main Sendiri:** P1 alone with four ghosts (no bots). Ghosts wander and
  chase but never drop dynamite. A ghost caught in P1's blast is +1 and comes
  back at a corner 3 s later (any free tile once the corners have closed), rising (harmless while it blinks). A ghost
  touching P1 catches it: −1 (never below 0), back in 2.5 s. The arena has
  fewer crates (`solo_crate_chance`), so the ghosts have corridors. The end
  screen shows the score, the ghosts blown up and the times caught.

**Both modes: the arena shrinks.** Every 30 s (`shrink_every_seconds`) the
next outer ring fills with pillars, spiralling in from its top-left corner:
ring 1 at 1:30 left, ring 2 at 1:00, ring 3 at 0:30 (`shrink_rings`), each
with the "AWAS, PROYEK DITUTUP!" banner. A pillar landing on someone catches
them (no points). Nobody respawns on a ring tile still waiting for its
pillar. The timer burns red for the last 30 s (`hot_timer_seconds`).

The approved prototype is the claude.ai
artifact "Meledak – Jetang Jetong" (`QGTs2bTwXsmKbfzXwrcE8c`). Its rules,
numbers and look are the source of truth.

## Layout

| File | What it does |
|---|---|
| `meledak_config.gd` + `assets/data/meledak_config.tres` | Every balance value, sound and the Koboi model |
| `meledak_arena_state.gd` | The rules as plain data with signals, at a fixed 60 ticks/s with a seeded RNG (no nodes) |
| `meledak_input.gd` | Per-player input struct (direction + drop) |
| `meledak_bot.gd` | Bot brain: danger map, escape, crate hunting, chasing; per-level numbers in the config's Bots group |
| `meledak_ghost_brain.gd` | Main Sendiri ghosts: dodge (sometimes), chase P1, else wander without turning back |
| `meledak_view.gd` | Runs a round: fixed-step loop, 3D world, audio, HUD, results |
| `view/` | 3D: arena (`meledak_world`), players (`meledak_actor`), ghosts (`meledak_ghost_actor`), fire and particles (`meledak_fx`), dynamite, items, crates and pillars (`meledak_props`), P1's Koboi (`meledak_koboi`, `meledak_run_modifier`) |
| `ui/` | 2D: HUD, fixed joystick and button, name plates, how-to-play card, winner screen, the picker's live tile, colours and fonts |

Tests: `tests/unit/meledak/meledak_arena_state_test.gd`, `tests/unit/meledak/meledak_ghosts_test.gd`.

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
  | `meledak` | A live Main Sendiri round from the start (you play P1 against ghosts) |
  | `meledak-play` | 8 s into a round, a bot playing P1 too |
  | `meledak-sudden` | The first shrink wave (pillars falling on ring 1) |
  | `meledak-result` | The end screen (Main Sendiri: the score) |
  | `meledak-how` | The how-to-play card |

  Add `--menu-bot=santai|sedang|jago` to any of these for Lawan Bot at that
  level (the ghosts plus one bot, the winner screen, Lawan Bot's wording on the card).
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
