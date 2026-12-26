class_name Shaker
extends Node2D
## Port of objects/shaker (Create_0, Step_0): shakes one numeric property of a target node.
## The reference alternates the applied offset between +distance and -distance (or a random
## offset in [-distance, distance]) every (shake_speed + 1) frames, reducing the amplitude by
## shake_decrease on each negative bounce, and destroys itself once shake_distance drops to 0
## or the target no longer exists / has the named variable. The port maps GameMaker's
## variable_instance_get/set names (x, y, image_angle, xscale, yscale) onto Node2D properties.

## Node whose variable is shaken (reference target).
var target : Node2D = null

## Reference var_name: x / y / image_angle / xscale / yscale (rotation, scale_x, scale_y accepted too).
var var_name : String = ""

## Reference shake_distance.
var shake_distance : float = 0.0

## Reference shake_speed: frames between offset changes.
var shake_speed : float = 0.0

## Reference shake_random.
var shake_random : bool = false

## Reference shake_decrease: removed from shake_distance on each negative bounce.
var shake_decrease : float = 1.0

var _shake_base : float = NAN
var _shake_pos : float = 0.0
var _shake_time : float = 0.0
var _shake_positive : bool = true
var _frame_accumulator : float = 0.0


func _process(delta : float) -> void:
	_frame_accumulator += delta * GameConstants.FramesPerSecond
	var guard : int = 0
	while _frame_accumulator >= 1.0 and guard < 16:
		guard += 1
		_frame_accumulator -= 1.0
		_step_frame()
		if is_queued_for_deletion():
			return


## One reference Step_0: update the offset, then write base + offset to the target variable.
func _step_frame() -> void:
	# Step_0.gml: only runs while the target exists, exposes var_name and shake_distance > 0.
	if target == null or not is_instance_valid(target) or not _has_var(target, var_name) or shake_distance <= 0.0:
		queue_free()
		return

	var current : float = _get_var(target, var_name)
	if is_nan(_shake_base):
		_shake_base = current

	if _shake_time > 0.0:
		_shake_time -= 1.0
	else:
		if not shake_random:
			if _shake_positive:
				_shake_pos = shake_distance
			else:
				shake_distance -= shake_decrease
				_shake_pos = -shake_distance

			_shake_positive = not _shake_positive
		else:
			_shake_pos = randf_range(-shake_distance, shake_distance)
			shake_distance -= shake_decrease

		_shake_time = shake_speed

	_set_var(target, var_name, _shake_base + _shake_pos)


static func _has_var(_node : Node2D, name : String) -> bool:
	return name in ["x", "y", "image_angle", "rotation", "xscale", "scale_x", "yscale", "scale_y"]


static func _get_var(node : Node2D, name : String) -> float:
	match name:
		"x":
			return node.position.x
		"y":
			return node.position.y
		"image_angle", "rotation":
			return node.rotation
		"xscale", "scale_x":
			return node.scale.x
		"yscale", "scale_y":
			return node.scale.y
	return 0.0


static func _set_var(node : Node2D, name : String, value : float) -> void:
	match name:
		"x":
			node.position = Vector2(value, node.position.y)
		"y":
			node.position = Vector2(node.position.x, value)
		"image_angle", "rotation":
			node.rotation = value
		"xscale", "scale_x":
			node.scale = Vector2(value, node.scale.y)
		"yscale", "scale_y":
			node.scale = Vector2(node.scale.x, value)
