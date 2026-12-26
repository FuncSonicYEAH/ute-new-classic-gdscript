class_name SaveService
extends GameService
## Port of scripts/Storage_InitUninit, scripts/Storage_Custom and the Storage_Custom_* zone scripts:
## the zone/unit save system (static, dynamic, settings, temp, info) persisted as JSON files under
## user://saves/<GameSaveName>/.
##
## GML addresses data through a global manager (global._storage_manager) and global._save_slot. The port
## owns the same five storages, exposes the cached "general" zones the GML cached in globals, and keeps
## the current slot in save_slot. All disk access stays inside save_root_path (default SaveRoot).
## The reference only ever calls Storage_SaveGame/LoadGame/Storage_SaveDynamic; the settings storage is
## loaded at init() here because the ported settings room needs persistent options.

static var instance : SaveService = null

## Port of scripts/Storage_Custom/Storage_Custom.gml's GAME_SAVE_NAME folder.
const SaveRoot : String = "user://saves/" + GameMacros.GameSaveName

## File name registered by scripts/Storage_Custom_Static/Storage_Custom_Static.gml.
const StaticFileName : String = "static.json"

## File name registered by scripts/Storage_Custom_Dynamic/Storage_Custom_Dynamic.gml.
const DynamicFileName : String = "dynamic.json"

## File name registered by scripts/Storage_Custom_Info/Storage_Custom_Info.gml.
const InfoFileName : String = "info.json"

## File name registered by scripts/Storage_Custom_Settings/Storage_Custom_Settings.gml.
const SettingsFileName : String = "settings.json"

## Unit id "general" used by every Storage_Custom_* zone script.
const UnitGeneral : String = "general"

## Unit id "inventories" registered by scripts/Storage_Custom_Static/Storage_Custom_Static.gml.
const UnitInventories : String = "inventories"

## Unit id "flag_compat" registered by scripts/Storage_Custom_Static/Storage_Custom_Static.gml.
const UnitFlagCompat : String = "flag_compat"

## Settings key holding the language id (port extension; the reference settings room is empty).
const SettingsKeyLanguage : String = "language"

## Settings key holding the frame skip amount, equivalent to world._frame_skip in objects/world/Create_0.gml.
const SettingsKeyFrameSkip : String = "frame_skip"

## Settings key holding the game speed multiplier (port extension for the settings room).
const SettingsKeyGameSpeed : String = "game_speed"

## Default language id, matching assets/locale/list.txt in the reference project.
const DefaultLanguage : String = "english"

## Default game speed multiplier.
const DefaultGameSpeed : float = 1.0

var _current_room_name : String = ""
var _has_current_room_name : bool = false

## Save folder used for every path this service builds. Defaults to SaveRoot; tests point it at a
## throwaway folder so their saves never touch the player's data.
var save_root_path : String = SaveRoot

## Port of global._save_slot in scripts/Storage_Custom/Storage_Custom.gml (a string here, "0" by default).
var save_slot : String = "0"

## Port of Storage_GetStatic() in scripts/Storage_Custom_Static/Storage_Custom_Static.gml.
var static_res : SaveStorage = null

## Port of Storage_GetDynamic() in scripts/Storage_Custom_Dynamic/Storage_Custom_Dynamic.gml.
var dynamic_res : SaveStorage = null

## Port of Storage_GetSettings() in scripts/Storage_Custom_Settings/Storage_Custom_Settings.gml.
var settings_res : SaveStorage = null

## Port of Storage_GetTemp() in scripts/Storage_Custom_Temp/Storage_Custom_Temp.gml (memory only, no file).
var temp_res : SaveStorage = null

## Port of Storage_GetInfo() in scripts/Storage_Custom_Info/Storage_Custom_Info.gml.
var info_res : SaveStorage = null

## Port of global._storage_cache_static_general in scripts/Storage_Custom_Static/Storage_Custom_Static.gml.
var static_general : SaveZone = SaveZone.new()

## Port of the "flag_compat" StorageZoneStruct in scripts/Storage_Custom_Static/Storage_Custom_Static.gml.
var static_flag_compat : SaveZone = SaveZone.new()

## Port of global._storage_cache_dynamic_general in scripts/Storage_Custom_Dynamic/Storage_Custom_Dynamic.gml.
var dynamic_general : SaveZone = SaveZone.new()

## Port of global._storage_cache_settings_general in scripts/Storage_Custom_Settings/Storage_Custom_Settings.gml.
var settings_general : SaveZone = SaveZone.new()

## Port of global._storage_cache_temp_general in scripts/Storage_Custom_Temp/Storage_Custom_Temp.gml.
var temp_general : SaveZone = SaveZone.new()

## Port of global._storage_cache_info_general in scripts/Storage_Custom_Info/Storage_Custom_Info.gml.
var info_general : SaveZone = SaveZone.new()

## Port hook for the Player_CustomInitialData() call at the end of the New Game branch in
## objects/menu/Alarm_0.gml; PlayerService installs its defaults here (a Callable).
var initial_data_factory : Callable = Callable()

## Port of room_get_name(room) usage in Storage_SaveGame of scripts/Storage_Custom_Info/Storage_Custom_Info.gml.
var current_room_name : String:
	get:
		if _has_current_room_name:
			return _current_room_name
		var tree : SceneTree = get_tree() if is_inside_tree() else null
		var scene : Node = tree.current_scene if tree != null else null
		return "" if scene == null else String(scene.name)

## Language id stored in the settings zone; default "english" (port extension for the settings room).
var language : String:
	get:
		return settings_general.get_string(SettingsKeyLanguage, DefaultLanguage)
	set(value):
		settings_general.set_value(SettingsKeyLanguage, DefaultLanguage if value.is_empty() else value)

## Game speed multiplier stored in the settings zone (port extension for the settings room).
var game_speed : float:
	get:
		return settings_general.get_double(SettingsKeyGameSpeed, DefaultGameSpeed)
	set(value):
		settings_general.set_value(SettingsKeyGameSpeed, value)

var _active_save_root : String:
	get:
		return SaveRoot if save_root_path.is_empty() else save_root_path


func _enter_tree() -> void:
	instance = self


func _exit_tree() -> void:
	if instance == self:
		instance = null


## Port of Storage_Init() in scripts/Storage_InitUninit/Storage_InitUninit.gml plus the settings load extension.
func init() -> void:
	_build_storages()
	load_settings()


## Replacement for the GML delete of global._storage_manager in Storage_Uninit: rebuild every zone and reload settings.
func reset() -> void:
	save_slot = "0"
	_build_storages()
	load_settings()


## Port of Storage_Uninit() in scripts/Storage_InitUninit/Storage_InitUninit.gml.
func uninit() -> void:
	if instance == self:
		instance = null


## Port of Storage_MakeGetFilePathFunc(useSlots, fileName) in scripts/Storage_Custom/Storage_Custom.gml.
## use_slots: true for per-slot files (static/dynamic/info), false for settings.
## file_name: file name inside the save folder.
func make_get_file_path(use_slots : bool, file_name : String) -> String:
	var path : String = _active_save_root.trim_suffix("/") + "/"
	if use_slots:
		path += "file" + save_slot + "/"

	return path + file_name


## Port of Storage_SetSaveSlot(slot) in scripts/Storage_Custom/Storage_Custom.gml.
func set_save_slot(slot : String) -> bool:
	if slot.is_empty():
		push_warning("Save slot cannot be empty!")
		return false

	save_slot = slot
	return true


## Port of Storage_GetSaveSlot() in scripts/Storage_Custom/Storage_Custom.gml.
func get_save_slot() -> String:
	return save_slot


## Overrides the room name reported to the info zone (tests and scenes without a current scene).
func set_current_room_name(room_name : Variant) -> void:
	if room_name == null:
		_current_room_name = ""
		_has_current_room_name = false
	else:
		_current_room_name = str(room_name)
		_has_current_room_name = true


## Port of Storage_SaveGame() in scripts/Storage_Custom_Info/Storage_Custom_Info.gml.
## GML reads Player_GetLv()/Player_GetName(); those are the static zone's "lv"/"name" flags, read here
## directly with the same defaults (1 and "???").
func save_game(slot : String = "0") -> bool:
	if not set_save_slot(slot):
		return false

	# Reference: every Player_Set* writes Storage_GetStaticGeneral() directly and Storage_SaveGame
	# reads Player_GetLv()/Player_GetName() from that same zone. The port caches the record in
	# PlayerService, so flush it into the zone before building info.json.
	sync_player_to_static()

	var room_name_value : String = current_room_name
	static_general.set_value(Flags.StaticRoom, room_name_value)
	info_general.set_value(Flags.InfoName, static_general.get_value(Flags.StaticName, "???"))
	info_general.set_value(Flags.InfoLv, static_general.get_value(Flags.StaticLv, 1))
	info_general.set_value(Flags.InfoTime, static_general.get_value(Flags.StaticTime, 0))
	info_general.set_value(Flags.InfoRoom, room_name_value)

	var static_saved : bool = static_res.save_to_file()
	var info_saved : bool = info_res.save_to_file()
	return static_saved and info_saved


## Port of Storage_LoadGame() in scripts/Storage_InitUninit/Storage_InitUninit.gml (static then dynamic only).
## GML ignores both LoadFromFile results. The port returns the static result, because that file is the save
## itself, and treats dynamic.json as best effort: Storage_SaveGame only writes static/info, so a freshly
## saved slot legitimately has no dynamic.json.
func load_game(slot : String = "0") -> bool:
	if not set_save_slot(slot):
		return false

	var static_loaded : bool = static_res.load_from_file()
	dynamic_res.load_from_file()
	if static_loaded:
		_restore_player_from_static()
		# FLAG_STATIC_TIME comes back with the static zone; the persistent world object reads the
		# new value (reference objects/menu + objects/world keep counting from the loaded time).
		if GameBootstrap.instance != null and GameBootstrap.instance.world != null:
			GameBootstrap.instance.world.sync_seconds()

	return static_loaded


## Port of Storage_GetInfo() reading its file (the reference only writes info.json inside Storage_SaveGame).
## objects/menu/Other_10.gml:17-18 and objects/ui_save/Other_10.gml:4-5 call
## s.ClearData(); s.LoadFromFile(); before reading the info zone. Clearing first matters when the
## file is missing or corrupt after an earlier successful read: the summary must fall back to the
## zone defaults (EMPTY / LV 0 / 0:00 / --) instead of showing the previously loaded slot.
func load_info() -> bool:
	info_res.clear_data()
	return info_res.load_from_file()


## Port of Storage_SaveDynamic() in scripts/Storage_Custom_Dynamic/Storage_Custom_Dynamic.gml.
func save_dynamic() -> bool:
	return dynamic_res.save_to_file()


## Loads the dynamic zone only, mirroring the Dynamic.LoadFromFile() call of Storage_LoadGame.
func load_dynamic() -> bool:
	return dynamic_res.load_from_file()


## Loads the static zone only, mirroring the Static.LoadFromFile() call of Storage_LoadGame.
func load_static() -> bool:
	return static_res.load_from_file()


## Port of the New Game branch in objects/menu/Alarm_0.gml.
## GML clears static and dynamic, reloads dynamic, then calls Player_CustomInitialData();
## the last step runs through <c>initial_data_factory</c> because the player lives in PlayerService.
func new_game(slot : String = "0") -> bool:
	if not set_save_slot(slot):
		return false

	static_res.clear_data()
	dynamic_res.clear_data()
	var dynamic_loaded : bool = dynamic_res.load_from_file()
	# Reference objects/menu/Alarm_0.gml calls Player_CustomInitialData() directly after clearing
	# the static zone. GameBootstrap binds the factory at startup; the GameBootstrap fallback keeps
	# SaveService.new_game working when called directly on a freshly built service.
	var factory : Callable = initial_data_factory
	if not factory.is_valid() and GameBootstrap.instance != null and GameBootstrap.instance.player != null:
		factory = Callable(GameBootstrap.instance.player, "custom_initial_data")
	if factory.is_valid():
		factory.call()
	# Player_CustomInitialData writes the eleven initial flags straight into the static zone in
	# the reference; mirror that so the zone holds them right after New Game.
	sync_player_to_static()
	if GameBootstrap.instance != null and GameBootstrap.instance.world != null:
		GameBootstrap.instance.world.sync_seconds()
	return dynamic_loaded


## True when file<slot>/info.json exists, i.e. a Storage_SaveGame ran for that slot.
func has_save(slot : String = "0") -> bool:
	if slot.is_empty():
		return false

	var path : String = _active_save_root.trim_suffix("/") + "/file" + slot + "/" + InfoFileName
	return FileAccess.file_exists(path)


## Port of Storage_GetStaticGeneral() in scripts/Storage_Custom_Static/Storage_Custom_Static.gml.
func get_static_general() -> SaveZone:
	return static_general


## Port of Storage_GetDynamic() in scripts/Storage_Custom_Dynamic/Storage_Custom_Dynamic.gml.
func get_dynamic() -> SaveStorage:
	return dynamic_res


## Port of Storage_GetDynamicGeneral() in scripts/Storage_Custom_Dynamic/Storage_Custom_Dynamic.gml.
func get_dynamic_general() -> SaveZone:
	return dynamic_general


## Port of Storage_GetSettings() in scripts/Storage_Custom_Settings/Storage_Custom_Settings.gml.
func get_settings() -> SaveStorage:
	return settings_res


## Port of Storage_GetSettingsGeneral() in scripts/Storage_Custom_Settings/Storage_Custom_Settings.gml.
func get_settings_general() -> SaveZone:
	return settings_general


## Port of Storage_GetTemp() in scripts/Storage_Custom_Temp/Storage_Custom_Temp.gml.
func get_temp() -> SaveStorage:
	return temp_res


## Port of Storage_GetTempGeneral() in scripts/Storage_Custom_Temp/Storage_Custom_Temp.gml.
func get_temp_general() -> SaveZone:
	return temp_general


## Port of Storage_GetInfo() in scripts/Storage_Custom_Info/Storage_Custom_Info.gml.
func get_info() -> SaveStorage:
	return info_res


## Port of Storage_GetInfoGeneral() in scripts/Storage_Custom_Info/Storage_Custom_Info.gml.
func get_info_general() -> SaveZone:
	return info_general


## Port of Storage_GetStatic() in scripts/Storage_Custom_Static/Storage_Custom_Static.gml.
func get_static() -> SaveStorage:
	return static_res


## Copies the player record's present keys into the static general zone (equivalent to the reference's
## Player_Set* calls writing Storage_GetStaticGeneral() as they happen).
func sync_player_to_static() -> void:
	if GameBootstrap.instance == null or GameBootstrap.instance.player == null:
		return

	var player : PlayerService = GameBootstrap.instance.player
	var record : Dictionary = player.to_static_general()
	for key : Variant in record.keys():
		var value : Variant = record[key]
		if value != null:
			static_general.set_value(String(key), value)


func _restore_player_from_static() -> void:
	if GameBootstrap.instance == null or GameBootstrap.instance.player == null:
		return

	var record : Dictionary = {}
	for key : Variant in static_general.data.keys():
		record[String(key)] = static_general.data[key]

	GameBootstrap.instance.player.from_static_general(record)


## Value accessor over the static general zone, matching StorageZoneStruct.Get(key, defaultValue) in scripts/Storage/Storage.gml.
## (C# SaveService.Get; named get_value here because Object.get is built-in.)
func get_value(key : String, default_value : Variant = null) -> Variant:
	return static_general.get_value(key, default_value)


## Value setter over the static general zone, matching StorageZoneStruct.Set(key, value).
## (C# SaveService.Set; named set_value here because Object.set is built-in.)
func set_value(key : String, value : Variant) -> bool:
	return static_general.set_value(key, value)


## Presence check over the static general zone.
func has(key : String) -> bool:
	return static_general.has(key)


## Removal over the static general zone (counterpart of StorageZoneStruct.Set).
func remove(key : String) -> bool:
	return static_general.remove(key)


## Typed int accessor over the static general zone.
func get_int(key : String, default_value : int = 0) -> int:
	return static_general.get_int(key, default_value)


## Typed double accessor over the static general zone.
func get_double(key : String, default_value : float = 0.0) -> float:
	return static_general.get_double(key, default_value)


## Typed string accessor over the static general zone.
func get_string(key : String, default_value : String = "") -> String:
	return static_general.get_string(key, default_value)


## Typed bool accessor over the static general zone.
func get_bool(key : String, default_value : bool = false) -> bool:
	return static_general.get_bool(key, default_value)


## Loads settings.json and fills any missing option with its default value.
## Returns true when settings.json was found and parsed.
func load_settings() -> bool:
	var loaded : bool = settings_res.load_from_file()
	_apply_setting_defaults()
	return loaded


## Writes the settings zone to settings.json (no slot, per Storage_Custom_Settings).
func save_settings() -> bool:
	return settings_res.save_to_file()


## Port of scripts/Game_GetFrameSkip: <c>return world._frame_skip</c>. A plain runtime field of the
## world, not a persisted setting: it reads 0 before the world exists and again after every restart.
func get_frame_skip() -> int:
	if GameBootstrap.instance != null and GameBootstrap.instance.world != null:
		return GameBootstrap.instance.world.frame_skip
	return 0


## Port of scripts/Game_SetFrameSkip: negative amounts are rejected, otherwise <c>world._frame_skip = amount</c>.
## Returns true when the amount was stored.
func set_frame_skip(amount : int) -> bool:
	if amount < 0:
		return false

	if GameBootstrap.instance == null or GameBootstrap.instance.world == null:
		return false

	GameBootstrap.instance.world.frame_skip = amount
	return true


func _apply_setting_defaults() -> void:
	if not settings_general.has(SettingsKeyLanguage):
		settings_general.set_value(SettingsKeyLanguage, DefaultLanguage)

	# scripts/Game_GetFrameSkip/Game_SetFrameSkip read and write world._frame_skip (Create_0: 0),
	# so frame_skip is a runtime field of the world and gets no persistent settings default.
	settings_general.remove(SettingsKeyFrameSkip)

	if not settings_general.has(SettingsKeyGameSpeed):
		settings_general.set_value(SettingsKeyGameSpeed, DefaultGameSpeed)


func _build_storages() -> void:
	static_general = SaveZone.new()
	static_flag_compat = SaveZone.new()
	dynamic_general = SaveZone.new()
	settings_general = SaveZone.new()
	temp_general = SaveZone.new()
	info_general = SaveZone.new()

	static_res = SaveStorage.new(func() -> String: return make_get_file_path(true, StaticFileName))
	static_res.register(UnitGeneral, static_general)
	static_res.register(UnitInventories, SaveInventoryZone.new(func() -> ItemInventoryManager:
		if ItemService.instance != null:
			return ItemService.instance.inventories
		return null))
	static_res.register(UnitFlagCompat, static_flag_compat)

	dynamic_res = SaveStorage.new(func() -> String: return make_get_file_path(true, DynamicFileName))
	dynamic_res.register(UnitGeneral, dynamic_general)

	settings_res = SaveStorage.new(func() -> String: return make_get_file_path(false, SettingsFileName))
	settings_res.register(UnitGeneral, settings_general)

	temp_res = SaveStorage.new()
	temp_res.register(UnitGeneral, temp_general)

	info_res = SaveStorage.new(func() -> String: return make_get_file_path(true, InfoFileName))
	info_res.register(UnitGeneral, info_general)
