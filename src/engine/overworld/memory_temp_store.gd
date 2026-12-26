class_name MemoryTempStore
extends ITempFlagStore
## Default ITempFlagStore: a process-lifetime dictionary (survives scene changes).

var _values : Dictionary[String, Variant] = {}


func get_flag(key: String, fallback: Variant = null) -> Variant:
	return _values[key] if _values.has(key) else fallback


func set_flag(key: String, value: Variant) -> void:
	_values[key] = value


## Drops every stored flag (test / New Game support).
func clear() -> void:
	_values.clear()
