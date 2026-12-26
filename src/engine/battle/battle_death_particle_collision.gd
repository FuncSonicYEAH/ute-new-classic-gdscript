class_name BattleDeathParticleCollision
extends Node2D
## Port of objects/battle_death_particle_collision: an invisible, event-less instance (visible=false
## in the .yy) whose rectangle mask is the dying sprite's bounding box. The death particle scan tests
## position_meeting(X, _line, _inst) against it.

## Sprite of the dying enemy.
var sprite_name : String = ""

## Reference scale of the dying sprite.
var sprite_scale : Vector2 = Vector2.ONE

## Sprite bbox in room space (the reference collision kind is a rectangle over the bbox).
var bounds : Rect2:
	get:
		var local : Rect2 = Rect2(-BattleSprites.origin(sprite_name), BattleSprites.size(sprite_name))
		BattleSprites._ensure_manifest()
		var meta : Dictionary = BattleSprites._meta(sprite_name)
		if not meta.is_empty() and meta.has("bbox_left"):
			var origin_vec : Vector2 = Vector2(float(meta.get("origin_x", 0.0)), float(meta.get("origin_y", 0.0)))
			local = Rect2(
				Vector2(float(meta["bbox_left"]) - origin_vec.x, float(meta["bbox_top"]) - origin_vec.y),
				Vector2(float(meta["bbox_right"]) - float(meta["bbox_left"]) + 1.0, float(meta["bbox_bottom"]) - float(meta["bbox_top"]) + 1.0))
		# The collision instance is a child of the death particle, so its room-space origin is
		# the parent's position (global_position includes the parent transform).
		return Rect2(global_position + local.position * sprite_scale, local.size * sprite_scale)


## GameMaker position_meeting against the rectangular sprite mask.
func contains(point : Vector2) -> bool:
	return bounds.has_point(point)


func _ready() -> void:
	visible = false
