class_name HintHalfSize
extends Node2D
## Port of objects/hint_half_size (Create_0, Alarm_0): halves the visible room by applying
## the reference camera.scale_x/scale_y = 2 one frame after the room starts. The ported
## camera exposes that value as UtCamera.view_scale_x / UtCamera.view_scale_y.

## Reference camera.scale_x.
@export var scale_x : float = 2.0

## Reference camera.scale_y.
@export var scale_y : float = 2.0

## Reference alarm[0] = 1 frame expressed in seconds.
@export var delay_seconds : float = 1.0 / 60.0

var _elapsed : float = 0.0
var _applied : bool = false


## True once the camera scale was applied.
func applied() -> bool:
	return _applied


func _process(delta : float) -> void:
	if _applied:
		return

	_elapsed += delta
	if _elapsed < delay_seconds:
		return

	apply()


## Alarm_0.gml: camera.scale_x = 2; camera.scale_y = 2.
func apply() -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null:
		return

	_applied = true
	boot.world.camera.view_scale_x = scale_x
	boot.world.camera.view_scale_y = scale_y
