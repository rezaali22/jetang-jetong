## The two screens between "Pilih minigame" and the round, from the
## "Intro Judul Minigame" artifact and the clickable prototype: the
## minigame's short description slammed in word by word under its name
## (or the name alone when there is no description) ([MinigameTitleIntro],
## a maze look or a bomb look), then "GET READY!" ([GetReadyView], one of a
## few pre-rendered videos). Neither can be skipped. Values live in
## res://assets/data/minigame_intro.tres; descriptions in the database
## ([MinigameIntroTexts]).
##
## Example:
##   var cfg: MinigameIntroConfig = load(MinigameIntroConfig.DEFAULT_PATH)
##   var look := cfg.pick_look(rng)          # MAZE or BOMB
##   var video := cfg.pick_get_ready(rng)    # one of get_ready_videos
class_name MinigameIntroConfig
extends Resource

const DEFAULT_PATH := "res://assets/data/minigame_intro.tres"

## How the title intro looks. RANDOM picks MAZE or BOMB each time.
enum Look { RANDOM, MAZE, BOMB }

## Which look the title intro uses.
@export var look: Look = Look.RANDOM

@export_group("Maze look")
## The purple maze with the logo tiles behind the words.
@export var maze_backdrop: Texture2D
## Seconds before the first word lands, then between words.
@export_range(0.0, 3.0) var maze_first_word: float = 0.45
@export_range(0.05, 2.0) var maze_word_step: float = 0.45
## Seconds the full title stays after the last word, before Get Ready.
@export_range(0.0, 5.0) var maze_tail: float = 1.6
## The "deng" for words 1, 2, 3, 4+ (rising), and for the last word.
@export var maze_hits: Array[AudioStream]
@export var maze_last_hits: Array[AudioStream]

@export_group("Bomb look")
## Seconds before the first word lands, then between words.
@export_range(0.0, 3.0) var bomb_first_word: float = 0.18
@export_range(0.05, 2.0) var bomb_word_step: float = 0.12
## Seconds after the last word before the bomb goes off.
@export_range(0.0, 2.0) var bomb_boom_gap: float = 0.12
## Seconds the full title stays after the blast, before Get Ready.
@export_range(0.0, 5.0) var bomb_tail: float = 2.4
## The "deng" for words 1, 2, 3, 4+, and for the last word.
@export var bomb_hits: Array[AudioStream]
@export var bomb_last_hits: Array[AudioStream]
## The blast.
@export var boom_sound: AudioStream
@export var boom_volume_db: float = 0.8

@export_group("Sound")
@export var hit_volume_db: float = -0.4

@export_group("Get Ready")
## Pre-rendered Get Ready screens (see tools/asset-pipeline/capture_get_ready.mjs);
## one is picked at random each time.
@export var get_ready_videos: Array[VideoStream]
## The jingle under every Get Ready video.
@export var get_ready_sound: AudioStream
@export var get_ready_volume_db: float = 0.0
## Seconds Get Ready stays before the round starts.
@export_range(1.0, 8.0) var get_ready_seconds: float = 3.6


## MAZE or BOMB: [member look], or a coin flip when it is RANDOM.
func pick_look(rng: RandomNumberGenerator) -> Look:
	if look != Look.RANDOM:
		return look
	return Look.MAZE if rng.randf() < 0.5 else Look.BOMB


## One of [member get_ready_videos] at random; null when there are none.
func pick_get_ready(rng: RandomNumberGenerator) -> VideoStream:
	if get_ready_videos.is_empty():
		return null
	return get_ready_videos[rng.randi_range(0, get_ready_videos.size() - 1)]


## The hit for word [param index] (0-based): the rising set's sound for
## that word, the last of the set past its end, the "last word" set's when
## [param last]. Null when the set is empty.
static func hit_for(hits: Array[AudioStream], last_hits: Array[AudioStream], index: int, last: bool) -> AudioStream:
	var set := last_hits if last else hits
	if set.is_empty():
		return null
	return set[clampi(index, 0, set.size() - 1)]


## When word [param index] (0-based) lands, in seconds from the start.
func word_time(maze: bool, index: int) -> float:
	if maze:
		return maze_first_word + index * maze_word_step
	return bomb_first_word + index * bomb_word_step


## When the bomb goes off after [param count] words (bomb look only).
func boom_time(count: int) -> float:
	return bomb_first_word + count * bomb_word_step + bomb_boom_gap


## When the intro hands over to Get Ready, after [param count] words.
func end_time(maze: bool, count: int) -> float:
	if maze:
		return maze_first_word + count * maze_word_step + maze_tail
	return boom_time(count) + bomb_tail


## The words of [param title] for the intro: upper case, one per word, the
## last one shouting ("!!" for the maze look, "!" for the bomb look) in
## place of any "!", "." or "?" it ended with.
static func title_words(title: String, maze: bool) -> PackedStringArray:
	var words := PackedStringArray()
	for w in title.strip_edges().to_upper().split(" ", false):
		words.append(w)
	var last := words[words.size() - 1].rstrip("!.?") if not words.is_empty() else ""
	if last.is_empty():
		if words.size() > 0:
			words.remove_at(words.size() - 1)
		if words.is_empty():
			words.append("?")
			last = "?"
		else:
			last = words[words.size() - 1].rstrip("!.?")
	words[words.size() - 1] = last + ("!!" if maze else "!")
	return words



## The font size for [param words], as in the artifact: as big as fits
## 1120 px across and 500 px down, at most 210. [param char_width] is a
## character's width per pixel of size (measured from the words for the maze, 0.8 bomb).
static func word_size(words: PackedStringArray, char_width: float) -> int:
	var longest := 1
	for w in words:
		longest = maxi(longest, w.length())
	return int(floor(minf(minf(1120.0 / (longest * char_width), 500.0 / (words.size() * 1.02)), 210.0)))
