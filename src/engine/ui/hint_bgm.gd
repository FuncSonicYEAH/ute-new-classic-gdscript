class_name HintBgm
extends Node2D
## Port of objects/hint_bgm (Create_0, Alarm_0): a room marker that starts (or restarts) a
## background track when the room is entered. The reference instance variables (bgm, bgm_slot,
## pitch) are exported so a room instance can override them.

## Reference bgm: audio asset name; empty means "nothing to play".
@export var bgm : String = ""

## Reference bgm_slot: which of the six BGM slots to use.
@export var bgm_slot : int = 0

## Reference pitch.
@export var pitch : float = 1.0

## Reference alarm[0] = 1 frame expressed in seconds.
@export var delay_seconds : float = 1.0 / 60.0

var _elapsed : float = 0.0
var _applied : bool = false


## True once the alarm fired.
func applied() -> bool:
	return _applied


func _process(delta : float) -> void:
	if _applied:
		return

	_elapsed += delta
	if _elapsed < delay_seconds:
		return

	_applied = true
	apply()


## Alarm_0.gml: play the track when the slot is idle or holds a different track.
func apply() -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null or bgm.is_empty():
		return

	if not boot.audio.has_sound(bgm):
		push_warning("HintBgm: audio stream '%s' is missing" % bgm)
		return

	var playing : bool = boot.audio.is_bgm_playing(bgm_slot)
	if not playing or boot.audio.get_bgm(bgm_slot) != bgm:
		boot.audio.play_bgm(bgm_slot, bgm)
		boot.audio.set_bgm_pitch(bgm_slot, pitch)
