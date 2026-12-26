class_name HintLandmark
extends Node2D
## Port of objects/hint_landmark (Create_0): an invisible warp target. char_player looks
## these up by landmark_id on room start (Other_4.gml).

## Group char_player searches on room start.
const GroupName : String = "hint_landmark"

## landmark_id (Create_0.gml: -1; the room creation code assigns the id).
@export var landmark_id : int = -1


func _enter_tree() -> void:
	add_to_group(GroupName)
	visible = false
