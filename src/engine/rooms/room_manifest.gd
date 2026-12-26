class_name RoomManifest
extends RefCounted
## Read-only view over generated/manifest.json, produced by tools/GmImport from the reference
## GameMaker project. Rooms are rebuilt from this manifest at runtime so the ported content stays
## in sync with the reference instead of being re-authored by hand.

const MANIFEST_PATH: String = "res://generated/manifest.json"

static var _sprite_map : Dictionary[String, ManifestSprite] = {}
static var _object_map : Dictionary[String, ManifestObject] = {}
static var _room_map : Dictionary[String, ManifestRoom] = {}
static var _loaded : bool = false

## True once EnsureLoaded ran (the manifest was read or found missing).
static var loaded : bool:
	get:
		return _loaded


static func ensure_loaded() -> void:
	if _loaded:
		return

	_loaded = true

	if not FileAccess.file_exists(MANIFEST_PATH):
		push_error("[RoomManifest] missing " + MANIFEST_PATH + "; run tools/GmImport first.")
		return

	var text : String = FileAccess.get_file_as_string(MANIFEST_PATH)
	var root : Variant = JSON.parse_string(text)
	if not (root is Dictionary):
		push_error("[RoomManifest] failed to parse " + MANIFEST_PATH)
		return
	var root_dict : Dictionary = root

	var sprites : Variant = root_dict.get("Sprites")
	if sprites is Array:
		for sprite : Variant in sprites:
			var sprite_dict : Dictionary = _as_dict(sprite)
			var def : ManifestSprite = ManifestSprite.new()
			def.name = _read_string(sprite_dict, "Name")
			def.origin_x = _read_float(sprite_dict, "OriginX")
			def.origin_y = _read_float(sprite_dict, "OriginY")
			def.frame_count = int(_read_float(sprite_dict, "FrameCount"))
			if def.name.length() > 0:
				_sprite_map[def.name] = def

	var objects : Variant = root_dict.get("Objects")
	if objects is Array:
		for item : Variant in objects:
			var item_dict : Dictionary = _as_dict(item)
			var def : ManifestObject = ManifestObject.new()
			def.name = _read_string(item_dict, "Name")
			def.sprite = _read_string(item_dict, "Sprite")
			def.parent = _read_string(item_dict, "Parent")
			if def.name.length() > 0:
				_object_map[def.name] = def

	var rooms : Variant = root_dict.get("Rooms")
	if rooms is Array:
		for item : Variant in rooms:
			var item_dict : Dictionary = _as_dict(item)
			var room : ManifestRoom = ManifestRoom.new()
			room.name = _read_string(item_dict, "Name")
			room.width = _read_float(item_dict, "Width")
			room.height = _read_float(item_dict, "Height")

			var instances : Variant = item_dict.get("Instances")
			if instances is Array:
				for instance : Variant in instances:
					var instance_dict : Dictionary = _as_dict(instance)
					var target_instance : ManifestInstance = ManifestInstance.new()
					target_instance.object = _read_string(instance_dict, "Object")
					target_instance.x = _read_float(instance_dict, "X")
					target_instance.y = _read_float(instance_dict, "Y")
					target_instance.scale_x = _read_float(instance_dict, "ScaleX", 1.0)
					target_instance.scale_y = _read_float(instance_dict, "ScaleY", 1.0)
					target_instance.rotation = _read_float(instance_dict, "Rotation")
					target_instance.depth = int(_read_float(instance_dict, "Depth"))
					target_instance.sprite = _read_string(instance_dict, "Sprite")
					room.instances.append(target_instance)

					var variables : Variant = instance_dict.get("Variables")
					if variables is Array:
						for variable : Variant in variables:
							var variable_dict : Dictionary = _as_dict(variable)
							var target_variable : ManifestVariable = ManifestVariable.new()
							target_variable.name = _read_string(variable_dict, "Name")
							target_variable.kind = _read_string(variable_dict, "Kind")
							target_variable.value = _read_string(variable_dict, "Value")
							target_instance.variables.append(target_variable)

			var layers : Variant = item_dict.get("Layers")
			if layers is Array:
				for layer : Variant in layers:
					var layer_dict : Dictionary = _as_dict(layer)
					var target : ManifestLayer = ManifestLayer.new()
					target.name = _read_string(layer_dict, "Name")
					target.kind = _read_string(layer_dict, "Kind")
					target.depth = int(_read_float(layer_dict, "Depth"))
					target.visible = not layer_dict.has("Visible") or not (layer_dict["Visible"] is bool and not bool(layer_dict["Visible"]))
					target.colour = _read_colour(layer_dict, "Colour")
					target.sprite = _read_string(layer_dict, "Sprite")
					target.stretch = _read_bool(layer_dict, "Stretch")
					target.h_speed = _read_float(layer_dict, "HSpeed")
					target.v_speed = _read_float(layer_dict, "VSpeed")
					target.h_tiled = _read_bool(layer_dict, "HTiled")
					target.v_tiled = _read_bool(layer_dict, "VTiled")

					var graphics : Variant = layer_dict.get("Graphics")
					if graphics is Array:
						for graphic : Variant in graphics:
							var graphic_dict : Dictionary = _as_dict(graphic)
							var target_graphic : ManifestGraphic = ManifestGraphic.new()
							target_graphic.sprite = _read_string(graphic_dict, "Sprite")
							target_graphic.x = _read_float(graphic_dict, "X")
							target_graphic.y = _read_float(graphic_dict, "Y")
							target_graphic.scale_x = _read_float(graphic_dict, "ScaleX", 1.0)
							target_graphic.scale_y = _read_float(graphic_dict, "ScaleY", 1.0)
							target_graphic.rotation = _read_float(graphic_dict, "Rotation")
							target_graphic.colour = _read_colour(graphic_dict, "Colour")
							target.graphics.append(target_graphic)

					room.layers.append(target)

			if room.name.length() > 0:
				_room_map[room.name] = room


static func get_room(name: String) -> ManifestRoom:
	ensure_loaded()
	return _room_map.get(name)


static func get_object(name: String) -> ManifestObject:
	ensure_loaded()
	return _object_map.get(name)


static func get_sprite(name: String) -> ManifestSprite:
	ensure_loaded()
	return _sprite_map.get(name)


## Sprite assigned to an object, or "" when the object draws itself.
static func sprite_of(object_name: String) -> String:
	var def : ManifestObject = get_object(object_name)
	return def.sprite if def != null else ""


static func _as_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


static func _read_string(element: Dictionary, name: String) -> String:
	if not element.has(name):
		return ""
	var value : Variant = element[name]
	if value is String:
		return value
	return ""


static func _read_float(element: Dictionary, name: String, fallback: float = 0.0) -> float:
	if not element.has(name):
		return fallback
	var value : Variant = element[name]
	if value is float or value is int:
		return float(value)
	if value is String:
		var text : String = value
		if text.is_valid_float():
			return text.to_float()
		return fallback
	return fallback


static func _read_bool(element: Dictionary, name: String, fallback: bool = false) -> bool:
	if not element.has(name):
		return fallback
	var value : Variant = element[name]
	if value is bool:
		return value
	return fallback


static func _read_colour(element: Dictionary, name: String, fallback: int = 0xFFFFFFFF) -> int:
	if not element.has(name):
		return fallback
	var value : Variant = element[name]
	if value is int or value is float:
		# JSON numbers arrive as floats in GDScript. C# read the number as uint; a negative value
		# falls back to the default (matching TryGetUInt32 failing on the first branch).
		var number : float = float(value)
		if number >= 0.0 and number <= 4294967295.0:
			return int(number)
		return fallback
	return fallback
