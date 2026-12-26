class_name GameBootstrap
extends Node
## Persistent entry point for the engine (reference <c>objects/world</c>): owns the service
## registration order, the global game clock and a full reset() used when the game restarts.
## This script is the project autoload <c>GameBootstrapRoot</c> (the autoload node name differs from
## the class_name because GDScript forbids an autoload name that equals a global class_name).

static var instance : GameBootstrap = null

## Tween engine (reference scripts/Anim_*), stepped once per frame from here.
var anim : AnimService = null

## Input state machine (reference scripts/Input_*).
var input : InputService = null

## Localisation: strings, fonts, sprite buttons (reference scripts/Lang_*).
var lang : LangService = null

## Item types and inventories (reference scripts/Item_*, Inventory).
var items : ItemService = null

## Zone/unit save persistence (reference scripts/Storage_*).
var save : SaveService = null

## Encounter registry (reference scripts/Encounter_*).
var encounters : EncounterService = null

## BGM/sound playback (reference scripts/BGM_*).
var audio : AudioService = null

## Dialog page queue (reference scripts/Dialog_*).
var dialog : DialogService = null

## Input recording and replay (reference scripts/Demo_*).
var demo : DemoService = null

## Player stats and LV curve (reference scripts/Player_*).
var player : PlayerService = null

## Persistent world object: camera, fader, closed captions, clock (reference objects/world).
var world : World = null

## Seconds since the bootstrap started (reference world _time / 60).
var game_time : float = 0.0

## True once _ready() has initialised every service.
var is_initialised : bool = false


func _enter_tree() -> void:
	instance = self
	print("[GameBootstrap] enter tree")


func _ready() -> void:
	anim = _add_service(AnimService.new(), "Anim")
	input = _add_service(InputService.new(), "Input")
	lang = _add_service(LangService.new(), "Lang")
	items = _add_service(ItemService.new(), "Items")
	save = _add_service(SaveService.new(), "Save")
	encounters = _add_service(EncounterService.new(), "Encounters")
	audio = _add_service(AudioService.new(), "Audio")
	dialog = _add_service(DialogService.new(), "Dialog")
	demo = _add_service(DemoService.new(), "Demo")
	player = _add_service(PlayerService.new(), "Player")

	anim.init()
	input.init()
	lang.init()
	items.init()
	save.init()
	encounters.init()
	audio.init()
	dialog.init()
	demo.init()
	player.init()
	# objects/menu/Alarm_0.gml calls Player_CustomInitialData() directly on New Game; bind the
	# factory at startup so SaveService.NewGame never depends on the menu having run first.
	save.initial_data_factory = player.custom_initial_data
	# Storage_Custom seeds the static zone through Player_CustomInitialData at engine start.
	save.sync_player_to_static()

	world = World.new()
	world.name = "World"
	add_child(world)
	world.init()

	is_initialised = true

	# Other_2.gml prints this six-line banner (show_debug_message) at engine start.
	print("UNDERTALE by Toby Fox")
	print("UNDERTALE Engine by " + GameMacros.GameAuthor)
	print("Engine Version: " + GameMacros.EngineVersion)
	print("Game Name: " + GameMacros.GameName)
	print("Game Author: " + GameMacros.GameAuthor)
	print("Game Version: " + GameMacros.GameVersion)


func _process(delta : float) -> void:
	game_time += delta
	if anim != null:
		anim.step(delta)


func _exit_tree() -> void:
	if is_initialised:
		anim.uninit()
		input.uninit()
		lang.uninit()
		items.uninit()
		save.uninit()
		encounters.uninit()
		audio.uninit()
		dialog.uninit()
		demo.uninit()
		player.uninit()
		world.uninit()
		is_initialised = false

	if instance == self:
		instance = null


## Rebuilds all service state (tests call this between cases).
func reset() -> void:
	game_time = 0.0
	anim.reset()
	input.reset()
	lang.reset()
	items.reset()
	save.reset()
	encounters.reset()
	audio.reset()
	dialog.reset()
	demo.reset()
	player.reset()
	save.sync_player_to_static()
	world.reset()
	print("[GameBootstrap] reset")


## Reference <c>game_restart()</c> (objects/world/Step_0.gml F2): global services are rebuilt from
## scratch (saves stay on disk, just like GameMaker's game_restart) and the flow starts again at the
## first room of room_init -> room_logo.
func restart() -> void:
	reset()
	get_tree().change_scene_to_file("res://src/game/rooms/room_logo.tscn")


func _add_service(service : GameService, service_name : String) -> GameService:
	service.name = service_name
	service.boot = self
	add_child(service)
	return service
