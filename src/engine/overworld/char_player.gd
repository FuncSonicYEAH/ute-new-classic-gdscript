class_name CharPlayer
extends Char
## Port of objects/char_player (Create_0, Step_0, Alarm_0, Other_4, Draw_0): the player
## controller. Reads the four direction inputs, translates them into char move[] slots,
## turns Confirm into an interaction test and Menu into a menu request, applies the warp
## landmark/direction stored in the temp flags on room start and owns the 2x camera.
##
## Intentional deviations from the GML: the 1-frame room-start alarm is folded into _ready;
## ui_menu / ui_dialog creation becomes menu_requested plus TextPresenterHook so the scene layer
## owns instantiation; camera.target is implemented by parenting the camera or following the
## player from _process.

## spr_char_frisk_up (res_idle_sprite[DIR.UP], and the res_move entry too).
@export var sprite_up : String = "spr_char_frisk_up"

## spr_char_frisk_down (res_idle_sprite[DIR.DOWN]).
@export var sprite_down : String = "spr_char_frisk_down"

## spr_char_frisk_right (res_idle_sprite[DIR.LEFT] with image_xscale = -1).
@export var sprite_left : String = "spr_char_frisk_right"

## spr_char_frisk_right (res_idle_sprite[DIR.RIGHT]).
@export var sprite_right : String = "spr_char_frisk_right"

## Camera2D offset (reference camera has none; exposed for room framing).
@export var camera_offset : Vector2 = Vector2.ZERO

## moveable: master switch for player control.
@export var moveable : bool = true

## _moveable_dialog: cleared while a dialog owns the player.
@export var moveable_dialog : bool = true

## _moveable_menu: cleared while the menu is open.
@export var moveable_menu : bool = true

## _moveable_save: cleared while the save menu is open.
@export var moveable_save : bool = true

## _moveable_warp: cleared by trigger_warp until the next room starts.
@export var moveable_warp : bool = true

## _moveable_encounter: cleared during encounters.
@export var moveable_encounter : bool = true

## _moveable_box: cleared while the box UI is open.
@export var moveable_box : bool = true

## ui_menu creation request (the GML created instance ui_menu directly).
signal menu_requested

var _camera : Camera2D = null
var _followCamera : bool = false
var _pendingWarpLandmark : bool = false
var _pendingCameraSetup : bool = false
var _swallowConfirm : bool = false


## Step_0.gml: can_move = moveable && _moveable_*.
func can_move() -> bool:
	return moveable and moveable_dialog and moveable_menu and moveable_save \
		and moveable_warp and moveable_encounter and moveable_box


func _ready() -> void:
	char_id = 0
	if sprite_name.is_empty():
		sprite_name = "spr_char_frisk_down"
	if collision_sprite.is_empty():
		collision_sprite = "spr_char_frisk_mask"

	super._ready()

	# Other_4.gml runs in Alarm_0 (one step after all instances exist). It is deferred here
	# for the same reason: RoomLoader adds instances one at a time, so hint_landmark may not
	# be in the tree yet while this char's _ready runs.
	_pendingWarpLandmark = true
	# Alarm_0 also sets camera.scale_x/scale_y = 2 and camera.target = char_player. It must run
	# after RoomHost's attach_room reset the camera (objects/camera/Other_4.gml Room Start runs
	# before any alarm), otherwise the reset would wipe the 2x scale again. Defer to the first
	# physics step, like the reference alarm.
	_pendingCameraSetup = true


## Create_0.gml: res_idle/res_move use one sprite per direction.
func _configure_direction_sprites() -> void:
	super._configure_direction_sprites()

	var right : String = sprite_right if not sprite_right.is_empty() else sprite_left
	var left : String = sprite_left if not sprite_left.is_empty() else sprite_right
	var up : String = sprite_up if not sprite_up.is_empty() else sprite_down
	var down : String = sprite_down if not sprite_down.is_empty() else sprite_name

	if right.is_empty():
		right = sprite_name
	if left.is_empty():
		left = right
	if up.is_empty():
		up = sprite_name
	if down.is_empty():
		down = sprite_name

	_apply_direction_sprites(Dir.Right, right, false, false)
	# The GML used one right-facing sprite with image_xscale = -1 for LEFT; flip only when
	# both sides share the same artwork.
	_apply_direction_sprites(Dir.Left, left, left == right, false)
	_apply_direction_sprites(Dir.Up, up, false, false)
	_apply_direction_sprites(Dir.Down, down, false, false)


func _physics_process(delta: float) -> void:
	# A UI screen that closes on Confirm restores _moveable_* in its own cleanup (reference:
	# the screen's step runs after char_player's step, so char_player never sees the closing
	# press again). In the port the UI updates during the idle frame while char_player runs
	# in physics; a press injected during idle can still be seen as a fresh edge by the next
	# physics tick. Swallow that closing press until it is released so one press never
	# both closes a screen and immediately re-triggers its world object.
	if _swallowConfirm and not OverworldBridge.is_held(UtInput.Confirm):
		_swallowConfirm = false

	if _pendingWarpLandmark:
		_pendingWarpLandmark = false
		# A persistent overworld room in the reference keeps char_player exactly where the
		# encounter started; the port rebuilds the room from the manifest, so restore the saved
		# position/facing instead of running the warp-landmark placement for a battle return.
		if not _try_restore_battle_return():
			_apply_warp_landmark()

	if _pendingCameraSetup:
		_pendingCameraSetup = false
		_setup_camera()

	if can_move():
		# Step_0.gml: vertical and horizontal are independent (Up/Down and Left/Right
		# each set a move slot), so holding two axes walks diagonally at 2 px per axis.
		if OverworldBridge.is_held(UtInput.Up):
			set_move(Dir.Up, 2)
		elif OverworldBridge.is_held(UtInput.Down):
			set_move(Dir.Down, 2)

		if OverworldBridge.is_held(UtInput.Left):
			set_move(Dir.Left, 2)
		elif OverworldBridge.is_held(UtInput.Right):
			set_move(Dir.Right, 2)

		if not _swallowConfirm and OverworldBridge.is_pressed(UtInput.Confirm):
			_try_interact()

		if not TextPresenterHook.is_busy() and OverworldBridge.is_pressed(UtInput.Menu):
			menu_requested.emit()

	super._physics_process(delta)


## Ignore the Confirm press currently in flight until the key is released. UI screens call
## this from their CleanUp when they close on Confirm (see _physics_process).
func swallow_confirm_until_release() -> void:
	_swallowConfirm = true


## Step_0.gml Confirm branch: collision_rectangle in front of the player, then event_user(0)
## on the first char found. The rectangles are the reference ones, verbatim (including the
## LEFT/RIGHT asymmetry of the original).
func _try_interact() -> void:
	var area : Rect2 = _interaction_rect()

	# collision_rectangle returns one instance (the first collision in instance order); the
	# reference never picks the nearest one, so neither does the port.
	for node : Node in get_tree().get_nodes_in_group(GroupName):
		if not (node is Char):
			continue
		var target : Char = node as Char
		if target == self or not is_instance_valid(target):
			continue

		var body : Rect2 = target.get_world_body_rect()
		if not body.intersects(area):
			continue

		target.interact()
		return


func _interaction_rect() -> Rect2:
	var size : Vector2 = sprite_size() * global_scale.abs()
	var position : Vector2 = global_position
	var w : float = size.x
	var h : float = size.y

	var a : Vector2 = Vector2.ZERO
	var b : Vector2 = Vector2.ZERO

	match dir:
		Dir.Up:
			a = Vector2(position.x - w / 2.0 + 4.0, position.y - 5.0)
			b = Vector2(position.x + w / 2.0 - 4.0, position.y - h + 5.0)
		Dir.Down:
			a = Vector2(position.x - w / 2.0 + 4.0, position.y - h + 20.0)
			b = Vector2(position.x + w / 2.0 - 4.0, position.y + 15.0)
		Dir.Left:
			a = Vector2(position.x, position.y - h + 19.0)
			b = Vector2(position.x + w / 2.0 - 15.0, position.y)
		_: # Dir.Right
			a = Vector2(position.x, position.y - h + 19.0)
			b = Vector2(position.x + w / 2.0 + 15.0, position.y)

	return normalized_rect(a, b)


## Companion of EncounterService's FLAG_TEMP_BATTLE_ROOM_RETURN write: this room was left by
## Encounter_Start (room_persistent=true in the reference), so put the player back where the
## battle started and consume the saved placement. Returns false for ordinary room entries.
func _try_restore_battle_return() -> bool:
	var parent : Node = get_parent()
	if not (parent is MapRoom):
		return false
	var room_host : MapRoom = parent as MapRoom

	var return_room_value : Variant = OverworldBridge.temp_get(Flags.TempBattleRoomReturn)
	var return_room : String = return_room_value if return_room_value is String else ""
	if return_room.is_empty() or return_room != room_host.room_name:
		return false

	var save_service : SaveService = null
	if GameBootstrap.instance != null:
		save_service = GameBootstrap.instance.save
	var temp : SaveZone = save_service.temp_general if save_service != null else null
	if temp == null or not temp.has(Flags.TempBattlePlayerX) or not temp.has(Flags.TempBattlePlayerY):
		return false

	global_position = Vector2(
		float(temp.get_double(Flags.TempBattlePlayerX, global_position.x)),
		float(temp.get_double(Flags.TempBattlePlayerY, global_position.y)))
	var saved_dir : int = temp.get_int(Flags.TempBattlePlayerDir, dir)
	if saved_dir == Dir.Up or saved_dir == Dir.Down or saved_dir == Dir.Left or saved_dir == Dir.Right:
		dir = saved_dir

	temp.remove(Flags.TempBattlePlayerX)
	temp.remove(Flags.TempBattlePlayerY)
	temp.remove(Flags.TempBattlePlayerDir)
	temp.remove(Flags.TempBattleRoomReturn)
	return true


## Other_4.gml (Room Start): teleport to FLAG_TEMP_TRIGGER_WARP_LANDMARK and face
## FLAG_TEMP_TRIGGER_WARP_DIR, then run the reference's two flag writes. Both writes hit the
## landmark flag (upstream typo: the second write repeats FLAG_TEMP_TRIGGER_WARP_LANDMARK
## instead of clearing the direction flag), so the landmark flag ends at 0 and the direction flag
## keeps its stored value. The port reproduces that verbatim; combined with the reference's
## default of 0 for an unset direction flag the player faces DIR.RIGHT on a room entry with no
## stored warp direction.
func _apply_warp_landmark() -> void:
	var landmark : int = OverworldBridge.temp_get_int(Flags.TempTriggerWarpLandmark, -1)
	var warp_dir : int = OverworldBridge.temp_get_int(Flags.TempTriggerWarpDir, 0)

	if landmark != -1:
		# Other_4.gml: with(hint_landmark){ if(landmark_id==warp_landmark){ lx=x; ly=y; } }
		# visits every landmark in instance order, so the last match wins.
		for node : Node in get_tree().get_nodes_in_group(HintLandmark.GroupName):
			if node is HintLandmark:
				var hint : HintLandmark = node as HintLandmark
				if hint.landmark_id == landmark:
					global_position = hint.global_position

	# Other_4.gml: if(warp_dir != -1){ dir = warp_dir; } - written verbatim, even out of range.
	if warp_dir != -1:
		dir = warp_dir

	OverworldBridge.temp_set(Flags.TempTriggerWarpLandmark, -1)
	OverworldBridge.temp_set(Flags.TempTriggerWarpLandmark, 0)


## Re-applies Alarm_0's camera setup when a preserved room is reattached after battle.
func restore_camera() -> void:
	_setup_camera()


## Alarm_0.gml: camera.scale_x = 2; camera.scale_y = 2; camera.target = char_player;
## The persistent World camera already owns following/clamping, so with a live bootstrap this
## configures that camera instead of creating a competing one (a local camera would be
## overridden by World.attach_room's make_current and would leave the view at 1x).
func _setup_camera() -> void:
	_camera = null
	_followCamera = false

	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.is_initialised and boot.world != null and boot.world.camera != null:
		var world_camera : UtCamera = boot.world.camera
		_camera = world_camera
		world_camera.view_scale_x = 2.0
		world_camera.view_scale_y = 2.0
		world_camera.target = self
		world_camera.make_current()
		return

	for child : Node in get_children():
		if child is Camera2D:
			_camera = child as Camera2D
			break

	if _camera == null:
		var scene : Node = get_tree().current_scene
		if scene != null and scene != self:
			for node : Node in scene.find_children("*", "Camera2D", true, false):
				if node is Camera2D:
					_camera = node as Camera2D
					break

	if _camera == null:
		var camera : Camera2D = Camera2D.new()
		camera.name = "Camera2D"
		add_child(camera)
		_camera = camera

	_followCamera = _camera.get_parent() != self
	_camera.zoom = Vector2(2.0, 2.0)
	_camera.offset = camera_offset
	_camera.make_current()


## Camera follow for a fallback camera that is not a child of the player (camera.target).
func _process(_delta: float) -> void:
	if not _followCamera or _camera == null or not is_instance_valid(_camera):
		return
	_camera.global_position = global_position
