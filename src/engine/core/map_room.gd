class_name MapRoom
extends Node2D
## Common base of every room root (manifest-built RoomHost and hand-authored OverworldRoom).
## World / EncounterService / CharPlayer only need the reference room name and the camera follow
## target, so those live here.

## Reference room name, e.g. "room_area_0"; stored in saves and used for battle-return checks.
@export var room_name : String = "room_logo"


## The node the World camera should follow in this room (null = fixed centre camera).
func find_follow_target() -> Node2D:
	return null
