class_name LangService
extends GameService
## Port of GMU_Lang v1.0.4 (reference scripts/Lang_*): the language list, localised strings,
## sprites and fonts loaded from res://assets/locale/&lt;language&gt;/.
## Implements the ITextResources contract (get_font / get_string / get_sprite) through duck typing.
##
## The reference keeps one global string map and fills it with ds_map_add, which never overwrites
## an existing key; this port keeps that rule. Use set_language(...) for runtime switching: it clears
## the three tables first and then reloads the package.

## Raised after set_language() has reloaded the string, sprite and font tables, with the new language code.
signal locale_changed(language : String)

## Port of the GMU_LANG_PATH_BASE macro in scripts/Lang_Custom/Lang_Custom.gml.
const LocaleRoot : String = "res://assets/locale/"

## Port of the GMU_LANG_PATH_LIST macro in scripts/Lang_Custom/Lang_Custom.gml.
const ListFileName : String = "list.txt"

## Port of the GMU_LANG_PATH_STRING macro in scripts/Lang_Custom/Lang_Custom.gml.
const StringFileName : String = "string.txt"

## Port of the GMU_LANG_PATH_SPRITE macro in scripts/Lang_Custom/Lang_Custom.gml.
const SpriteFileName : String = "sprite.txt"

## Port of the GMU_LANG_PATH_FONT macro in scripts/Lang_Custom/Lang_Custom.gml.
const FontFileName : String = "font.txt"

## Port of the GMU_LANG_PATH_INFO macro in scripts/Lang_Custom/Lang_Custom.gml.
const InfoFileName : String = "info.ini"

# GameMaker loaded a sprite with image_number sub-images; the port exposes them as the frames
# of this single SpriteFrames animation.
const DefaultAnimation : String = "default"

var _languages : Array[String] = []
var _strings : Dictionary = {}  # String -> String
var _sprites : Dictionary = {}  # String -> LangSpriteInfo
var _fonts : Dictionary = {}  # String -> LangFontInfo

## Known language codes in list.txt order (port of global._gmu_lang_list).
var languages : Array[String]:
	get:
		return _languages

## Language most recently loaded with set_language(). Not part of GMU_Lang
## (the reference always keeps language 0 loaded); added for runtime language switching.
var current_language : String = ""


## Port of scripts/Lang_Init/Lang_Init.gml plus the startup sequence objects/world/Other_2.gml
## performs right after it (LoadList, then language 0 for strings, sprites and fonts).
## GameBootstrap only calls init(), so the service performs that sequence itself.
func init() -> void:
	_clear_all()
	load_list()
	if not _languages.is_empty():
		set_language_by_index(0)


## Rebuilds the startup state (used by GameBootstrap.reset()).
func reset() -> void:
	init()


## Port of scripts/Lang_Uninit/Lang_Uninit.gml.
func uninit() -> void:
	_clear_all()


## Port of scripts/Lang_ClearList/Lang_ClearList.gml.
func clear_list() -> void:
	_languages.clear()


## Port of scripts/Lang_ClearString/Lang_ClearString.gml.
func clear_string() -> void:
	_strings.clear()


## Port of scripts/Lang_ClearSprite/Lang_ClearSprite.gml. GameMaker deletes its runtime sprites;
## Godot hands out cached imported resources, so only this service's table is cleared.
func clear_sprite() -> void:
	_sprites.clear()


## Port of scripts/Lang_ClearFont/Lang_ClearFont.gml. GameMaker deletes its runtime fonts;
## Godot hands out cached imported resources, so only this service's table is cleared.
func clear_font() -> void:
	_fonts.clear()


## Port of scripts/Lang_LoadList/Lang_LoadList.gml. One entry per line; lines starting with
## "//" are ignored by load_file_to_string(). A missing or empty list.txt returns
## false and leaves the language table empty, exactly like the GML (no directory discovery).
## locale_root overrides LocaleRoot for tests and tooling; the list is still the only source of
## language names, never a directory scan.
func load_list(locale_root : String = "") -> bool:
	clear_list()

	var root : String = locale_root if not locale_root.is_empty() else LocaleRoot
	if not root.ends_with("/"):
		root += "/"

	var text : String = load_file_to_string(root + ListFileName)
	for language : String in _enumerate_entries(text):
		if not is_exists(language):
			_languages.append(language)

	return not _languages.is_empty()


## Port of scripts/Lang_LoadString/Lang_LoadString.gml (language id overload).
func load_string_by_index(language_id : int) -> bool:
	if not _is_valid_index(language_id):
		return false
	return load_string(_languages[language_id])


## Port of scripts/Lang_LoadString/Lang_LoadString.gml. Reads string.txt (a list of JSON files
## relative to the language folder) and adds every string-valued key to the table. Like
## ds_map_add, a key that already exists keeps its previous value.
func load_string(language : String) -> bool:
	if not is_exists(language):
		return false

	var directory : String = _language_directory(language)
	var list_path : String = directory + StringFileName
	if not FileAccess.file_exists(list_path):
		return false

	var list : String = load_file_to_string(list_path)
	for entry : String in _enumerate_entries(list):
		_load_string_file(directory + entry)

	return true


## Port of scripts/Lang_LoadSprite/Lang_LoadSprite.gml (language id overload).
func load_sprite_by_index(language_id : int) -> bool:
	if not _is_valid_index(language_id):
		return false
	return load_sprite(_languages[language_id])


## Port of scripts/Lang_LoadSprite/Lang_LoadSprite.gml. Reads sprite.txt, then each .ini's
## sprite_add parameters and loads the PNG as a set of horizontal frames.
func load_sprite(language : String) -> bool:
	if not is_exists(language):
		return false

	var directory : String = _language_directory(language)
	var list_path : String = directory + SpriteFileName
	if not FileAccess.file_exists(list_path):
		return false

	var list : String = load_file_to_string(list_path)
	for entry : String in _enumerate_entries(list):
		_load_sprite_file(directory, entry)

	return true


## Port of scripts/Lang_LoadFont/Lang_LoadFont.gml (language id overload).
func load_font_by_index(language_id : int) -> bool:
	if not _is_valid_index(language_id):
		return false
	return load_font(_languages[language_id])


## Port of scripts/Lang_LoadFont/Lang_LoadFont.gml. Reads font.txt and each .ini's font_add
## parameters. Godot keeps TTF fonts dynamic, so the baked size/bold/italic parameters are kept
## in LangFontInfo for the text layer instead of being applied by the loader.
func load_font(language : String) -> bool:
	if not is_exists(language):
		return false

	var directory : String = _language_directory(language)
	var list_path : String = directory + FontFileName
	if not FileAccess.file_exists(list_path):
		return false

	var list : String = load_file_to_string(list_path)
	for entry : String in _enumerate_entries(list):
		_load_font_file(directory, entry)

	return true


## Extension over GMU_Lang: clears the string/sprite/font tables and loads one package, so the
## running game can switch language (the reference only ever loads language 0 at boot).
## Returns false when the language is unknown; a package missing part of the assets still loads
## the parts that exist, exactly like the individual load_* calls.
func set_language(language : String) -> bool:
	if not is_exists(language):
		return false

	clear_string()
	clear_sprite()
	clear_font()

	var loaded : bool = load_string(language)
	loaded = load_sprite(language) and loaded
	loaded = load_font(language) and loaded
	current_language = language
	locale_changed.emit(language)
	return loaded


## Extension over GMU_Lang: set_language() by language id.
func set_language_by_index(language_id : int) -> bool:
	if not _is_valid_index(language_id):
		return false
	return set_language(_languages[language_id])


## Port of scripts/Lang_GetID/Lang_GetID.gml (ds_list_find_index, -1 when absent).
func get_id(language_name : String) -> int:
	return _languages.find(language_name)


## Port of scripts/Lang_GetName/Lang_GetName.gml.
func get_language_name(language_id : int, fallback : String = "") -> String:
	return _languages[language_id] if language_id >= 0 and language_id < _languages.size() else fallback


## Port of scripts/Lang_GetNumber/Lang_GetNumber.gml.
func get_number() -> int:
	return _languages.size()


## Port of scripts/Lang_IsExists/Lang_IsExists.gml (real/id form).
## (Named is_exists_by_index because GDScript has no overloads; is_exists is the string form.)
func is_exists_by_index(language_id : int) -> bool:
	return _is_valid_index(language_id)


## Port of scripts/Lang_IsExists/Lang_IsExists.gml (string/name form).
func is_exists(language : String) -> bool:
	return not language.is_empty() and _languages.has(language)


## Port of scripts/Lang_GetInfo/Lang_GetInfo.gml. The reference concatenates
## GMU_LANG_PATH_STRING + language + GMU_LANG_PATH_INFO, a path that can never exist; no shipped
## package contains an info.ini, so this port reads the intended &lt;language&gt;/info.ini and
## keeps the same default when the file or key is absent.
func get_info(language : String, key : String, fallback : String = "") -> String:
	if not is_exists(language):
		return fallback

	var path : String = _language_directory(language) + InfoFileName
	return _read_ini_value(path, "info", key, fallback)


## Port of scripts/Lang_GetInfo/Lang_GetInfo.gml (language id overload).
func get_info_by_index(language_id : int, key : String, fallback : String = "") -> String:
	if not _is_valid_index(language_id):
		return fallback
	return get_info(_languages[language_id], key, fallback)


## Port of scripts/Lang_IsStringExists/Lang_IsStringExists.gml.
func is_string_exists(key : String) -> bool:
	return _strings.has(key)


## Port of scripts/Lang_GetString/Lang_GetString.gml (empty string when the key is missing).
func get_string(key : String, fallback : String = "") -> String:
	var value : Variant = _strings.get(key)
	return value if value != null else fallback


## Port of scripts/Lang_IsSpriteExists/Lang_IsSpriteExists.gml.
func is_sprite_exists(key : String) -> bool:
	return _sprites.has(key)


## Port of scripts/Lang_GetSprite/Lang_GetSprite.gml, implementing ITextResources. Returns the
## first sub-image of the localised .png (image_index 0, the unselected battle button). Use
## get_sprite_frame(key, 1) for image_index 1 and get_sprite_frames(key) for the whole sprite.
func get_sprite(key : String) -> Texture2D:
	return get_sprite_frame(key)


## The whole localised sprite as a SpriteFrames: one AtlasTexture per image_number sub-image in
## the "default" animation (frame 0 unselected, frame 1 selected for the battle buttons).
func get_sprite_frames(key : String, fallback : SpriteFrames = null) -> SpriteFrames:
	var info : LangSpriteInfo = _sprites.get(key) as LangSpriteInfo
	return info.frames if info != null else fallback


## Convenience addition over Lang_GetSprite: one frame of a localised sprite.
func get_sprite_frame(key : String, frame : int = 0, fallback : Texture2D = null) -> Texture2D:
	var info : LangSpriteInfo = _sprites.get(key) as LangSpriteInfo
	if info == null or not info.frames.has_animation(DefaultAnimation):
		return fallback

	var count : int = info.frames.get_frame_count(DefaultAnimation)
	if count == 0:
		return fallback

	return info.frames.get_frame_texture(DefaultAnimation, clampi(frame, 0, count - 1))


## Convenience addition over Lang_GetSprite: image_number of a localised sprite.
func get_sprite_frame_count(key : String) -> int:
	var info : LangSpriteInfo = _sprites.get(key) as LangSpriteInfo
	if info != null and info.frames.has_animation(DefaultAnimation):
		return info.frames.get_frame_count(DefaultAnimation)
	return 0


## Convenience addition over Lang_GetSprite: origin_x/origin_y of the sprite .ini.
func get_sprite_origin(key : String, fallback : Vector2 = Vector2.ZERO) -> Vector2:
	var info : LangSpriteInfo = _sprites.get(key) as LangSpriteInfo
	return info.origin if info != null else fallback


## Port of scripts/Lang_IsFontExists/Lang_IsFontExists.gml.
func is_font_exists(key : String) -> bool:
	return _fonts.has(key)


## Port of scripts/Lang_GetFont/Lang_GetFont.gml, implementing ITextResources. Returns the ttf
## (wrapped in a FontVariation when bold=1) together with the font_add size and bold flag, or null.
func get_font(key : String, fallback : EngineFont = null) -> EngineFont:
	var info : LangFontInfo = _fonts.get(key) as LangFontInfo
	return info.font if info != null else fallback


## Convenience addition over Lang_GetFont: the size= value baked by font_add.
func get_font_size(key : String, fallback : int = 12) -> int:
	var info : LangFontInfo = _fonts.get(key) as LangFontInfo
	return info.font.size if info != null else fallback


## Full font_add parameters of a loaded font, for the text typer port.
func get_font_info(key : String) -> LangFontInfo:
	return _fonts.get(key) as LangFontInfo


## Port of scripts/Lang_LoadFileToString/Lang_LoadFileToString.gml. Lines starting with "//"
## are dropped. GameMaker concatenated the remaining lines without separators (the packages rely
## on CRLF files keeping their "\r"); the port joins them with "\n" so the same entry lists work
## for LF and CRLF files alike.
static func load_file_to_string(file_name : String) -> String:
	if not FileAccess.file_exists(file_name):
		return ""

	var file : FileAccess = FileAccess.open(file_name, FileAccess.READ)
	if file == null:
		push_warning("LangService: could not open %s." % file_name)
		return ""

	var builder : String = ""
	while not file.eof_reached():
		var line : String = file.get_line()
		if line.begins_with("//"):
			continue
		builder += line + "\n"

	return builder


func _clear_all() -> void:
	clear_list()
	clear_string()
	clear_sprite()
	clear_font()
	current_language = ""


static func _language_directory(language : String) -> String:
	return LocaleRoot + language + "/"


func _is_valid_index(language_id : int) -> bool:
	return language_id >= 0 and language_id < _languages.size()


## Port of the file_text_read_string + file_text_readln loop used by the Load* scripts.
static func _enumerate_entries(text : String) -> Array[String]:
	var entries : Array[String] = []
	for raw : String in text.split("\n"):
		var line : String = raw.strip_edges()
		if line.is_empty():
			continue

		var end : int = 0
		while end < line.length() and not _is_whitespace(line.unicode_at(end)):
			end += 1

		if end > 0:
			entries.append(line.substr(0, end))
	return entries


static func _is_whitespace(code : int) -> bool:
	return code == 32 or code == 9 or code == 10 or code == 13 or code == 11 or code == 12 or code == 0x85 or code == 0xA0


## Port of the json_parse branch of scripts/Lang_LoadString/Lang_LoadString.gml.
func _load_string_file(path : String) -> void:
	if not FileAccess.file_exists(path):
		return

	var text : String = load_file_to_string(path)
	if text.is_empty():
		return

	var parsed : Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("LangService: %s is not a JSON object; skipped." % path)
		return

	var source : Dictionary = parsed
	for raw_key : Variant in source.keys():
		var value : Variant = source[raw_key]
		if typeof(value) != TYPE_STRING:
			continue

		# ds_map_add semantics: an existing key keeps the value loaded first.
		var key : String = String(raw_key)
		if not _strings.has(key):
			_strings[key] = value


## Port of the sprite_add branch of scripts/Lang_LoadSprite/Lang_LoadSprite.gml.
func _load_sprite_file(directory : String, entry : String) -> void:
	var ini_path : String = directory + entry
	if not FileAccess.file_exists(ini_path):
		return

	var config : ConfigFile = _load_ini(ini_path)
	if config == null:
		return

	var key : String = _read_ini_string(config, "sprite", "key", "")
	if key.is_empty():
		return

	var source : String = _read_ini_string(config, "sprite", "source", "")
	var source_path : String = _get_directory_part(ini_path) + source
	if source.is_empty() or not FileAccess.file_exists(source_path):
		return

	var texture : Texture2D = _load_texture(source_path)
	if texture == null:
		return

	var image_number : int = maxi(1, _read_ini_int(config, "sprite", "image_number", 1))
	var origin : Vector2 = Vector2(
		_read_ini_int(config, "sprite", "origin_x", 0),
		_read_ini_int(config, "sprite", "origin_y", 0))
	_sprites[key] = LangSpriteInfo.new(
		_build_sprite_frames(texture, image_number),
		texture,
		image_number,
		origin,
		_read_ini_bool(config, "sprite", "is_smooth", false),
		_read_ini_bool(config, "sprite", "remove_background", false))


## Port of the font_add branch of scripts/Lang_LoadFont/Lang_LoadFont.gml.
func _load_font_file(directory : String, entry : String) -> void:
	var ini_path : String = directory + entry
	if not FileAccess.file_exists(ini_path):
		return

	var config : ConfigFile = _load_ini(ini_path)
	if config == null:
		return

	var key : String = _read_ini_string(config, "font", "key", "")
	if key.is_empty():
		return

	if _read_ini_bool(config, "font", "is_sprite", false):
		# font_add_sprite needs per-glyph metrics that the .ini does not carry, and no shipped
		# language package uses a bitmap font here.
		push_warning("LangService: bitmap sprite font '%s' is not supported; font skipped." % key)
		return

	var source : String = _read_ini_string(config, "font", "source", "")
	var source_path : String = _get_directory_part(ini_path) + source
	if source.is_empty() or not FileAccess.file_exists(source_path):
		return

	var base_font : FontFile = _load_font_resource(source_path)
	if base_font == null:
		return

	var size : int = _read_ini_int(config, "font", "size", 12)
	var bold : bool = _read_ini_bool(config, "font", "bold", false)
	var resolved : Font = base_font
	if bold:
		# GameMaker's bold is a synthetic FreeType embolden of size/24 px, which FontMetrics
		# adds to the advance. Godot's embolden grows the ink on each side, so half of that
		# strength reproduces the same total glyph width while keeping the glyph inside the
		# GameMaker advance (0.6 px per side overflowed the 5 px advance and glued letters).
		var variation : FontVariation = FontVariation.new()
		variation.base_font = base_font
		variation.variation_embolden = float(size) / 48.0
		resolved = variation

	var font : EngineFont = EngineFont.make(resolved, size, bold)
	_fonts[key] = LangFontInfo.new(
		key,
		font,
		_read_ini_bool(config, "font", "italic", false),
		_read_ini_int(config, "font", "first", 32),
		_read_ini_int(config, "font", "last", 128),
		_read_ini_string(config, "font", "string_map", ""),
		_read_ini_bool(config, "font", "is_proportional", false),
		_read_ini_int(config, "font", "separation", 0))


static func _build_sprite_frames(texture : Texture2D, image_number : int) -> SpriteFrames:
	var frames : SpriteFrames = SpriteFrames.new()
	if not frames.has_animation(DefaultAnimation):
		frames.add_animation(DefaultAnimation)

	# GameMaker's battle buttons assign image_index themselves every step; keep the animation
	# speed at zero so frame selection stays explicit.
	frames.set_animation_speed(DefaultAnimation, 0.0)
	frames.set_animation_loop(DefaultAnimation, false)

	var count : int = maxi(1, image_number)
	var width : int = texture.get_width()
	var height : int = texture.get_height()
	var frame_width : int = maxi(1, width / count)

	for index : int in range(count):
		var frame : AtlasTexture = AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(index * frame_width, 0, frame_width, height)
		frames.add_frame(DefaultAnimation, frame)

	return frames


static func _load_texture(path : String) -> Texture2D:
	if not ResourceLoader.exists(path):
		push_warning("LangService: texture not found: " + path)
		return null

	var texture : Texture2D = load(path) as Texture2D
	if texture == null:
		push_warning("LangService: could not load texture: " + path)

	return texture


static func _load_font_resource(path : String) -> FontFile:
	if not ResourceLoader.exists(path):
		push_warning("LangService: font not found: " + path)
		return null

	var font : FontFile = load(path) as FontFile
	if font == null:
		push_warning("LangService: could not load font: " + path)

	return font


static func _get_directory_part(path : String) -> String:
	var index : int = path.rfind("/")
	return "" if index < 0 else path.substr(0, index + 1)


## Reads a GameMaker-style .ini through Godot's ConfigFile, which also strips the quotes around
## string values the way ini_read_string does.
static func _load_ini(path : String) -> ConfigFile:
	if not FileAccess.file_exists(path):
		return null

	var config : ConfigFile = ConfigFile.new()
	var error : Error = config.load(path)
	if error != OK:
		push_warning("LangService: could not read %s (%d)." % [path, error])
		return null

	return config


static func _read_ini_value(path : String, section : String, key : String, fallback : String) -> String:
	var config : ConfigFile = _load_ini(path)
	return fallback if config == null else _read_ini_string(config, section, key, fallback)


static func _read_ini_string(config : ConfigFile, section : String, key : String, fallback : String) -> String:
	var value : Variant = config.get_value(section, key, fallback)
	return String(value) if typeof(value) == TYPE_STRING else fallback


static func _read_ini_int(config : ConfigFile, section : String, key : String, fallback : int) -> int:
	var value : Variant = config.get_value(section, key, fallback)
	match typeof(value):
		TYPE_INT:
			return int(value)
		TYPE_FLOAT:
			return int(value)
		TYPE_STRING:
			var parsed : Dictionary = SaveZone.try_parse_int(String(value))
			return int(parsed["value"]) if parsed["ok"] else fallback
		_:
			return fallback


static func _read_ini_bool(config : ConfigFile, section : String, key : String, fallback : bool) -> bool:
	var value : Variant = config.get_value(section, key, fallback)
	match typeof(value):
		TYPE_BOOL:
			return value
		TYPE_INT:
			return int(value) != 0
		TYPE_FLOAT:
			return not is_zero_approx(float(value))
		TYPE_STRING:
			var text : String = String(value)
			if text == "1" or text.to_lower() == "true":
				return true
			if text == "0" or text.to_lower() == "false":
				return false
			return fallback
		_:
			return fallback
