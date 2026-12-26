class_name ItemTypeManager
extends RegisterManager
## Port of ItemTypeManager() in scripts/ItemType/ItemType.gml: a RegisterManager of item types with the
## item-id fallbacks the UI relies on.

## Port of the #macro ITEM_EMPTY "" in scripts/ItemType/ItemType.gml.
const ItemEmpty : String = ""

## Port of the #macro FALLBACK_ITEM_NAME_EMPTY "!EMPTY!" in scripts/ItemType/ItemType.gml.
const FallbackItemNameEmpty : String = "!EMPTY!"

## Port of the #macro FALLBACK_ITEM_NAME_UNDEFINED "!UNDEFINED!" in scripts/ItemType/ItemType.gml.
const FallbackItemNameUndefined : String = "!UNDEFINED!"


## Port of ItemTypeManager.GetNameOrFallback(id) in scripts/ItemType/ItemType.gml.
func get_name_or_fallback(item_id : String) -> String:
	if item_id == ItemEmpty or item_id.is_empty():
		return FallbackItemNameEmpty

	var item_type : ItemType = get_or_undefined(item_id) as ItemType
	return FallbackItemNameUndefined if item_type == null else item_type.get_name()


## Port of ItemTypeManager.IsValid(itemId) in scripts/ItemType/ItemType.gml.
func is_valid(item_id : String) -> bool:
	return not item_id.is_empty() and contains(item_id)


## Port of ItemTypeManager.IsEmptyOrValid(itemId) in scripts/ItemType/ItemType.gml.
func is_empty_or_valid(item_id : String) -> bool:
	return item_id.is_empty() or contains(item_id)
