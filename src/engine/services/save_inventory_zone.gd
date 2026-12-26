class_name SaveInventoryZone
extends SaveUnit
## Port of the StorageZoneInventories(inventoryManager) constructor in scripts/Storage/Storage.gml:
## a save unit that writes one raw item-id array per registered inventory and restores them on load.
##
## The GML unit holds a direct reference to the inventory manager. Because ItemService
## rebuilds its managers in reset(), the port takes a lazy accessor instead of a hard reference.

var _get_manager : Callable = Callable()


## Port of StorageZoneInventories(inventoryManager) in scripts/Storage/Storage.gml.
## get_manager: Callable returning the current ItemInventoryManager (or null when items are not initialised).
func _init(get_manager : Callable = Callable()) -> void:
	_get_manager = get_manager


func _manager() -> ItemInventoryManager:
	if not _get_manager.is_valid():
		return null
	return _get_manager.call() as ItemInventoryManager


## Port of StorageZoneInventories.OnWrite() in scripts/Storage/Storage.gml.
func on_write() -> Variant:
	var obj : Dictionary = {}
	var manager : ItemInventoryManager = _manager()
	if manager == null:
		return obj

	for id : String in manager.get_ids():
		var inventory : ItemInventory = manager.get_or_undefined(id) as ItemInventory
		if inventory == null:
			continue

		obj[id] = inventory.get_raw_array()

	return obj


## Port of StorageZoneInventories.OnRead(from) in scripts/Storage/Storage.gml.
## Missing ids are skipped, non-array values are reported and skipped, matching the GML loop.
func on_read(from : Variant) -> void:
	var manager : ItemInventoryManager = _manager()
	if manager == null:
		push_warning("Cannot read saved inventories because the item inventory manager is not available.")
		return

	if not (from is Dictionary):
		push_warning("Inventory save data is not an object but %s; no inventory was restored." % type_string(typeof(from)))
		return

	var source : Dictionary = from
	for id : String in manager.get_ids():
		if not source.has(id):
			continue

		var data : Variant = source[id]
		if not (data is Array):
			push_warning("Inventory data of %s in save file is invalid!" % id)
			continue

		var inventory : ItemInventory = manager.get_or_undefined(id) as ItemInventory
		if inventory != null:
			inventory.set_raw_array(data as Array)


## Port of StorageZoneInventories.OnClear() in scripts/Storage/Storage.gml.
func on_clear() -> void:
	var manager : ItemInventoryManager = _manager()
	if manager == null:
		return

	for id : String in manager.get_ids():
		var inventory : ItemInventory = manager.get_or_undefined(id) as ItemInventory
		if inventory != null:
			inventory.clear()
