class_name World
extends Node
## Port of objects/world (Create_0, Other_2 - engine startup -, Other_3 - every *Uninit call -,
## Other_4 - room_persistent=false -, Step_0): the persistent object that owns the camera, the fader
## and the closed captions, counts elapsed time and handles the global hotkeys (F2 restart, F4
## fullscreen). GameBootstrap performs Other_2/Other_3; this node owns the per-frame Step_0 work.
## It lives under GameBootstrap so it survives room changes.

## Raised once per elapsed second with the new second count.
signal second_elapsed(seconds : int)

## Follow camera (reference objects/camera).
var camera : UtCamera = null

## Layer holding GUI-space UI (closed captions, menus).
var ui_layer : CanvasLayer = null

## Full-screen colour wipe (reference objects/fader).
var fader : Fader = null

## Subtitle bar (reference objects/closed_captions).
var captions : ClosedCaptions = null

## Whole seconds elapsed (reference FLAG_STATIC_TIME, incremented once every 61 process frames).
var seconds : float = 0.0

## Port of <c>world._frame_skip</c> (Game_SetFrameSkip / Game_GetFrameSkip): a runtime field, initial 0
## on every world creation, never persisted in settings. F2 / game_restart() starts from 0 again.
var frame_skip : int = 0

## The room node currently attached, if any.
var current_room : Node2D = null

## Frames skipped since the last drawn frame (reference <c>_frame_skipped</c>).
var frames_skipped : int:
	get:
		return _frame_skipped

## Whether this frame's drawing is enabled (reference <c>draw_enable_drawevent</c>). The reference
## runs Game_GetFrameSkip(): with N > 0 it disables drawing for N frames after every drawn frame,
## which is how the engine's "frame skip" option speeds up animations without touching logic.
var draw_enabled : bool = true

var _accumulator : float = 0.0
var _initialised : bool = false
var _frame_skipped : int = 0
# The reference keeps the overworld room alive across an encounter with room_persistent=true
# (Encounter_Start) and returns to that same instance (Battle_End / room_goto). Godot replaces
# CurrentScene when entering battle, so the port detaches the whole RoomHost from the tree and
# reattaches it on return instead of rebuilding it from the manifest.
var _preserved_room : MapRoom = null
var _preserved_room_scene_path : String = ""
var _restore_pending : bool = false


func init() -> void:
	if _initialised:
		return

	camera = UtCamera.new()
	camera.name = "Camera"
	add_child(camera)

	ui_layer = CanvasLayer.new()
	ui_layer.name = "UiLayer"
	ui_layer.layer = 100
	add_child(ui_layer)

	captions = ClosedCaptions.new()
	captions.name = "ClosedCaptions"
	ui_layer.add_child(captions)

	fader = Fader.new()
	fader.name = "Fader"
	add_child(fader)

	# Encounter_Start cannot change rooms by itself in a scene-based engine: the service raises the
	# request and the persistent world performs it, which also keeps the return scene intact.
	var encounters : EncounterService = null
	if GameBootstrap.instance != null:
		encounters = GameBootstrap.instance.encounters
	if encounters != null:
		encounters.battle_requested.connect(_on_battle_requested)
		encounters.encounter_animation_requested.connect(_on_encounter_animation_requested)

	_initialised = true


func _on_battle_requested(_encounter_id : int, _return_scene : String, _pause_bgm : bool) -> void:
	# The request is raised from Encounter_Start (possibly while an encounter animation alarm is
	# ticking); defer the scene work to an idle callback like change_room does.
	call_deferred("_enter_battle_scene")


## port of Encounter_Start's room_goto(room_battle) with room_persistent=true: the current overworld
## RoomHost is detached from the tree (kept alive with all instance state and signal wiring) and
## restored by _restore_preserved_room when Battle_End goes back to that scene path.
func _enter_battle_scene() -> void:
	var tree : SceneTree = get_tree()
	var room : MapRoom = tree.current_scene as MapRoom
	if room != null and is_instance_valid(room) and not room.scene_file_path.is_empty():
		_release_preserved_room()
		_preserved_room = room
		_preserved_room_scene_path = room.scene_file_path
		tree.current_scene = null
		var parent : Node = room.get_parent()
		if parent != null:
			parent.remove_child(room)
	else:
		_release_preserved_room()

	tree.change_scene_to_file(EncounterService.BattleScenePath)


## Drops a preserved room (leaving it for any other scene, game restart or shutdown).
func _release_preserved_room() -> void:
	var room : MapRoom = _preserved_room
	_preserved_room = null
	_preserved_room_scene_path = ""
	_restore_pending = false
	if room == null or not is_instance_valid(room):
		return

	if room.is_inside_tree():
		room.queue_free()
	else:
		room.free()


## Reattaches the detached overworld room for room_goto(room_persistent room): the battle scene is
## removed, the preserved RoomHost becomes current_scene again with its instance state intact, and the
## camera / save room name are rebuilt the way RoomHost._ready did on first entry.
func _restore_preserved_room(scene_path : String) -> void:
	var tree : SceneTree = get_tree()
	var room : MapRoom = _preserved_room
	var preserved_path : String = _preserved_room_scene_path
	_preserved_room = null
	_preserved_room_scene_path = ""
	_restore_pending = false

	if room == null or not is_instance_valid(room) or preserved_path != scene_path:
		if room != null and is_instance_valid(room):
			if room.is_inside_tree():
				room.queue_free()
			else:
				room.free()
		tree.change_scene_to_file(scene_path)
		return

	var battle_scene : Node = tree.current_scene
	if battle_scene != null and battle_scene != room:
		tree.current_scene = null
		var battle_parent : Node = battle_scene.get_parent()
		if battle_parent != null:
			battle_parent.remove_child(battle_scene)
		battle_scene.queue_free()

	var old_parent : Node = room.get_parent()
	if old_parent != null:
		old_parent.remove_child(room)
	tree.root.add_child(room)
	tree.current_scene = room
	attach_room(room, room.find_follow_target())
	if GameBootstrap.instance != null and GameBootstrap.instance.save != null:
		GameBootstrap.instance.save.set_current_room_name(room.room_name)

	# RoomHost._ready does not run again on a node that was only detached: re-apply the camera
	# setup from char_player.Alarm_0 and hint_half_size.Alarm_0 when they had already fired.
	var follow : Node2D = room.find_follow_target()
	if follow is CharPlayer:
		(follow as CharPlayer).restore_camera()

	for child : Node in _find_descendants(room):
		if child is HintHalfSize and (child as HintHalfSize).applied():
			(child as HintHalfSize).apply()


func _find_descendants(root : Node) -> Array[Node]:
	# Equivalent of FindChildren("*", "", true, false): every descendant, owned or not.
	var result : Array[Node] = []
	var stack : Array[Node] = []
	for child : Node in root.get_children():
		stack.append(child)
	while not stack.is_empty():
		var node : Node = stack.pop_back()
		result.append(node)
		for child : Node in node.get_children():
			stack.append(child)
	return result


func _on_encounter_animation_requested(request : EncounterAnimationRequest) -> void:
	var anim : EncounterAnim = EncounterAnim.new()
	anim.name = "EncounterAnim"
	anim.encounter_id = request.encounter_id
	anim.exclam = request.exclam
	anim.quick = request.quick
	anim.soul_x = request.soul_x
	anim.soul_y = request.soul_y
	anim.pause_bgm = request.pause_bgm
	ui_layer.add_child(anim)


func reset() -> void:
	_accumulator = 0.0
	sync_seconds()
	if camera != null:
		camera.reset()
	_release_preserved_room()
	# F2 re-runs Create_0 / Other_0 of the persistent objects: world._frame_skip, _frame_skipped,
	# draw_enable_drawevent(true) and fader.color / alpha go back to their creation values.
	frame_skip = 0
	_frame_skipped = 0
	draw_enabled = true
	RenderingServer.render_loop_enabled = true
	fader.color = Color.BLACK
	fader.alpha = 0.0
	captions.clear()
	# game_restart() (F2) rebuilds the whole game: UI screens (ui_menu, ui_dialog, ui_box,
	# ui_save, the dialog presenter, encounter animations, the demo overlay) live under the
	# persistent UiLayer in this port, so they must be destroyed here or they survive the
	# restart and stay drawn over room_logo. ClosedCaptions is a persistent World child and
	# is only cleared.
	if ui_layer != null:
		for child : Node in ui_layer.get_children():
			if child == captions:
				continue
			ui_layer.remove_child(child)
			child.free()
	current_room = null


## Reads FLAG_STATIC_TIME back from the static general zone. The zone is the single source of truth
## (objects/world/Step_0.gml keeps the counter there, objects/menu/Alarm_0.gml clears the zone on a
## new game and Storage_LoadGame overwrites it on load), so call this after either of those.
func sync_seconds() -> void:
	if GameBootstrap.instance != null and GameBootstrap.instance.save != null:
		seconds = float(GameBootstrap.instance.save.static_general.get_int(Flags.StaticTime, 0))
	else:
		seconds = 0.0


func uninit() -> void:
	_release_preserved_room()
	_initialised = false


## Makes the camera follow the room and clamps it to the room rectangle.
func attach_room(room : Node2D, follow : Node2D = null) -> void:
	# objects/camera/Other_4.gml (Room Start) calls event_user(0), which resets the camera
	# (width 640, height 480, scale 1, angle 0, target noone, room limit on, shake cleared)
	# before enabling the view. Without this reset the 2x scale set by hint_half_size /
	# char_player in the previous room leaked into rooms without either object (battle,
	# gameover, shop, settings), rendering the next room zoomed 2x and cropped.
	camera.reset()
	current_room = room
	camera.room_size = RoomExtensions.size(room)

	if follow != null:
		camera.target = follow
	else:
		# No follow target: the view stays fixed on the room centre (reference rooms are 640x480).
		camera.target = null
		camera.set_centre(RoomExtensions.size(room) / 2.0)

	camera.enabled = true
	camera.make_current()


## Changes room by scene path (reference room_goto).
func change_room(scene_path : String) -> void:
	# Battle_End returns to the persisted overworld RoomHost instance rather than reloading it.
	if _preserved_room != null and is_instance_valid(_preserved_room) \
			and _preserved_room_scene_path == scene_path:
		if _restore_pending:
			return
		_restore_pending = true
		call_deferred("_restore_preserved_room", scene_path)
		return

	_release_preserved_room()
	get_tree().call_deferred("change_scene_to_file", scene_path)


func _process(delta : float) -> void:
	# objects/world/Step_0.gml:4-11 - if(_time >= 60){ tick; _time = 0 } else { _time += 1 }.
	# _time starts at 0, so with 60 frames per second the first tick is on frame 61 and every
	# following one 61 frames later (~1.64% slower than a real second). Count frames, not seconds.
	if _accumulator >= 60.0 - 1e-6:
		_accumulator = 0.0
		_tick_second()
		second_elapsed.emit(int(seconds))
	else:
		_accumulator += delta * GameConstants.FramesPerSecond

	_update_frame_skip()


## Port of the time block of objects/world/Step_0.gml: once every 61 frames (the counter goes 0..60) read FLAG_STATIC_TIME from
## the static general zone, add one and write it back. The zone stores seconds, which is what
## ui_save/menu format as floor(time/60) : time % 60.
func _tick_second() -> void:
	if GameBootstrap.instance == null or GameBootstrap.instance.save == null:
		seconds += 1.0
		return

	var zone : SaveZone = GameBootstrap.instance.save.static_general
	if zone == null:
		seconds += 1.0
		return

	var time : int = zone.get_int(Flags.StaticTime, 0) + 1
	zone.set_value(Flags.StaticTime, time)
	seconds = float(time)


## Port of the frame-skip block of objects/world/Step_0.gml.
func _update_frame_skip() -> void:
	var skip : int = frame_skip
	if skip > 0:
		if _frame_skipped >= skip:
			draw_enabled = true
			_frame_skipped = 0
		else:
			_frame_skipped += 1
			draw_enabled = false
	else:
		draw_enabled = true

	# Godot's equivalent of draw_enable_drawevent: freeze rendering while logic keeps running.
	if RenderingServer.render_loop_enabled != draw_enabled:
		RenderingServer.render_loop_enabled = draw_enabled


func _unhandled_input(event : InputEvent) -> void:
	var key : InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F2:
			# Step_0.gml: keyboard_check_pressed(vk_f2) -> game_restart().
			if GameBootstrap.instance != null:
				GameBootstrap.instance.restart()
		KEY_F4:
			# Step_0.gml: F4 toggles fullscreen only without alt/control/shift held.
			if key.alt_pressed or key.ctrl_pressed or key.shift_pressed:
				return
			var window : Window = get_window()
			window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


## Small helpers shared by the room nodes (C# extension methods on Node2D).
class RoomExtensions:
	## Reference room size; every room in the project is 640x480 unless it overrides it (the
	## "room_size" meta).
	static func size(room : Node2D) -> Vector2:
		if room.has_meta("room_size"):
			return room.get_meta("room_size") as Vector2
		return Vector2(GameConstants.ViewWidth, GameConstants.ViewHeight)
