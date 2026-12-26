class_name RoomLoader
extends RefCounted
## Rebuilds one GameMaker room from generated/manifest.json: every instance is created through its
## ported GDScript class when one exists, otherwise as a RoomSprite stand-in at the exact
## reference coordinates.

const SEARCH_NAMESPACES : Array[String] = [
	"overworld",
	"battle",
	"combat",
	"display",
	"ui",
	"text",
	"services",
	"core",
]

## GML instance variable names that do not simply pascal-case into the class member.
const MEMBER_ALIASES : Dictionary[String, Dictionary] = {
	"trigger_warp": {
		"target_room": "TargetScene",
		"target_landmark": "TargetLandmark",
	},
	"hint_landmark": {"landmark_id": "LandmarkId"},
	"hint_border": {"sprite": "BorderSprite"},
	"char_sign": {"text": "Text"},
	"char_save": {"text": "Text"},
	"char_box": {"text": "Text"},
	"block": {"block_enabled": "BlockEnabled"},
}

static var _type_cache : Dictionary[String, Script] = {}


static func populate(root: Node2D, room_name: String) -> ManifestRoom:
	var room : ManifestRoom = RoomManifest.get_room(room_name)
	if room == null:
		push_error("[RoomLoader] unknown room '" + room_name + "'")
		return null

	# The reference engine draws in a fixed 640x480 coordinate space (board at 320,320, logo at
	# 320,240, ...) while several room files carry stale 320x240 dimensions. Content therefore
	# wins over the stored size: rooms never become smaller than the 640x480 canvas.
	var size : Vector2 = Vector2(
		maxf(room.width, float(GameConstants.ViewWidth)),
		maxf(room.height, float(GameConstants.ViewHeight)))
	root.set_meta("room_size", size)

	for instance : ManifestInstance in room.instances:
		var node : Node2D = create_instance(instance)
		if node == null:
			push_warning("[RoomLoader] cannot build instance '" + instance.object + "'")
			continue

		node.position = Vector2(instance.x, instance.y)
		node.scale = Vector2(instance.scale_x, instance.scale_y)
		node.rotation = deg_to_rad(instance.rotation)
		node.z_index = -instance.depth

		# Object-level defaults must land before add_child: adding the node runs _ready immediately
		# (the room host is already inside the tree), and Char._ready builds its sprite table from
		# sprite_name. Setting it afterwards would leave props invisible.
		apply_object_defaults(node, instance)
		root.add_child(node)
		apply_variables(node, instance, room_name)

	_build_layers(root, room)

	return room


## Rebuilds the non-instance GameMaker layers: asset layers (sprite graphics placed in the room
## editor) and background layers. Depth maps to Godot as z_index = -depth, so the white
## background (depth 200) and wall graphics (depth 100) of room_area_0 end up behind instances.
static func _build_layers(root: Node2D, room: ManifestRoom) -> void:
	for layer : ManifestLayer in room.layers:
		if not layer.visible:
			continue

		if layer.kind == "background":
			# The reference background layer colour clears the view behind the room; a rect
			# covering at least the 640x480 canvas reproduces that for scaled cameras too.
			var background : ColorRect = ColorRect.new()
			background.name = layer.name if layer.name.length() > 0 else &"BackgroundLayer"
			background.color = _to_color(layer.colour)
			background.position = Vector2.ZERO
			background.size = Vector2(
				maxf(room.width, float(GameConstants.ViewWidth)),
				maxf(room.height, float(GameConstants.ViewHeight)))
			background.mouse_filter = Control.MOUSE_FILTER_IGNORE
			background.z_index = -layer.depth
			root.add_child(background)
		elif layer.kind == "asset":
			var holder : Node2D = Node2D.new()
			holder.name = layer.name if layer.name.length() > 0 else &"AssetLayer"
			holder.z_index = -layer.depth

			for graphic : ManifestGraphic in layer.graphics:
				var sprite : Sprite2D = _create_graphic(graphic)
				if sprite != null:
					holder.add_child(sprite)

			root.add_child(holder)


static func _create_graphic(graphic: ManifestGraphic) -> Sprite2D:
	if graphic.sprite.is_empty():
		return null

	var path : String = "res://assets/sprites/" + graphic.sprite + "/f0.png"
	if not ResourceLoader.exists(path):
		return null

	var texture : Texture2D = load(path) as Texture2D
	if texture == null:
		return null

	var sprite : Sprite2D = Sprite2D.new()
	sprite.name = graphic.sprite + "_graphic"
	sprite.texture = texture
	sprite.centered = false
	sprite.position = Vector2(graphic.x, graphic.y)
	sprite.scale = Vector2(graphic.scale_x, graphic.scale_y)
	sprite.rotation = deg_to_rad(graphic.rotation)
	sprite.modulate = _to_color(graphic.colour)

	var def : ManifestSprite = RoomManifest.get_sprite(graphic.sprite)
	if def != null:
		sprite.offset = Vector2(-def.origin_x, -def.origin_y)

	return sprite


## GameMaker stores room colours as 0xAABBGGRR; Godot's Color takes RGBA.
static func _to_color(colour: int) -> Color:
	return Color(
		float((colour >> 0) & 0xFF) / 255.0,
		float((colour >> 8) & 0xFF) / 255.0,
		float((colour >> 16) & 0xFF) / 255.0,
		float((colour >> 24) & 0xFF) / 255.0)


static func create_instance(instance: ManifestInstance) -> Node2D:
	var script : Script = resolve_type(instance.object)
	if script != null:
		# The script is known to instantiate; a failing _init() is reported by the engine itself.
		var created : Variant = script.new()
		if created is Node2D:
			var node : Node2D = created as Node2D
			node.name = instance.object
			return node

	var sprite : String = instance.sprite if instance.sprite.length() > 0 else RoomManifest.sprite_of(instance.object)
	var stub : RoomSprite = RoomSprite.for_sprite(sprite)

	# Objects that draw themselves (logo, menu, ...) have no sprite at all; keep an empty node so
	# later passes (or hand-authored scenes) can still find the instance by name.
	var fallback : Node2D = stub if stub != null else Node2D.new()
	fallback.name = instance.object
	return fallback


## Seeds the members that the object resource (not the room instance) provides. GameMaker draws
## sprite_index automatically, so the ported Char family only renders once its sprite_name is
## filled from the object definition (for example char_sign uses spr_char_sign even though the
## room instance stores no sprite of its own).
static func apply_object_defaults(node: Node, instance: ManifestInstance) -> void:
	var sprite : String = RoomManifest.sprite_of(instance.object)
	if sprite.length() == 0:
		return

	_try_assign_string(node, "SpriteName", sprite)


## C# reflection name (PascalCase) -> GDScript member name (snake_case).
static func to_member_name(member_name: String) -> String:
	if member_name.is_empty():
		return ""
	var result : String = ""
	for i in member_name.length():
		var c : String = member_name[i]
		var upper : String = c.to_upper()
		if c == upper and c != c.to_lower():
			if i > 0:
				result += "_"
			result += c.to_lower()
		else:
			result += c
	return result


## Assigns a String member when the node exposes one and it is still empty. String members are
## exported script properties (C# public string fields/properties), so the script property list
## is the exact equivalent of the C# property/field lookup.
static func _try_assign_string(node: Node, member_name: String, value: String) -> void:
	var member : String = to_member_name(member_name)
	if member.is_empty():
		return
	for property : Dictionary in node.get_property_list():
		if str(property["name"]) != member:
			continue
		if int(property.get("type", TYPE_NIL)) != TYPE_STRING:
			return
		# Exported script variables only (C# public instance members).
		if int(property.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			return
		var current : Variant = node.get(member)
		if current is String and (current as String).length() > 0:
			return
		node.set(member, value)
		return


## GameMaker exposes per-instance variables through InstanceCreationCode_*.gml. The importer
## stores the literal assignments and this method writes them onto the ported node, translating
## the snake_case reference names to the script members through MEMBER_ALIASES.
static func apply_variables(node: Node, instance: ManifestInstance, room_name: String) -> void:
	if instance.variables.is_empty():
		return

	for variable : ManifestVariable in instance.variables:
		var member_name : String = _resolve_member_name(instance.object, variable.name)
		var member : Dictionary = _find_member(node, member_name)
		if member.is_empty():
			push_warning("[RoomLoader] " + instance.object + "." + variable.name + " has no member " + member_name)
			continue

		var member_type : int = int(member.get("type", TYPE_NIL))
		var converted : Dictionary = _try_convert(variable, member_type, room_name)
		if not bool(converted["ok"]):
			push_warning("[RoomLoader] cannot convert " + instance.object + "." + variable.name
				+ " = '" + variable.value + "' to " + _type_name(member_type))
			continue

		node.set(str(member["name"]), converted["value"])


## Finds the node's own script variable for a C# member name (PascalCase -> snake_case). Only
## script variables (C# public and non-public instance members) are candidates, not engine
## properties of the same name.
static func _find_member(node: Node, member_name: String) -> Dictionary:
	var snake_name : String = to_member_name(member_name)
	var candidates : Array[String] = [snake_name]
	if member_name != snake_name:
		candidates.append(member_name)
	for property : Dictionary in node.get_property_list():
		if int(property.get("usage", 0)) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var property_name : String = str(property["name"])
		if candidates.has(property_name):
			return property
	return {}


static func _resolve_member_name(object_name: String, variable_name: String) -> String:
	if MEMBER_ALIASES.has(object_name):
		var aliases : Dictionary = MEMBER_ALIASES[object_name]
		if aliases.has(variable_name):
			return str(aliases[variable_name])

	return to_pascal_case(variable_name)


static func _try_convert(variable: ManifestVariable, target_type: int, room_name: String) -> Dictionary:
	var text : String = variable.value

	if target_type == TYPE_STRING:
		if variable.kind == "ref":
			# "target_room = room" means the room the instance lives in.
			return {"ok": true, "value": scene_path_for_room(room_name) if text == "room" else scene_path_for_room(text)}
		return {"ok": true, "value": text}

	if target_type == TYPE_BOOL:
		if text == "true" or text == "True":
			return {"ok": true, "value": true}
		if text == "false" or text == "False":
			return {"ok": true, "value": false}
		var parsed_bool : Dictionary = _parse_float(text)
		if bool(parsed_bool["ok"]):
			return {"ok": true, "value": absf(float(parsed_bool["value"])) > 0.0001}
		return {"ok": false, "value": null}

	if target_type == TYPE_INT:
		var parsed_int : Dictionary = _parse_float(text)
		if not bool(parsed_int["ok"]):
			return {"ok": false, "value": null}
		var number : float = float(parsed_int["value"])
		if number < -2147483648.0 or number > 2147483647.0:
			return {"ok": false, "value": null}
		return {"ok": true, "value": int(number)}

	if target_type == TYPE_FLOAT:
		return _parse_float(text)

	if target_type == TYPE_COLOR:
		var parsed_color : Dictionary = _try_parse_color(text)
		if bool(parsed_color["ok"]):
			return parsed_color
		return {"ok": false, "value": null}

	return {"ok": false, "value": null}


## NumberStyles.Float + CultureInfo.InvariantCulture: leading/trailing whitespace, sign, decimal
## point, exponent. Also rejects "nan"/"inf", which GDScript's is_valid_float would accept.
static func _parse_float(text: String) -> Dictionary:
	var trimmed : String = text.strip_edges()
	if trimmed.is_empty():
		return {"ok": false, "value": 0.0}
	var lower : String = trimmed.to_lower()
	if lower.contains("nan") or lower.contains("inf"):
		return {"ok": false, "value": 0.0}
	var start : int = 0
	if trimmed[0] == "+" or trimmed[0] == "-":
		start = 1
		if trimmed.length() == 1:
			return {"ok": false, "value": 0.0}
	var body : String = trimmed.substr(start)
	if not body.is_valid_float():
		return {"ok": false, "value": 0.0}
	return {"ok": true, "value": trimmed.to_float()}


static func _try_parse_color(text: String) -> Dictionary:
	var trimmed : String = text
	while trimmed.begins_with("#"):
		trimmed = trimmed.substr(1)
	if trimmed.length() == 6 and trimmed.is_valid_hex_number():
		var rgb : int = trimmed.hex_to_int()
		var color : Color = Color8((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF)
		return {"ok": true, "value": color}
	return {"ok": false, "value": Color.WHITE}


## res:// scene that hosts a reference room, mirroring src/game/rooms/*.tscn (snake_case names).
static func scene_path_for_room(room_name: String) -> String:
	if room_name.is_empty():
		return ""

	return "res://src/game/rooms/" + room_name + ".tscn"


## Resolve an object name (snake_case) to a ported GDScript script, or null when unported. The C#
## version reflected over UndertaleEngine.* namespaces; every ported GDScript class is a global
## class registered in ProjectSettings' global class list, looked up by its PascalCase class name
## in the same namespace order.
static func resolve_type(object_name: String) -> Script:
	if _type_cache.has(object_name):
		return _type_cache[object_name]

	var type_name : String = to_pascal_case(object_name)
	var found : Script = null
	var global_classes : Array = Array(ProjectSettings.get_global_class_list())
	for ns : String in SEARCH_NAMESPACES:
		for entry : Dictionary in global_classes:
			if str(entry.get("class", "")) != type_name:
				continue
			var script_path : String = str(entry.get("path", ""))
			if not script_path.contains("/" + ns + "/"):
				continue
			var script : Script = load(script_path) as Script
			if script == null or not script.can_instantiate():
				continue
			found = script
			break
		if found != null:
			break

	_type_cache[object_name] = found
	return found


static func to_pascal_case(snake: String) -> String:
	if snake.is_empty():
		return ""

	var builder : String = ""
	var upper : bool = true
	for i in snake.length():
		var c : String = snake[i]
		if c == "_":
			upper = true
			continue
		builder += c.to_upper() if upper else c
		upper = false

	return builder


static func _type_name(type: int) -> String:
	match type:
		TYPE_STRING:
			return "String"
		TYPE_BOOL:
			return "bool"
		TYPE_INT:
			return "int"
		TYPE_FLOAT:
			return "float"
		TYPE_COLOR:
			return "Color"
	return "Variant"
