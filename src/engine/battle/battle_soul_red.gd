class_name BattleSoulRed
extends BattleSoul
## Port of objects/battle_soul_red: the red (moveable) soul variant.


func _get_sprite_name() -> String:
	return "spr_battle_soul_red"


func _ready() -> void:
	# objects/battle_soul_red/Create_0.gml: moveable=true.
	moveable = true
	super._ready()
