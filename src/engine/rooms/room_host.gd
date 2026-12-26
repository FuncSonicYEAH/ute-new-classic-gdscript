class_name RoomHost
extends MapRoom
## Scene root of every ported room. The room's contents are rebuilt from generated/manifest.json
## instead of being hand-placed, so instance coordinates always match the reference GameMaker room.

## Manifest data of the room that was built, if any.
var room : ManifestRoom = null

static var _player_script : Script = null
static var _player_script_resolved : bool = false


func _ready() -> void:
	room = RoomLoader.populate(self, room_name)

	# The camera clamps to the room rectangle; rooms smaller than the 640x480 default
	# (room_logo / room_menu / room_area_0 / room_shop are 320x240, room_settings 1024x768)
	# must report their manifest size through RoomExtensions.size().
	if room != null:
		set_meta("room_size", Vector2(room.width, room.height))

	var world : World = null
	if GameBootstrap.instance != null:
		world = GameBootstrap.instance.world
	if world == null:
		push_warning("[RoomHost] GameBootstrap missing; camera not attached for " + room_name)
		return

	world.attach_room(self, find_follow_target())

	# SaveService stamps the current room name into info.json; the reference engine stored the
	# GameMaker room id there. Scene names are only a fallback, and the ported rooms keep the
	# reference names (room_area_0 ...), so register the manifest name explicitly.
	if GameBootstrap.instance.save != null:
		GameBootstrap.instance.save.set_current_room_name(room_name)

	print("[RoomHost] " + room_name + ": " + str(get_child_count()) + " instances, manifest " +
		(str(room.width) + "x" + str(room.height) if room != null else "<missing>"))


## The ported player character, used as the camera follow target when present.
func find_follow_target() -> Node2D:
	if not _player_script_resolved:
		_player_script_resolved = true
		_player_script = RoomLoader.resolve_type("char_player")

	if _player_script == null:
		return null

	for child : Node in get_children():
		if _is_instance_of_script(child, _player_script):
			return child as Node2D

	return null


## C# Type.IsInstanceOfType: true when the node's script is `script` or derives from it.
static func _is_instance_of_script(node: Node, script: Script) -> bool:
	var current : Script = node.get_script() as Script
	while current != null:
		if current == script:
			return true
		current = current.get_base_script()
	return false
