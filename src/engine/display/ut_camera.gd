class_name UtCamera
extends Camera2D
## Port of objects/camera: a follow camera with per-axis screen shake.
##
## GameMaker expressed the view rectangle as (x, y, width, height) scaled by scale_x/scale_y;
## Godot expresses it as a Camera2D position (the view centre) plus zoom, so the same numbers map
## to zoom = (scale_x, scale_y) and to a centre computed from the clamped target.

## Node followed by the camera; the camera looks at its centre.
var target : Node2D = null

## View width in pixels before scaling (reference width).
var view_width : float = 640.0

## View height in pixels before scaling (reference height).
var view_height : float = 480.0

var view_scale_x : float = 1.0

var view_scale_y : float = 1.0

var view_angle : float = 0.0

## Clamp to the room rectangle rather than to the explicit limits.
var use_room_limit : bool = true

var custom_limit_left : float = 0.0

var custom_limit_top : float = 0.0

var custom_limit_right : float = 0.0

var custom_limit_bottom : float = 0.0

var shake_x : float = 0.0

var shake_y : float = 0.0

## Seconds between new shake offsets (reference shake_speed_x, a frame count).
var shake_speed_x : float = 0.0

var shake_speed_y : float = 0.0

var shake_random_x : bool = false

var shake_random_y : bool = false

## Amount removed from the shake amplitude per frame (reference shake_decrease_x).
var shake_decrease_x : float = -1.0

var shake_decrease_y : float = -1.0

## Rectangle the camera clamps to when use_room_limit is set; every reference room is 640x480.
var room_size : Vector2 = Vector2(640.0, 480.0)

var _shake_pos_x : float = 0.0
var _shake_pos_y : float = 0.0
var _shake_time_x : float = 0.0
var _shake_time_y : float = 0.0
var _shake_positive_x : bool = true
var _shake_positive_y : bool = true

## Unshaken view centre (reference camera x + sizeX/2, y + sizeY/2). The reference keeps x/y free
## of the shake offset and adds _shake_pos_x/_shake_pos_y once when it calls camera_set_view_pos;
## a separate centre stops the offset from being fed back into the next clamp.
var _centre : Vector2 = Vector2.ZERO

## Top-left corner of the current view rect. GameMaker's camera x/y are that corner (the reference
## subtracts sizeX/2 / sizeY/2 from its centre), while a Godot Camera2D position is the centre.
var top_left : Vector2:
	get:
		return global_position - view_size / 2.0

## Size of the view rect in world units. GameMaker's width is the scaled pixel width, so the world
## extent is width / scale; _process clamps to the same numbers.
var view_size : Vector2:
	get:
		return Vector2(view_width / maxf(view_scale_x, 0.0001), view_height / maxf(view_scale_y, 0.0001))


## Restores every field to its reference default (reference event_user(0)).
func reset() -> void:
	position = Vector2.ZERO
	_centre = Vector2.ZERO
	target = null
	view_width = 640.0
	view_height = 480.0
	view_scale_x = 1.0
	view_scale_y = 1.0
	view_angle = 0.0
	use_room_limit = true
	custom_limit_left = 0.0
	custom_limit_top = 0.0
	custom_limit_right = 0.0
	custom_limit_bottom = 0.0
	shake_x = 0.0
	shake_y = 0.0
	shake_speed_x = 0.0
	shake_speed_y = 0.0
	shake_random_x = false
	shake_random_y = false
	shake_decrease_x = -1.0
	shake_decrease_y = -1.0
	_shake_pos_x = 0.0
	_shake_pos_y = 0.0
	_shake_time_x = 0.0
	_shake_time_y = 0.0
	_shake_positive_x = true
	_shake_positive_y = true


## Sets the unshaken view centre (reference camera x/y when no target exists), e.g. the fixed
## room centre chosen by World.attach_room for rooms without a follow target.
func set_centre(centre : Vector2) -> void:
	_centre = centre
	position = centre + Vector2(_shake_pos_x, _shake_pos_y)


## Port of Camera_Shake(shake_x, shake_y, shake_speed_x, shake_speed_y, shake_random_x,
## shake_random_y, shake_decrease_x, shake_decrease_y): default speed 0, random false,
## decrease 1, and the per-axis phase (position/time/positive) is cleared on every call.
## Speeds and decreases are in reference frames; they are converted per second here.
func shake(x : float, y : float, speed_x : float = 0.0, speed_y : float = 0.0, random_x : bool = false,
		random_y : bool = false, decrease_x : float = 1.0, decrease_y : float = 1.0) -> void:
	shake_x = x
	shake_y = y
	shake_speed_x = speed_x / GameConstants.FramesPerSecond
	shake_speed_y = speed_y / GameConstants.FramesPerSecond
	shake_decrease_x = decrease_x
	shake_decrease_y = decrease_y
	shake_random_x = random_x
	shake_random_y = random_y
	_shake_pos_x = 0.0
	_shake_pos_y = 0.0
	_shake_time_x = 0.0
	_shake_time_y = 0.0
	_shake_positive_x = true
	_shake_positive_y = true


## Alias of shake() named after the reference script Camera_Shake.
func camera_shake(x : float, y : float, speed_x : float = 0.0, speed_y : float = 0.0, random_x : bool = false,
		random_y : bool = false, decrease_x : float = 1.0, decrease_y : float = 1.0) -> void:
	shake(x, y, speed_x, speed_y, random_x, random_y, decrease_x, decrease_y)


func _process(delta : float) -> void:
	_step_shake(delta)

	var size : Vector2 = Vector2(view_width / maxf(view_scale_x, 0.0001), view_height / maxf(view_scale_y, 0.0001))
	# A room change frees the follow target before the new room builds its player, so drop stale
	# references instead of touching a disposed GodotObject.
	if target != null and not is_instance_valid(target):
		target = null

	# objects/camera/Step_0.gml: x/y only change while the target exists, and they never hold
	# the shake offset (camera_set_view_pos adds _shake_pos to x/y afterwards). With no target the
	# previous unshaken centre is kept, so a stale shake offset is never baked into the baseline.
	if target != null:
		var limit_left : float = 0.0 if use_room_limit else custom_limit_left
		var limit_top : float = 0.0 if use_room_limit else custom_limit_top
		var limit_right : float = room_width if use_room_limit else custom_limit_right
		var limit_bottom : float = room_height if use_room_limit else custom_limit_bottom

		var half_width : float = size.x / 2.0
		var half_height : float = size.y / 2.0
		var target_pos : Vector2 = target.global_position
		_centre = Vector2(
			clampf(target_pos.x, limit_left + half_width, maxf(limit_left + half_width, limit_right - half_width)),
			clampf(target_pos.y, limit_top + half_height, maxf(limit_top + half_height, limit_bottom - half_height)))

	zoom = Vector2(view_scale_x, view_scale_y)
	rotation = deg_to_rad(view_angle)
	global_position = _centre + Vector2(_shake_pos_x, _shake_pos_y)


var room_width : float:
	get:
		return room_size.x

var room_height : float:
	get:
		return room_size.y


func _step_shake(delta : float) -> void:
	var axis : Dictionary = _advance_axis(delta, shake_x, shake_speed_x, shake_decrease_x, shake_random_x,
		_shake_time_x, _shake_pos_x, _shake_positive_x)
	shake_x = axis["shake"]
	shake_speed_x = axis["speed"]
	shake_decrease_x = axis["decrease"]
	shake_random_x = axis["random"]
	_shake_time_x = axis["time"]
	_shake_pos_x = axis["pos"]
	_shake_positive_x = axis["positive"]

	axis = _advance_axis(delta, shake_y, shake_speed_y, shake_decrease_y, shake_random_y,
		_shake_time_y, _shake_pos_y, _shake_positive_y)
	shake_y = axis["shake"]
	shake_speed_y = axis["speed"]
	shake_decrease_y = axis["decrease"]
	shake_random_y = axis["random"]
	_shake_time_y = axis["time"]
	_shake_pos_y = axis["pos"]
	_shake_positive_y = axis["positive"]


## C# ref parameters become a dictionary round-trip (shake, speed, decrease, random, time, pos, positive).
func _advance_axis(delta : float, p_shake : float, p_speed : float, p_decrease : float, p_random : bool,
		p_time : float, p_pos : float, p_positive : bool) -> Dictionary:
	var shake : float = p_shake
	var speed : float = p_speed
	var decrease : float = p_decrease
	var random : bool = p_random
	var time : float = p_time
	var pos : float = p_pos
	var positive : bool = p_positive

	if shake <= 0.0:
		speed = 0.0
		decrease = 1.0
		random = false
		time = 0.0
		pos = 0.0
		positive = true
	elif time > 0.0:
		time -= delta
	elif random:
		pos = randf_range(-shake, shake)
		shake -= decrease * GameConstants.FramesPerSecond * delta
	elif positive:
		pos = shake
		positive = false
	else:
		shake -= decrease * GameConstants.FramesPerSecond * delta
		pos = -shake
		positive = true

	if p_shake > 0.0 and p_time <= 0.0:
		time = speed

	return {
		"shake": shake,
		"speed": speed,
		"decrease": decrease,
		"random": random,
		"time": time,
		"pos": pos,
		"positive": positive,
	}
