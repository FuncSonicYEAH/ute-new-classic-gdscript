class_name ItemDice
extends ItemType
## Port of scripts/CustomItem_Dice/CustomItem_Dice.gml.
## The GML name uses choose() so it can vary per call; the port picks from the same three strings with
## the same uniform random source (irandom_range(1,6) becomes randi_range(1,6), inclusive).

## Port of CustomItem_Dice.GetName() in scripts/CustomItem_Dice/CustomItem_Dice.gml.
func get_name() -> String:
	var options : Array[String] = ["Dice", "Dice?", "Dice!"]
	return options[randi_range(0, options.size() - 1)]


## Port of CustomItem_Dice.OnUse(inventory, index) in scripts/CustomItem_Dice/CustomItem_Dice.gml.
func on_use(inventory : ItemInventory, index : int) -> void:
	var number : int = randi_range(1, 6)
	add_dialog("* You rowed the dice.&* It's a " + str(number) + "!")

	if number == 1:
		if inventory.add(ItemService.ItemDice):
			add_dialog("* You got another dice!&* Check your inventory.")
		else:
			add_dialog("* A new dice wanted to jump into&  your inventory, but your inventory&  is too full!")
	elif number == 6:
		add_dialog("* This dice disappeared without&  a trace!")
		inventory.remove(index)

	_start_dialog()


## Port of CustomItem_Dice.OnInfo(inventory, index) in scripts/CustomItem_Dice/CustomItem_Dice.gml.
func on_info(_inventory : ItemInventory, _index : int) -> void:
	add_dialog("* This is a 6-sided dice.&* You can roll it and something&  might happen.")
	_start_dialog()
