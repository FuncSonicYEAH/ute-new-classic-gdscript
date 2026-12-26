## Sprite helpers shared by the battle and UI objects (port of the C# static class BattleSprites).
## The reference sets sprite_index / image_index by hand and never plays the animation, so every
## helper builds an AnimatedSprite2D with centered = false and the imported GameMaker origin.
class_name BattleSprites
extends RefCounted
## Animation name produced by the sprite importer (see Overworld.Char).
const DefaultAnimation : String = "default"

## Parsed manifest lookup: sprite name -> Dictionary (origin_x, origin_y, width, height, frames).
static var _manifest : Dictionary = {}
static var _manifest_loaded : bool = false
static var _frames_cache : Dictionary = {}

static func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	_manifest_loaded = true
	var path : String = "res://generated/manifest.json"
	if not FileAccess.file_exists(path):
		push_warning("BattleSprites: '" + path + "' not found; using texture sizes and centre-bottom origins.")
		return
	var root : Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (root is Dictionary):
		return
	var sprites : Variant = (root as Dictionary).get("Sprites")
	if not (sprites is Array):
		return
	for entry : Variant in sprites:
		if not (entry is Dictionary):
			continue
		var dict : Dictionary = entry
		var sprite_name : String = str(dict.get("Name", ""))
		if sprite_name.is_empty():
			continue
		var frames : Variant = dict.get("Frames", [])
		_manifest[sprite_name] = {
			"width": float(dict.get("Width", 0.0)),
			"height": float(dict.get("Height", 0.0)),
			"origin_x": float(dict.get("OriginX", 0.0)),
			"origin_y": float(dict.get("OriginY", 0.0)),
			"frames": frames if frames is Array else [],
		}

static func _meta(sprite_name : String) -> Dictionary:
	_ensure_manifest()
	return _manifest.get(sprite_name, {})

## Loads (and caches) the imported SpriteFrames for a sprite name.
static func frames(sprite_name : String) -> SpriteFrames:
	if sprite_name.is_empty():
		return null
	if _frames_cache.has(sprite_name):
		return _frames_cache[sprite_name]
	var path : String = "res://assets/sprites/" + sprite_name + ".tres"
	var result : SpriteFrames = null
	if ResourceLoader.exists(path):
		result = load(path) as SpriteFrames
	if result == null:
		push_warning("BattleSprites: SpriteFrames '" + path + "' not found (sprite '" + sprite_name + "').")
	_frames_cache[sprite_name] = result
	return result

## sprite_width / sprite_height, falling back to 20x20 for unknown sprites.
static func size(sprite_name : String) -> Vector2:
	var meta : Dictionary = _meta(sprite_name)
	if meta.is_empty():
		if not sprite_name.is_empty():
			var frames_res : SpriteFrames = frames(sprite_name)
			if frames_res != null and frames_res.has_animation(DefaultAnimation) and frames_res.get_frame_count(DefaultAnimation) > 0:
				var tex : Texture2D = frames_res.get_frame_texture(DefaultAnimation, 0)
				if tex != null:
					return Vector2(tex.get_width(), tex.get_height())
		return Vector2(20.0, 20.0)
	return Vector2(float(meta.get("width", 20.0)), float(meta.get("height", 20.0)))

## GameMaker origin, falling back to centre-bottom (the common character origin).
static func origin(sprite_name : String) -> Vector2:
	var meta : Dictionary = _meta(sprite_name)
	if not meta.is_empty():
		return Vector2(float(meta.get("origin_x", 0.0)), float(meta.get("origin_y", 0.0)))
	var sprite_size : Vector2 = size(sprite_name)
	return Vector2(sprite_size.x / 2.0, sprite_size.y)

## Collision bounds relative to the node origin, falling back to the whole sprite.
static func bounds(sprite_name : String) -> Rect2:
	var meta : Dictionary = _meta(sprite_name)
	if not meta.is_empty() and meta.has("bbox_left"):
		var origin_vec : Vector2 = Vector2(float(meta.get("origin_x", 0.0)), float(meta.get("origin_y", 0.0)))
		return Rect2(
			Vector2(float(meta["bbox_left"]) - origin_vec.x, float(meta["bbox_top"]) - origin_vec.y),
			Vector2(float(meta["bbox_right"]) - float(meta["bbox_left"]) + 1.0, float(meta["bbox_bottom"]) - float(meta["bbox_top"]) + 1.0))
	var sprite_size : Vector2 = size(sprite_name)
	var origin_vec2 : Vector2 = origin(sprite_name)
	return Rect2(-origin_vec2.x, -origin_vec2.y, sprite_size.x, sprite_size.y)

## Creates a sprite child under parent and applies the sprite frames.
static func create(parent : Node, sprite_name : String, node_name : String = "Sprite", z_index_value : int = 0) -> AnimatedSprite2D:
	var sprite : AnimatedSprite2D = AnimatedSprite2D.new()
	sprite.name = node_name
	sprite.centered = false
	sprite.z_index = z_index_value

	var frames_res : SpriteFrames = frames(sprite_name)
	if frames_res != null:
		sprite.sprite_frames = frames_res
		if frames_res.has_animation(DefaultAnimation):
			sprite.animation = DefaultAnimation
		sprite.offset = -origin(sprite_name)
	else:
		# Missing sprite: stay invisible instead of drawing Godot's magenta placeholder.
		sprite.visible = false

	parent.add_child(sprite)
	return sprite

## Replaces the sprite of an existing node (reference sprite_index assignment).
static func apply(sprite : AnimatedSprite2D, sprite_name : String) -> void:
	if sprite == null:
		return
	var frames_res : SpriteFrames = frames(sprite_name)
	if frames_res == null:
		return
	sprite.sprite_frames = frames_res
	if frames_res.has_animation(DefaultAnimation):
		sprite.animation = DefaultAnimation
	sprite.offset = -origin(sprite_name)
	sprite.frame = 0

## image_index / sprite_get_frame equivalent; clamped to the available frames.
static func set_frame(sprite : AnimatedSprite2D, frame : int) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var count : int = sprite.sprite_frames.get_frame_count(DefaultAnimation)
	if count <= 0:
		return
	sprite.frame = clampi(frame, 0, count - 1)

## sprite_get_width equivalent.
static func size_of(sprite_name : String) -> Vector2:
	return size(sprite_name)

## One frame of a sprite as a texture (used by the hand-drawn UI nodes).
static func frame_texture(sprite_name : String, frame : int = 0) -> Texture2D:
	var frames_res : SpriteFrames = frames(sprite_name)
	if frames_res == null or not frames_res.has_animation(DefaultAnimation):
		return null
	var count : int = frames_res.get_frame_count(DefaultAnimation)
	if count <= 0:
		return null
	return frames_res.get_frame_texture(DefaultAnimation, clampi(frame, 0, count - 1))


## Manifest entry at a zero-based catalogue index (SpriteLibrary.get_by_index; used by {sprite N}).
static func get_by_index(index : int) -> SpriteMeta:
	return SpriteLibrary.get_by_index(index)


## Manifest entry for one sprite, or null when unknown (SpriteLibrary.lookup).
static func lookup(sprite_name : String) -> SpriteMeta:
	return SpriteLibrary.lookup(sprite_name)
