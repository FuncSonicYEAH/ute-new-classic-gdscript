class_name CharSave
extends CharSign
## Port of objects/char_save (Create_0, Other_10): the save point. Shows its text, heals
## the player fully (Player_Heal(999)), plays snd_item_heal and opens the save menu (ui_save).

## ui_save creation request (the GML created the ui_save instance directly).
signal save_menu_requested


func _ready() -> void:
	super._ready()

	# Create_0.gml: spd = 1/3 applied to every res_*_speed entry.
	set_all_animation_speeds(1.0 / 3.0)


func interact() -> void:
	if not text.is_empty():
		super.interact()

	OverworldBridge.player_heal(999)
	OverworldBridge.request_sound("snd_item_heal")
	save_menu_requested.emit()
