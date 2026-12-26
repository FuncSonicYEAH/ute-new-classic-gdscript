class_name ItemFadedRibbon
extends ItemTypeSimple
## Port of scripts/CustomItem_FadedRibbon/CustomItem_FadedRibbon.gml.
## Mirror of the toy knife: the equipped armor is traded back into the slot, DefItem becomes the reference's
## hard-coded 3, and snd_item_equip plays.


## Port of the CustomItem_FadedRibbon() constructor in scripts/CustomItem_FadedRibbon/CustomItem_FadedRibbon.gml.
func _init() -> void:
	super("faded_ribbon")


## Port of CustomItem_FadedRibbon.OnUse(inventory, index) in scripts/CustomItem_FadedRibbon/CustomItem_FadedRibbon.gml.
func on_use(inventory : ItemInventory, index : int) -> void:
	var equip_text : String = ""
	if ItemService.instance != null:
		equip_text = ItemService.instance.get_text_equip(get_name())
	add_dialog(equip_text)
	_start_dialog()

	var player : PlayerService = _player()
	if player != null:
		var current_armor : String = player.item_armor
		inventory.set_item(index, current_armor)
		player.set_item_armor(ItemService.ItemFadedRibbon)
		player.def_item = 3

	play_sound("snd_item_equip")
