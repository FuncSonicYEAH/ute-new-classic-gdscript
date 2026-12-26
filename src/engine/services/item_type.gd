class_name ItemType
extends RefCounted
## Port of scripts/ItemType/ItemType.gml: the base item type. Derived types override
## get_name(), on_use(), on_info() and, only when needed, on_drop().
##
## The GML functions reach the global item managers, dialog queue and localization through globals; the
## port routes them through ItemService.instance so item types stay plain classes.


## Port of ItemService.instance access in the CustomItem_* scripts.
static var _service : ItemService:
	get:
		return ItemService.instance


## Port of ItemType.GetName() in scripts/ItemType/ItemType.gml.
func get_name() -> String:
	return "Item"


## Port of ItemType.OnUse(inventory, index) in scripts/ItemType/ItemType.gml.
func on_use(_inventory : ItemInventory, _index : int) -> void:
	pass


## Port of ItemType.OnInfo(inventory, index) in scripts/ItemType/ItemType.gml.
func on_info(_inventory : ItemInventory, _index : int) -> void:
	pass


## Port of the default ItemType.OnDrop(inventory, index) in scripts/ItemType/ItemType.gml.
## Picks irandom(18) (inclusive 0..18); rolls 0..3 select one of the four "item.drop.N" lines, every
## other roll uses index 0. The item is removed after the dialog is queued, exactly as in GML.
func on_drop(inventory : ItemInventory, index : int) -> void:
	var roll : int = randi_range(0, 18)
	var sub : int = 0

	match roll:
		0:
			sub = 1
		1:
			sub = 2
		2:
			sub = 3
		3:
			sub = 4

	add_dialog(ItemService.define_item(get_name()) + _localize("item.drop." + str(sub)))
	_start_dialog()

	inventory.remove(index)


## Port of the Dialog_Add calls in scripts/ItemType/ItemType.gml.
static func add_dialog(text : String) -> void:
	if ItemService.instance != null:
		ItemService.instance.add_dialog(text)


## Port of the Dialog_Start calls in scripts/ItemType/ItemType.gml.
static func _start_dialog() -> void:
	if ItemService.instance != null:
		ItemService.instance.start_dialog()


## Port of the Lang_GetString calls in scripts/ItemType/ItemType.gml (single-argument Localize).
static func _localize(key : String) -> String:
	if ItemService.instance != null:
		return ItemService.instance.localize(key)
	return ""


## Port of Lang_GetString(key, fallback) calls used by ItemTypeSimple.
## (C# overload Localize(key, fallback); GDScript has no overloads, this is localize_fallback.)
static func localize_fallback(key : String, fallback : String) -> String:
	if ItemService.instance != null:
		return ItemService.instance.localize(key, fallback)
	return fallback


## Port of audio_play_sound calls in the CustomItem_* scripts.
static func play_sound(sound_name : String) -> void:
	if ItemService.instance != null:
		ItemService.instance.play_sound(sound_name)


## Port of the global player reach-through used by Player_Heal / Player_SetItemWeapon / Player_SetAtkItem
## (and the armor counterparts) in the CustomItem_* scripts.
static func _player() -> PlayerService:
	if GameBootstrap.instance != null:
		return GameBootstrap.instance.player
	return null
