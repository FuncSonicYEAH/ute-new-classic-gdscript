class_name Trigger
extends Node2D
## Port of objects/trigger (Create_0, Step_0, Other_10/Other_11): the invisible area
## trigger base class. Every physics tick it tests whether a matching char body overlaps its own
## mask rectangle and fires user event 0 on entry and user event 1 on exit.
## The GML used place_meeting; here the same mask is rebuilt from the manifest bbox.

## user_char: char_id allowed to fire the trigger, -1 for any char.
@export var user_char : int = -1

## Sprite whose bbox forms the trigger mask (spr_trigger, 20x20 at origin 0,0).
@export var sprite_name : String = "spr_trigger"

## Optional explicit mask size; Vector2.ZERO uses the sprite bbox.
@export var size_override : Vector2 = Vector2.ZERO

## Scene child CollisionShape2D whose RectangleShape2D defines the trigger area (object scenes).
@export var mask_shape_path : NodePath = ^"Mask"

var _triggered : bool = false
var _collidedPrevious : bool = false


## _triggered: set once user event 0 has fired (the reference trigger is one-shot).
func is_triggered() -> bool:
	return _triggered


func _ready() -> void:
	# The reference object has visible = false and no draw event.
	visible = false


func _physics_process(_delta: float) -> void:
	evaluate()


## Step_0.gml.
func evaluate() -> void:
	var result : bool = false
	var tree : SceneTree = get_tree()

	if tree != null:
		for node : Node in tree.get_nodes_in_group(Char.GroupName):
			if not (node is Char):
				continue
			var character : Char = node as Char
			if not is_instance_valid(character):
				continue
			if user_char != -1 and character.char_id != user_char:
				continue
			if not character.get_world_body_rect().intersects(get_mask_rect()):
				continue

			result = true
			break

	if not _triggered and result:
		_triggered = true
		_collidedPrevious = true
		on_trigger_enter()
	elif _triggered and _collidedPrevious and not result:
		_collidedPrevious = false
		on_trigger_exit()


## User event 0.
func on_trigger_enter() -> void:
	pass


## User event 1.
func on_trigger_exit() -> void:
	pass


## World-space mask of the trigger (the reference collision mask, scaled).
## A child CollisionShape2D with a RectangleShape2D (the usual object-scene setup) wins; the
## sprite-bbox path stays as a fallback for manifest-built rooms.
func get_mask_rect() -> Rect2:
	if not mask_shape_path.is_empty():
		var mask_node : Node = get_node_or_null(mask_shape_path)
		if mask_node is CollisionShape2D and (mask_node as CollisionShape2D).shape is RectangleShape2D:
			var shape_node : CollisionShape2D = mask_node as CollisionShape2D
			var rectangle : RectangleShape2D = shape_node.shape as RectangleShape2D
			var world_size : Vector2 = rectangle.size * shape_node.global_scale.abs()
			return Rect2(shape_node.global_position - world_size * 0.5, world_size)

	var mask_size : Vector2 = Vector2.ZERO
	var offset : Vector2 = Vector2.ZERO

	if size_override != Vector2.ZERO:
		mask_size = size_override
		offset = Vector2.ZERO
	else:
		mask_size = SpriteLibrary.size(sprite_name)
		offset = -SpriteLibrary.origin(sprite_name)

	return Rect2(global_position + offset * global_scale, mask_size * global_scale.abs())
