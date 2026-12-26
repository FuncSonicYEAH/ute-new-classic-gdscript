class_name GameoverShard
extends Node2D
## Port of objects/gameover_shard (Create_0, Other_0): one piece of the shattered soul. The
## GML used the built-in physics (speed 3.5, direction random(360), gravity 0.1/frame^2); the port
## integrates those values in seconds and destroys the shard once it leaves the room.

## Reference speed (pixels per frame) converted to pixels per second.
@export var speed : float = 3.5 * 60.0

## Reference gravity (pixels per frame squared) converted to pixels per second squared.
@export var gravity : float = 0.1 * 60.0 * 60.0

## Reference image_speed = 1/4 times the slice sheet's playbackSpeed 15 = 3.75 fps.
@export var anim_fps : float = 15.0 * 0.25

var _velocity : Vector2 = Vector2.ZERO
var _elapsed : float = 0.0
var _frames : SpriteFrames = null
var _frame : int = 0


## Current slice animation frame.
func frame() -> int:
	return _frame


func _ready() -> void:
	_frames = SpriteLibrary.frames("spr_battle_soul_slice")

	# Create_0.gml: direction = random(360); GameMaker angles are counter-clockwise, Godot's Y grows down.
	# The reference never sets image_angle, so the slice keeps its authored orientation while flying.
	var direction : float = randf_range(0.0, 360.0)
	var radians : float = deg_to_rad(direction)
	_velocity = Vector2(cos(radians) * speed, -sin(radians) * speed)


func _process(delta : float) -> void:
	_elapsed += delta
	_velocity.y += gravity * float(delta)
	position += _velocity * float(delta)
	var frame_ : int = int(_elapsed * anim_fps) % 4
	if frame_ != _frame:
		_frame = frame_
		queue_redraw()

	# Other_0.gml (Outside Room): instance_destroy() once the 8x8 sprite's bounding box
	# (origin 4,4) has completely left the 640x480 room.
	var origin : Vector2 = SpriteLibrary.origin("spr_battle_soul_slice")
	var size_ : Vector2 = SpriteLibrary.size("spr_battle_soul_slice")
	var left : float = position.x - origin.x
	var right : float = left + size_.x
	var top : float = position.y - origin.y
	var bottom : float = top + size_.y
	if right < 0.0 or left > GameConstants.ViewWidth or bottom < 0.0 or top > GameConstants.ViewHeight:
		queue_free()


func _draw() -> void:
	var texture : Texture2D = null
	if _frames != null:
		texture = _frames.get_frame_texture("default", _frame)
	if texture == null:
		texture = UiView.slice_texture()
	if texture == null:
		return

	var origin : Vector2 = SpriteLibrary.origin("spr_battle_soul_slice")
	draw_texture(texture, -origin)
