class_name SaveStorage
extends RegisterManager
## Port of scripts/Storage/Storage.gml: a registry of SaveUnit entries that serializes
## every unit into one JSON object and feeds the parsed values back through on_read.
##
## The GML storage owns a <c>ds_map</c> of unit ids and an optional path function; the port reuses
## RegisterManager (itself the RegisterManager GML constructor) and a path Callable.
## GML calls show_error(..., true) for a storage without a path; those calls only warn here.

var _get_file_path : Callable = Callable()


## Port of the Storage(funcGetFilePath) constructor in scripts/Storage/Storage.gml.
## get_file_path: path accessor Callable (returns String); an invalid Callable mirrors a GML storage
## created without a path function (memory only).
func _init(get_file_path : Callable = Callable()) -> void:
	_get_file_path = get_file_path


## Port of Storage.ClearData() in scripts/Storage/Storage.gml.
func clear_data() -> void:
	for id : String in get_ids():
		print("Clearing StorageUnit \"%s\"..." % id)
		var unit : SaveUnit = get_or_undefined(id) as SaveUnit
		if unit != null:
			unit.on_clear()


## Port of Storage.SerializeToJson() in scripts/Storage/Storage.gml.
## GML builds a struct of id to OnWrite() and calls json_stringify(obj, false); the key order is registration order.
func serialize_to_json() -> String:
	var obj : Dictionary = {}

	for id : String in get_ids():
		var unit : SaveUnit = get_or_undefined(id) as SaveUnit
		if unit == null:
			continue

		obj[id] = unit.on_write()

	return JSON.stringify(obj, "", false, true)


## Port of Storage.DeserializeFromJson(json) in scripts/Storage/Storage.gml.
## A parse failure leaves the current unit data untouched (GML returns before ClearData);
## units present in the JSON but not registered are reported and skipped.
func deserialize_from_json(json : String) -> bool:
	var json_parser : JSON = JSON.new()
	if json_parser.parse(json) != OK:
		push_warning("Failed to deserialize json content! %s (line %d)" % [json_parser.get_error_message(), json_parser.get_error_line()])
		return false

	var parsed : Variant = json_parser.data
	if not (parsed is Dictionary):
		push_warning("Failed to deserialize json content! Expected an object but got %s." % type_string(typeof(parsed)))
		return false

	clear_data()

	var source : Dictionary = parsed
	for raw_key : Variant in source.keys():
		var obj_id : String = raw_key if raw_key is String else str(raw_key)
		print("Reading StorageUnit \"%s\"..." % obj_id)

		if obj_id.is_empty() or not contains(obj_id):
			print("StorageUnit id \"%s\" not found when deserializing json. These data will not be read." % obj_id)
			continue

		var unit : SaveUnit = get_or_undefined(obj_id) as SaveUnit
		if unit != null:
			unit.on_read(source[raw_key])

	return true


## Port of Storage.GetFilePath() in scripts/Storage/Storage.gml. Returns "" when unset (C# null).
func get_file_path() -> String:
	if not _get_file_path.is_valid():
		return ""
	var path : Variant = _get_file_path.call()
	return "" if path == null else str(path)


## Port of Storage.SaveToFile() in scripts/Storage/Storage.gml.
## Returns true when the JSON text was written to disk.
func save_to_file() -> bool:
	var path : String = get_file_path()
	if path.is_empty():
		push_warning("This storage doesn't allow saving to disk!")
		return false

	var json : String = serialize_to_json()
	var written : bool = write_all_text(path, json)
	if not written:
		print("Failed to write storage to " + path)

	return written


## Port of Storage.LoadFromFile() in scripts/Storage/Storage.gml.
## Returns true when the file was read and deserialized.
func load_from_file() -> bool:
	var path : String = get_file_path()
	if path.is_empty():
		push_warning("This storage doesn't allow loading from disk!")
		return false

	var json : Variant = read_all_text(path)
	if json == null:
		print("Failed to load storage data from %s!" % path)
		return false

	return deserialize_from_json(json as String)


## Port of Storage.IsFileExists() in scripts/Storage/Storage.gml.
func is_file_exists() -> bool:
	var path : String = get_file_path()
	return not path.is_empty() and FileAccess.file_exists(path)


## Port of scripts/FileUtils/FileUtils.gml File_WriteAllText(path, text): writes the whole text file
## and returns whether it succeeded.
static func write_all_text(path : String, text : String) -> bool:
	var directory : String = path.get_base_dir()
	if not directory.is_empty():
		var error : Error = DirAccess.make_dir_recursive_absolute(directory)
		if error != OK:
			push_warning("Failed to create save directory %s (error %d)." % [directory, error])
			return false

	var file : FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false

	file.store_string(text)
	return true


## Port of scripts/FileUtils/FileUtils.gml File_ReadAllText(path), which returns undefined when the
## file cannot be opened; null is the GDScript equivalent here.
static func read_all_text(path : String) -> Variant:
	if not FileAccess.file_exists(path):
		return null

	var file : FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null

	return file.get_as_text()
