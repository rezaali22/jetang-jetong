## The "READY" / "GO!" call every minigame opens its round with: the
## referee's two words, one sound each, so each plays the moment its word
## comes up. Values live in res://assets/data/ready_go.tres; each
## minigame's config points at it ([member CekihConfig.ready_go] and the
## like).
##
## Example:
##   var call := ReadyGoSound.new(config.ready_go)
class_name ReadyGoConfig
extends Resource

const DEFAULT_PATH := "res://assets/data/ready_go.tres"

## The word on screen while the round counts down.
const READY_TEXT := "READY"
## The word on screen as play starts.
const GO_TEXT := "GO!"

## Played as "READY" comes up.
@export var ready_sound: AudioStream
## Played as "GO!" comes up.
@export var go_sound: AudioStream
@export var volume_db: float = 0.0
## How long "GO!" stays over the start of play (where the minigame does
## not set its own).
@export_range(0.2, 2.0) var go_seconds: float = 0.8
