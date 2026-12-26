class_name ItemTypeSimple
extends ItemType
## Port of ItemTypeSimple(keyId) in scripts/ItemType/ItemType.gml: an item whose name and info dialog are
## read from the "item.<keyId>.name" and "item.<keyId>.info" localization keys.

## Port of ItemTypeSimple's nameKey field in scripts/ItemType/ItemType.gml.
var name_key : String = ""

## Port of ItemTypeSimple's infoTextKey field in scripts/ItemType/ItemType.gml.
var info_text_key : String = ""


## Port of the ItemTypeSimple(keyId) constructor in scripts/ItemType/ItemType.gml.
func _init(key_id : String = "") -> void:
	name_key = "item." + key_id + ".name"
	info_text_key = "item." + key_id + ".info"


## Port of ItemTypeSimple.GetName() in scripts/ItemType/ItemType.gml.
func get_name() -> String:
	return localize_fallback(name_key, name_key)


## Port of ItemTypeSimple.OnInfo(inventory, index) in scripts/ItemType/ItemType.gml.
func on_info(_inventory : ItemInventory, _index : int) -> void:
	add_dialog(localize_fallback(info_text_key, info_text_key))
	_start_dialog()
