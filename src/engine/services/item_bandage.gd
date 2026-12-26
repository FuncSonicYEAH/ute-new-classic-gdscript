class_name ItemBandage
extends ItemTypeSimple
## Port of scripts/CustomItem_Bandage/CustomItem_Bandage.gml.
## Dialog order matters: the GML queues the page first (item.bandage.use.0 + Item_GetTextHeal(10), which
## appends the "HP" definition and the all-full/partial heal line), starts the dialog, and only then heals,
## plays snd_item_heal and consumes the bandage. Item_GetTextHeal reads the pre-heal HP, so the wording still
## says the partial-heal line when the bandage tops the player off.


## Port of the CustomItem_Bandage() constructor in scripts/CustomItem_Bandage/CustomItem_Bandage.gml.
func _init() -> void:
	super("bandage")


## Port of CustomItem_Bandage.OnUse(inventory, index) in scripts/CustomItem_Bandage/CustomItem_Bandage.gml.
func on_use(inventory : ItemInventory, index : int) -> void:
	var heal_text : String = ""
	if ItemService.instance != null:
		heal_text = ItemService.instance.get_text_heal(10)
	add_dialog(_localize("item.bandage.use.0") + heal_text)
	_start_dialog()

	var player : PlayerService = _player()
	if player != null:
		player.heal(10)
	play_sound("snd_item_heal")

	inventory.remove(index)
