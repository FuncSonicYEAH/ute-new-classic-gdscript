class_name ItemService
extends GameService
## Port of scripts/Item_InitUninit, scripts/Item_Custom, scripts/Item_Get and the Item_GetText* helpers:
## the item type registry, the inventory registry and the item-related dialog text builders.
##
## GML keeps both managers in globals (global._item_type_manager, global._item_inventory_manager) and item
## types call Dialog_Add/Dialog_Start/Lang_GetString/audio_play_sound directly. The port keeps the same
## registries and exposes seams (localize_func, dialog_sink, dialog_start, play_sound_action) that init()
## wires to the sibling services; unset seams fall back to print() so item behaviour is still observable.

static var instance : ItemService = null

## Port of the #macro ITEM_DICE "dice" in scripts/Item_Custom/Item_Custom.gml.
const ItemDice : String = "dice"

## Port of the #macro ITEM_STICK "stick" in scripts/Item_Custom/Item_Custom.gml.
const ItemStick : String = "stick"

## Port of the #macro ITEM_BANDAGE "bandage" in scripts/Item_Custom/Item_Custom.gml.
const ItemBandage : String = "bandage"

## Port of the #macro ITEM_TOY_KNIFE "toy_knife" in scripts/Item_Custom/Item_Custom.gml.
const ItemToyKnife : String = "toy_knife"

## Port of the #macro ITEM_FADED_RIBBON "faded_ribbon" in scripts/Item_Custom/Item_Custom.gml.
const ItemFadedRibbon : String = "faded_ribbon"

## Port of the #macro ITEM_PHONE_TML "phone_tml" in scripts/Item_Custom/Item_Custom.gml.
const ItemPhoneTml : String = "phone_tml"

## Inventory id "items" from scripts/Item_Custom/Item_Custom.gml.
const InventoryItems : String = "items"

## Inventory id "phones" from scripts/Item_Custom/Item_Custom.gml.
const InventoryPhones : String = "phones"

## Inventory id "box1" from scripts/Item_Custom/Item_Custom.gml.
const InventoryBox1 : String = "box1"

## Inventory id "box2" from scripts/Item_Custom/Item_Custom.gml.
const InventoryBox2 : String = "box2"

## Backtick that delimits the keys of the GML dialog markup, written as a unicode escape so the source
## stays plain ASCII. Used by define_item() for the Item_GetText* helpers.
const MarkupQuote : String = "\u0060"

## Port of global._item_type_manager in scripts/Item_InitUninit/Item_InitUninit.gml.
var type_manager : ItemTypeManager = null

## Port of global._item_inventory_manager in scripts/Item_InitUninit/Item_InitUninit.gml.
var inventories : ItemInventoryManager = null

## Seam for Lang_GetString(key, fallback); wired to LangService in init().
var localize_func : Callable = Callable()

## Seam for Dialog_Add(text); wired to DialogService.add in init().
var dialog_sink : Callable = Callable()

## Seam for Dialog_Start(); wired to DialogService.start in init().
var dialog_start : Callable = Callable()

## Seam for audio_play_sound(name, 0, false); wired to AudioService.play_sound in init().
var play_sound_action : Callable = Callable()


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


## Port of Item_Init() in scripts/Item_InitUninit/Item_InitUninit.gml, including the Item_Custom() registrations.
func init() -> void:
	_build_managers()
	_wire_engine_seams()


## Replacement for the GML delete in Item_Uninit followed by Item_Init: rebuild every type and inventory.
func reset() -> void:
	_build_managers()
	_wire_engine_seams()


## Port of Item_Uninit() in scripts/Item_InitUninit/Item_InitUninit.gml.
func uninit() -> void:
	if instance == self:
		instance = null


## Port of Item_GetTypeManager() in scripts/Item_InitUninit/Item_InitUninit.gml.
func get_type_manager() -> ItemTypeManager:
	if type_manager == null:
		type_manager = ItemTypeManager.new()
	return type_manager


## Port of Item_GetInventoryManager() in scripts/Item_InitUninit/Item_InitUninit.gml.
func get_inventory_manager() -> ItemInventoryManager:
	if inventories == null:
		inventories = ItemInventoryManager.new()
	return inventories


## Port of Item_Get(id) (Item_GetTypeManager().GetOrUndefined(id)) in the reference scripts.
func get_item(item_id : String) -> ItemType:
	return get_type_manager().get_or_undefined(item_id) as ItemType


## Registration counterpart of Item_Custom's type block; later ports register content through this.
func register_type(item_id : String, item_type : ItemType) -> bool:
	return get_type_manager().register(item_id, item_type)


## Registration counterpart of Item_Custom's inventory block.
func register_inventory(inventory_id : String, capacity : int) -> bool:
	return get_inventory_manager().register(inventory_id, ItemInventory.new(get_type_manager(), capacity))


## Port of ItemTypeManager.GetNameOrFallback through the current manager.
func get_name_or_fallback(item_id : String) -> String:
	return get_type_manager().get_name_or_fallback(item_id)


## Port of the inventory lookup behind Item_GetInventoryItems in scripts/Item_Custom/Item_Custom.gml.
func get_inventory(inventory_id : String) -> ItemInventory:
	return get_inventory_manager().get_or_undefined(inventory_id) as ItemInventory


## Port of Item_GetInventoryItems() in scripts/Item_Custom/Item_Custom.gml.
func get_inventory_items() -> ItemInventory:
	return get_inventory(InventoryItems)


## Port of Item_GetInventoryPhones() in scripts/Item_Custom/Item_Custom.gml.
func get_inventory_phones() -> ItemInventory:
	return get_inventory(InventoryPhones)


## Port of Item_GetInventoryBoxes(index) in scripts/Item_Custom/Item_Custom.gml.
## The reference switch has no break between case 0 and case 1, so index 0 falls through and also
## returns "box2"; every index other than 0 or 1 returns "box1". The quirk is preserved.
func get_inventory_boxes(index : int) -> ItemInventory:
	var box_id : String = InventoryBox2 if index == 0 or index == 1 else InventoryBox1
	return get_inventory(box_id)


## Port of the inventory part of Player_CustomInitialData in scripts/Player_CustomInitialData/Player_CustomInitialData.gml:
## items get toy knife, faded ribbon and dice, phones get the TML phone.
func apply_initial_inventory() -> void:
	var items : ItemInventory = get_inventory(InventoryItems)
	if items != null:
		items.add(ItemToyKnife)
		items.add(ItemFadedRibbon)
		items.add(ItemDice)

	var phones : ItemInventory = get_inventory(InventoryPhones)
	if phones != null:
		phones.add(ItemPhoneTml)


## Port of Item_GetTextEat(item_name) in scripts/Item_GetTextEat/Item_GetTextEat.gml.
func get_text_eat(item_name : String) -> String:
	return define_item(item_name) + localize("item.eat")


## Port of Item_GetTextEquip(item_name) in scripts/Item_GetTextEquip/Item_GetTextEquip.gml.
func get_text_equip(item_name : String) -> String:
	return define_item(item_name) + localize("item.equip")


## Port of Item_GetTextHeal(heal_hp, new_line) in scripts/Item_GetTextHeal/Item_GetTextHeal.gml.
## GML reads Player_GetHp()/Player_GetHpMax(), i.e. the live player flags. The port reads them from
## PlayerService when the bootstrap exists and only falls back to the static save zone for
## bootstrapping contexts that drive SaveService alone.
func get_text_heal(heal : int, line : bool = true) -> String:
	var result : String = ("&" if line else "") + _define("HP", str(heal))

	var player : PlayerService = null
	if GameBootstrap.instance != null:
		player = GameBootstrap.instance.player
	var save : SaveService = SaveService.instance
	var current_hp : int = 0
	var max_hp : int = 0
	if player != null:
		current_hp = player.hp
		max_hp = player.hp_max
	elif save != null:
		current_hp = save.get_int(Flags.StaticHp, 0)
		max_hp = save.get_int(Flags.StaticHpMax, 0)

	result += localize("item.heal.all") if current_hp >= max_hp else localize("item.heal.part")
	return result


## Builds the dialog markup "{define ...}" used by the Item_GetText* helpers.
static func define_item(item_name : String) -> String:
	return _define("ITEM", item_name)


## Port of the Dialog_Add(text) calls in the item scripts.
func add_dialog(text : String) -> void:
	if dialog_sink.is_valid():
		dialog_sink.call(text)
		return

	var bootstrap : GameBootstrap = GameBootstrap.instance
	if bootstrap != null and bootstrap.dialog != null:
		bootstrap.dialog.add(text)
		return

	print(text)


## Port of the Dialog_Start() calls in the item scripts.
func start_dialog() -> void:
	if dialog_start.is_valid():
		dialog_start.call()


## Port of the audio_play_sound(name, 0, false) calls in the CustomItem_* scripts.
func play_sound(sound_name : String) -> void:
	if play_sound_action.is_valid():
		play_sound_action.call(sound_name)
		return

	print("[audio] play " + sound_name)


## Port of the Lang_GetString calls in the item scripts; absent seams fall back to the fallback string.
func localize(key : String, fallback : String = "") -> String:
	var localize_call : Callable = localize_func
	if not localize_call.is_valid():
		var bootstrap : GameBootstrap = GameBootstrap.instance
		if bootstrap != null and bootstrap.lang != null:
			localize_call = Callable(bootstrap.lang, "get_string")

	return localize_call.call(key, fallback) if localize_call.is_valid() else fallback


static func _define(key : String, value : String) -> String:
	return "{define " + MarkupQuote + key + MarkupQuote + " " + MarkupQuote + value + MarkupQuote + "}"


func _build_managers() -> void:
	type_manager = ItemTypeManager.new()
	inventories = ItemInventoryManager.new()
	_register_default_content()


func _register_default_content() -> void:
	# The id constants share their names with the ItemType subclasses; global class names take
	# precedence inside this class, so load the scripts by path to instantiate them.
	register_type(ItemDice, _new_item_type("ItemDice"))
	register_type(ItemStick, _new_item_type("ItemStick"))
	register_type(ItemBandage, _new_item_type("ItemBandage"))
	register_type(ItemToyKnife, _new_item_type("ItemToyKnife"))
	register_type(ItemFadedRibbon, _new_item_type("ItemFadedRibbon"))
	register_type(ItemPhoneTml, _new_item_type("ItemPhoneTml"))

	register_inventory(InventoryItems, 8)
	register_inventory(InventoryPhones, 8)
	register_inventory(InventoryBox1, 10)
	register_inventory(InventoryBox2, 10)


func _wire_engine_seams() -> void:
	var bootstrap : GameBootstrap = GameBootstrap.instance
	if bootstrap == null:
		return

	if bootstrap.lang != null:
		localize_func = Callable(bootstrap.lang, "get_string")

	if bootstrap.dialog != null:
		var dialog_service : DialogService = bootstrap.dialog
		dialog_sink = func(text : String) -> void: dialog_service.add(text)
		dialog_start = func() -> void: dialog_service.start()

	if bootstrap.audio != null:
		var audio_service : AudioService = bootstrap.audio
		play_sound_action = func(sound_name : String) -> void: audio_service.play_sound(sound_name)


static func _new_item_type(class_name_value : String) -> ItemType:
	for entry : Dictionary in ProjectSettings.get_global_class_list():
		if String(entry.get("class", "")) == class_name_value:
			return (load(String(entry.get("path", ""))) as Script).new() as ItemType
	push_error("ItemService: item class '%s' not found" % class_name_value)
	return null
