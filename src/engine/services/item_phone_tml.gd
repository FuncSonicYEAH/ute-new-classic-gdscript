class_name ItemPhoneTml
extends ItemType
## Port of scripts/CustomItem_PhoneToriel/CustomItem_PhoneToriel.gml: the "Call TML" phone item.


## Port of CustomItem_Phone_TML.GetName() in scripts/CustomItem_PhoneToriel/CustomItem_PhoneToriel.gml.
func get_name() -> String:
	return "Call TML"


## Port of CustomItem_Phone_TML.OnUse(inventory, index) in scripts/CustomItem_PhoneToriel/CustomItem_PhoneToriel.gml.
func on_use(_inventory : ItemInventory, _index : int) -> void:
	play_sound("snd_phone_call")
	add_dialog("* Dialing...")
	add_dialog("* ...{pause}{clear}* Nobody picked up.")
	_start_dialog()
