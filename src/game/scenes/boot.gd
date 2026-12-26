class_name Boot
extends Node2D
## Root scene. Services are up (autoload) before this node readies, so it only hands control to the
## first room of the reference flow: room_init is replaced by GameBootstrap itself, room_logo follows.

const FirstRoom : String = "res://src/game/rooms/room_logo.tscn"


func _ready() -> void:
	print("[Boot] ready, entering room_logo")

	if GameBootstrap.instance == null:
		push_error("[Boot] GameBootstrap autoload missing")
		return

	call_deferred("_go_to_first_room")


func _go_to_first_room() -> void:
	get_tree().change_scene_to_file(FirstRoom)
