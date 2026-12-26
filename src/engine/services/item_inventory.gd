class_name ItemInventory
extends RefCounted
## Port of scripts/Inventory/Inventory.gml: a fixed-capacity, compacted list of item type ids.
##
## GML stores the id array in itemIds and mutates it in place (array_delete/array_insert/array_resize);
## the port keeps a string array and performs the same compaction in normalize().
## show_error(..., true) calls become non-fatal warnings.

var _type_manager : ItemTypeManager = null
var _item_ids : Array[String] = []

## Port of the Inventory capacity field in scripts/Inventory/Inventory.gml.
var capacity : int = 0


## Port of the Inventory(itemTypeManager, capacity) constructor in scripts/Inventory/Inventory.gml.
func _init(type_manager : ItemTypeManager = null, p_capacity : int = 0) -> void:
	_type_manager = type_manager
	capacity = p_capacity


## Port of the itemTypeManager field in scripts/Inventory/Inventory.gml.
var type_manager : ItemTypeManager:
	get:
		return _type_manager


## Port of Inventory.GetRawArray() in scripts/Inventory/Inventory.gml (the live array).
func get_raw_array() -> Array[String]:
	return _item_ids


## Port of Inventory.SetRawArray(arr) in scripts/Inventory/Inventory.gml.
## GML keeps the incoming array instance and normalizes it; the port copies the ids into a string array first.
func set_raw_array(raw : Array) -> void:
	var converted : Array[String] = []
	for value : Variant in raw:
		converted.append(str(value))

	_item_ids = converted
	normalize()


## Port of Inventory.IsItemTypeValid(itemId) in scripts/Inventory/Inventory.gml.
func is_item_type_valid(item_id : String) -> bool:
	return _type_manager.is_valid(item_id)


## Port of Inventory.IsItemTypeEmptyOrValid(itemId) in scripts/Inventory/Inventory.gml.
func is_item_type_empty_or_valid(item_id : String) -> bool:
	return _type_manager.is_empty_or_valid(item_id)


## Port of Inventory.GetCapacity() in scripts/Inventory/Inventory.gml.
func get_capacity() -> int:
	return capacity


## Port of Inventory.GetCount() in scripts/Inventory/Inventory.gml.
func get_count() -> int:
	return _item_ids.size()


## Port of Inventory.Get(index) in scripts/Inventory/Inventory.gml; "" stands for GML undefined
## (C# returned null for a valid index with an empty slot id; slot ids are never empty here).
func get_at(index : int) -> String:
	var count : int = get_count()
	if index < 0 or index >= count:
		push_warning("Inventory index out of range(%d>=%d)!" % [index, count])
		return ""

	return _item_ids[index]


## Port of Inventory.GetOrEmpty(index) in scripts/Inventory/Inventory.gml.
func get_or_empty(index : int) -> String:
	if index < 0 or index >= capacity:
		push_warning("Inventory index out of range(%d>=%d)!" % [index, capacity])
		return ItemTypeManager.ItemEmpty

	if index >= get_count():
		return ItemTypeManager.ItemEmpty

	return _item_ids[index]


## Port of Inventory.GetItem(index) in scripts/Inventory/Inventory.gml.
func get_item(index : int) -> ItemType:
	var type_id : String = get_at(index)
	if type_id.is_empty():
		return null

	return _type_manager.get_content(type_id) as ItemType


## Port of Inventory.GetItemOrUndefined(index) in scripts/Inventory/Inventory.gml.
func get_item_or_undefined(index : int) -> ItemType:
	var type_id : String = get_or_empty(index)
	if type_id.is_empty():
		return null

	return _type_manager.get_or_undefined(type_id) as ItemType


## Port of Inventory.Normalize() in scripts/Inventory/Inventory.gml.
func normalize() -> void:
	var slot : int = 0
	var length : int = _item_ids.size()
	if length > capacity:
		_item_ids.resize(capacity)
		length = capacity

	for i : int in range(length):
		var item_id : String = _item_ids[i]
		if is_item_type_valid(item_id):
			_item_ids[i] = ItemTypeManager.ItemEmpty
			_item_ids[slot] = item_id
			slot += 1

	if length != slot:
		_item_ids.resize(slot)


## Port of Inventory.Set(index, itemId) in scripts/Inventory/Inventory.gml.
func set_item(index : int, item_id : String) -> bool:
	if item_id.is_empty():
		return remove(index)

	if not is_item_type_valid(item_id):
		push_warning("Item type does not exist in inventory's item type manager!")
		return false

	var count : int = get_count()
	if index < 0 or index >= count:
		push_warning("Inventory index out of range(%d>=%d)!" % [index, count])
		return false

	_item_ids[index] = item_id
	return true


## Port of Inventory.Remove(index) in scripts/Inventory/Inventory.gml.
func remove(index : int) -> bool:
	var count : int = get_count()
	if index < 0 or index >= count:
		push_warning("Inventory index out of range(%d>=%d)!" % [index, count])
		return false

	_item_ids.remove_at(index)
	return true


## Port of Inventory.Clear() in scripts/Inventory/Inventory.gml.
func clear() -> bool:
	_item_ids.resize(0)
	return true


## Port of Inventory.Insert(index, itemId) in scripts/Inventory/Inventory.gml.
func insert(index : int, item_id : String) -> bool:
	if not is_item_type_valid(item_id):
		push_warning("Item type does not exist in inventory's item type manager!")
		return false

	var count : int = get_count()
	if index < 0 or index > count:
		push_warning("Inventory index out of range(%d>%d)!" % [index, count])
		return false

	if count >= capacity:
		print("Failed to insert item %s because inventory is full!" % item_id)
		return false

	_item_ids.insert(index, item_id)
	return true


## Port of Inventory.Add(itemId) in scripts/Inventory/Inventory.gml.
func add(item_id : String) -> bool:
	return insert(get_count(), item_id)


## Port of Inventory.GetItemName(index) in scripts/Inventory/Inventory.gml.
func get_item_name(index : int) -> String:
	var item : ItemType = get_item(index)
	return "" if item == null else item.get_name()


## Port of Inventory.InvokeItemUse(index) in scripts/Inventory/Inventory.gml.
func invoke_item_use(index : int) -> void:
	var item : ItemType = get_item(index)
	if item != null:
		item.on_use(self, index)


## Port of Inventory.InvokeItemInfo(index) in scripts/Inventory/Inventory.gml.
func invoke_item_info(index : int) -> void:
	var item : ItemType = get_item(index)
	if item != null:
		item.on_info(self, index)


## Port of Inventory.InvokeItemDrop(index) in scripts/Inventory/Inventory.gml.
func invoke_item_drop(index : int) -> void:
	var item : ItemType = get_item(index)
	if item != null:
		item.on_drop(self, index)
