## MELEDAK, the round on screen: the 3D arena ([MeledakWorld]) with the
## players ([MeledakActor]), dynamite and items ([MeledakProps]), fire and
## debris ([MeledakFx]), the flat marks over them ([MeledakMarks]), the HUD
## ([MeledakHud]), the touch controls ([MeledakTouch]) and, at the end, the
## winner screen ([MeledakResultView]). P1's keys, pad and touches fill a
## [MeledakInput]; the rules run in a [MeledakArenaState], stepped at a
## fixed rate ([member MeledakConfig.ticks_per_second]); drawing only reads it.
##
## Two modes, both with ghosts ([MeledakGhostActor]) that score for each one
## blown up: Main Sendiri (P1 alone against them) and Lawan Bot (P1 and one
## bot at the picked level among them, ranked at the end). Multiplayer, when
## it comes, has players only.
##
## The 3D draws straight into the screen under this Control (sharpest on a
## phone), so the menu hides its pages while MELEDAK is up, as for CEKIH.
##
## Example:
##   var view := MeledakView.new(load(MeledakConfig.DEFAULT_PATH))           # Main Sendiri
##   var vs := MeledakView.new(load(MeledakConfig.DEFAULT_PATH), -1, 2)      # Lawan Bot, Jago
##   view.left.connect(_close_round)
##   add_child(view)
##   view.begin()
class_name MeledakView
extends Control

## Back to "Pilih minigame".
signal left
## The round ended; [param ranking] is player indices, best first.
signal finished(ranking: Array)

const MINIGAME_ID := "meledak"
## Directions per move action.
const MOVES := {
	&"move_up": Vector2i.UP,
	&"move_down": Vector2i.DOWN,
	&"move_left": Vector2i.LEFT,
	&"move_right": Vector2i.RIGHT,
}
## The local player.
const LOCAL := 0
## The caught-player words, as in the prototype (the same in both languages).
const KILL_WORDS: Array[String] = ["DUAR!", "JEDER!", "BLAR!"]
const UP_KEYS: Array[String] = ["MELEDAK_UP_FIRE", "MELEDAK_UP_BOMB", "MELEDAK_UP_SHOE"]
## Shake and flash per event (prototype seconds).
const SHAKE_BLAST := 0.22
const SHAKE_KILL := 0.3
const FLASH_BLAST := 0.35
const FLASH_CAP := 0.5
## Blasts at once from which a new bang is played quieter.
const DUCK_FROM := 3
const RESPAWN_PUFF := Color("ede6fa")
## Banner times (prototype ms / 1000).
const SD_BANNER := 1.6

var config: MeledakConfig
var state: MeledakArenaState
## Lawan Bot's level (index in [member BotConfig.difficulty_ids]), or -1
## for Main Sendiri.
var bot_difficulty := -1
var world: MeledakWorld
var fx: MeledakFx
var props: MeledakProps
var marks: MeledakMarks
var hud: MeledakHud
var touch: MeledakTouch
## P1's controls (the state reads it each tick).
var input := MeledakInput.new()

var _seed: int
var _inputs: Array = []
var _actors: Array[MeledakActor] = []
var _prev: PackedVector2Array = PackedVector2Array()
var _ghost_actors: Array[MeledakGhostActor] = []
var _ghost_prev: PackedVector2Array = PackedVector2Array()
var _stage: Control
var _results: MeledakResultView
var _confirm: PlayConfirm
var _acc := 0.0
var _clock := 0.0
var _running := false
var _paused := false
var _ready_shown := false
var _run_out: RunOutBanner
var _ready_go: ReadyGoSound
## Move keys held now, last pressed last.
var _held: Array[Vector2i] = []
var _rng := RandomNumberGenerator.new()
var _music: AudioStreamPlayer
var _jingle: AudioStreamPlayer
var _sting: AudioStreamPlayer
var _boom: AudioStreamPlayer
var _place: AudioStreamPlayer
var _pickup: AudioStreamPlayer
var _beep: AudioStreamPlayer
var _queued_beeps: Array[Dictionary] = []
var _dead_puffed := {}


## [param round_seed] decides the crates and every random choice (-1: random).
## [param p_bot_difficulty]: Lawan Bot's level (index in
## [member BotConfig.difficulty_ids]); -1 plays Main Sendiri (ghosts, no bot).
func _init(p_config: MeledakConfig, round_seed: int = -1, p_bot_difficulty: int = -1) -> void:
	config = p_config
	bot_difficulty = p_bot_difficulty
	_rng.randomize()
	_seed = round_seed if round_seed >= 0 else _rng.randi()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_music = _player(config.music, GameSettings.MUSIC_BUS, config.music_volume_db)
	_jingle = _player(config.win_sound, GameSettings.MUSIC_BUS, config.music_volume_db)
	_sting = _player(config.lose_sound, GameSettings.SFX_BUS, config.sfx_volume_db)
	_boom = _player(config.explosion_sound, GameSettings.SFX_BUS, config.sfx_volume_db)
	_boom.max_polyphony = 6
	_place = _player(config.place_sound, GameSettings.SFX_BUS, config.sfx_volume_db)
	_pickup = _player(config.pickup_sound, GameSettings.SFX_BUS, config.sfx_volume_db)
	_beep = _player(null, GameSettings.SFX_BUS, config.sfx_volume_db)
	_beep.max_polyphony = 4
	_ready_go = ReadyGoSound.new(config.ready_go)
	add_child(_ready_go)
	_new_round()


## Starts the round at its "READY" (walking allowed, no dynamite yet).
func begin() -> void:
	_running = true
	_paused = false


## The Back key: during the round, pause and ask first; on the results,
## leave. Returns true (the press is used up).
func handle_back() -> bool:
	if _confirm:
		_confirm.close()
		_confirm = null
		_set_paused(false)
	elif _results:
		_leave()
	else:
		_ask_quit()
	return true


## Dev/screenshots: plays the round on its own (P1 too) up to [param what]
## and holds there: "play" (a moment into the fighting), "sudden" (the
## first shrink wave under way), "runout" ("RUN OUT!" just up), "result"
## (the winner screen).
func show_demo(what: String) -> void:
	begin()
	state.players[LOCAL].is_bot = true
	var until := config.warmup_seconds + 8.0
	match what:
		"sudden":
			until = config.warmup_seconds + config.shrink_every_seconds + 6.0
		"runout":
			until = config.warmup_seconds + config.round_seconds
		"result":
			until = config.warmup_seconds + config.round_seconds + _run_out.config.hold_seconds + 0.5
	# Only the rules until the last two seconds, which are drawn in full.
	var dt := config.tick_seconds()
	var t := 0.0
	var drawn_from := maxf(0.0, until - 2.0)
	while t < drawn_from:
		state.step(_inputs)
		_countdown()
		t += dt
	fx.clear()
	marks.clear()
	_queued_beeps.clear()
	if state.phase == MeledakArenaState.Phase.DONE:
		_run_out.advance(maxf(0.0, t - (config.warmup_seconds + config.round_seconds)))
	while t < until:
		_process(dt)
		t += dt
	if what == "result" and _results == null:
		_show_results()
	elif what == "runout":
		# Kills' hitstops push the end past the clock: play on to it.
		var guard := ceili(10.0 / dt)
		while state.phase != MeledakArenaState.Phase.DONE and guard > 0:
			_process(dt)
			guard -= 1
		for i in ceili(0.4 / dt):
			_process(dt)
		_set_paused(true)


func _new_round() -> void:
	_ready_shown = false
	state = MeledakArenaState.for_mode(config, _seed, bot_difficulty)
	_inputs.resize(state.players.size())
	_inputs.fill(null)
	_inputs[LOCAL] = input
	world = MeledakWorld.new(state)
	add_child(world)
	fx = MeledakFx.new(world)
	world.add_child(fx)
	props = MeledakProps.new(world, fx)
	world.add_child(props)
	for p: MeledakArenaState.Player in state.players:
		var a := MeledakActor.new(p.index)
		world.add_child(a)
		if p.index == LOCAL:
			var body := MeledakKoboi.build(config, a)
			if body:
				a.use_body(body, MeledakKoboi.head_height(body, config))
		_actors.append(a)
		_prev.append(p.pos)
	for g: MeledakArenaState.Ghost in state.ghosts:
		var ga := MeledakGhostActor.new(g.index, config.ghost_rise_seconds)
		world.add_child(ga)
		_ghost_actors.append(ga)
		_ghost_prev.append(g.pos)
	marks = MeledakMarks.new(world)
	add_child(marks)
	_stage = PlayUi.make_stage(self)
	hud = MeledakHud.new(state.players.size(), LOCAL)
	hud.seconds_left = config.round_seconds
	_stage.add_child(hud)
	touch = MeledakTouch.new()
	touch.dropped.connect(func() -> void: input.drop = true)
	touch.direction_changed.connect(_on_pad)
	_stage.add_child(touch)
	_run_out = RunOutBanner.new(config.run_out)
	_run_out.done.connect(_show_results)
	add_child(_run_out)
	state.phase_changed.connect(_on_phase)
	state.bomb_placed.connect(_on_bomb_placed)
	state.exploded.connect(_on_exploded)
	state.crate_hit.connect(props.crate_hit)
	state.crate_broken.connect(props.crate_broken)
	state.item_spawned.connect(props.add_item)
	state.item_dropped.connect(_on_item_dropped)
	state.item_picked.connect(_on_item_picked)
	state.item_burnt.connect(props.remove_item.bind(true))
	state.pillar_landed.connect(props.pillar_landed)
	state.player_killed.connect(_on_killed)
	state.player_respawned.connect(_on_respawned)
	state.score_changed.connect(hud.set_score)
	state.arena_shrinking.connect(_on_arena_shrinking)
	state.ghost_killed.connect(_on_ghost_killed)
	state.ghost_respawned.connect(_on_ghost_respawned)
	_sync_actors(0.0, 1.0)


func _player(stream: AudioStream, bus: StringName, volume_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	p.volume_db = volume_db
	add_child(p)
	return p


func _process(delta: float) -> void:
	if not _running or _paused:
		return
	_clock += delta
	var dt := config.tick_seconds()
	_acc = minf(_acc + delta, dt * 8.0)
	while _acc >= dt:
		_acc -= dt
		for p: MeledakArenaState.Player in state.players:
			_prev[p.index] = p.pos
		for g: MeledakArenaState.Ghost in state.ghosts:
			_ghost_prev[g.index] = g.pos
		state.step(_inputs)
	_countdown()
	_sync_actors(delta, _acc / dt)
	props.update(delta, _clock)
	fx.update(delta, _clock)
	marks.warmup = state.phase == MeledakArenaState.Phase.WARMUP
	marks.step(delta, _clock)
	hud.seconds_left = state.time_left
	hud.hot = state.phase == MeledakArenaState.Phase.PLAY and state.time_left <= config.hot_timer_seconds
	hud.step(delta)
	_dim_controls()
	_play_beeps(delta)
	_run_out.advance(delta)


## "READY" through the warm-up (GO! comes with the phase change).
func _countdown() -> void:
	if state.phase != MeledakArenaState.Phase.WARMUP or _ready_shown:
		return
	_ready_shown = true
	hud.banner(ReadyGoConfig.READY_TEXT, false, config.warmup_seconds)
	_ready_go.play_ready()


func _sync_actors(delta: float, alpha: float) -> void:
	var shown: Array = []
	for p: MeledakArenaState.Player in state.players:
		var from := _prev[p.index]
		# A jump (respawn) is not walked through.
		var pos := from.lerp(p.pos, alpha) if from.distance_to(p.pos) < 1.0 else p.pos
		var a := _actors[p.index]
		a.sync(p, pos, delta, _clock)
		if p.alive and a.is_figure_visible():
			shown.append([p, MeledakWorld.tile_point(pos), a.head_height()])
		if not p.alive and p.dead_time >= MeledakActor.DEAD_SHOW_SECONDS and not _dead_puffed.has(p.index):
			_dead_puffed[p.index] = true
			fx.puff(MeledakWorld.tile_point(pos, 14.0 / MeledakFx.PX_HEIGHT), MeledakLook.SMOKE, 6, 14.0)
	marks.players = shown
	for g: MeledakArenaState.Ghost in state.ghosts:
		var from := _ghost_prev[g.index]
		var pos := from.lerp(g.pos, alpha) if from.distance_to(g.pos) < 1.0 else g.pos
		_ghost_actors[g.index].sync(g, pos, delta, _clock)


## The resting stick and the button fade while a player stands behind them.
func _dim_controls() -> void:
	var to_stage := _stage.get_global_transform_with_canvas().affine_inverse() * get_global_transform_with_canvas()
	var pad := false
	var button := false
	for p: MeledakArenaState.Player in state.players:
		if not p.alive:
			continue
		var s := to_stage * world.screen_point(MeledakWorld.tile_point(p.pos))
		# The prototype counts a player 40 px tall above its feet.
		var body := Rect2(s.x, s.y - 40.0, 0.0, 40.0)
		pad = pad or MeledakTouch.PAD_DIM_AREA.intersects(body, true)
		button = button or MeledakTouch.BUTTON_DIM_AREA.intersects(body, true)
	touch.dim_pad = pad
	touch.dim_button = button


# --- State events ---------------------------------------------------------------


func _on_phase(phase: MeledakArenaState.Phase) -> void:
	match phase:
		MeledakArenaState.Phase.PLAY:
			hud.banner(ReadyGoConfig.GO_TEXT, false, _ready_go.config.go_seconds)
			_ready_go.play_go()
			_music.play()
		MeledakArenaState.Phase.DONE:
			_music.stop()
			touch.reset()
			_run_out.show_banner()


func _on_arena_shrinking(_wave: int) -> void:
	hud.banner(tr("MELEDAK_SUDDEN_DEATH"), true, SD_BANNER)
	_tone(330.0, 0.3, 0.0, MeledakTones.Wave.SQUARE, 220.0)


func _on_bomb_placed(b: MeledakArenaState.Bomb) -> void:
	props.add_bomb(b)
	if b.owner == LOCAL:
		_place.play()


func _on_exploded(_cells: Array, _owner: int, center: Vector2i) -> void:
	fx.explode(center)
	marks.flash = minf(FLASH_CAP, marks.flash + FLASH_BLAST)
	world.shake = maxf(world.shake, SHAKE_BLAST)
	var duck := config.explosion_duck_db if state.blasts.size() >= DUCK_FROM else 0.0
	_boom.volume_db = maxf(config.explosion_floor_db, config.sfx_volume_db - duck)
	_boom.play()


func _on_killed(victim: int, killer: int) -> void:
	world.shake = maxf(world.shake, SHAKE_KILL)
	var p := state.player(victim)
	var at := world.screen_point(MeledakWorld.tile_point(p.pos)) - Vector2(0, 58)
	marks.pop(at, KILL_WORDS[_rng.randi() % KILL_WORDS.size()], false)
	_tone(180.0, 0.25, 0.0, MeledakTones.Wave.SAW, 60.0)
	var v := [_tag(victim), MeledakLook.PLAYER_COLORS[victim]]
	if killer == MeledakArenaState.GHOST:
		hud.feed([v, [tr("MELEDAK_GHOSTED"), Color.WHITE]])
	elif killer < 0:
		hud.feed([v, [tr("MELEDAK_CRUSHED"), Color.WHITE]])
	elif killer == victim:
		hud.feed([v, [tr("MELEDAK_SELF"), Color.WHITE]])
	else:
		hud.feed([[_tag(killer), MeledakLook.PLAYER_COLORS[killer]], ["→", Color.WHITE], v])


func _on_ghost_killed(index: int, killer: int) -> void:
	world.shake = maxf(world.shake, SHAKE_KILL)
	var g := state.ghost(index)
	var feet := MeledakWorld.tile_point(g.pos)
	fx.puff(MeledakWorld.tile_point(g.pos, 20.0 / MeledakFx.PX_HEIGHT), MeledakLook.GHOST_COLORS[index % MeledakLook.GHOST_COLORS.size()], 8, 16.0)
	var at := world.screen_point(feet) - Vector2(0, 58)
	marks.pop(at, KILL_WORDS[_rng.randi() % KILL_WORDS.size()], false)
	_tone(660.0, 0.18, 0.0, MeledakTones.Wave.SQUARE, 1320.0)
	var ghost := [tr("MELEDAK_GHOST"), MeledakLook.GHOST_FEED]
	if killer >= 0:
		marks.pop(at - Vector2(0, 34), "+%d" % config.ghost_points, true, MeledakLook.YELLOW_LIGHT)
		hud.feed([[_tag(killer), MeledakLook.PLAYER_COLORS[killer]], ["→", Color.WHITE], ghost])
	else:
		hud.feed([ghost, [tr("MELEDAK_CRUSHED"), Color.WHITE]])


func _on_ghost_respawned(index: int) -> void:
	var g := state.ghost(index)
	_ghost_prev[index] = g.pos
	fx.puff(MeledakWorld.tile_point(g.pos), RESPAWN_PUFF, 5)


func _on_respawned(index: int) -> void:
	_dead_puffed.erase(index)
	var p := state.player(index)
	_prev[index] = p.pos
	fx.puff(MeledakWorld.tile_point(p.pos), RESPAWN_PUFF, 5)
	if index == LOCAL:
		_held.clear()
		input.clear()
		touch.reset()


func _on_item_picked(index: int, it: MeledakArenaState.ItemDrop) -> void:
	props.remove_item(it)
	var p := state.player(index)
	marks.pop(world.screen_point(MeledakWorld.tile_point(p.pos)) - Vector2(0, 60), tr(UP_KEYS[it.kind]), true, MeledakLook.PLAYER_COLORS[index])
	if index == LOCAL:
		_pickup.play()


func _on_item_dropped(_index: int, it: MeledakArenaState.ItemDrop) -> void:
	props.add_item(it)
	marks.pop(world.screen_point(MeledakWorld.cell_point(it.cell)) - Vector2(0, 40), tr("MELEDAK_DROPPED"), true, MeledakLook.YELLOW_LIGHT)


func _tag(index: int) -> String:
	return "P%d" % (index + 1)


# --- Results ---------------------------------------------------------------------


func _show_results() -> void:
	if _results:
		return
	_results = MeledakResultView.new(config)
	_results.back_pressed.connect(_leave)
	add_child(_results)
	if state.is_solo():
		_results.show_solo(state.player(LOCAL))
	else:
		_results.show_ranking(state)
	touch.visible = false
	var order := state.ranking()
	var won := state.is_solo() or (not state.is_draw() and order[0] == LOCAL)
	if not won and config.lose_sound:
		_sting.play()
		_sting.finished.connect(_jingle.play, CONNECT_ONE_SHOT)
	else:
		_jingle.play()
	finished.emit(order)


# --- Sound -------------------------------------------------------------------------


## One of the prototype's synth beeps, [param after] seconds from now.
func _tone(freq: float, seconds: float, after: float = 0.0, wave: MeledakTones.Wave = MeledakTones.Wave.SQUARE, slide: float = 0.0) -> void:
	_queued_beeps.append({"at": after, "stream": MeledakTones.tone(freq, seconds, wave, slide)})
	_play_beeps(0.0)


func _play_beeps(delta: float) -> void:
	for b in _queued_beeps.duplicate():
		b.at -= delta
		if b.at <= 0.0:
			_queued_beeps.erase(b)
			_beep.stream = b.stream
			_beep.play()


# --- Input ---------------------------------------------------------------------


func _input(event: InputEvent) -> void:
	if not _running or _paused or _confirm or _results:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if touch.press(event.index, event.position):
				get_viewport().set_input_as_handled()
		else:
			touch.release(event.index)
		return
	if event is InputEventScreenDrag:
		touch.move(event.index, event.position)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed:
			touch.press(-1, event.position)
		else:
			touch.release(-1)
		return
	if event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		touch.move(-1, event.position)
		return
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.pressed:
		get_viewport().set_input_as_handled()
		handle_back()
		return
	if event.is_echo():
		return
	for action: StringName in MOVES:
		if not event.is_action(action):
			continue
		var d: Vector2i = MOVES[action]
		if event.is_action_pressed(action):
			_held.erase(d)
			_held.append(d)
			input.press_direction(d)
		elif event.is_action_released(action):
			_held.erase(d)
			_refresh_held()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"drop_dynamite"):
		input.drop = true
		get_viewport().set_input_as_handled()


func _on_pad(d: Vector2i) -> void:
	if d != Vector2i.ZERO:
		input.press_direction(d)
	else:
		_refresh_held()


## What is held now: the pad first, else the last key still down.
func _refresh_held() -> void:
	if touch.direction != Vector2i.ZERO:
		input.held = touch.direction
	else:
		input.held = _held.back() if not _held.is_empty() else Vector2i.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held.clear()
		if touch:
			touch.reset()
		input.held = Vector2i.ZERO
	elif what == NOTIFICATION_APPLICATION_PAUSED and _running and not _results:
		# Deferred: this notification walks the tree, which refuses add_child.
		_ask_quit.call_deferred()


# --- Leaving -------------------------------------------------------------------------


func _set_paused(on: bool) -> void:
	_paused = on
	_music.stream_paused = on
	_run_out.set_paused(on)
	_ready_go.set_paused(on)
	if on:
		_held.clear()
		touch.reset()
		input.clear()


func _ask_quit() -> void:
	if _confirm:
		return
	_set_paused(true)
	_confirm = PlayConfirm.new(PlayConfirm.Look.NORMAL, PlayIcon.Kind.LOGOUT,
			"UI_ROUND_QUIT_TITLE", "UI_ROUND_QUIT_BODY", "UI_ROUND_QUIT_GO")
	_confirm.confirmed.connect(func() -> void:
		_confirm.close()
		_confirm = null
		_leave())
	_confirm.cancelled.connect(func() -> void:
		_confirm = null
		_set_paused(false))
	add_child(_confirm)


func _leave() -> void:
	_running = false
	_music.stop()
	_run_out.stop()
	_ready_go.stop()
	_jingle.stop()
	_sting.stop()
	world.visible = false
	left.emit()
