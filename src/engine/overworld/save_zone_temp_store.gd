class_name SaveZoneTempStore
extends ITempFlagStore
## ITempFlagStore over SaveService.get_temp_general(): the reference stored temp general values in
## the "temp" storage zone so they survived room changes without being saved.

var _zone : Variant = null


## Wraps one live save zone.
func _init(zone: Variant) -> void:
	assert(zone != null, "SaveZoneTempStore: zone is null")
	_zone = zone


func get_flag(key: String, fallback: Variant = null) -> Variant:
	if key.is_empty() or not _zone.has(key):
		return fallback

	var value : Variant = _from_variant(_zone.get(key))
	return value if value != null else fallback


func set_flag(key: String, value: Variant) -> void:
	if key.is_empty():
		return

	_zone.set(key, _to_variant(value))


## C# `ToVariant(object? value)`: keeps the four primitive temp flag types, converts anything else
## with Convert.ToString (String(value, ...)).
static func _to_variant(value: Variant) -> Variant:
	match typeof(value):
		TYPE_NIL:
			return null
		TYPE_BOOL:
			return bool(value)
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_STRING, TYPE_STRING_NAME:
			return str(value)
		_:
			return str(value)


## C# `FromVariant(Variant value)`: nil becomes null so the caller falls back to its default.
static func _from_variant(value: Variant) -> Variant:
	match typeof(value):
		TYPE_NIL:
			return null
		TYPE_BOOL:
			return bool(value)
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return float(value)
		TYPE_STRING, TYPE_STRING_NAME:
			return str(value)
		_:
			return value
