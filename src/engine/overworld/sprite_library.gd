class_name SpriteLibrary
extends RefCounted
## Loads sprite metadata and imported SpriteFrames for the overworld objects. The manifest is the
## only place that still knows the GameMaker origin/bbox, so it is read lazily once and cached.

## GmImport output; include it with the exported game resources.
const ManifestPath: String = "res://generated/manifest.json"

static var _sprites : Dictionary[String, SpriteMeta] = {}
static var _loaded : bool = false
static var _ordered : Array[SpriteMeta] = []
static var _frame_cache : Dictionary[String, SpriteFrames] = {}

## Number of sprites in manifest order (GameMaker resource-index analogue for text_typer).
static var count : int:
	get:
		_ensure_loaded()
		return _ordered.size()


## Returns the manifest entry at a zero-based catalogue index. The manifest keeps the order of the
## reference project resources, which is how {sprite N} addresses a sprite in text_typer
## (Other_12.gml:537-556 asset_get_index / sprite_exists); negative or out-of-range indices are unknown.
static func get_by_index(index: int) -> SpriteMeta:
	if index < 0:
		return null
	_ensure_loaded()
	return _ordered[index] if index < _ordered.size() else null


## Returns the manifest entry for one sprite, or null when it is unknown. (C# SpriteLibrary.Get;
## named lookup because `get` is a built-in RefCounted method in GDScript.)
static func lookup(name: String) -> SpriteMeta:
	if name.is_empty():
		return null
	_ensure_loaded()
	return _sprites.get(name)


## Loads (and caches) the imported SpriteFrames for a sprite name.
static func frames(name: String) -> SpriteFrames:
	if name.is_empty():
		return null
	if _frame_cache.has(name):
		return _frame_cache[name]

	var meta : SpriteMeta = lookup(name)
	var path : String = meta.sprite_frames_res if meta != null and not meta.sprite_frames_res.is_empty() \
		else "res://assets/sprites/" + name + ".tres"

	var loaded : SpriteFrames = null
	if ResourceLoader.exists(path):
		loaded = load(path) as SpriteFrames
		if loaded == null:
			push_warning("SpriteLibrary: '" + path + "' is not a SpriteFrames resource.")
	else:
		push_warning("SpriteLibrary: SpriteFrames '" + path + "' not found (sprite '" + name + "').")

	_frame_cache[name] = loaded
	return loaded


## sprite_width / sprite_height, falling back to 20x20 for unknown sprites.
static func size(name: String) -> Vector2:
	var meta : SpriteMeta = lookup(name)
	return Vector2(20.0, 20.0) if meta == null else Vector2(float(meta.width), float(meta.height))


## GameMaker origin, falling back to centre-bottom (the common character origin).
static func origin(name: String) -> Vector2:
	var meta : SpriteMeta = lookup(name)
	if meta != null:
		return meta.origin
	var sprite_size : Vector2 = size(name)
	return Vector2(sprite_size.x / 2.0, sprite_size.y)


## Collision bounds relative to the node origin, falling back to the whole sprite.
static func bounds(name: String) -> Rect2:
	var meta : SpriteMeta = lookup(name)
	if meta != null:
		return meta.bounds
	var sprite_size : Vector2 = size(name)
	var sprite_origin : Vector2 = origin(name)
	return Rect2(-sprite_origin.x, -sprite_origin.y, sprite_size.x, sprite_size.y)


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true

	if not FileAccess.file_exists(ManifestPath):
		push_warning("SpriteLibrary: '" + ManifestPath + "' not found; using texture sizes and centre-bottom origins.")
		return

	var text : String = FileAccess.get_file_as_string(ManifestPath)
	if text.is_empty():
		push_warning("SpriteLibrary: could not open '" + ManifestPath + "'.")
		return

	var root : Variant = JSON.parse_string(text)
	if not (root is Dictionary):
		push_warning("SpriteLibrary: failed to parse '" + ManifestPath + "'.")
		return
	var root_dict : Dictionary = root

	var array : Variant = root_dict.get("Sprites")
	if not (array is Array):
		push_warning("SpriteLibrary: '" + ManifestPath + "' has no Sprites array.")
		return

	for item : Variant in array:
		if not (item is Dictionary):
			continue
		var element : Dictionary = item
		var meta : SpriteMeta = SpriteMeta.new()
		meta.name = _str(element, "Name")
		meta.width = _int(element, "Width")
		meta.height = _int(element, "Height")
		meta.origin_x = _flt(element, "OriginX")
		meta.origin_y = _flt(element, "OriginY")
		meta.bbox_left = _int(element, "BBoxLeft")
		meta.bbox_top = _int(element, "BBoxTop")
		meta.bbox_right = _int(element, "BBoxRight")
		meta.bbox_bottom = _int(element, "BBoxBottom")
		meta.sprite_frames_res = _str(element, "SpriteFramesRes")
		if meta.name.length() > 0:
			_sprites[meta.name] = meta
			_ordered.append(meta)


static func _str(element: Dictionary, name: String) -> String:
	var value : Variant = element.get(name)
	return value if value is String else ""


static func _int(element: Dictionary, name: String) -> int:
	var value : Variant = element.get(name)
	if value is int:
		return value
	if value is float and float(value) >= -2147483648.0 and float(value) <= 2147483647.0:
		return int(value)
	return 0


static func _flt(element: Dictionary, name: String) -> float:
	var value : Variant = element.get(name)
	if value is int or value is float:
		return float(value)
	return 0.0
