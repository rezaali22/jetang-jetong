## The TOTEM screen: unload your 50-container totem from the bottom by
## pressing the bottom container's colour on the dingdong, fastest wins,
## 30 seconds. From the prototype (claude.ai artifact "Totem – Jetang
## Jetong"): the "GET READY!" band with 3-2-1, "MULAI!", play, "RUN OUT!"
## with the totems wobbling, then the results, which stay until the player
## taps (as CEKIH's) and then go back to the game picker.
##
## The round is decided by a [TotemServer]; this screen sends the local
## player's presses (slot 1) and draws what happens ([TotemWorld],
## [TotemHud], [TotemResultView]).
##
## Input: tap the dingdong buttons, or keys A/S/D, 1/2/3, Left/Down/Right,
## or a pad's d-pad left/down/right and X/A/B. Back (or a pad's Start)
## pauses and asks before leaving.
##
## Example:
##   var view := TotemView.new(cfg, TotemServer.for_match(cfg, bots, setup), ["Santai", "Sedang", "Jago"])
##   view.left.connect(view.queue_free)
##   add_child(view)
##   view.begin()
class_name TotemView
extends Control

## Back to the minigame picker (the player tapped the results, or left).
signal left
## The round ended: the seats ranked (Array of [TotemServer.Seat]).
signal finished(standings: Array)

const MINIGAME_ID := "totem"
const LOCAL_SLOT := 1
const CONTROLLER_POS := Vector2(340, 558)
const BACKING := Color("10142b")
## A tapped button stays down at least this long, so a quick tap shows.
const MIN_DOWN_SECONDS := 0.1
## Bots' blips come at most this often (ms), so eight seats do not buzz.
const BOT_BLIP_GAP := 0.07

var config: TotemConfig
var server: TotemServer

var _level_names: PackedStringArray
var _stage: Control
var _world: TotemWorld
var _hud: TotemHud
var _controller: CekihController
var _results: TotemResultView
var _run_out: RunOutBanner
var _music: AudioStreamPlayer
var _result_music: AudioStreamPlayer
var _finish_sfx: AudioStreamPlayer
var _finish_bot: AudioStreamPlayer
var _wrong_sfx: AudioStreamPlayer
var _wrong_bot: AudioStreamPlayer
var _blips: Array[AudioStreamPlayer] = []
var _confirm: PlayConfirm
var _rng := RandomNumberGenerator.new()

var _paused := false
var _clock := 0.0
var _shown_count := -1
## Clock when "RUN OUT!" came up (the results follow when it is done); -1 none.
var _stop_at := -1.0
var _standings: Array[TotemServer.Seat] = []
## On the results: taps count once this reaches 0 (seconds; -1 = not on them).
var _tap_lock_left := -1.0
var _last_bot_blip := -10.0
## Clock when each lane's button may come up again; -1 while held.
var _release_at: Array[float] = [0.0, 0.0, 0.0]
## Which lane each finger or key holds.
var _held_by: Dictionary = {}
## Demo: the local player presses on its own this many times a second.
var _demo_rate := 0.0
var _demo_next := 0.0


## [param p_server] runs the round; the local player is slot 1.
## [param level_names] names the bot difficulties, by index.
func _init(p_config: TotemConfig, p_server: TotemServer, level_names: PackedStringArray = PackedStringArray()) -> void:
	config = p_config
	server = p_server
	_level_names = level_names
	_rng.randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	server.countdown_started.connect(_on_countdown)
	server.round_started.connect(_on_round_started)
	server.hit.connect(_on_hit)
	server.missed.connect(_on_missed)
	server.finished.connect(_on_finished)
	server.round_ended.connect(_on_round_ended)


## Starts the round at the 3-2-1.
func begin() -> void:
	_run_out.stop()
	_results.visible = false
	_stop_at = -1.0
	_tap_lock_left = -1.0
	_paused = false
	_shown_count = -1
	server.start()
	_world.setup()
	_hud.backdrop_name = tr(_world.backdrop_key()) if not _world.backdrop_key().is_empty() else ""


## The Back key: during the round, pause and ask first; on the results,
## leave. Returns true (the press is used up).
func handle_back() -> bool:
	if _tap_lock_left >= 0.0:
		_tap_lock_left = 0.0
		_leave_results()
		return true
	if _confirm:
		_confirm.close()
		_confirm = null
		_set_paused(false)
		return true
	if server.phase == TotemServer.Phase.COUNTDOWN or server.phase == TotemServer.Phase.PLAY:
		_ask_quit()
	elif _stop_at >= 0.0:
		pass
	else:
		left.emit()
	return true


## Dev/screenshots: plays the round on its own up to [param what] and holds
## there: "play" (a few seconds in), "wrong" (P1 just pressed a wrong
## colour), "finish" (the first seat has just cleared its totem and its
## cowgirl is mid-gag), "stop" ("RUN OUT!"), "result" (the results, held).
## P1 presses on its own too, from [param demo_seed].
func show_demo(what: String, demo_seed: int = 7) -> void:
	_rng.seed = demo_seed
	_demo_rate = 3.6
	begin()
	_step_until(func() -> bool: return server.phase == TotemServer.Phase.PLAY)
	match what:
		"play":
			_step_for(8.0)
		"wrong":
			_step_for(5.0)
			_demo_rate = 0.0
			_step_for(0.6)
			var s := server.seat(LOCAL_SLOT)
			server.press(LOCAL_SLOT, (server.bottom_color(s) + 1) % TotemRules.LANES)
			_controller.set_down((server.bottom_color(s) + 1) % TotemRules.LANES, true)
			_step_for(0.15)
		"finish":
			_step_until(func() -> bool:
				for s in server.seats:
					if s.is_finished():
						return true
				return false)
			_step_for(1.0)
		"stop":
			_step_until(func() -> bool: return _stop_at >= 0.0)
			_step_for(0.6)
		"result":
			_step_until(func() -> bool: return _tap_lock_left >= 0.0)
			_step_for(1.5)
	_set_paused(true)
	if what == "result":
		_tap_lock_left = 0.0
		_results.show_tap_prompt(true)
	set_process_input(false)


func _process(delta: float) -> void:
	if _paused:
		# Held for a screenshot or behind the quit card: drawings stay put.
		return
	_step(delta)


func _notification(what: int) -> void:
	# Leaving the app mid-round pauses it, and asks on the way back.
	# Deferred: this notification walks the tree, which refuses add_child.
	if what == NOTIFICATION_APPLICATION_PAUSED and server and server.phase == TotemServer.Phase.PLAY:
		_ask_quit.call_deferred()


## One frame: the server first, then our clock-driven bits.
func _step(delta: float) -> void:
	_clock += delta
	_demo_presses()
	server.advance(delta)
	_world.clock = _clock
	_hud.clock = _clock
	_results.clock = _clock
	if server.phase == TotemServer.Phase.COUNTDOWN:
		var n := ceili(-server.now_ms / (config.count_step_seconds * 1000.0))
		if n != _shown_count and n > 0:
			_shown_count = n
			_hud.count(n)
	var left_s := server.time_left_ms() / 1000.0
	var hot := server.phase == TotemServer.Phase.PLAY and left_s <= config.rush_seconds
	_hud.set_time(left_s, hot)
	if hot and _music.pitch_scale != config.rush_pitch:
		_music.pitch_scale = config.rush_pitch
	for lane in TotemRules.LANES:
		if _release_at[lane] > 0.0 and _clock >= _release_at[lane]:
			_release_at[lane] = 0.0
			_controller.set_down(lane, false)
	_run_out.advance(delta)
	if _tap_lock_left > 0.0:
		_tap_lock_left = maxf(0.0, _tap_lock_left - delta)
		if _tap_lock_left == 0.0:
			_results.show_tap_prompt(true)


# --- Building ---------------------------------------------------------------------------


func _build() -> void:
	var back := ColorRect.new()
	back.color = BACKING
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	_stage = PlayUi.make_stage(self)
	_world = TotemWorld.new(config, server, LOCAL_SLOT)
	_stage.add_child(_world)
	_controller = CekihController.new()
	_controller.position = CONTROLLER_POS
	_stage.add_child(_controller)
	_hud = TotemHud.new(config, server, _level_names, LOCAL_SLOT)
	_stage.add_child(_hud)
	_run_out = RunOutBanner.new(config.run_out)
	_run_out.done.connect(_show_results)
	add_child(_run_out)
	_results = TotemResultView.new()
	_results.visible = false
	add_child(_results)

	_music = _player(config.music, GameSettings.MUSIC_BUS, config.music_volume_db)
	_result_music = _player(config.result_music, GameSettings.MUSIC_BUS, config.result_music_volume_db)
	_finish_sfx = _player(config.finish_sound, GameSettings.SFX_BUS, config.sfx_volume_db)
	_finish_bot = _player(config.finish_sound, GameSettings.SFX_BUS, config.sfx_volume_db + config.bot_sfx_db)
	_finish_bot.max_polyphony = 4
	_wrong_sfx = _player(config.wrong_sound, GameSettings.SFX_BUS, config.sfx_volume_db)
	_wrong_bot = _player(config.wrong_sound, GameSettings.SFX_BUS, config.sfx_volume_db + config.bot_sfx_db)
	for lane in TotemRules.LANES:
		var f := config.hit_pitches[lane] if lane < config.hit_pitches.size() else 440.0
		var p := _player(_blip(f), GameSettings.SFX_BUS, config.hit_volume_db)
		p.max_polyphony = 3
		_blips.append(p)


func _player(stream: AudioStream, bus: StringName, volume_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	p.volume_db = volume_db
	add_child(p)
	return p


## The prototype's press blip: a square tone at [param freq] sliding down
## to 55% in 80 ms, with a tick of noise on top.
static func _blip(freq: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.09)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var noise := RandomNumberGenerator.new()
	noise.seed = int(freq)
	for i in n:
		var t := float(i) / rate
		phase += freq * pow(0.55, t / 0.08) / rate
		var sq := 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		var env := exp(-t * 38.0)
		var tick := noise.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.6
		data.encode_s16(i * 2, int(clampf((sq * env + tick) * 0.32, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


# --- Server events ----------------------------------------------------------------------


func _on_countdown(_count_from: int, _step_ms: float) -> void:
	_held_by.clear()
	for lane in TotemRules.LANES:
		_controller.set_down(lane, false)


func _on_round_started(_seats: Array) -> void:
	_hud.count(0)
	_hud.banner(tr("TOTEM_GO"), false)
	if config.music:
		_music.pitch_scale = 1.0
		_music.play()


func _on_hit(slot: int, color: int, _left: int) -> void:
	_world.on_hit(slot)
	if slot == LOCAL_SLOT:
		_blips[color].volume_db = config.hit_volume_db
		_blips[color].play()
	elif _clock - _last_bot_blip >= BOT_BLIP_GAP:
		_last_bot_blip = _clock
		_blips[color].volume_db = config.hit_volume_db + config.bot_sfx_db
		_blips[color].play()


func _on_missed(slot: int, _color: int, _until_ms: float) -> void:
	_world.on_miss(slot)
	_hud.shake(slot)
	var p := _wrong_sfx if slot == LOCAL_SLOT else _wrong_bot
	if p.stream:
		p.stop()
		p.play()


func _on_finished(slot: int, _finish_ms: float) -> void:
	_world.on_finish(slot)
	var p := _finish_sfx if slot == LOCAL_SLOT else _finish_bot
	if p.stream:
		p.play()


func _on_round_ended(standings: Array) -> void:
	_standings.assign(standings)
	_music.stop()
	_world.stopped = true
	_run_out.show_banner()
	_stop_at = _clock
	_held_by.clear()
	for lane in TotemRules.LANES:
		_controller.set_down(lane, false)
	finished.emit(standings)


func _show_results() -> void:
	_world.results = true
	_results.show_standings(_standings, server.colors.size(), _level_names, _hud.backdrop_name)
	_world.champs = _results.champion_slots()
	_results.visible = true
	_tap_lock_left = config.result_tap_lock_seconds
	_results.show_tap_prompt(_tap_lock_left <= 0.0)
	if _tap_lock_left <= 0.0:
		_tap_lock_left = 0.0
	if config.result_music:
		_result_music.play()


## Off the results to the game picker (once; taps count only after
## [member TotemConfig.result_tap_lock_seconds]).
func _leave_results() -> void:
	if _tap_lock_left != 0.0:
		return
	_tap_lock_left = -1.0
	_result_music.stop()
	left.emit()


# --- Input --------------------------------------------------------------------------------


func _input(event: InputEvent) -> void:
	if _paused or _confirm or not visible:
		return
	if _tap_lock_left >= 0.0:
		_results_input(event)
		return
	if event is InputEventScreenTouch:
		_touch(event.index, event.position, event.pressed)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		_touch(-1, event.position, event.pressed)
	elif event is InputEventKey and not event.echo:
		var lane := _key_lane(event.physical_keycode)
		if lane >= 0:
			_lane_input("k%d" % event.physical_keycode, lane, event.pressed)
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_START and event.pressed:
			get_viewport().set_input_as_handled()
			handle_back()
			return
		var lane := _pad_lane(event.button_index)
		if lane >= 0:
			_lane_input("j%d" % event.button_index, lane, event.pressed)


## A tap, click, key or pad button going down on the results.
func _results_input(event: InputEvent) -> void:
	var down := false
	if event is InputEventScreenTouch:
		down = event.pressed
	elif event is InputEventMouseButton:
		down = event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION
	elif event is InputEventKey:
		down = event.pressed and not event.echo
	elif event is InputEventJoypadButton:
		down = event.pressed
	if down:
		get_viewport().set_input_as_handled()
		_leave_results()


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	var key := "t%d" % index
	if pressed:
		var local := _controller.get_global_transform_with_canvas().affine_inverse() * pos
		var lane := _controller.lane_at(local)
		if lane >= 0:
			_lane_input(key, lane, true)
	elif _held_by.has(key):
		_lane_input(key, _held_by[key], false)


## A button (touch, key or pad) went down or up.
func _lane_input(key: String, lane: int, down: bool) -> void:
	get_viewport().set_input_as_handled()
	if down:
		if _held_by.has(key):
			return
		_held_by[key] = lane
		_controller.set_down(lane, true)
		_release_at[lane] = -1.0
		server.press(LOCAL_SLOT, lane)
	else:
		_held_by.erase(key)
		if not _held_by.values().has(lane):
			_release_at[lane] = _clock + MIN_DOWN_SECONDS


static func _key_lane(code: Key) -> int:
	match code:
		KEY_1, KEY_KP_1, KEY_LEFT, KEY_A:
			return 0
		KEY_2, KEY_KP_2, KEY_DOWN, KEY_S:
			return 1
		KEY_3, KEY_KP_3, KEY_RIGHT, KEY_D:
			return 2
	return -1


static func _pad_lane(button: JoyButton) -> int:
	match button:
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_X:
			return 0
		JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_A:
			return 1
		JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_B:
			return 2
	return -1


# --- Pause ----------------------------------------------------------------------------------


func _set_paused(on: bool) -> void:
	_paused = on
	_music.stream_paused = on
	_result_music.stream_paused = on
	_run_out.set_paused(on)


func _ask_quit() -> void:
	if _confirm:
		return
	_set_paused(true)
	_confirm = PlayConfirm.new(PlayConfirm.Look.NORMAL, PlayIcon.Kind.LOGOUT,
			"UI_ROUND_QUIT_TITLE", "UI_ROUND_QUIT_BODY", "UI_ROUND_QUIT_GO")
	_confirm.confirmed.connect(func() -> void:
		_confirm.close()
		_confirm = null
		_music.stop()
		_run_out.stop()
		left.emit())
	_confirm.cancelled.connect(func() -> void:
		_confirm = null
		_set_paused(false))
	add_child(_confirm)


# --- Demo -------------------------------------------------------------------------------------


func _step_for(seconds: float) -> void:
	var left_s := seconds
	while left_s > 0.0:
		var d := minf(left_s, 1.0 / 60.0)
		_step(d)
		left_s -= d


func _step_until(done: Callable, max_seconds: float = 90.0) -> void:
	var t := 0.0
	while not done.call() and t < max_seconds:
		_step(1.0 / 60.0)
		t += 1.0 / 60.0


## The local player presses the right colour now and then (dev views).
func _demo_presses() -> void:
	if _demo_rate <= 0.0 or server.phase != TotemServer.Phase.PLAY:
		return
	if _clock < _demo_next:
		return
	_demo_next = _clock + 1.0 / _demo_rate * _rng.randf_range(0.7, 1.3)
	var s := server.seat(LOCAL_SLOT)
	if s and not s.is_finished():
		var c := server.bottom_color(s)
		if _rng.randf() < 0.06:
			c = (c + 1) % TotemRules.LANES
		server.press(LOCAL_SLOT, c)
