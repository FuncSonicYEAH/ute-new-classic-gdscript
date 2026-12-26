class_name EncounterService
extends GameService
## Port of scripts/Encounter_*: the encounter registry (global._encounter in the reference) and
## Encounter_Start, which hands the chosen encounter to the battle room.
## The reference ends Encounter_Start with <c>room_goto(room_battle)</c>; a service must not change the
## scene itself, so start() raises <c>battle_requested</c> and the overworld performs the change to
## <c>BattleScenePath</c>. The encounter id that the battle room used to read from
## FLAG_TEMP_ENCOUNTER is exposed as <c>pending_encounter_id</c>.

## Port of the reference <c>room_battle</c> target used by Encounter_Start.
const BattleScenePath : String = "res://src/game/rooms/room_battle.tscn"

## Port of the reference's three enemy slots (enemy_0 .. enemy_2).
const EnemySlotCount : int = 3

## Port of the enemy object registered by Encounter_Custom (<c>battle_enemy</c>).
const DefaultEnemyId : String = "battle_enemy"

## Port of the menu dialog text registered by Encounter_Custom.
const DefaultMenuDialog : String = "* You encountered nothing!"

## Port of the default soul X written by Encounter_Set (48).
const DefaultSoulX : float = 48.0

## Port of the default soul Y written by Encounter_Set (454).
const DefaultSoulY : float = 454.0

## Raised instead of the reference's <c>room_goto(room_battle)</c>: (encounter_id : int, return_scene : String, pause_bgm : bool).
## The overworld listens, changes the scene to <c>BattleScenePath</c> and lets the battle room read
## <c>pending_encounter_id</c>.
signal battle_requested(encounter_id : int, return_scene : String, pause_bgm : bool)

## Raised when Encounter_Start takes the animated path: the UI layer spawns the reference's
## <c>encounter_anim</c> object with this payload (an EncounterAnimationRequest) and calls
## <c>start(id, false)</c> again once its alarm[3] fires.
signal encounter_animation_requested(request : EncounterAnimationRequest)

var _encounters : Dictionary = {}  # int -> EncounterDefinition (keeps insertion order)
var _player : PlayerService = null
var _audio : AudioService = null

## Encounter id handed to the battle scene. Port of FLAG_TEMP_ENCOUNTER, which objects/battle/Create_0.gml
## reads with a default of 0 (the "encountered nothing" entry).
var pending_encounter_id : int = 0

## Scene that Battle_End returns to. Port of FLAG_TEMP_BATTLE_ROOM_RETURN, written by Encounter_Start
## only while the player is outside a battle. "" when unset (C# null).
var battle_return_scene : String = ""

## Player record consulted for the "already in battle" check (Player_IsInBattle).
var player : PlayerService:
	get:
		if _player == null or not is_instance_valid(_player):
			_player = _resolve_player()
		return _player

## Audio service used by Encounter_Start to pause slot 0 (BGM_Pause(0)).
var audio : AudioService:
	get:
		if _audio == null or not is_instance_valid(_audio):
			_audio = _resolve_audio()
		return _audio

## Number of registered encounters (ds_map_size of global._encounter).
var count : int:
	get:
		return _encounters.size()

## Registered encounters, keyed by id (read-only view of global._encounter).
var encounters : Dictionary:
	get:
		return _encounters


## Port of scripts/Encounter_Init/Encounter_Init.gml: create the registry, then run Encounter_Custom.
func init() -> void:
	reset()


## Port of scripts/Encounter_Init/Encounter_Init.gml + Encounter_Uninit: drop the registry, register the
## custom encounters again and clear the pending handoff flags.
func reset() -> void:
	_encounters.clear()
	pending_encounter_id = 0
	battle_return_scene = ""
	custom()


## Port of scripts/Encounter_Uninit/Encounter_Uninit.gml: destroy every registered encounter.
func uninit() -> void:
	_encounters.clear()


## Port of scripts/Encounter_Custom/Encounter_Custom.gml: registers encounter 0,
## <c>Encounter_Set(0, -1, battle_enemy, -1, "* You encountered nothing!", -1)</c>.
func custom() -> void:
	set_encounter(0, "", DefaultEnemyId, "", DefaultMenuDialog, "")


## Port of scripts/Encounter_Set/Encounter_Set.gml: replaces (or creates) the entry for
## <paramref name="id"/> with all ten fields. The reference passes -1 for "no enemy"/"no bgm";
## "" plays that role here. Returns false for a negative id.
func set_encounter(id : int, enemy0 : String, enemy1 : String, enemy2 : String, menu_dialog : String, bgm : String = "",
		menu_mercy_flee_enabled : bool = true, pause_bgm : bool = true, quick : bool = false,
		soul_x : float = DefaultSoulX, soul_y : float = DefaultSoulY) -> bool:
	if id < 0:
		return false

	var definition : EncounterDefinition = EncounterDefinition.new()
	definition.id = id
	definition.enemy0 = enemy0
	definition.enemy1 = enemy1
	definition.enemy2 = enemy2
	definition.menu_dialog = menu_dialog
	definition.bgm = bgm
	definition.menu_mercy_flee_enabled = menu_mercy_flee_enabled
	definition.pause_bgm = pause_bgm
	definition.quick = quick
	definition.soul_x = soul_x
	definition.soul_y = soul_y
	_encounters[id] = definition
	return true


## Port of scripts/Encounter_IsExists/Encounter_IsExists.gml (ds_map_exists).
func is_exists(id : int) -> bool:
	return _encounters.has(id)


## Port of the ds_map lookup behind every Encounter_Get* script.
func get_encounter(id : int) -> EncounterDefinition:
	if _encounters.has(id):
		return _encounters[id] as EncounterDefinition
	return null


## Port of scripts/Encounter_GetBGM/Encounter_GetBGM.gml: the registered bgm when it is a sound that
## exists, otherwise "" (the reference -1).
func get_bgm(id : int) -> String:
	var definition : EncounterDefinition = get_encounter(id)
	if definition == null or definition.bgm.is_empty():
		return ""
	var bgm : String = definition.bgm
	var audio_service : AudioService = audio
	return bgm if audio_service == null or audio_service.has_sound(bgm) else ""


## Port of scripts/Encounter_GetEnemy/Encounter_GetEnemy.gml: the enemy id in a valid slot, otherwise
## "" (the reference -1). The reference also requires <c>object_exists(enemy)</c>; here a known
## enemy id is the base battle_enemy or a registered enemy script class.
func get_enemy(id : int, slot : int) -> String:
	if slot < 0 or slot >= EnemySlotCount:
		return ""
	var definition : EncounterDefinition = get_encounter(id)
	if definition == null:
		return ""
	var enemy : String = definition.get_enemy(slot)
	return enemy if is_enemy_object_known(enemy) else ""


## The port's equivalent of <c>object_exists(enemy)</c> for an encounter enemy id: the base
## battle_enemy id (the default dummy) or a class deriving from BattleEnemy (global script classes
## whose class_name is the PascalCase of the enemy id, e.g. "froggit" -> "Froggit").
static func is_enemy_object_known(enemy_id : String) -> bool:
	if enemy_id.is_empty():
		return false
	if enemy_id == DefaultEnemyId:
		return true
	if enemy_id.contains("."):
		return false  # C# namespace.Type names have no GDScript equivalent
	var pascal : String = _to_pascal_case(enemy_id)
	for entry : Dictionary in ProjectSettings.get_global_class_list():
		if String(entry.get("class", "")) != pascal:
			continue
		var path : String = String(entry.get("path", ""))
		var probe : Variant = (load(path) as Script).new()
		return probe is BattleEnemy
	return false


static func _to_pascal_case(snake : String) -> String:
	var builder : String = ""
	for part : String in snake.split("_", false):
		builder += part.substr(0, 1).to_upper() + part.substr(1)
	return builder


## Port of scripts/Encounter_GetMenuDialog/Encounter_GetMenuDialog.gml (is_string check -> "").
func get_menu_dialog(id : int) -> String:
	var definition : EncounterDefinition = get_encounter(id)
	return definition.menu_dialog if definition != null else ""


## Port of scripts/Encounter_GetSoulX/Encounter_GetSoulX.gml (non-number -> 48).
func get_soul_x(id : int) -> float:
	var definition : EncounterDefinition = get_encounter(id)
	return definition.soul_x if definition != null else DefaultSoulX


## Port of scripts/Encounter_GetSoulY/Encounter_GetSoulY.gml (non-number -> 454).
func get_soul_y(id : int) -> float:
	var definition : EncounterDefinition = get_encounter(id)
	return definition.soul_y if definition != null else DefaultSoulY


## Port of scripts/Encounter_IsMenuMercyFleeEnabled/Encounter_IsMenuMercyFleeEnabled.gml (non-bool -> true).
func is_menu_mercy_flee_enabled(id : int) -> bool:
	var definition : EncounterDefinition = get_encounter(id)
	return definition.menu_mercy_flee_enabled if definition != null else true


## Port of scripts/Encounter_IsPauseBGM/Encounter_IsPauseBGM.gml (non-bool -> true).
func is_pause_bgm(id : int) -> bool:
	var definition : EncounterDefinition = get_encounter(id)
	return definition.pause_bgm if definition != null else true


## Port of scripts/Encounter_IsQuick/Encounter_IsQuick.gml: an unknown id (or a missing/non-bool
## quick value, which the registry models as a null entry) falls back to true, i.e. a quick
## transition without the opening animation.
func is_quick(id : int) -> bool:
	var definition : EncounterDefinition = get_encounter(id)
	return definition.quick if definition != null else true


## Port of scripts/Encounter_Start/Encounter_Start.gml. With <paramref name="animate"/> and a live
## overworld player the animated path is taken: <c>encounter_animation_requested</c> is raised and
## the UI layer replays the reference's encounter_anim sequence, then calls start(id, false).
## Otherwise the battle is requested immediately: slot 0 is paused when the encounter asks for it, the
## id and (outside battles) the return scene are recorded, and <c>battle_requested</c> fires.
## Never changes the scene itself.
func start(encounter_id : int, animate : bool = true, exclam : bool = true) -> bool:
	if not is_exists(encounter_id):
		push_warning("EncounterService: encounter id %d doesn't exist." % encounter_id)
		return false

	# Encounter_Start: if(!instance_exists(char_player)){anim=false;}. char_player is the Char in the
	# "char" group with char_id 0 (see Char.find_player), not a separate "player" group.
	var player_in_room : bool = is_inside_tree() and Char.find_player() != null
	if not animate or not player_in_room:
		request_battle(encounter_id)
		return true

	if not encounter_animation_requested.has_connections():
		# Nothing re-plays encounter_anim (no overworld UI listening), so fall through to the battle
		# request rather than leaving the game stuck, matching the reference's net effect.
		push_warning("EncounterService: no EncounterAnimation handler; starting the battle directly.")
		request_battle(encounter_id)
		return true

	var request : EncounterAnimationRequest = EncounterAnimationRequest.new()
	request.encounter_id = encounter_id
	request.exclam = exclam
	request.quick = is_quick(encounter_id)
	request.soul_x = get_soul_x(encounter_id)
	request.soul_y = get_soul_y(encounter_id)
	request.pause_bgm = is_pause_bgm(encounter_id)
	encounter_animation_requested.emit(request)
	return true


## Port of the non-animated branch of scripts/Encounter_Start/Encounter_Start.gml: BGM_Pause(0) when
## requested, FLAG_TEMP_ENCOUNTER + FLAG_TEMP_BATTLE_ROOM_RETURN writes, then room_goto(room_battle)
## (raised as battle_requested). Also used by the animation's alarm[3] replay.
func request_battle(encounter_id : int) -> void:
	var pause_bgm : bool = is_pause_bgm(encounter_id)
	if pause_bgm:
		var audio_service : AudioService = audio
		if audio_service != null:
			audio_service.pause_bgm(0)

	pending_encounter_id = encounter_id

	var player_service : PlayerService = player
	if player_service == null or not player_service.is_in_battle:
		var return_scene : String = ""
		if is_inside_tree() and get_tree().current_scene != null:
			return_scene = get_tree().current_scene.scene_file_path
		if not return_scene.is_empty():
			battle_return_scene = return_scene

		# Encounter_Start also writes FLAG_TEMP_BATTLE_ROOM_RETURN and sets room_persistent=true,
		# which keeps the overworld room instance (the player's position/facing, opened state, ...)
		# alive in the reference. World keeps that RoomHost instance detached from the tree for the
		# battle and reattaches it on return; the flag is the reference-visible return room name.
		if is_inside_tree():
			var room_host : MapRoom = get_tree().current_scene as MapRoom
			if room_host != null and GameBootstrap.instance != null and GameBootstrap.instance.save != null:
				var temp : SaveZone = GameBootstrap.instance.save.temp_general
				if temp != null:
					temp.set_value(Flags.TempBattleRoomReturn, room_host.room_name)

	battle_requested.emit(encounter_id, battle_return_scene, pause_bgm)


func _resolve_player() -> PlayerService:
	var sibling : PlayerService = _find_sibling_player()
	if sibling != null:
		return sibling
	if GameBootstrap.instance != null and GameBootstrap.instance.is_initialised:
		return GameBootstrap.instance.player
	return null


func _resolve_audio() -> AudioService:
	var sibling : AudioService = _find_sibling_audio()
	if sibling != null:
		return sibling
	if GameBootstrap.instance != null and GameBootstrap.instance.is_initialised:
		return GameBootstrap.instance.audio
	return null


func _find_sibling_player() -> PlayerService:
	var parent : Node = get_parent()
	if parent == null:
		return null
	for child : Node in parent.get_children():
		if child is PlayerService:
			return child as PlayerService
	return null


func _find_sibling_audio() -> AudioService:
	var parent : Node = get_parent()
	if parent == null:
		return null
	for child : Node in parent.get_children():
		if child is AudioService:
			return child as AudioService
	return null
