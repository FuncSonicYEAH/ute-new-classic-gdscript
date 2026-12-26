class_name SaveZone
extends SaveUnit
## Port of the StorageZoneStruct constructor in scripts/Storage/Storage.gml: a unit holding one
## dictionary that is serialized verbatim as a JSON object.

var _data : Dictionary = {}  # String -> Variant

## Port of StorageZoneStruct.GetData() in scripts/Storage/Storage.gml (the live dictionary).
var data : Dictionary:
	get:
		return _data

## Number of stored keys, mirroring <c>struct_size(data)</c> in GML.
var count : int:
	get:
		return _data.size()


## Port of StorageZoneStruct.Get(key, defaultValue = undefined) in scripts/Storage/Storage.gml.
## Returns the stored value when the key exists, else <paramref name="default_value"/>.
## (Named get_value because Object.get(key) is a built-in that cannot be overridden.)
func get_value(key : String, default_value : Variant = null) -> Variant:
	if key.is_empty():
		return default_value

	return _data.get(key, default_value)


## Port of StorageZoneStruct.GetOrDefault(key, defaultValue) in scripts/Storage/Storage.gml.
func get_or_default(key : String, default_value : Variant) -> Variant:
	return get_value(key, default_value)


## Port of StorageZoneStruct.Set(key, value) in scripts/Storage/Storage.gml.
## Returns true when stored; false when the key is empty (GML would store an empty struct key).
func set_value(key : String, value : Variant) -> bool:
	if key.is_empty():
		push_warning("Save zone key cannot be empty!")
		return false

	_data[key] = value
	return true


## Removal counterpart of StorageZoneStruct.Set in scripts/Storage/Storage.gml.
func remove(key : String) -> bool:
	if key.is_empty():
		return false

	return _data.erase(key)


## Port of StorageZoneStruct.Get(key) presence check used by the settings room in GML.
func has(key : String) -> bool:
	return not key.is_empty() and _data.has(key)


## Keys in insertion order, mirroring <c>variable_struct_get_names(data)</c> in GML.
func keys() -> Array[String]:
	var result : Array[String] = []
	for key : Variant in _data.keys():
		result.append(String(key))
	return result


## Typed accessor over StorageZoneStruct.Get, reading an int as GML would.
func get_int(key : String, default_value : int = 0) -> int:
	return _to_int(get_value(key, default_value), default_value)


## Typed accessor over StorageZoneStruct.Get, reading a number as GML would.
func get_double(key : String, default_value : float = 0.0) -> float:
	return _to_double(get_value(key, default_value), default_value)


## Typed accessor over StorageZoneStruct.Get, reading a string as GML would.
func get_string(key : String, default_value : String = "") -> String:
	var value : Variant = get_value(key, default_value)
	match typeof(value):
		TYPE_STRING, TYPE_STRING_NAME:
			return String(value)
		TYPE_NIL:
			return default_value
		_:
			return str(value)


## Typed accessor over StorageZoneStruct.Get, reading a bool as GML would.
func get_bool(key : String, default_value : bool = false) -> bool:
	var value : Variant = get_value(key, default_value)
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT:
			return int(value) != 0
		TYPE_FLOAT:
			return float(value) != 0.0
		TYPE_STRING, TYPE_STRING_NAME:
			var text : String = String(value).strip_edges().to_lower()
			if text == "true":
				return true
			if text == "false":
				return false
			return default_value
		_:
			return default_value


## Port of StorageZoneStruct.OnWrite() in scripts/Storage/Storage.gml.
func on_write() -> Variant:
	return _data


## Port of StorageZoneStruct.OnRead(from) in scripts/Storage/Storage.gml.
## GML assigns the parsed struct directly; here the incoming object is converted to a string-keyed dictionary.
func on_read(from : Variant) -> void:
	_data = to_zone_dictionary(from, "storage zone")


## Port of StorageZoneStruct.OnClear() in scripts/Storage/Storage.gml.
func on_clear() -> void:
	_data = {}


## Port of json_stringify(data) usage in scripts/Storage/Storage.gml (compact, full precision).
func to_json() -> String:
	return JSON.stringify(_data, "", false, true)


## Parses the JSON object a zone was saved as, mirroring the json_parse round trip in scripts/Storage/Storage.gml.
## Returns true when the text parsed to an object and the zone data was replaced.
func from_json(json : String) -> bool:
	var parsed : Variant = JSON.parse_string(json)
	if parsed == null:
		push_warning("Failed to deserialize save zone json content! (not valid JSON)")
		return false

	if not (parsed is Dictionary):
		push_warning("Failed to deserialize save zone json content! Expected an object but got %s." % type_string(typeof(parsed)))
		return false

	on_read(parsed)
	return true


## Converts a parsed JSON variant into the zone dictionary, used by every struct save unit.
static func to_zone_dictionary(from : Variant, unit_id : String) -> Dictionary:
	var result : Dictionary = {}

	if not (from is Dictionary):
		push_warning("Save data of " + unit_id + " is not an object but " + type_string(typeof(from)) + "; the unit was cleared.")
		return result

	var source : Dictionary = from
	for raw_key : Variant in source.keys():
		var key : String = raw_key if raw_key is String else str(raw_key)
		if not key.is_empty():
			result[key] = source[raw_key]

	return result


## C# int.TryParse(value, NumberStyles.Integer, InvariantCulture) semantics: optional sign, digits only.
## Returns {"ok": bool, "value": int}.
static func try_parse_int(text : String) -> Dictionary:
	var stripped : String = text.strip_edges()
	if stripped.is_empty():
		return {"ok": false, "value": 0}
	var digits : String = stripped
	if digits.begins_with("+") or digits.begins_with("-"):
		digits = digits.substr(1)
	if digits.is_empty():
		return {"ok": false, "value": 0}
	for i : int in range(digits.length()):
		var code : int = digits.unicode_at(i)
		if code < 48 or code > 57:
			return {"ok": false, "value": 0}
	var parsed : int = stripped.to_int()
	# C# int is 32-bit: out-of-range text fails to parse.
	if parsed < -2147483648 or parsed > 2147483647:
		return {"ok": false, "value": 0}
	return {"ok": true, "value": parsed}


## C# double.TryParse(text, NumberStyles.Float, InvariantCulture): optional sign, decimal point, exponent;
## no thousands separators, no hex, no inf/nan (unlike String.is_valid_float).
## Returns {"ok": bool, "value": float}.
static func try_parse_float(text : String) -> Dictionary:
	var stripped : String = text.strip_edges()
	if stripped.is_empty():
		return {"ok": false, "value": 0.0}
	var body : String = stripped
	if body.begins_with("+") or body.begins_with("-"):
		body = body.substr(1)
	var exponent_index : int = body.find("e")
	if exponent_index < 0:
		exponent_index = body.find("E")
	var mantissa : String = body
	if exponent_index >= 0:
		mantissa = body.substr(0, exponent_index)
		var exponent : String = body.substr(exponent_index + 1)
		if exponent.begins_with("+") or exponent.begins_with("-"):
			exponent = exponent.substr(1)
		if exponent.is_empty():
			return {"ok": false, "value": 0.0}
		for i : int in range(exponent.length()):
			var exp_code : int = exponent.unicode_at(i)
			if exp_code < 48 or exp_code > 57:
				return {"ok": false, "value": 0.0}
	if mantissa.is_empty():
		return {"ok": false, "value": 0.0}
	var dots : int = 0
	for i : int in range(mantissa.length()):
		var code : int = mantissa.unicode_at(i)
		if code == 46:
			dots += 1
		elif code < 48 or code > 57:
			return {"ok": false, "value": 0.0}
	if dots > 1:
		return {"ok": false, "value": 0.0}
	var normalized : String = stripped
	if normalized.begins_with("+") or normalized.begins_with("-"):
		normalized = normalized.substr(1)
	if normalized.begins_with(".") or normalized.ends_with(".") or normalized.contains("e-") == false and normalized.ends_with("e"):
		return {"ok": false, "value": 0.0}
	if not stripped.is_valid_float():
		return {"ok": false, "value": 0.0}
	return {"ok": true, "value": stripped.to_float()}


static func _to_int(value : Variant, default_value : int) -> int:
	match typeof(value):
		TYPE_INT:
			return value
		TYPE_FLOAT:
			return int(value)
		TYPE_BOOL:
			return 1 if value else 0
		TYPE_STRING, TYPE_STRING_NAME:
			var parsed : Dictionary = try_parse_int(String(value))
			return parsed["value"] if parsed["ok"] else default_value
		_:
			return default_value


static func _to_double(value : Variant, default_value : float) -> float:
	match typeof(value):
		TYPE_INT:
			return float(value)
		TYPE_FLOAT:
			return value
		TYPE_BOOL:
			return 1.0 if value else 0.0
		TYPE_STRING, TYPE_STRING_NAME:
			var parsed : Dictionary = try_parse_float(String(value))
			return parsed["value"] if parsed["ok"] else default_value
		_:
			return default_value
