class_name ItemToyKnife
extends ItemTypeSimple
## Port of scripts/CustomItem_ToyKnife/CustomItem_ToyKnife.gml.
## The equipment swap is an inventory trade, not a plain delete: the previously equipped weapon goes back
## into the slot the new weapon came from, so equipping from the item menu never loses gear. AtkItem follows
## the reference's hard-coded 3 (the toy knife's attack bonus), then snd_item_equip plays.


## Port of the CustomItem_ToyKnife() constructor in scripts/CustomItem_ToyKnife/CustomItem_ToyKnife.gml.
func _init() -> void:
	super("toy_knife")


## Port of CustomItem_ToyKnife.OnUse(inventory, index) in scripts/CustomItem_ToyKnife/CustomItem_ToyKnife.gml.
func on_use(inventory : ItemInventory, index : int) -> void:
	var equip_text : String = ""
	if ItemService.instance != null:
		equip_text = ItemService.instance.get_text_equip(get_name())
	add_dialog(equip_text)
	_start_dialog()

	var player : PlayerService = _player()
	if player != null:
		var current_weapon : String = player.item_weapon
		inventory.set_item(index, current_weapon)
		player.set_item_weapon(ItemService.ItemToyKnife)
		player.atk_item = 3

	play_sound("snd_item_equip")
