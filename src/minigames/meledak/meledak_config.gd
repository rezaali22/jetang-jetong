## Every MELEDAK number in one place, to tune at playtests without touching
## the logic. Values live in res://assets/data/meledak_config.tres; the
## defaults here are the approved prototype's (artifact "Meledak – Jetang
## Jetong", 2026-12-10). Times are seconds, distances tiles.
##
## Example:
##   var cfg: MeledakConfig = load(MeledakConfig.DEFAULT_PATH)
##   var state := MeledakArenaState.new(cfg, 1234)
class_name MeledakConfig
extends Resource

const DEFAULT_PATH := "res://assets/data/meledak_config.tres"

@export_group("Round")
## How long the round lasts after GO!.
@export_range(10.0, 600.0) var round_seconds: float = 120.0
## The 3-2-1 before GO!: players may already walk, but not drop dynamite.
@export_range(0.0, 10.0) var warmup_seconds: float = 3.0
## Logic ticks per second (fixed timestep; the same on every device).
@export_range(10, 240) var ticks_per_second: int = 60
## Everything freezes this long when someone is caught (hit-stop).
@export_range(0.0, 0.5) var hitstop_seconds: float = 0.07
## Players in the round (people plus bots).
@export_range(1, 8) var player_count: int = 8

## How long the how-to-play card stays before Get Ready (reading time).
@export_range(1.0, 15.0) var tutorial_seconds: float = 5.0

@export_group("Arena")
## Grid size including the outer wall.
@export_range(7, 41) var cols: int = 23
@export_range(7, 41) var rows: int = 17
## Chance that an empty tile gets a crate (rolled on the top-left quarter,
## then mirrored four ways).
@export_range(0.0, 1.0) var crate_chance: float = 0.38
## Tiles this close to a spawn (Manhattan) stay empty.
@export_range(0, 4) var spawn_clear_radius: int = 2
## Spawn tile per player index (P1 first: bottom middle).
@export var spawns: PackedVector2Array = PackedVector2Array([
	Vector2(11, 15), Vector2(21, 1), Vector2(1, 15), Vector2(21, 15),
	Vector2(1, 1), Vector2(11, 1), Vector2(1, 8), Vector2(21, 8)])

@export_group("Player")
## Walking speed in tiles per second, the boost per shoe, and the cap.
@export var base_speed: float = 4.0
@export var speed_step: float = 0.6
@export var max_speed: float = 6.4
## Dynamite out at once: start, cap (one more per item).
@export_range(1, 10) var base_bombs: int = 1
@export_range(1, 10) var max_bombs: int = 5
## Blast reach in tiles: start, cap (one more per item).
@export_range(1, 20) var base_range: int = 2
@export_range(1, 20) var max_range: int = 6
## A direction pressed this long before a crossing still turns there.
@export_range(0.0, 0.5) var turn_buffer_seconds: float = 0.18

@export_group("Dynamite")
## The fuse.
@export_range(0.5, 6.0) var fuse_seconds: float = 2.2
## Dynamite caught in a blast goes off this soon (chain reaction).
@export_range(0.0, 1.0) var chain_seconds: float = 0.09
## The fire reaches each next tile this much later.
@export_range(0.0, 0.2) var spread_seconds_per_tile: float = 0.025
## Fire kills from 0 to this, in each tile's own time.
@export_range(0.05, 2.0) var lethal_seconds: float = 0.45
## The blast is gone after this (fire grows 0-0.07, full to 0.33, shrinks to 0.55).
@export_range(0.1, 3.0) var blast_seconds: float = 0.7

@export_group("Crates and items")
## A crate takes this long to break (flash, crack, planks).
@export_range(0.0, 1.0) var crate_break_seconds: float = 0.15
## Chance a broken crate leaves an item (fire, dynamite, shoe, equally).
@export_range(0.0, 1.0) var item_drop_chance: float = 0.32
## A new item can't burn for this long, and can't be picked up for this long.
@export_range(0.0, 3.0) var item_fireproof_seconds: float = 0.6
@export_range(0.0, 3.0) var item_pickup_delay: float = 0.2
## An item dropped by a caught player: fireproof this long.
@export_range(0.0, 3.0) var dropped_item_fireproof_seconds: float = 1.0

@export_group("Respawn and score")
## A caught player is back after this, then blinks (can't be caught) this long.
@export_range(0.0, 10.0) var respawn_seconds: float = 2.5
@export_range(0.0, 10.0) var respawn_invulnerable_seconds: float = 2.0
## The human player respawns below this row when possible (the top HUD covers rows 0-2).
@export_range(0, 10) var human_min_respawn_row: int = 3
## Points to the dynamite's owner per opponent caught; lost for catching yourself.
@export_range(0, 10) var kill_points: int = 1
@export_range(0, 10) var self_kill_penalty: int = 1

@export_group("Sudden death")
## The last this-many seconds: pillars fall on the outer rings, spiralling in.
@export_range(0.0, 120.0) var sudden_death_seconds: float = 30.0
@export_range(0, 5) var sudden_death_rings: int = 2
## One pillar every this-many seconds; each falls for fall_seconds.
@export_range(0.05, 2.0) var pillar_interval_seconds: float = 0.22
@export_range(0.05, 2.0) var pillar_fall_seconds: float = 0.4
## Bots treat this many next pillars as danger.
@export_range(0, 10) var pillar_warning_count: int = 4

@export_group("Bots")
## Difficulty presets in [member BotConfig.difficulty_ids] order
## (Mudah, Sedang, Jago). Sedang is the prototype.
## Chance to drop dynamite when an opponent is in line within reach.
@export var bot_enemy_bomb_chance: PackedFloat32Array = PackedFloat32Array([0.45, 0.75, 0.9])
## Chance to drop dynamite next to a crate.
@export var bot_crate_bomb_chance: PackedFloat32Array = PackedFloat32Array([0.4, 0.55, 0.65])
## Chance a bot walks to an opponent rather than a crate or item.
@export var bot_hunt_chance: PackedFloat32Array = PackedFloat32Array([0.3, 0.5, 0.7])
## Chance to stand still a moment when there is nothing to do.
@export var bot_idle_chance: PackedFloat32Array = PackedFloat32Array([0.45, 0.3, 0.15])
## Reaction delay: after reaching a tile, a bot waits this long before
## deciding again (not when in danger).
@export var bot_reaction_seconds: PackedFloat32Array = PackedFloat32Array([0.14, 0.0, 0.0])
## The idle pause is between these.
@export var bot_idle_min_seconds: float = 0.15
@export var bot_idle_max_seconds: float = 0.45
## A bot drops dynamite only with a safe tile at most this many steps away.
@export_range(1, 20) var bot_escape_steps: int = 7
## Fleeing looks this far; items count when at most this far.
@export_range(1, 40) var bot_flee_steps: int = 12
@export_range(1, 40) var bot_item_steps: int = 8
@export_range(1, 60) var bot_search_steps: int = 30
## A tile counts as unsafe to step on when it goes off within this window
## around the bot's arrival (before .. after).
@export var bot_arrive_margin_before: float = 0.7
@export var bot_arrive_margin_after: float = 0.55
## Difficulty used when a round has no pick (Main Sendiri).
@export_range(0, 2) var default_bot_difficulty: int = 1

@export_group("Sound")
@export var music: AudioStream
@export_range(-40.0, 6.0) var music_volume_db: float = -8.0
@export var explosion_sound: AudioStream
## Explosions overlapping: each extra one is this much quieter (down to the floor).
@export_range(0.0, 12.0) var explosion_duck_db: float = 3.0
@export_range(-40.0, 0.0) var explosion_floor_db: float = -18.0
## Played for everyone on the winner screen (CEKIH's result music).
@export var win_sound: AudioStream
## A short sting before the result music when P1 did not win.
@export var lose_sound: AudioStream
## Dropping a stick of dynamite.
@export var place_sound: AudioStream
## Picking up a power-up.
@export var pickup_sound: AudioStream
@export_range(-40.0, 6.0) var sfx_volume_db: float = -10.0
## The results take taps only after this (presses mashed at the end don't close them).
@export_range(0.0, 5.0) var result_tap_lock_seconds: float = 1.0

@export_group("Look")
## P1's rigged model (Koboi, feet at the origin, facing +Z). Empty keeps
## the chibi made of shapes.
@export var koboi_model: PackedScene
## How much bigger than the GLB Koboi stands (the prompt's ~1.25).
@export_range(0.2, 4.0) var koboi_scale: float = 1.25


## The fixed step in seconds.
func tick_seconds() -> float:
	return 1.0 / float(ticks_per_second)


## [param values][difficulty], clamped to the array (or [param fallback] when empty).
static func pick(values: PackedFloat32Array, difficulty: int, fallback: float) -> float:
	if values.is_empty():
		return fallback
	return values[clampi(difficulty, 0, values.size() - 1)]
