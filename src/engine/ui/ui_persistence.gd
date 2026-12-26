class_name UiPersistence
extends RefCounted
## Small glue between PlayerService and SaveService used by ui_save and menu.
##
## The reference keeps the player stats inside Storage_GetStaticGeneral(), so Storage_SaveGame() writes
## them straight from the zone. The port keeps them in PlayerService instead, so the UI marshals the
## record into the static zone before saving and back after loading. Flags.StaticTime is not written
## here: World keeps it up to date in the static zone in seconds, and Storage_SaveGame only copies it
## from there into info.json.

## Writes the player record into the static general zone.
static func write_player(boot : GameBootstrap) -> void:
	var save : SaveService = boot.save
	var record : Variant = boot.player.to_static_general()
	if record is Dictionary:
		for key : Variant in (record as Dictionary):
			var value : Variant = (record as Dictionary)[key]
			if value != null:
				save.static_general.set_value(str(key), to_variant(value))


## Reference Storage_SaveGame(): persist the player record to the given slot.
static func save_game(boot : GameBootstrap, slot : String = "0") -> bool:
	# SaveService.save_game flushes the player record into the static zone itself (matching the
	# reference, where every Player_Set* writes the zone directly) and uses room_get_name(room);
	# SaveService falls back to the current scene.
	return boot.save.save_game(slot)


## Reference Storage_LoadGame() plus Player_UpdateStatic() restoring the record from the zone.
static func load_game(boot : GameBootstrap, slot : String = "0") -> bool:
	# SaveService.load_game restores the player record and the world clock from the loaded static
	# zone (objects/world/Step_0.gml counts from whatever Storage_LoadGame restored).
	return boot.save.load_game(slot)


## Reference room_goto(Storage_GetStaticGeneral().Get(FLAG_STATIC_ROOM)) in menu.
static func room_scene_path(boot : GameBootstrap) -> String:
	var room : String = boot.save.static_general.get_string(Flags.StaticRoom, "")
	if room.is_empty():
		return ""
	# Room id "room_area_0" maps to res://src/game/rooms/room_area_0.tscn (both snake_case).
	var path : String = "res://src/game/rooms/" + room + ".tscn"
	# asset_get_index + room_exists: an unknown room is an error, not a fallback to the first room.
	return path if ResourceLoader.exists(path) else ""


## Reference ui_save time format: time is seconds, minute = floor(time/60), second padded to two digits.
static func format_time(seconds : int) -> String:
	var minute : int = seconds / 60
	var second : int = seconds % 60
	if second < 0:
		second = 0
	return str(minute) + ":" + ("0" if second < 10 else "") + str(second)


## Reference Player_GetRoomName(asset_get_index(room)): unknown asset reads as -1 ("--").
static func room_display_name(room : String) -> String:
	if room.is_empty():
		return "--"
	var display_name : String = PlayerService.get_room_name(room)
	return "--" if display_name.is_empty() else display_name


## Maps the CLR values of PlayerService.to_static_general() onto Variant (boxed object is not supported).
static func to_variant(value : Variant) -> Variant:
	match typeof(value):
		TYPE_STRING, TYPE_STRING_NAME, TYPE_INT, TYPE_FLOAT, TYPE_BOOL:
			return value
		_:
			return str(value)
