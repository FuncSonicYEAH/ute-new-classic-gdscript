class_name UiSave
extends UiScreen
## Port of objects/ui_save (Create_0, Step_0, Other_10, Draw_0 - empty in the reference -,
## Draw_64, CleanUp_0): the SAVE/LOAD slot panel shown by save points. State -1 waits for
## the dialog box to close, state 0 offers Save/Return, state 1 shows the freshly written
## file and closes on any input.

## Reference Draw_64 frame: outer (108,118,424,174) with a 6 px black inset.
static var SavePanel : Rect2 = Rect2(108.0, 118.0, 424.0, 174.0)

## Reference soul positions for _choice 0 (Save) and 1 (Return).
static var SoulSave : Vector2 = Vector2(151.0, 255.0)
static var SoulReturn : Vector2 = Vector2(331.0, 255.0)

## Save slot written by this panel (the reference has one slot).
var slot : String = "0"

var _state : int = -1
var _choice : int = 0
var _nameText : TextTyper = null
var _lvText : TextTyper = null
var _timeText : TextTyper = null
var _roomText : TextTyper = null
var _saveText : TextTyper = null
var _returnText : TextTyper = null
var _closed : bool = false

## Raised after the slot file has been written.
signal saved()


## Reference _state: -1 waiting, 0 slot view, 1 file written.
func state() -> int:
	return _state


## Reference _choice: 0 Save, 1 Return (state 0 only).
func choice() -> int:
	return _choice


## True while the panel is alive.
var is_open : bool:
	get:
		return not _closed and is_inside_tree()


## Reference instance_create of ui_save. Returns the existing panel when one is open.
static func open(boot : GameBootstrap = null) -> UiSave:
	if boot == null:
		boot = GameBootstrap.instance
	if boot == null:
		return null

	var existing : UiSave = boot.world.ui_layer.get_node_or_null("UiSave") as UiSave
	if existing != null and existing.is_open:
		return existing

	var panel : UiSave = UiSave.new()
	panel.name = "UiSave"
	boot.world.ui_layer.add_child(panel)
	return panel


func _on_init() -> void:
	# Create_0.gml: char_player._moveable_save = false
	var player : CharPlayer = _find_player()
	if player != null:
		player.moveable_save = false


func _on_update(_delta : float) -> void:
	var boot_ : GameBootstrap = boot
	if boot_ == null or _closed:
		return

	if _state < 0:
		# Step_0.gml: wait until the dialog box disappears, then build the panel.
		var dialog : UiDialog = UiDialog.active
		if dialog == null or not is_instance_valid(dialog) or not dialog.is_open:
			_state = 0
			_build_state0(boot_)
		return

	var input : InputService = boot_.input
	if _state == 0:
		if input.is_pressed(UtInput.Left) and _choice == 1:
			_choice = 0
			boot_.audio.play_sound("snd_menu_switch")
		elif input.is_pressed(UtInput.Right) and _choice == 0:
			_choice = 1
			boot_.audio.play_sound("snd_menu_switch")
		elif input.is_pressed(UtInput.Confirm):
			if _choice == 0:
				save_slot(boot_)
			else:
				close()
			return
		elif input.is_pressed(UtInput.Cancel):
			close()
		return

	# Step_0.gml: state 1 closes on either Confirm or Cancel.
	if input.is_pressed(UtInput.Confirm) or input.is_pressed(UtInput.Cancel):
		close()


## Destroys the panel (reference instance_destroy).
func close() -> void:
	if _closed:
		return
	_closed = true
	queue_free()


## Reference state 1 branch: Storage_SaveGame(), snd_save, redraw in yellow.
func save_slot(boot_ : GameBootstrap = null) -> bool:
	if boot_ == null:
		boot_ = boot
	if boot_ == null:
		return false

	var ok : bool = UiPersistence.save_game(boot_, slot)
	if not ok:
		push_warning("UiSave: failed to write slot \"%s\"" % slot)

	boot_.audio.play_sound("snd_save")
	_state = 1
	_destroy_texts()
	_build_state1(boot_)
	_redraw()
	saved.emit()
	return ok


func _draw_view(view : UiView) -> void:
	# Draw_64.gml only draws the frame while _state is 0 or 1. State -1 (created by char_save
	# while the save dialog is still open) must stay invisible, otherwise the empty panel shows
	# behind the dialog box.
	if _state < 0:
		return

	# Draw_64.gml: white frame with the 6 px black inset, drawn in both states 0 and 1.
	view.draw_frame(SavePanel)

	if _state == 0:
		view.draw_soul(SoulSave if _choice == 0 else SoulReturn)


func _exit_tree() -> void:
	_destroy_texts()

	if _view != null and is_instance_valid(_view) and not _view.is_queued_for_deletion():
		_view.queue_free()
	_created = false

	var player : CharPlayer = _find_player()
	if player != null:
		# CleanUp_0.gml: char_player._moveable_save = true
		player.moveable_save = true
		player.swallow_confirm_until_release()


func _build_state0(boot_ : GameBootstrap) -> void:
	# Other_10.gml state 0: read info.json and show name/LV/time/room plus the two commands.
	boot_.save.load_info()
	var info : SaveZone = boot_.save.info_general

	var empty : String = boot_.lang.get_string("ui.save.name.empty", "EMPTY")
	var name : String = info.get_string(Flags.InfoName, empty)
	var lv : int = info.get_int(Flags.InfoLv, 0)
	var time : int = info.get_int(Flags.InfoTime, 0)
	var room : String = info.get_string(Flags.InfoRoom, "")

	_nameText = _make_text(name, Vector2(140.0, 140.0))
	_lvText = _make_text("LV " + str(lv), Vector2(294.0, 140.0))
	_timeText = _make_text(UiPersistence.format_time(time), Vector2(452.0, 140.0))
	_roomText = _make_text(UiPersistence.room_display_name(room), Vector2(140.0, 180.0))
	_saveText = _make_text(boot_.lang.get_string("ui.save.save", "Save"), Vector2(170.0, 240.0))
	_returnText = _make_text(boot_.lang.get_string("ui.save.return", "Return"), Vector2(350.0, 240.0))


func _build_state1(boot_ : GameBootstrap) -> void:
	# Other_10.gml state 1: the same four info lines, now yellow, and "File Saved." instead of Return.
	var info : SaveZone = boot_.save.info_general
	# Other_10.gml state 1: {color `yellow`} preset (gradient text colour), not a flat color_text.
	var prefix : String = UiStyle.MenuPrefix + "{color `yellow`}"

	# Other_10.gml:57: Lang_GetString("ui.save.name.empty") - the same "EMPTY" fallback as state 0.
	_nameText = _make_text(info.get_string(Flags.InfoName, boot_.lang.get_string("ui.save.name.empty", "EMPTY")), Vector2(140.0, 140.0), prefix)
	_lvText = _make_text("LV " + str(info.get_int(Flags.InfoLv, 0)), Vector2(294.0, 140.0), prefix)
	_timeText = _make_text(
		UiPersistence.format_time(info.get_int(Flags.InfoTime, 0)),
		Vector2(452.0, 140.0),
		prefix)
	_roomText = _make_text(
		UiPersistence.room_display_name(info.get_string(Flags.InfoRoom, "")),
		Vector2(140.0, 180.0),
		prefix)
	_saveText = _make_text(boot_.lang.get_string("ui.save.saved", "File Saved."), Vector2(170.0, 240.0), prefix)


func _destroy_texts() -> void:
	_destroy(_nameText)
	_destroy(_lvText)
	_destroy(_timeText)
	_destroy(_roomText)
	_destroy(_saveText)
	_destroy(_returnText)
	_nameText = null
	_lvText = null
	_timeText = null
	_roomText = null
	_saveText = null
	_returnText = null
