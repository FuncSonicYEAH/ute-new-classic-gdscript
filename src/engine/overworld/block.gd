class_name Block
extends StaticBody2D
## Port of objects/block (Create_0, Step_0): an invisible static collider. The collision
## rectangle comes from the sprite bbox (spr_block is 20x20) and is scaled by the node's
## scale_x / scale_y, exactly like the reference rooms (e.g. 9x1 walls).

## Group every block registers into (the GML instance_place_list(..., block)).
const GroupName : String = "block"

## Sprite whose bbox provides the collision rectangle (spr_block).
@export var sprite_name : String = "spr_block"

## Optional explicit size; Vector2.ZERO uses the sprite bbox.
@export var collision_size : Vector2 = Vector2.ZERO

## Scene child CollisionShape2D that owns the block's collision rectangle.
@export var collision_shape_path : NodePath = ^"CollisionShape"

## block_enabled: when false the shape is disabled, so chars walk through the block
## (the reference char Step_0 skipped blocks whose block_enabled was false).
@export var block_enabled : bool = true:
	get:
		return _blockEnabled
	set(value):
		_blockEnabled = value
		apply_enabled()

var _blockEnabled : bool = true
var _shape : CollisionShape2D = null
var _local_bounds : Rect2 = Rect2(0.0, 0.0, 20.0, 20.0)


func _ready() -> void:
	add_to_group(GroupName)
	# The reference object has visible = false and no draw event.
	visible = false
	collision_layer = 1
	collision_mask = 0

	var local : Rect2 = Rect2(Vector2.ZERO, collision_size) \
		if collision_size != Vector2.ZERO \
		else SpriteLibrary.bounds(sprite_name)

	if local.size.x <= 0.0 or local.size.y <= 0.0:
		local = Rect2(0.0, 0.0, 20.0, 20.0)
	_local_bounds = local

	_shape = _get_or_create_shape()

	var rectangle : RectangleShape2D = _shape.shape as RectangleShape2D
	if rectangle == null:
		rectangle = RectangleShape2D.new()
		_shape.shape = rectangle

	rectangle.size = local.size
	_shape.position = local.position + local.size / 2.0
	apply_enabled()


## Applies block_enabled to the collision shape.
func apply_enabled() -> void:
	if _shape != null:
		_shape.disabled = not _blockEnabled


## World-space collision rectangle (sprite bbox scaled by the node's scale_x / scale_y),
## used by Char.step_movement() for the reference instance_place_list(..., block).
func get_world_rect() -> Rect2:
	var node_scale : Vector2 = global_scale.abs()
	return Rect2(global_position + _local_bounds.position * node_scale, _local_bounds.size * node_scale)


func _get_or_create_shape() -> CollisionShape2D:
	if _shape != null and is_instance_valid(_shape):
		return _shape

	if not collision_shape_path.is_empty():
		var node : Node = get_node_or_null(collision_shape_path)
		if node is CollisionShape2D:
			_shape = node as CollisionShape2D
			return _shape

	for child : Node in get_children():
		if child is CollisionShape2D:
			_shape = child as CollisionShape2D
			return _shape

	_shape = CollisionShape2D.new()
	_shape.name = "CollisionShape"
	add_child(_shape)
	return _shape
