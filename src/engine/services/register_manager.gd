class_name RegisterManager
extends RefCounted
## Port of scripts/RegisterManager/RegisterManager.gml: an id-to-content registry built on a struct
## in GML, here on a Dictionary that keeps registration order.
## The C# original was generic (<c>RegisterManager&lt;T&gt;</c>); GDScript has no generics, so this
## class stores untyped objects and subclasses use it directly (ItemTypeManager, ItemInventoryManager,
## SaveStorage). Callers cast the returned value to the concrete type.
## GML calls show_error(message, true) for invalid registrations and missing ids; those calls are
## non-fatal here and become push_warning so a bad registration cannot abort the game.

var _contents : Dictionary = {}  # String -> Object (content)


## Port of the struct field <c>contents</c> in scripts/RegisterManager/RegisterManager.gml.
var count : int:
	get:
		return _contents.size()


## Port of RegisterManager.Register(id, content) in scripts/RegisterManager/RegisterManager.gml.
## Returns true when the content was registered; false on empty/duplicate id or null content.
func register(id : String, content : Variant) -> bool:
	if id.is_empty():
		push_warning("id cannot be empty!")
		return false

	if content == null:
		push_warning("content of id \"%s\" cannot be null!" % id)
		return false

	if _contents.has(id):
		push_warning("id \"%s\" has already been registered!" % id)
		return false

	_contents[id] = content
	return true


## Port of RegisterManager.GetOrUndefined(id) in scripts/RegisterManager/RegisterManager.gml.
func get_or_undefined(id : String) -> Variant:
	if id.is_empty():
		return null

	return _contents.get(id, null)


## Port of RegisterManager.Get(id) in scripts/RegisterManager/RegisterManager.gml.
## GML aborts the game when the id is missing; the port warns and returns null instead.
func get_content(id : String) -> Variant:
	if not id.is_empty() and _contents.has(id):
		return _contents[id]

	push_warning("id \"%s\" not found!" % id)
	return null


## Port of RegisterManager.Contains(id) in scripts/RegisterManager/RegisterManager.gml.
func contains(id : String) -> bool:
	return not id.is_empty() and _contents.has(id)


## Port of RegisterManager.GetIds() in scripts/RegisterManager/RegisterManager.gml.
## Returns a snapshot in registration order, mirroring struct_get_names().
func get_ids() -> Array[String]:
	var ids : Array[String] = []
	for key : Variant in _contents.keys():
		ids.append(String(key))
	return ids


## Replacement for the GML <c>delete</c> of the manager in scripts/Item_InitUninit/Item_InitUninit.gml.
func clear() -> void:
	_contents.clear()
