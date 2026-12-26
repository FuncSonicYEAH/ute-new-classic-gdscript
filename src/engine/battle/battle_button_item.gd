class_name BattleButtonItem
extends BattleButton
## objects/battle_button_item: button slot 2, switches to battle.button.item.empty when empty.


func _ready() -> void:
	slot = 2
	sprite_key = "battle.button.item" if _item_count() > 0 else "battle.button.item.empty"
	super._ready()


func _process(delta : float) -> void:
	var count : int = _item_count()
	sprite_key = "battle.button.item" if count > 0 else "battle.button.item.empty"
	super._process(delta)


static func _item_count() -> int:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null or boot.items == null:
		return 0
	var inventory : ItemInventory = boot.items.get_inventory_items()
	return inventory.get_count() if inventory != null else 0
