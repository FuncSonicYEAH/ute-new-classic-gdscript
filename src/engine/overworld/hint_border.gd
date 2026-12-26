class_name HintBorder
extends Node2D
## Port of objects/hint_border (Create_0, Alarm_0): asks the border system for a sprite.
## The reference compared Border_GetSprite() with its own sprite after one step and only
## called Border_SetSprite() when they differed; the event carries the requested sprite and the
## border renderer is expected to ignore a repeated value.

## Group used to find the hint (also handy for tooling).
const GroupName : String = "hint_border"

## Sprite name requested from the border renderer (Create_0 uses -1, the room creation code
## overrides it with a sprite asset such as spr_border_simple). Asset names replace GameMaker
## sprite indices, matching the rest of the port.
@export var border_sprite : String = ""

## Border_SetSprite(sprite) request.
signal border_sprite_requested(sprite: String)

var _delay : float = 0.0
var _fired : bool = false


func _ready() -> void:
	# Create_0.gml: sprite = -1; alarm[0] = 1.
	visible = false
	add_to_group(GroupName)
	_delay = 1.0 / GameConstants.FramesPerSecond


func _physics_process(delta: float) -> void:
	if _fired:
		return

	_delay -= delta
	if _delay > 0.0:
		return

	_fired = true
	border_sprite_requested.emit(border_sprite)
