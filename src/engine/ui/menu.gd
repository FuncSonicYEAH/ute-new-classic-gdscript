class_name Menu
extends UiScreen
## Port of objects/menu (Create_0, Step_0, Other_10, Other_11 - Change Text Color -, Other_12 -
## Update Menu 0 Text Color -, Other_13 - Update Menu 1 Text Color -, Other_14, Other_15 - Update Menu
## 2 Text Color -, Alarm_0, Draw_0, Draw_64): the main menu of room_menu, including the
## CONTINUE / RESET / SETTINGS screen, the name picker and its confirmation page.
##
## Reference states: _menu 0 = main menu (its _mode 0 has no save, _mode 1 shows the save), 1 = name
## entry, 2 = "is this name correct?", 3 = fade-out then new game. The background sprite is drawn in
## room space (Draw_0) through _draw; everything else is GUI space and therefore lives on the UI
## layer. The name picker uses one instant text object whose 52 glyph instances are coloured one by
## one (TextTyper.set_glyph_color), standing in for the per-character text_single children that
## Other_13.gml writes color_text on through text_typer._list_inst.

## Scene entered after a new game is confirmed (reference room_goto_next from room_menu).
const FirstRoomScene : String = "res://src/game/rooms/room_area_0.tscn"

## Scene opened by Settings (reference room_goto(room_settings)).
const SettingsRoomScene : String = "res://src/game/rooms/room_settings.tscn"

## Reference alarm[0] / Fader_Fade duration for the new-game transition (240 frames).
const NewGameFadeSeconds : float = 240.0 / 60.0

## Reference Anim_Create duration for the confirmation name animation (270 frames).
const ConfirmNameSeconds : float = 270.0 / 60.0

## Reference instruction text of the no-save main menu.
const InstructionText : String = "{color_text `gray_light`} --- Instruction ---{space_y -1}&&{space_y 2}[Z or ENTER] - Confirm&[X or SHIFT] - Cancel&[C or CTRL] - Menu (In-game)&[F4] - Fullscreen&[Hold ESC] - Quit&When HP is 0, you lose."

## Reference Draw_64 copyright lines.
const CopyrightText : String = "UNDERTALE (C) TOBY FOX 2015-2019&UNDERTALE ENGINE " + GameMacros.EngineVersion + " BY TML"

var _menuState : int = 0
var _mode : int = 0
var _choice : int = 0
var _choiceNaming : int = 0
var _choiceLetter : int = 0
var _choiceCommand : int = 0
var _choiceConfirm : int = 0
var _confirmValid : bool = true
var _confirmTitle : String = "menu.confirm.title"
var _namingName : String = ""

var _texts : Array = []
var _instructionText : TextTyper = null
var _namePreview : TextTyper = null
var _confirmName : TextTyper = null
var _letters : TextTyper = null
var _beginText : TextTyper = null
var _settingsText : TextTyper = null
var _continueText : TextTyper = null
var _resetText : TextTyper = null
var _namingQuit : TextTyper = null
var _namingBackspace : TextTyper = null
var _namingDone : TextTyper = null
var _confirmNo : TextTyper = null
var _confirmYes : TextTyper = null
var _confirmNameX : float = 0.0
var _confirmNameY : float = 0.0
var _confirmNameScale : float = 2.0
var _confirmOffsetX : float = 0.0
var _confirmOffsetY : float = 0.0
var _confirmAngle : float = 0.0
## Reference _confirm_name_update: the jitter is refreshed every other frame.
var _confirmNameUpdate : bool = true
## Prefix + name handed to _confirmName; re-applied when the tween scale changes.
var _confirmNameText : String = ""
## Scale the current glyph layout was built at (see _update_confirm_name).
var _confirmNameLayoutScale : float = -1.0
var _fadeTimer : float = -1.0
var _newGameApplied : bool = false


## Step_0.gml's Continue error text for a save whose room does not exist.
static func unexisting_room_message(room_name : String) -> String:
	return "ERROR:\nAttempt to goto an unexisting room " + room_name


## Reference _menu.
func menu_state() -> int:
	return _menuState


## Reference _mode: 0 no save file, 1 info.json exists.
func mode() -> int:
	return _mode


## Reference _choice (main menu row).
func choice() -> int:
	return _choice


## Reference _choice_naming: 0 letter grid, 1 command row.
func choice_naming() -> int:
	return _choiceNaming


## Reference _choice_naming_letter (0..51).
func choice_letter() -> int:
	return _choiceLetter


## Reference _choice_naming_command: 0 Quit, 1 Backspace, 2 Done.
func choice_command() -> int:
	return _choiceCommand


## Reference _choice_confirm: 0 No, 1 Yes.
func choice_confirm() -> int:
	return _choiceConfirm


## Reference _confirm_valid: false for the reserved names.
func confirm_valid() -> bool:
	return _confirmValid


## Reference _confirm_title (localisation key).
func confirm_title() -> String:
	return _confirmTitle


## Reference _naming_name.
func naming_name() -> String:
	return _namingName


## Revealed glyphs of the single letter-grid typer (reference _list_inst of the letters).
func naming_letter_count() -> int:
	return _letters.glyph_count if _letters != null and is_instance_valid(_letters) else 0


## Per-glyph colour override of the letter grid; null = drawn with the typer colour.
func naming_letter_color(index : int) -> Variant:
	if _letters != null and is_instance_valid(_letters):
		return _letters.get_glyph_color(index)
	return null


## First text colour of a revealed instruction-text glyph, or null when out of range.
func instruction_glyph_color(index : int) -> Variant:
	var glyph : TextGlyph = null
	if _instructionText != null and is_instance_valid(_instructionText):
		glyph = _instructionText.get_glyph(index)
	if glyph != null and glyph.color_text.size() > 0:
		return glyph.color_text[0]
	return null


## Live value of the confirmation name tween (reference _confirm_name_scale).
func confirm_name_scale() -> float:
	return _confirmNameScale


## Glyph count of the confirmation-page name typer (0 once it has been cleared).
func confirm_name_glyph_count() -> int:
	return _confirmName.glyph_count if _confirmName != null and is_instance_valid(_confirmName) else 0


## Live top-left of the confirmation name (reference _confirm_name_x/_confirm_name_y).
func confirm_name_position() -> Vector2:
	return Vector2(_confirmNameX, _confirmNameY)


## Rotation applied to the confirming name (reference _confirm_name_angle, degrees).
func confirm_name_rotation() -> float:
	return _confirmName.rotation if _confirmName != null and is_instance_valid(_confirmName) else 0.0


func _on_init() -> void:
	var boot_ : GameBootstrap = boot
	_mode = 1 if boot_ != null and boot_.save.has_save("0") else 0
	_menuState = 0
	_choice = 0
	_namingName = ""
	_build_main_menu()


func _on_update(delta : float) -> void:
	var boot_ : GameBootstrap = boot
	if boot_ == null:
		return

	if _menuState == 3:
		# Other_10.gml _menu == 3 only starts the white fade; the name keeps animating in Draw_64.
		_update_new_game_fade(boot_, delta)
	else:
		var input : InputService = boot_.input
		match _menuState:
			0:
				_update_main_menu(boot_, input)
			1:
				_update_naming(boot_, input)
			2:
				_update_confirm(boot_, input)

	if _menuState == 2 or _menuState == 3:
		# Step_0.gml:204-210: random jitter on the shaking name, refreshed every other frame
		# (_confirm_name_update), in _menu 2 and 3 alike.
		if _confirmNameUpdate:
			_confirmOffsetX = randf_range(-1.0, 1.0)
			_confirmOffsetY = randf_range(-1.0, 1.0)
			_confirmAngle = randf_range(-1.0, 1.0)

		_confirmNameUpdate = not _confirmNameUpdate
		_update_confirm_name()

	_refresh_colors()

	# Draw_0.gml paints spr_bg_area_1 only while _menu == 0; the main-menu background must
	# disappear as soon as the menu enters naming / confirm / fade (_menu 1..3).
	queue_redraw()


func _draw_view(view : UiView) -> void:
	if _menuState == 0:
		# Draw_64.gml: grey two-line copyright, horizontally centred at 320.
		_draw_copyright(view)


func _draw() -> void:
	# Draw_0.gml: the save-file background is a room-space sprite at (0, -120), only in _mode 1.
	if _mode != 1 or _menuState != 0:
		return

	var frames : SpriteFrames = SpriteLibrary.frames("spr_bg_area_1")
	var texture : Texture2D = null
	if frames != null:
		texture = frames.get_frame_texture("default", 0)
	if texture != null:
		draw_texture(texture, Vector2(0.0, -120.0))


func _update_main_menu(boot_ : GameBootstrap, input : InputService) -> void:
	if _mode == 0:
		if input.is_pressed(UtInput.Down) and _choice < 1:
			_choice = 1
		elif input.is_pressed(UtInput.Up) and _choice > 0:
			_choice = 0
		elif input.is_pressed(UtInput.Confirm):
			if _choice == 0:
				_menuState = 1
				_build_naming(boot_)
			else:
				_go_to(SettingsRoomScene)
		return

	# _mode 1: two rows, Continue / Reset / Settings.
	if input.is_pressed(UtInput.Left) and _choice == 1:
		_choice = 0
	elif input.is_pressed(UtInput.Right) and _choice == 0:
		_choice = 1
	elif input.is_pressed(UtInput.Down) and _choice != 2:
		_choice = 2
	elif input.is_pressed(UtInput.Up) and _choice == 2:
		_choice = 0
	elif input.is_pressed(UtInput.Confirm):
		match _choice:
			0:
				if UiPersistence.load_game(boot_, "0"):
					var scene : String = UiPersistence.room_scene_path(boot_)
					if not scene.is_empty():
						_go_to(scene)
					else:
						# Step_0.gml: show_message("ERROR:\nAttempt to goto an unexisting room <name>").
						# The reference blocks on a native message box; OS.alert is its Godot counterpart
						# (a no-op in headless runs, where the error is still logged).
						var message : String = unexisting_room_message(boot_.save.static_general.get_string(Flags.StaticRoom, ""))
						push_error(message)
						if DisplayServer.get_name().to_lower() != "headless":
							OS.alert(message, "ERROR")
			1:
				_menuState = 2
				_namingName = boot_.save.info_general.get_string(Flags.InfoName, "???")
				if boot_.save.load_info():
					_namingName = boot_.save.info_general.get_string(Flags.InfoName, "???")
				# Step_0.gml's Reset branch does not touch _confirm_valid; it keeps the value
				# from Create_0 / the last name validation (Other_14.gml:56).
				_confirmTitle = "menu.confirm.title.reset"
				_build_confirm(boot_)
			2:
				_go_to(SettingsRoomScene)


func _update_naming(boot_ : GameBootstrap, input : InputService) -> void:
	if _choiceNaming == 0:
		# Step_0.gml: cursor over the 52 letters, with the reference wrap tables.
		if input.is_pressed(UtInput.Right) and _choiceLetter < 51:
			_choiceLetter += 1
		elif input.is_pressed(UtInput.Left) and _choiceLetter > 0:
			_choiceLetter -= 1
		elif input.is_pressed(UtInput.Up):
			if _choiceLetter <= 1:
				_choiceNaming = 1
				_choiceCommand = 0
			elif _choiceLetter >= 2 and _choiceLetter <= 4:
				_choiceNaming = 1
				_choiceCommand = 1
			elif _choiceLetter >= 5 and _choiceLetter <= 6:
				_choiceNaming = 1
				_choiceCommand = 2
			elif _choiceLetter >= 26 and _choiceLetter <= 30:
				_choiceLetter -= 5
			elif _choiceLetter == 31 or _choiceLetter == 32:
				_choiceLetter -= 12
			else:
				_choiceLetter -= 7
		elif input.is_pressed(UtInput.Down):
			if _choiceLetter >= 21 and _choiceLetter <= 25:
				_choiceLetter += 5
			elif _choiceLetter == 19 or _choiceLetter == 20:
				_choiceLetter += 12
			elif _choiceLetter == 45 or _choiceLetter == 46:
				_choiceNaming = 1
				_choiceCommand = 2
			elif _choiceLetter == 47 or _choiceLetter == 48:
				_choiceNaming = 1
				_choiceCommand = 0
			elif _choiceLetter >= 49:
				_choiceNaming = 1
				_choiceCommand = 1
			else:
				_choiceLetter += 7
		elif input.is_pressed(UtInput.Confirm):
			if _namingName.length() < 6:
				_namingName += _letter_at(_choiceLetter)
				_refresh_naming_text()
		elif input.is_pressed(UtInput.Cancel):
			_backspace()
		return

	# Command row: Quit / Backspace / Done.
	if input.is_pressed(UtInput.Right) and _choiceCommand < 2:
		_choiceCommand += 1
	elif input.is_pressed(UtInput.Left) and _choiceCommand > 0:
		_choiceCommand -= 1
	elif input.is_pressed(UtInput.Up):
		_choiceNaming = 0
		match _choiceCommand:
			0:
				_choiceLetter = 47
			1:
				_choiceLetter = 49
			_:
				_choiceLetter = 45
	elif input.is_pressed(UtInput.Down):
		_choiceNaming = 0
		match _choiceCommand:
			0:
				_choiceLetter = 0
			1:
				_choiceLetter = 2
			_:
				_choiceLetter = 5
	elif input.is_pressed(UtInput.Confirm):
		match _choiceCommand:
			0:
				_menuState = 0
				_build_main_menu()
			1:
				_backspace()
			_:
				if _namingName.length() > 0:
					_validate_name()
					_menuState = 2
					_build_confirm(boot_)
		return
	elif input.is_pressed(UtInput.Cancel):
		_backspace()


func _update_confirm(boot_ : GameBootstrap, input : InputService) -> void:
	if input.is_pressed(UtInput.Left) and _choiceConfirm > 0:
		_choiceConfirm = 0
	elif input.is_pressed(UtInput.Right) and _choiceConfirm < 1 and _confirmValid:
		_choiceConfirm = 1
	elif input.is_pressed(UtInput.Confirm):
		if _choiceConfirm == 0:
			_menuState = 1 if _mode == 0 else 0
			if _menuState == 1:
				_build_naming(boot_)
			else:
				_build_main_menu()
			return

		if _confirmValid:
			_menuState = 3
			_start_new_game_fade(boot_)


func _start_new_game_fade(boot_ : GameBootstrap) -> void:
	# Other_10.gml _menu == 3: white fade to full, alarm[0] = 240.
	# Other_10 destroys the title/No/Yes typers of _menu 2 but Draw_64 keeps drawing the name.
	_clear_texts(_confirmName)
	boot_.world.fader.color = UiStyle.White
	boot_.world.fader.alpha = 0.0
	boot_.anim.destroy(boot_.world.fader, "alpha")
	boot_.anim.tween(boot_.world.fader, "alpha", AnimTween.Linear, AnimEase.InOut, 0.0, 1.0, NewGameFadeSeconds)
	_fadeTimer = NewGameFadeSeconds
	_newGameApplied = false


func _update_new_game_fade(boot_ : GameBootstrap, delta : float) -> void:
	if _fadeTimer < 0.0:
		return

	_fadeTimer -= delta
	if _fadeTimer > 0.0:
		return

	_fadeTimer = -1.0

	# Alarm_0.gml: clear the save data, apply the initial record, set the name, fade back in.
	if not boot_.save.initial_data_factory.is_valid():
		boot_.save.initial_data_factory = Callable(boot_.player, "custom_initial_data")
	boot_.save.new_game("0")
	boot_.world.sync_seconds()
	boot_.player.set_player_name(_namingName)

	boot_.world.fader.color = UiStyle.Black
	boot_.world.fader.alpha = 1.0
	boot_.anim.destroy(boot_.world.fader, "alpha")
	boot_.anim.tween(boot_.world.fader, "alpha", AnimTween.Linear, AnimEase.InOut, 1.0, -1.0, 20.0 / 60.0)

	if not _newGameApplied:
		_newGameApplied = true
		_go_to(FirstRoomScene)


func _backspace() -> void:
	if _namingName.length() > 0:
		_namingName = _namingName.substr(0, _namingName.length() - 1)
		_refresh_naming_text()


static func _letter_at(index : int) -> String:
	# 0..25 = A..Z, 26..51 = a..z (Create/Step order of the reference letters object).
	if index < 26:
		return char(65 + index)
	return char(97 + (index - 26))


## Font of a locale font group ("dialog", "menu", "battle"), from font.<group>.0.
static func _group_font(boot_ : GameBootstrap, group : String) -> Variant:
	var key : String = boot_.lang.get_string("font." + group + ".0")
	return boot_.lang.get_font(key) if key.length() > 0 else null


func _validate_name() -> void:
	# Other_14.gml: reserved names map to a specific title; some are also invalid.
	var key : String = _namingName.to_lower()
	var valid : bool = true
	match key:
		"aaaaaa":
			_confirmTitle = "menu.confirm.title.aaaaaa"
			valid = true
		"alphys":
			_confirmTitle = "menu.confirm.title.alphys"
			valid = false
		"alphy":
			_confirmTitle = "menu.confirm.title.alphy"
			valid = true
		"asgore":
			_confirmTitle = "menu.confirm.title.asgore"
			valid = false
		"toriel":
			_confirmTitle = "menu.confirm.title.toriel"
			valid = false
		"asriel":
			_confirmTitle = "menu.confirm.title.asriel"
			valid = false
		"flowey":
			_confirmTitle = "menu.confirm.title.flowey"
			valid = false
		"sans":
			_confirmTitle = "menu.confirm.title.sans"
			valid = false
		"papyru":
			_confirmTitle = "menu.confirm.title.papyru"
			valid = true
		"undyne":
			_confirmTitle = "menu.confirm.title.undyne"
			valid = false
		"mtt", "metta", "mett":
			_confirmTitle = "menu.confirm.title.mtt"
			valid = true
		"chara":
			_confirmTitle = "menu.confirm.title.chara"
			valid = true
		_:
			_confirmTitle = "menu.confirm.title"
			valid = true
	_confirmValid = valid


func _build_main_menu() -> void:
	var boot_ : GameBootstrap = boot
	if boot_ == null:
		return

	_mode = 1 if boot_.save.has_save("0") else 0
	_clear_texts()

	if _mode == 0:
		# Other_10.gml mode 0: fixed English instruction text plus Begin Game / Settings.
		_instructionText = _make_text(InstructionText, Vector2(170.0, 40.0))
		_texts.append(_instructionText)
		_beginText = _make_text("Begin Game", Vector2(170.0, 344.0))
		_settingsText = _make_text("Settings", Vector2(170.0, 384.0))
		_texts.append(_beginText)
		_texts.append(_settingsText)
		_refresh_main_colors()
		return

	# mode 1: info.json holds name / LV / time / room.
	boot_.save.load_info()
	var info : SaveZone = boot_.save.info_general
	var frames : int = info.get_int(Flags.InfoTime, 0)
	var minute : int = frames / 60
	var second : int = frames % 60

	_texts.append(_make_text(
		info.get_string(Flags.InfoName, boot_.lang.get_string("ui.save.name.empty", "EMPTY")),
		Vector2(140.0, 124.0)))
	_texts.append(_make_text("LV " + str(info.get_int(Flags.InfoLv, 0)), Vector2(308.0, 124.0)))
	_texts.append(_make_text(
		str(minute) + ":" + ("0" if second < 10 else "") + str(second),
		Vector2(452.0, 124.0)))
	_texts.append(_make_text(
		UiPersistence.room_display_name(info.get_string(Flags.InfoRoom, "")),
		Vector2(140.0, 160.0)))

	_continueText = _make_text(boot_.lang.get_string("menu.continue", "Continue"), Vector2(170.0, 210.0))
	_resetText = _make_text(boot_.lang.get_string("menu.reset", "Reset"), Vector2(390.0, 210.0))
	_settingsText = _make_text(boot_.lang.get_string("menu.settings", "Settings"), Vector2(264.0, 250.0))
	_texts.append(_continueText)
	_texts.append(_resetText)
	_texts.append(_settingsText)
	_refresh_main_colors()


func _build_naming(boot_ : GameBootstrap) -> void:
	_clear_texts()
	# Other_10.gml _menu == 1 does not touch _choice_naming / _choice_naming_command: both
	# cursors keep their last position (Create_0.gml:26-28 initialises them once).

	_texts.append(_make_text(
		boot_.lang.get_string("menu.naming.title", "Name the fallen human."),
		Vector2(180.0, 60.0)))
	# Other_10.gml _menu == 1: one instant typer at (120, 152) carries both cases. space_x 24
	# sets the letter step, space_y -2 the row step, and the {space_y -7}&&{space_y -2} pair
	# opens the gap between the uppercase and lowercase rows. TextTyper lays every newline out
	# on GameMaker's reference string_height (16 px), so the reference tokens give the reference
	# pitch (28 px rows, 36 px gap) for any locale font size. Only space_x adapts: the column
	# pitch stays 30 px at scale 1 (60 px on screen) whatever the font's advance is.
	var dialogFont : Variant = _group_font(boot_, "dialog")
	if dialogFont == null:
		dialogFont = _group_font(boot_, "menu")
	var letterAdvance : int = FontMetrics.advance(dialogFont, "A") if dialogFont != null else 6
	var letterSpaceX : int = 30 - letterAdvance
	_letters = _make_text(
		"ABCDEFG&HIJKLMN&OPQRSTU&VWXYZ{space_y -7}&&{space_y -2}abcdefg&hijklmn&opqrstu&vwxyz",
		Vector2(120.0, 152.0),
		UiStyle.MenuPrefix + "{font 0}{effect 0}{space_x %d}{space_y -2}" % letterSpaceX)
	_texts.append(_letters)

	_namingQuit = _make_text(boot_.lang.get_string("menu.naming.quit", "Quit"), Vector2(120.0, 400.0))
	_namingBackspace = _make_text(boot_.lang.get_string("menu.naming.backspace", "Backspace"), Vector2(240.0, 400.0))
	_namingDone = _make_text(boot_.lang.get_string("menu.naming.done", "Done"), Vector2(440.0, 400.0))
	_texts.append(_namingQuit)
	_texts.append(_namingBackspace)
	_texts.append(_namingDone)

	# Draw_64.gml: the typed name preview at (280, 110).
	_namePreview = _make_text(_namingName, Vector2(280.0, 110.0))
	_texts.append(_namePreview)
	_refresh_naming_text()
	_refresh_naming_colors()


func _build_confirm(boot_ : GameBootstrap) -> void:
	_clear_texts()
	_choiceConfirm = 0

	_texts.append(_make_text(boot_.lang.get_string(_confirmTitle, "Is this name correct?"), Vector2(180.0, 60.0)))
	_confirmNo = _make_text("No", Vector2(146.0, 400.0))
	_confirmYes = _make_text("Yes", Vector2(460.0, 400.0))
	_texts.append(_confirmNo)
	_texts.append(_confirmYes)

	_confirmNameScale = 2.0
	# Draw_64.gml:20 draws the name with draw_text_transformed(..., _confirm_name_scale), so the
	# glyphs have to be re-laid out whenever that scale moves; the prefix therefore carries no
	# scale token and _update_confirm_name drives TextTyper.scale_x/scale_y directly.
	var prefix : String = UiStyle.MenuPrefix.replace("{scale 2}", "")
	_confirmNameText = prefix + _namingName
	_confirmNameLayoutScale = -1.0
	_confirmName = _make_text(_namingName, Vector2(_confirmNameX, _confirmNameY), prefix)
	_texts.append(_confirmName)
	_update_confirm_name()

	# Other_10.gml:120-125 _menu == 2: three 270-frame Anim_Create calls; (start, change) pairs are
	# (280, -80), (110, 120) and (2, 5), i.e. the name drifts to (200, 230) while growing to 7x.
	# AnimService.tween takes a delta ("change") and exposes no start setter, so the tween start
	# values are written here (the scale change is 5.0 - 2.0 = 3.0, reaching 5x).
	boot_.anim.destroy(self, "_confirmNameX")
	boot_.anim.destroy(self, "_confirmNameY")
	boot_.anim.destroy(self, "_confirmNameScale")
	boot_.anim.tween(self, "_confirmNameX", AnimTween.Linear, AnimEase.In, 280.0, -80.0, ConfirmNameSeconds)
	boot_.anim.tween(self, "_confirmNameY", AnimTween.Linear, AnimEase.In, 110.0, 120.0, ConfirmNameSeconds)
	boot_.anim.tween(self, "_confirmNameScale", AnimTween.Linear, AnimEase.In, 2.0, 5.0 - 2.0, ConfirmNameSeconds)
	_refresh_confirm_colors()


## Draw_64.gml:20 draws the name with draw_text_transformed(..., _confirm_name_scale) plus the
## jitter from Step_0.gml:206-208. TextTyper bakes its scale into the glyph layout, so the string is
## re-laid out whenever the tween moves the scale.
func _update_confirm_name() -> void:
	if _confirmName == null or not is_instance_valid(_confirmName):
		return

	_confirmName.scale_x = _confirmNameScale
	_confirmName.scale_y = _confirmNameScale
	if absf(_confirmNameScale - _confirmNameLayoutScale) > 0.0001:
		_confirmName.text_value = _confirmNameText
		_confirmName.finish()
		_confirmNameLayoutScale = _confirmNameScale

	_confirmName.position = Vector2(_confirmNameX + _confirmOffsetX, _confirmNameY + _confirmOffsetY)
	# Draw_64.gml:20 draw_text_transformed rotates the whole name around the draw origin;
	# glyphs draw with their local angle, so the rotation belongs on the node, not baked per glyph.
	_confirmName.angle = 0.0
	_confirmName.rotation = deg_to_rad(_confirmAngle)


func _refresh_naming_text() -> void:
	if _namePreview != null and is_instance_valid(_namePreview):
		_namePreview.text_value = UiStyle.MenuPrefix + _namingName


# ------------------------------------------------------------- colouring

func _refresh_colors() -> void:
	match _menuState:
		0:
			_refresh_main_colors()
		1:
			_refresh_naming_colors()
		2:
			_refresh_confirm_colors()


func _refresh_main_colors() -> void:
	if _mode == 0:
		_set_color(_beginText, UiStyle.Yellow if _choice == 0 else UiStyle.White)
		_set_color(_settingsText, UiStyle.Yellow if _choice == 1 else UiStyle.White)
		return

	# Other_12.gml _mode == 1 branch: override_color_text on the three command typers.
	_set_color(_continueText, UiStyle.Yellow if _choice == 0 else UiStyle.White)
	_set_color(_resetText, UiStyle.Yellow if _choice == 1 else UiStyle.White)
	_set_color(_settingsText, UiStyle.Yellow if _choice == 2 else UiStyle.White)


func _refresh_naming_colors() -> void:
	# Other_13.gml: everything white first, then the selected glyph or command yellow.
	_set_color(_letters, UiStyle.White)
	if _letters != null and is_instance_valid(_letters):
		_letters.clear_glyph_colors()
	_set_color(_namingQuit, UiStyle.White)
	_set_color(_namingBackspace, UiStyle.White)
	_set_color(_namingDone, UiStyle.White)

	if _choiceNaming == 0:
		if _letters != null and is_instance_valid(_letters):
			_letters.set_glyph_color(_choiceLetter, UiStyle.Yellow)
		return

	match _choiceCommand:
		0:
			_set_color(_namingQuit, UiStyle.Yellow)
		1:
			_set_color(_namingBackspace, UiStyle.Yellow)
		_:
			_set_color(_namingDone, UiStyle.Yellow)


func _refresh_confirm_colors() -> void:
	# Other_15.gml: Yes stays dark grey while the name is one of the reserved ones.
	_set_color(_confirmNo, UiStyle.Yellow if _choiceConfirm == 0 else UiStyle.White)
	_set_color(_confirmYes, (UiStyle.Yellow if _choiceConfirm == 1 else UiStyle.White) if _confirmValid else UiStyle.DarkGray)


func _set_color(typer : TextTyper, color : Color) -> void:
	if typer == null or not is_instance_valid(typer):
		return
	for i : int in range(typer.override_color_text.size()):
		typer.override_color_text[i] = color
	typer.override_color_text_enabled = true


func _draw_copyright(view : UiView) -> void:
	# Draw_64.gml: draw_set_font(font_crypt_of_tomorrow); draw_set_halign(fa_center);
	# draw_set_valign(fa_bottom); draw_set_color(c_gray);
	# draw_text_transformed(320, 476, "UNDERTALE (C) ... BY TML", 2, 2, 0)
	GameFonts.draw_crypt(view, CopyrightText, Vector2(320.0, 476.0), GameFonts.FontAlignX.Center,
		GameFonts.FontAlignY.Bottom, UiStyle.Gray)


func _clear_texts(keep : TextTyper = null) -> void:
	for item : Variant in _texts:
		if item == null or not is_instance_valid(item) or item == keep:
			continue
		_destroy(item as Node)

	_texts.clear()
	if keep != null:
		_texts.append(keep)

	_namePreview = null
	if keep == null:
		_confirmName = null
		_confirmNameText = ""
		_confirmNameLayoutScale = -1.0

	_letters = null
	_beginText = null
	_settingsText = null
	_continueText = null
	_resetText = null
	_namingQuit = null
	_namingBackspace = null
	_namingDone = null
	_confirmNo = null
	_confirmYes = null
	_instructionText = null


func _go_to(scene_path : String) -> void:
	var boot_ : GameBootstrap = boot
	if boot_ != null:
		boot_.world.change_room(scene_path)
