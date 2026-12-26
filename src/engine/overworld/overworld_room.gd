class_name OverworldRoom
extends MapRoom
## Root of a hand-authored overworld map scene (TileMapLayer terrain + instanced object scenes).
## Replaces the manifest-driven RoomHost for overworld rooms: the map is a normal Godot scene
## that can be edited in the 2D editor, while this script only wires the persistent world camera
## and save room name exactly like RoomHost did.

## Playfield size in world pixels; the World camera clamps to this rectangle. At the player's
## 2x camera scale a 320x240 room fills the 640x480 window.
@export var room_size : Vector2 = Vector2(320.0, 240.0)

## Path (relative to this room) to the CharPlayer instance the camera follows; empty = search children.
@export var player_path : NodePath = ^"char_player"

## Manifest data equivalent is gone for hand-authored rooms; keep a null-compatible field name
## out of the public API. (RoomHost exposes `room : ManifestRoom`; nothing in overworld needs it.)


func _ready() -> void:
	set_meta("room_size", room_size)

	var boot : GameBootstrap = GameBootstrap.instance
	var world : World = boot.world if boot != null else null
	if world == null:
		push_warning("[OverworldRoom] GameBootstrap missing; camera not attached for " + room_name)
		return

	# The persistent presenter / char-signal wiring (UiRuntime) is normally created by the
	# Logo/Menu UiScreen on first view. When an overworld scene is opened directly (F6 or as the
	# run scene) no UiScreen has run yet, so char_player's menu_requested / char_save / char_box
	# signals would have no listener. Ensure it here before the player can ask for a menu.
	UiRuntime.ensure(boot)

	world.attach_room(self, find_follow_target())

	if boot.save != null:
		boot.save.set_current_room_name(room_name)

	print("[OverworldRoom] " + room_name + ": " + str(get_child_count()) + " children, size " +
		str(room_size.x) + "x" + str(room_size.y))


## The player character the camera follows; also called by World when a preserved room returns
## from battle.
func find_follow_target() -> Node2D:
	if not player_path.is_empty():
		var node : Node = get_node_or_null(player_path)
		if node is Node2D and node is CharPlayer:
			return node as Node2D

	for child : Node in get_children():
		if child is CharPlayer:
			return child as Node2D

	return null
