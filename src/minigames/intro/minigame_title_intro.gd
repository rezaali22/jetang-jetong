## The minigame's short description (from the database), slammed onto the
## screen word by word under its name, between "Pilih minigame" and Get
## Ready, Bishi Bashi style, from the "Intro Judul Minigame" artifact.
## Without a description the name itself is slammed in, as before. Two looks ([enum MinigameIntroConfig.Look]):
##   MAZE  the purple maze with the logo tiles, chunky words (Lilita One)
##         stamping in with a white flash and a rising "deng" each, the last
##         word flickering yellow, white and cyan
##   BOMB  spinning sun rays, arcade words (Bungee) blasting in, then a pixel
##         explosion with a white flash and a big shake
## Both play under scanlines, hold the full title a moment, then emit
## [signal finished]. Taps do nothing (it always plays to the end); Back
## leaves.
##
## Example:
##   var intro := MinigameTitleIntro.new(cfg, tr("MG_CEKIH"), MinigameIntroConfig.Look.MAZE,
##           "Kartu terbesar menang")
##   intro.finished.connect(open_get_ready)
##   intro.back.connect(close_intro)
##   add_child(intro)
class_name MinigameTitleIntro
extends Control

## The intro is over (or was tapped away): on to Get Ready.
signal finished
## The Back key: back to the picker.
signal back

const MAZE_BG := Color("2a1650")
const BOMB_BG := Color("120826")
const DEEP := Color("3c1361")
## Lilita One, not a pixel font: Silkscreen's M read as H and its W as a
## blob, and Pixelify Sans was still not clear enough.
const MAZE_FONT_PATH := "res://assets/fonts/LilitaOne-Regular.ttf"
const BUNGEE_PATH := "res://assets/fonts/Bungee-Regular.ttf"
## Where the words stack, centred (the artifact's .words box).
const WORDS_RECT := Rect2(40, 70, 1200, 560)
## With the name above them, the words stack lower.
const WORDS_UNDER_NAME := Rect2(40, 150, 1200, 520)
## The name above a description: centred in this strip, at this size.
const NAME_RECT := Rect2(40, 34, 1200, 90)
const NAME_SIZE := 54
## The maze words' extruded shadow, front to back.
const MAZE_SHADOWS: Array[Vector2] = [Vector2(4, 4), Vector2(8, 8), Vector2(12, 12), Vector2(16, 16), Vector2(20, 20)]
const MAZE_SHADOW_COLORS: Array[Color] = [Color("f06f0e"), Color("f06f0e"), Color("c2510a"), Color("3c1361"), Color("3c1361")]
## The last maze word's colours, 0.12 s each, from 0.4 s after it lands.
const MAZE_LAST_COLORS: Array[Color] = [Color("ffe27a"), Color("ffffff"), Color("5df0e2")]
## Small shake on every word (0.32 s), big shake on the blast (0.7 s):
## offsets at even steps, the big one tilting 1 degree on its first two.
const SHAKE: Array[Vector2] = [Vector2.ZERO, Vector2(-12, 7), Vector2(10, -6), Vector2(-7, 4), Vector2(4, -2), Vector2.ZERO]
const SHAKE_TIME := 0.32
const BIG_SHAKE_TIMES: Array[float] = [0.0, 0.1, 0.25, 0.4, 0.55, 0.7, 0.85, 1.0]
const BIG_SHAKE: Array[Vector2] = [Vector2.ZERO, Vector2(-26, 14), Vector2(22, -16), Vector2(-16, 10), Vector2(12, -8), Vector2(-7, 4), Vector2(3, -2), Vector2.ZERO]
const BIG_SHAKE_TILT: Array[float] = [0.0, -1.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const BIG_SHAKE_TIME := 0.7
## Sounds can overlap (bomb words land 0.12 s apart).
const VOICES := 4
## Spare maze around the screen's edges, past the biggest shake.
const SHAKE_MARGIN := 40.0

var config: MinigameIntroConfig
var look: MinigameIntroConfig.Look
## Shown at this second and kept there (dev screenshots); -1 plays normally.
var hold_at := -1.0

var _maze: bool
var _count := 0
var _shaker: Control
var _words: Array[_Word] = []
var _flash: ColorRect
var _flash_time := 0.25
var _flash_from := 0.0
var _flash_age := -1.0
var _crt: _Crt
var _burst: _Burst
var _blast: _Blast
var _backdrop: TextureRect
var _stars: Array[_Star] = []
var _voices: Array[AudioStreamPlayer] = []
var _voice := 0
var _t := 0.0
var _landed := 0
var _boomed := false
var _shake_age := -1.0
var _big_shake := false
var _done := false
var _calm := false


## [param title] is the minigame's name as shown (already translated).
## [param p_look] is MAZE or BOMB (pick with [method MinigameIntroConfig.pick_look]).
## [param description] is the short description to slam in under the name;
## empty slams the name in instead.
func _init(p_config: MinigameIntroConfig, title: String, p_look: MinigameIntroConfig.Look,
		description: String = "") -> void:
	config = p_config
	look = MinigameIntroConfig.Look.BOMB if p_look == MinigameIntroConfig.Look.BOMB else MinigameIntroConfig.Look.MAZE
	_maze = look == MinigameIntroConfig.Look.MAZE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	accessibility_name = title
	_calm = JJUi.reduce_motion()

	var fill := ColorRect.new()
	fill.color = MAZE_BG if _maze else BOMB_BG
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	var stage := PlayUi.make_stage(self)
	_shaker = Control.new()
	_shaker.size = Vector2(1280, 720)
	_shaker.pivot_offset = Vector2(640, 360)
	_shaker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_shaker)

	var has_desc := not description.strip_edges().is_empty()
	var words := MinigameIntroConfig.title_words(description if has_desc else title, _maze)
	_count = words.size()
	if _maze:
		_build_maze()
	else:
		_build_bomb()
	if has_desc:
		accessibility_description = description
		_build_name(title)
	_build_words(words, WORDS_UNDER_NAME if has_desc else WORDS_RECT)
	# The flash and the CRT cover the whole screen and hold still, so neither
	# a shake nor a wider phone shows an edge.
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_crt = _Crt.new(_calm)
	_crt.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_crt)

	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = GameSettings.SFX_BUS
		add_child(p)
		_voices.append(p)


func _ready() -> void:
	_fit_backdrop()
	if get_viewport().gui_get_focus_owner() != null:
		grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit_backdrop()


## The Back key: leave for the picker. Returns true (the press is used up).
func handle_back() -> bool:
	if not _done:
		_done = true
		_stop_sounds()
		back.emit()
	return true


func _gui_input(event: InputEvent) -> void:
	# Taps do nothing: the intro always plays to the end. Swallowed so they do
	# not reach the picker underneath.
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		accept_event()


func _process(delta: float) -> void:
	if _done:
		return
	var step := delta
	if hold_at >= 0.0:
		step = clampf(hold_at - _t, 0.0, delta)
	_t += step
	# Words and the blast, each once, when their time comes.
	while _landed < _count and _t >= config.word_time(_maze, _landed):
		_land(_landed)
		_landed += 1
	if not _maze and not _boomed and _t >= config.boom_time(_count):
		_boomed = true
		_boom()
	for w in _words:
		w.advance(step)
	for s in _stars:
		s.advance(step)
	_crt.advance(step)
	if _burst:
		_burst.advance(step)
	if _blast:
		_blast.advance(step)
	_advance_flash(step)
	_advance_shake(step)
	if hold_at < 0.0 and _t >= config.end_time(_maze, _count):
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


func _stop_sounds() -> void:
	for p in _voices:
		p.stop()


# --- Building ------------------------------------------------------------------


func _build_maze() -> void:
	if config.maze_backdrop:
		_backdrop = TextureRect.new()
		_backdrop.texture = config.maze_backdrop
		_backdrop.size = Vector2(1280, 720)
		_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_backdrop.stretch_mode = TextureRect.STRETCH_SCALE
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_shaker.add_child(_backdrop)
	# Four pixel stars twinkling at the corners.
	var spots: Array[Vector2] = [Vector2(120, 120), Vector2(1170, 150), Vector2(1080, 600), Vector2(210, 610)]
	var delays: Array[float] = [0.0, 0.4, 0.8, 1.1]
	for i in spots.size():
		var s := _Star.new(delays[i], _calm)
		s.position = spots[i] - Vector2(15, 15)
		s.size = Vector2(30, 30)
		_shaker.add_child(s)
		_stars.append(s)


## Grows the maze, centred, until it covers the whole screen (wider phones
## too) with [constant SHAKE_MARGIN] to spare on every side.
func _fit_backdrop() -> void:
	if _backdrop == null:
		return
	var need := size + Vector2.ONE * SHAKE_MARGIN * 2.0
	var k := maxf(1.0, maxf(need.x / 1280.0, need.y / 720.0))
	_backdrop.size = Vector2(1280, 720) * k
	_backdrop.position = Vector2(640, 360) - _backdrop.size * 0.5


func _build_bomb() -> void:
	_burst = _Burst.new(_calm)
	_burst.size = Vector2(1280, 720)
	_shaker.add_child(_burst)
	_blast = _Blast.new()
	_blast.size = Vector2(1280, 720)
	_shaker.add_child(_blast)


## The minigame's name, small, above the description: in the look's font,
## white with a thick dark edge, on from the start.
func _build_name(title: String) -> void:
	var l := Label.new()
	l.text = title.to_upper()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = NAME_RECT.position
	l.size = NAME_RECT.size
	l.add_theme_font_override("font", _font(MAZE_FONT_PATH if _maze else BUNGEE_PATH))
	l.add_theme_font_size_override("font_size", NAME_SIZE)
	l.add_theme_color_override("font_color", MAZE_LAST_COLORS[0] if _maze else Color.WHITE)
	l.add_theme_color_override("font_outline_color", DEEP if _maze else BOMB_BG)
	l.add_theme_constant_override("outline_size", 14)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shaker.add_child(l)


func _build_words(words: PackedStringArray, rect: Rect2) -> void:
	var font: Font = _font(MAZE_FONT_PATH if _maze else BUNGEE_PATH)
	# Lilita One's letters differ a lot in width (W almost twice E), so the
	# maze measures its widest word instead of guessing per letter.
	var font_size := MinigameIntroConfig.word_size(words, _char_width(font, words) if _maze else 0.8)
	var line := font_size * (1.02 if _maze else 1.05)
	var top := rect.position.y + (rect.size.y - line * words.size()) * 0.5
	for i in words.size():
		var w := _Word.new(words[i], font, font_size, _maze, i == words.size() - 1, not _maze and i % 2 == 1, _calm)
		w.position = Vector2(rect.position.x, top + i * line)
		w.size = Vector2(rect.size.x, line)
		_shaker.add_child(w)
		_words.append(w)


static func _font(path: String) -> Font:
	return load(path)


## The widest per-letter width among [param words] in [param font], per
## pixel of size, as [method MinigameIntroConfig.word_size] wants it.
static func _char_width(font: Font, words: PackedStringArray) -> float:
	var widest := 0.5
	for w in words:
		if not w.is_empty():
			widest = maxf(widest, font.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / (100.0 * w.length()))
	return widest


# --- Moments -------------------------------------------------------------------


func _land(i: int) -> void:
	_words[i].land()
	var last := i == _count - 1
	var hit := MinigameIntroConfig.hit_for(config.maze_hits if _maze else config.bomb_hits,
			config.maze_last_hits if _maze else config.bomb_last_hits, i, last)
	_play(hit, config.hit_volume_db)
	_shake(false)
	if _maze:
		_flash_on(0.55, 0.25)


func _boom() -> void:
	_play(config.boom_sound, config.boom_volume_db)
	_shake(true)
	_flash_on(1.0, 0.5)
	_blast.boom()


func _play(stream: AudioStream, volume_db: float) -> void:
	if stream == null:
		return
	var p := _voices[_voice]
	_voice = (_voice + 1) % _voices.size()
	p.stream = stream
	p.volume_db = volume_db
	p.play()


func _flash_on(from: float, seconds: float) -> void:
	if _calm:
		return
	_flash_from = from
	_flash_time = seconds
	_flash_age = 0.0
	_flash.color.a = from


func _advance_flash(delta: float) -> void:
	if _flash_age < 0.0:
		return
	_flash_age += delta
	var p := clampf(_flash_age / _flash_time, 0.0, 1.0)
	# ease-out
	_flash.color.a = _flash_from * (1.0 - (1.0 - pow(1.0 - p, 2.0)))
	if p >= 1.0:
		_flash_age = -1.0
		_flash.color.a = 0.0


func _shake(big: bool) -> void:
	if _calm:
		return
	_big_shake = big
	_shake_age = 0.0


func _advance_shake(delta: float) -> void:
	if _shake_age < 0.0:
		return
	_shake_age += delta
	var length := BIG_SHAKE_TIME if _big_shake else SHAKE_TIME
	var p := _shake_age / length
	if p >= 1.0:
		_shake_age = -1.0
		_shaker.position = Vector2.ZERO
		_shaker.rotation = 0.0
		return
	if _big_shake:
		var k := 0
		while k < BIG_SHAKE_TIMES.size() - 2 and p > BIG_SHAKE_TIMES[k + 1]:
			k += 1
		var f := (p - BIG_SHAKE_TIMES[k]) / (BIG_SHAKE_TIMES[k + 1] - BIG_SHAKE_TIMES[k])
		_shaker.position = BIG_SHAKE[k].lerp(BIG_SHAKE[k + 1], f)
		_shaker.rotation = deg_to_rad(lerpf(BIG_SHAKE_TILT[k], BIG_SHAKE_TILT[k + 1], f))
	else:
		var x := p * (SHAKE.size() - 1)
		var k := mini(int(x), SHAKE.size() - 2)
		_shaker.position = SHAKE[k].lerp(SHAKE[k + 1], x - k)


# --- Pieces --------------------------------------------------------------------


## One word: outlined, with its shadow, animated in by [method land].
## Maze: stamps down from 2.4x in three hard steps; the last word then
## flickers. Bomb: blasts in from a tiny tilted speck, slanted; the last
## word then jitters.
class _Word:
	extends Control

	const SLAM_TIME := 0.24
	const BLAST_TIME := 0.14
	const SLAM_SCALES: Array[float] = [2.4, 1.6, 0.9]
	const LAST_DELAY_MAZE := 0.4
	const LAST_STEP_MAZE := 0.12
	const LAST_DELAY_BOMB := 0.6
	const JITTER_STEP := 0.045
	## Outline widths matched by eye to the artifact's 14 px CSS stroke: in
	## the bomb look it reads twice as wide (CSS paints it over the fill).
	const OUTLINE := 14
	const OUTLINE_BOMB := 28
	const SKEW := -8.0

	var text: String
	var font: Font
	var font_size: int
	var maze: bool
	var last: bool
	var alt: bool
	var calm: bool
	## Seconds since it landed; below 0 it is not shown yet.
	var age := -1.0

	func _init(p_text: String, p_font: Font, p_size: int, p_maze: bool, p_last: bool, p_alt: bool, p_calm: bool) -> void:
		text = p_text
		font = p_font
		font_size = p_size
		maze = p_maze
		last = p_last
		alt = p_alt
		calm = p_calm
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func land() -> void:
		age = 0.0
		queue_redraw()

	func advance(delta: float) -> void:
		if age < 0.0:
			return
		age += delta
		# Still moving, or the last word's endless flicker or jitter.
		if age < 0.3 or last and not calm:
			queue_redraw()

	func _draw() -> void:
		if age < 0.0:
			return
		var scale_k := 1.0
		var tilt := 0.0
		var alpha := 1.0
		var bright := 1.0
		var nudge := Vector2.ZERO
		if calm:
			pass
		elif maze:
			if age < SLAM_TIME:
				scale_k = SLAM_SCALES[mini(int(age / SLAM_TIME * 3.0), 2)]
		else:
			if age < BLAST_TIME:
				# steps(3, end): 0 hidden, then two frames on the way in.
				var p := floorf(age / BLAST_TIME * 3.0) / 3.0
				if p <= 0.0:
					return
				scale_k = lerpf(0.1, 1.0, p)
				tilt = lerpf(-20.0, 0.0, p)
				alpha = minf(1.0, p / 0.4)
				bright = lerpf(4.0, 2.0, p / 0.4) if p < 0.4 else lerpf(2.0, 1.0, (p - 0.4) / 0.6)
			elif last and age >= LAST_DELAY_BOMB:
				var odd := int((age - LAST_DELAY_BOMB) / JITTER_STEP) % 2 == 1
				nudge = Vector2(2, -1) if odd else Vector2(-2, 1)

		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var asc := font.get_ascent(font_size)
		var desc := font.get_descent(font_size)
		var pos := Vector2((size.x - w) * 0.5, (size.y - (asc + desc)) * 0.5 + asc)
		var c := size * 0.5
		var xf := Transform2D(deg_to_rad(tilt), c + nudge)
		xf = xf * Transform2D(0.0, Vector2(scale_k, scale_k), 0.0, Vector2.ZERO)
		if not maze:
			xf = xf * Transform2D(Vector2(1, 0), Vector2(tan(deg_to_rad(SKEW)), 1), Vector2.ZERO)
		xf = xf * Transform2D(0.0, -c)
		draw_set_transform_matrix(xf)

		var ol := OUTLINE if maze else OUTLINE_BOMB
		var fill: Color
		var stroke: Color
		if maze:
			fill = Color.WHITE
			if last:
				fill = MinigameTitleIntro.MAZE_LAST_COLORS[0]
				if not calm and age >= LAST_DELAY_MAZE:
					var k := int((age - LAST_DELAY_MAZE) / LAST_STEP_MAZE) % MinigameTitleIntro.MAZE_LAST_COLORS.size()
					fill = MinigameTitleIntro.MAZE_LAST_COLORS[k]
			stroke = MinigameTitleIntro.DEEP
			for i in range(MinigameTitleIntro.MAZE_SHADOWS.size() - 1, -1, -1):
				var col := MinigameTitleIntro.MAZE_SHADOW_COLORS[i]
				var at := pos + MinigameTitleIntro.MAZE_SHADOWS[i]
				draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, OUTLINE, col)
				draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)
		else:
			fill = Color("ff3ec8") if alt else Color("120826")
			stroke = Color("120826") if alt else Color.WHITE
			var shadow := Color.WHITE if alt else Color(18 / 255.0, 8 / 255.0, 38 / 255.0, 0.6)
			shadow.a *= alpha
			var at := pos + Vector2(10, 12)
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ol, shadow)
			if shadow.a >= 1.0:
				draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, shadow)
		var lit := Color(bright, bright, bright, alpha)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ol, stroke * lit)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fill * lit)
		draw_set_transform_matrix(Transform2D.IDENTITY)


## A yellow pixel plus that twinkles in three hard steps every 1.2 s.
class _Star:
	extends Control

	const LOOP := 1.2
	const COLOR := Color("ffe27a")

	var _age := 0.0
	var _calm := false
	var _state := -1

	func _init(delay: float, calm: bool) -> void:
		_age = -delay
		_calm = calm
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func advance(delta: float) -> void:
		_age += delta
		var s := 1 if _calm else (0 if fposmod(_age, LOOP) < LOOP / 3.0 else 1)
		if s != _state:
			_state = s
			queue_redraw()

	func _draw() -> void:
		# steps(3) over .3 -> 1 -> .3: small and dim, then near full twice.
		var k := 0.767 if _state == 1 else 0.3
		var a := 0.733 if _state == 1 else 0.2
		var c := size * 0.5
		var arm := 30.0 * k
		var bar := arm * 0.2
		var col := Color(COLOR, a)
		draw_rect(Rect2(c.x - bar * 0.5, c.y - arm * 0.5, bar, arm), col)
		draw_rect(Rect2(c.x - arm * 0.5, c.y - bar * 0.5, arm, bar), col)


## The sun rays behind the bomb look: 32 coloured wedges on orange turning
## once in 14 s in 140 hard steps, 20 thin white ones turning back over them.
class _Burst:
	extends Control

	const COLORS: Array[Color] = [Color("ff3e3e"), Color("f06f0e"), Color("ffc93c"), Color("ff5c7a"),
			Color("ffe27a"), Color("ff8a3c"), Color("ff3ec8"), Color("9d4edd")]
	const GROUND := Color("ff8a3c")
	const REACH := 2100.0

	var _t := 0.0
	var _calm := false
	var _wedges: Array[PackedVector2Array] = []
	var _thin: Array[PackedVector2Array] = []

	func _init(calm: bool) -> void:
		_calm = calm
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in 32:
			var a0 := i / 32.0 * TAU
			var a1 := a0 + PI / 32.0 * 1.15
			_wedges.append(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a0) * REACH, Vector2.from_angle(a1) * REACH]))
		for i in 20:
			var a0 := i / 20.0 * TAU
			_thin.append(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a0) * REACH, Vector2.from_angle(a0 + 0.06) * REACH]))

	func advance(delta: float) -> void:
		if _calm:
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		# The ground reaches as far as the wedges: past the screen's edges.
		var c := size * 0.5
		draw_rect(Rect2(c - Vector2.ONE * REACH, Vector2.ONE * REACH * 2.0), GROUND)
		var spin := floorf(_t / 0.1) * TAU / 140.0
		draw_set_transform(c, spin)
		for i in _wedges.size():
			draw_colored_polygon(_wedges[i], COLORS[i % COLORS.size()])
		draw_set_transform(c, spin - _t / 9.0 * TAU)
		var white := Color(1, 1, 1, 0.55)
		for p in _thin:
			draw_colored_polygon(p, white)
		draw_set_transform_matrix(Transform2D.IDENTITY)


## The pixel explosion: fireballs, purple smoke and rings drawn at 320x180
## and blown up 4x without smoothing, as in the artifact's canvas.
class _Blast:
	extends Control

	const LOW := Vector2i(320, 180)

	var _view: SubViewport
	var _canvas: _BlastCanvas
	var _shown: TextureRect

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_view = SubViewport.new()
		_view.size = LOW
		_view.transparent_bg = true
		_view.disable_3d = true
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_view)
		_canvas = _BlastCanvas.new()
		_view.add_child(_canvas)
		_shown = TextureRect.new()
		_shown.texture = _view.get_texture()
		_shown.set_anchors_preset(Control.PRESET_FULL_RECT)
		_shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_shown.stretch_mode = TextureRect.STRETCH_SCALE
		_shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Hidden until the blast: the texture holds garbage before its first draw.
		_shown.visible = false
		add_child(_shown)

	func boom() -> void:
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_canvas.boom()
		_shown.visible = true

	func advance(delta: float) -> void:
		if _canvas.busy():
			_canvas.step(delta)
		elif _view.render_target_update_mode == SubViewport.UPDATE_ALWAYS and _canvas.spent:
			_canvas.queue_redraw()
			_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## The particles behind [_Blast], one list reused for the whole blast.
class _BlastCanvas:
	extends Node2D

	const FIRE_LINE := Color("2a1650")
	const SMOKE_BACK: Array[Color] = [Color("2a1650"), Color("3c1361"), Color("3c1361")]
	const SMOKE_MID: Array[Color] = [Color("5a3a94"), Color("4e2f82"), Color("3e2275")]
	const SMOKE_TOP: Array[Color] = [Color("8a6bc2"), Color("6b4fa6"), Color("4e2f82")]
	const EMBER := Color("f06f0e")
	## A fireball cools from white through yellow and orange to dark red.
	const FIRE: Array[Color] = [Color("ffffff"), Color("fff6c9"), Color("ffe27a"), Color("ffc93c"),
			Color("f06f0e"), Color("e23b3b"), Color("9a2340")]

	## True once the blast has started and everything has faded.
	var spent := false
	var _parts: Array[_Part] = []
	var _rings: Array[_Ring] = []
	## Small pops a moment after the blast: [seconds left, x, y].
	var _pops: Array[Vector3] = []
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		_rng.randomize()

	func busy() -> bool:
		return not _parts.is_empty() or not _rings.is_empty() or not _pops.is_empty()

	func boom() -> void:
		var x := 160.0
		var y := 90.0
		_ring(x, y, 0.55, 190.0)
		_fireball(x, y, 130, 330.0, 19.0)
		_fireball(x, y, 45, 120.0, 28.0)
		_smoke(x, y, 26, 130.0, 13.0, 0.14)
		for i in 6:
			var a := _r(0.0, TAU)
			var d := _r(28.0, 62.0)
			_pops.append(Vector3(_r(0.08, 0.55), x + cos(a) * d, y + sin(a) * d * 0.6))
		queue_redraw()

	func step(delta: float) -> void:
		var dt := minf(0.05, delta)
		var i := 0
		while i < _pops.size():
			var p := _pops[i]
			p.x -= dt
			if p.x <= 0.0:
				_ring(p.y, p.z, 0.22, 26.0)
				_fireball(p.y, p.z, 14, 90.0, 8.0)
				_smoke(p.y, p.z, 3, 30.0, 6.0, 0.08)
				_pops.remove_at(i)
			else:
				_pops[i] = p
				i += 1
		i = 0
		while i < _rings.size():
			_rings[i].t += dt
			if _rings[i].t >= _rings[i].life:
				_rings.remove_at(i)
			else:
				i += 1
		i = 0
		while i < _parts.size():
			var o := _parts[i]
			if o.delay > 0.0:
				o.delay -= dt
				i += 1
				continue
			o.t += dt
			if o.t >= o.life:
				_parts.remove_at(i)
				continue
			var k := pow(o.drag, dt * 60.0)
			o.vx *= k
			o.vy = o.vy * k + o.g * dt
			o.x += o.vx * dt
			o.y += o.vy * dt
			i += 1
		if not busy():
			spent = true
		queue_redraw()

	func _draw() -> void:
		for r in _rings:
			var p := r.t / r.life
			var w := maxf(1.0, roundf(5.0 * (1.0 - p)))
			draw_arc(Vector2(roundf(r.x), roundf(r.y)), roundf(r.radius * sqrt(p)), 0.0, TAU, 48,
					Color.WHITE if p < 0.35 else Color("ffc93c"), w, false)
		# Smoke behind the fire.
		for o in _parts:
			if o.smoke and o.delay <= 0.0:
				var p := o.t / o.life
				var rr := (o.r + o.grow * p) * (1.0 - (p - 0.75) * 3.2 if p > 0.75 else 1.0)
				if rr < 1.0:
					continue
				var s := 0 if p < 0.5 else (1 if p < 0.75 else 2)
				_disc(o.x + 1.0, o.y + 2.0, rr, SMOKE_BACK[s])
				_disc(o.x, o.y, rr * 0.92, SMOKE_MID[s])
				_disc(o.x - rr * 0.3, o.y - rr * 0.35, rr * 0.42, SMOKE_TOP[s])
				if p < 0.18:
					_disc(o.x, o.y + rr * 0.2, rr * 0.5, EMBER)
		var n := FIRE.size()
		for o in _parts:
			if not o.smoke and o.delay <= 0.0:
				var p := o.t / o.life
				if p * n >= 2.0:
					_disc(o.x, o.y, o.r * (1.0 - p * 0.6) + 1.6, FIRE_LINE)
		for o in _parts:
			if not o.smoke and o.delay <= 0.0:
				var p := o.t / o.life
				_disc(o.x, o.y, o.r * (1.0 - p * 0.6), FIRE[mini(n - 1, int(p * n))])

	func _disc(x: float, y: float, r: float, c: Color) -> void:
		draw_circle(Vector2(roundf(x), roundf(y)), maxf(1.0, roundf(r)), c, true, -1.0, false)

	func _r(a: float, b: float) -> float:
		return _rng.randf_range(a, b)

	func _ring(x: float, y: float, life: float, radius: float) -> void:
		var r := _Ring.new()
		r.x = x
		r.y = y
		r.life = life
		r.radius = radius
		_rings.append(r)

	func _fireball(x: float, y: float, count: int, speed: float, big: float) -> void:
		for i in count:
			var a := _r(0.0, TAU)
			var v := _r(0.2, 1.0) * speed
			var o := _Part.new()
			o.x = x
			o.y = y
			o.vx = cos(a) * v
			o.vy = sin(a) * v * 0.8
			o.r = _r(big * 0.5, big)
			o.life = _r(0.45, 0.9)
			o.drag = 0.86
			o.g = -12.0
			_parts.append(o)

	func _smoke(x: float, y: float, count: int, speed: float, big: float, delay: float) -> void:
		for i in count:
			var a := _r(0.0, TAU)
			var v := _r(0.3, 1.0) * speed
			var o := _Part.new()
			o.smoke = true
			o.x = x + cos(a) * _r(0.0, 8.0)
			o.y = y + sin(a) * _r(0.0, 6.0)
			o.vx = cos(a) * v
			o.vy = sin(a) * v * 0.6 - _r(4.0, 12.0)
			o.r = _r(big * 0.6, big)
			o.grow = _r(5.0, 11.0)
			o.life = _r(1.0, 1.7)
			o.delay = delay + _r(0.0, 0.25)
			o.drag = 0.95
			o.g = -6.0
			_parts.append(o)


class _Part:
	var smoke := false
	var x := 0.0
	var y := 0.0
	var vx := 0.0
	var vy := 0.0
	var r := 1.0
	var grow := 0.0
	var t := 0.0
	var life := 1.0
	var delay := 0.0
	var drag := 0.9
	var g := 0.0


class _Ring:
	var x := 0.0
	var y := 0.0
	var t := 0.0
	var life := 0.3
	var radius := 30.0


## Scanlines and a dark vignette over everything, flickering briefly
## every 3 s, like an old arcade screen.
class _Crt:
	extends Control

	const LINE := Color(0, 0, 0, 0.28)

	var _t := 0.0
	var _calm := false

	func _init(calm: bool) -> void:
		_calm = calm
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var shade := TextureRect.new()
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.6)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 1.0)
		tex.width = 128
		tex.height = 128
		shade.texture = tex
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(shade)

	func advance(delta: float) -> void:
		if _calm:
			return
		_t = fposmod(_t + delta, 3.0)
		var p := _t / 3.0
		modulate.a = 0.82 if p >= 0.95 and p < 0.97 else (0.95 if p >= 0.97 else 1.0)

	func _draw() -> void:
		var y := 0.0
		while y < size.y:
			draw_rect(Rect2(0, y, size.x, 2), LINE)
			y += 4.0
