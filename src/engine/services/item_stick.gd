class_name ItemStick
extends ItemTypeSimple
## Port of scripts/CustomItem_Stick/CustomItem_Stick.gml.


## Port of the CustomItem_Stick() constructor in scripts/CustomItem_Stick/CustomItem_Stick.gml.
func _init() -> void:
	super("stick")


## Port of CustomItem_Stick.OnUse(inventory, index) in scripts/CustomItem_Stick/CustomItem_Stick.gml.
func on_use(_inventory : ItemInventory, _index : int) -> void:
	add_dialog(_localize("item.stick.use"))
	_start_dialog()
