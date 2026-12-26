class_name UiMenu
extends UiScreen
## Port of objects/ui_menu (Create_0, Step_0, Other_10, Draw_64, CleanUp_0): the in-game
## ITEM / STAT / CELL menu opened with the Menu key.
##
## Menu states match the reference: 0 main menu, 1 item list, 2 item command row, 3 stat page,
## 4 cell page, -1 "a dialog box appeared, close once it ends". Battle menus are not part of this
## object in the reference either (char_player switches to battle_menu_* there), so the port only
## guards with PlayerService.is_in_battle when opening.

## Reference status frame, offset by 270 when the dialog box would cover the player.
static var StatusFrame : Rect2 = Rect2(32.0, 52.0, 142.0, 110.0)

## Reference command frame under the status panel.
static var CommandFrame : Rect2 = Rect2(32.0, 168.0, 142.0, 148.0)

## Right-hand panel rectangles per submenu (item/commands, stat, phone).
static var ItemFrame : Rect2 = Rect2(188.0, 52.0, 346.0, 362.0)
static var StatFrame : Rect2 = Rect2(188.0, 52.0, 346.0, 418.0)
static var PhoneFrame : Rect2 = Rect2(188.0, 52.0, 346.0, 270.0)

var _menuState : int = 0
var _choice : int = 0
var _choiceItem : int = 0
var _choiceOperate : int = 0
var _choicePhone : int = 0
var _isTop : bool = false

var _texts : Array = []

var _statLeft : TextTyper = null
var _statRight : TextTyper = null
var _nameText : TextTyper = null
var _menuText : TextTyper = null
var _itemListText : TextTyper = null
var _itemUseText : TextTyper = null
var _itemInfoText : TextTyper = null
var _itemDropText : TextTyper = null
var _phoneText : TextTyper = null
# The world opens ui_menu from CharPlayer's physics step on the Menu-key edge; the reference
# instance does not run its own Step until the following frame, when that edge is gone. In the
# port the menu is added to the tree during physics and would see the same press in the idle
# frame of the same iteration (closing itself immediately), so skip input on the opening frame.
var _skipInputFrame : bool = true
var _closed : bool = false


## Reference _menu: 0 main menu, 1 item list, 2 item command row, 3 stat page, 4 cell page,
## -1 "a dialog box appeared, close once it ends".
var menu_state : int:
	get:
		return _menuState


## Reference _choice (main menu row).
func choice() -> int:
	return _choice


## Reference _choice_item (item list row).
func choice_item() -> int:
	return _choiceItem


## Reference _choice_item_operate (USE / INFO / DROP).
func choice_operate() -> int:
	return _choiceOperate


## Reference _choice_phone (cell row).
func choice_phone() -> int:
	return _choicePhone


## Reference _top: status frame is pushed down when the player stands low on screen.
func is_top() -> bool:
	return _isTop


## True while the menu is alive.
var is_open : bool:
	get:
		return not _closed and is_inside_tree()


## Reference instance_create of ui_menu; an open menu is reused.
static func open(boot : GameBootstrap = null) -> UiMenu:
	if boot == null:
		boot = GameBootstrap.instance
	if boot == null:
		return null

	if boot.player.is_in_battle:
		# TODO(battle): the reference switches to battle_menu_* when a battle is running.
		return null

	var existing : UiMenu = boot.world.ui_layer.get_node_or_null("UiMenu") as UiMenu
	if existing != null and existing.is_open:
		return existing

	var menu : UiMenu = UiMenu.new()
	menu.name = "UiMenu"
	boot.world.ui_layer.add_child(menu)
	return menu


## Left stat column text typer (MenuState 3); exposed for layout checks.
func stat_left() -> TextTyper:
	return _statLeft if _statLeft != null and is_instance_valid(_statLeft) else null


## Right stat column text typer (MenuState 3); exposed for layout checks.
func stat_right() -> TextTyper:
	return _statRight if _statRight != null and is_instance_valid(_statRight) else null


## Player name text typer (Create_0.gml _inst_name); kept while a dialog forces _menu = -1.
func name_text() -> TextTyper:
	return _nameText if _nameText != null and is_instance_valid(_nameText) else null


## ITEM/STAT list text typer (Create_0.gml _inst_menu); kept while a dialog forces _menu = -1.
func menu_text() -> TextTyper:
	return _menuText if _menuText != null and is_instance_valid(_menuText) else null


## Item list text typer (Other_10.gml _inst_item; created for _menu == 1 and kept in 2).
func item_list_text() -> TextTyper:
	return _itemListText if _itemListText != null and is_instance_valid(_itemListText) else null


## Item command text typer (Other_10.gml _inst_item_use; created for _menu == 1 and kept in 2).
func item_use_text() -> TextTyper:
	return _itemUseText if _itemUseText != null and is_instance_valid(_itemUseText) else null


## Item command text typer (Other_10.gml _inst_item_info; created for _menu == 1 and kept in 2).
func item_info_text() -> TextTyper:
	return _itemInfoText if _itemInfoText != null and is_instance_valid(_itemInfoText) else null


## Item command text typer (Other_10.gml _inst_item_drop; created for _menu == 1 and kept in 2).
func item_drop_text() -> TextTyper:
	return _itemDropText if _itemDropText != null and is_instance_valid(_itemDropText) else null


## Cell list text typer (Other_10.gml _inst_phone; exists only while _menu == 4).
func phone_list_text() -> TextTyper:
	return _phoneText if _phoneText != null and is_instance_valid(_phoneText) else null


func _on_init() -> void:
	_isTop = _is_player_low()

	# Create_0.gml: char_player._moveable_menu = false
	var player : CharPlayer = _find_player()
	if player != null:
		player.moveable_menu = false

	_menuState = 0
	_rebuild(boot)
	var boot_ : GameBootstrap = boot
	if boot_ != null:
		boot_.audio.play_sound("snd_menu_switch")


func _on_update(_delta : float) -> void:
	var boot_ : GameBootstrap = boot
	if boot_ == null or _closed:
		return

	# The reference creates ui_menu from char_player's Step event and only runs its own Step_0
	# on a later frame; in Godot the node is added during physics and would see the opening C
	# press (just_pressed) in the idle frame of the same iteration and close itself at once.
	if _skipInputFrame:
		_skipInputFrame = false
		return

	var input : InputService = boot_.input
	var dialog : UiDialog = UiDialog.active

	if dialog != null and is_instance_valid(dialog) and dialog.is_open:
		# Step_0.gml: a dialog box forces _menu = -1 and the menu closes once it is gone.
		if _menuState != -1:
			_menuState = -1
			_rebuild(boot_)
		return

	if _menuState == -1:
		close()
		return

	var items : ItemInventory = boot_.items.get_inventory_items()
	var itemCount : int = items.get_count() if items != null else 0
	var phones : ItemInventory = boot_.items.get_inventory_phones()
	var phoneCount : int = phones.get_count() if phones != null else 0

	match _menuState:
		0:
			_main_menu(boot_, input, itemCount, phoneCount)
		1:
			_item_list(boot_, input, itemCount)
		2:
			_item_commands(boot_, input, itemCount)
		3:
			if input.is_pressed(UtInput.Cancel):
				_menuState = 0
				_rebuild(boot_)
		4:
			_phone_list(boot_, input, phoneCount)


## Destroys the menu (reference instance_destroy).
func close() -> void:
	if _closed:
		return
	_closed = true
	queue_free()


func _draw_view(view : UiView) -> void:
	var offset : float = 270.0 if _isTop else 0.0

	# Draw_64.gml: status frame, command frame and the submenu panel.
	view.draw_frame(Rect2(StatusFrame.position + Vector2(0.0, offset), StatusFrame.size))
	view.draw_frame(CommandFrame)

	# Draw_64.gml: draw_set_font(font_crypt_of_tomorrow); draw_set_color(c_white);
	# draw_text_ext_transformed(46, 100, "LV ..\nHP ..\nG ..", 9, -1, 2, 2, 0)
	var boot_ : GameBootstrap = GameBootstrap.instance
	var player : PlayerService = boot_.player if boot_ != null else null
	if player != null:
		GameFonts.draw_crypt(view,
			"LV  %d&HP  %d/%d&G   %d" % [player.lv, player.hp, player.hp_max, player.gold],
			Vector2(46.0, 100.0 + offset), GameFonts.FontAlignX.Left, GameFonts.FontAlignY.Top, UiStyle.White, 1.0,
			GameFonts.CryptLineSep)

	if _menuState == 1 or _menuState == 2:
		view.draw_frame(ItemFrame)
	elif _menuState == 3:
		view.draw_frame(StatFrame)
	elif _menuState == 4:
		view.draw_frame(PhoneFrame)

	match _menuState:
		0:
			view.draw_soul(Vector2(65.0, 205.0 + 36.0 * _choice))
		1:
			view.draw_soul(Vector2(217.0, 97.0 + 32.0 * _choiceItem))
		2:
			var soulX : float = 217.0
			if _choiceOperate == 1:
				soulX = 313.0
			elif _choiceOperate != 0:
				soulX = 427.0
			view.draw_soul(Vector2(soulX, 377.0))
		4:
			view.draw_soul(Vector2(217.0, 97.0 + 32.0 * _choicePhone))


func _exit_tree() -> void:
	_clear_texts()

	if _view != null and is_instance_valid(_view) and not _view.is_queued_for_deletion():
		_view.queue_free()
	_created = false

	var player : CharPlayer = _find_player()
	if player != null:
		# CleanUp_0.gml: char_player._moveable_menu = true
		player.moveable_menu = true
		player.swallow_confirm_until_release()


func _main_menu(boot_ : GameBootstrap, input : InputService, itemCount : int, phoneCount : int) -> void:
	var last : int = 2 if phoneCount > 0 else 1
	if input.is_pressed(UtInput.Up) and _choice > 0:
		_choice -= 1
		boot_.audio.play_sound("snd_menu_switch")
	elif input.is_pressed(UtInput.Down) and _choice < last:
		_choice += 1
		boot_.audio.play_sound("snd_menu_switch")
	elif input.is_pressed(UtInput.Confirm):
		match _choice:
			0:
				if itemCount <= 0:
					return
				_menuState = 1
			1:
				_menuState = 3
			2:
				if phoneCount <= 0:
					return
				_menuState = 4
			_:
				return

		boot_.audio.play_sound("snd_menu_confirm")
		_rebuild(boot_)
		return
	elif input.is_pressed(UtInput.Menu) or input.is_pressed(UtInput.Cancel):
		close()


func _item_list(boot_ : GameBootstrap, input : InputService, itemCount : int) -> void:
	if input.is_pressed(UtInput.Up) and _choiceItem > 0:
		_choiceItem -= 1
		boot_.audio.play_sound("snd_menu_switch")
	elif input.is_pressed(UtInput.Down) and _choiceItem < itemCount - 1:
		_choiceItem += 1
		boot_.audio.play_sound("snd_menu_switch")
	elif input.is_pressed(UtInput.Confirm):
		_menuState = 2
		boot_.audio.play_sound("snd_menu_confirm")
		_rebuild(boot_)
	elif input.is_pressed(UtInput.Cancel):
		_menuState = 0
		_rebuild(boot_)


func _item_commands(boot_ : GameBootstrap, input : InputService, itemCount : int) -> void:
	if input.is_pressed(UtInput.Left) and _choiceOperate > 0:
		_choiceOperate -= 1
		boot_.audio.play_sound("snd_menu_switch")
	elif input.is_pressed(UtInput.Right) and _choiceOperate < 2:
		_choiceOperate += 1
		boot_.audio.play_sound("snd_menu_switch")
	elif input.is_pressed(UtInput.Confirm):
		# Step_0.gml:79-95: the command closes the menu first (_menu = -1; event_user(0)), then
		# the item callback runs (it may open a dialog) and the confirm sound plays.
		_menuState = -1
		_rebuild(boot_)

		var items : ItemInventory = boot_.items.get_inventory_items()
		if items != null and _choiceItem < itemCount:
			match _choiceOperate:
				0:
					items.invoke_item_use(_choiceItem)
				1:
					items.invoke_item_info(_choiceItem)
				_:
					items.invoke_item_drop(_choiceItem)

		boot_.audio.play_sound("snd_menu_confirm")
	elif input.is_pressed(UtInput.Cancel):
		_menuState = 1
		_rebuild(boot_)


func _phone_list(boot_ : GameBootstrap, input : InputService, phoneCount : int) -> void:
	if input.is_pressed(UtInput.Up) and _choicePhone > 0:
		_choicePhone -= 1
		boot_.audio.play_sound("snd_menu_switch")
	elif input.is_pressed(UtInput.Down) and _choicePhone < phoneCount - 1:
		_choicePhone += 1
		boot_.audio.play_sound("snd_menu_switch")
	elif input.is_pressed(UtInput.Confirm):
		var phones : ItemInventory = boot_.items.get_inventory_phones()
		if phones != null:
			phones.invoke_item_use(_choicePhone)
		_menuState = -1
		_rebuild(boot_)
		boot_.audio.play_sound("snd_menu_confirm")
	elif input.is_pressed(UtInput.Cancel):
		_menuState = 0
		_rebuild(boot_)


func _rebuild(boot_ : GameBootstrap) -> void:
	if boot_ == null:
		boot_ = boot
	if boot_ == null:
		return

	var offset : float = 270.0 if _isTop else 0.0
	# Create_0.gml: _inst_name and _inst_menu exist from the moment ui_menu starts and are never
	# destroyed; Other_10.gml only destroys _inst_item*/_inst_stat_*/_inst_phone on state
	# changes, so the name and the ITEM/STAT[/CELL] header stay on screen while a dialog forces
	# _menu = -1.
	if not _alive(_nameText):
		_nameText = _make_text(boot_.player.get_player_name(), Vector2(46.0, 60.0 + offset))
		_texts.append(_nameText)

	var items : ItemInventory = boot_.items.get_inventory_items()
	var hasItem : bool = (items.get_count() if items != null else 0) > 0
	var phones : ItemInventory = boot_.items.get_inventory_phones()
	var hasPhone : bool = (phones.get_count() if phones != null else 0) > 0

	if not _alive(_menuText):
		var menuText : String = "{space_y 2}"
		if not hasItem:
			menuText += "{color_text `gray`}"
		menuText += boot_.lang.get_string("ui.menu.item", "ITEM")
		if not hasItem:
			menuText += "{color_text `white`}"
		menuText += "&" + boot_.lang.get_string("ui.menu.stat", "STAT")
		if hasPhone:
			menuText += "&" + boot_.lang.get_string("ui.menu.phone", "CELL")
		_menuText = _make_text(menuText, Vector2(84.0, 188.0))
		_texts.append(_menuText)

	# Other_10.gml:1-40: the item list and the USE / INFO / DROP row are created the first
	# time _menu == 1, kept in the command state (2) and only destroyed when _menu is neither
	# 1 nor 2 ("if(_menu != 2)"), so 1 -> 2 reuses the very same four text instances.
	if _menuState == 1:
		if not _alive(_itemListText):
			_build_item_list_text(items)
		if not _alive(_itemUseText):
			_itemUseText = _make_text(boot_.lang.get_string("ui.menu.item.use", "USE"), Vector2(232.0, 360.0))
			_texts.append(_itemUseText)
		if not _alive(_itemInfoText):
			# objects/ui_menu/Other_10.gml: 188+6+134 = 328 and 188+6+248 = 442.
			_itemInfoText = _make_text(boot_.lang.get_string("ui.menu.item.info", "INFO"), Vector2(328.0, 360.0))
			_texts.append(_itemInfoText)
		if not _alive(_itemDropText):
			_itemDropText = _make_text(boot_.lang.get_string("ui.menu.item.drop", "DROP"), Vector2(442.0, 360.0))
			_texts.append(_itemDropText)
	elif _menuState != 2:
		_itemListText = _drop_text(_itemListText)
		_itemUseText = _drop_text(_itemUseText)
		_itemInfoText = _drop_text(_itemInfoText)
		_itemDropText = _drop_text(_itemDropText)

	# Other_10.gml:42-74: the two STAT columns exist only while _menu == 3.
	if _menuState == 3:
		if not _alive(_statLeft):
			_build_stat_left(boot_)
		if not _alive(_statRight):
			_build_stat_right(boot_)
	else:
		_statLeft = _drop_text(_statLeft)
		_statRight = _drop_text(_statRight)

	# Other_10.gml:76-92: the cell list exists only while _menu == 4.
	if _menuState == 4:
		if not _alive(_phoneText):
			_build_phone_panel(phones)
	else:
		_phoneText = _drop_text(_phoneText)

	_redraw()


static func _alive(typer : TextTyper) -> bool:
	return typer != null and is_instance_valid(typer)


## Destroys one state-owned text typer (reference instance_destroy) and clears its slot.
func _drop_text(typer : TextTyper) -> TextTyper:
	if typer == null:
		return null
	_texts.erase(typer)
	_destroy(typer)
	return null


func _build_item_list_text(items : ItemInventory) -> void:
	var list : String = ""
	var count : int = items.get_count() if items != null else 0
	for slot : int in range(count):
		list += items.get_item_name(slot) + "&"
	_itemListText = _make_text(list, Vector2(232.0, 80.0))
	_texts.append(_itemListText)


func _build_stat_left(boot_ : GameBootstrap) -> void:
	var player : PlayerService = boot_.player
	var items : ItemService = boot_.items
	var text : String = ""
	text += "{define `NAME` `" + player.get_player_name() + "`}"
	text += "{define `LV` %d}" % player.lv
	text += "{define `HP` %d}" % player.hp
	text += "{define `HP_MAX` %d}" % player.hp_max
	# Other_10.gml: ATK/DEF use Player_GetAtk()/Player_GetDef() (base stats), not the totals.
	text += "{define `ATK` %d}" % player.atk
	text += "{define `ATK_ITEM` %d}" % player.atk_item
	text += "{define `DEF` %d}" % player.def
	text += "{define `DEF_ITEM` %d}" % player.def_item
	text += "{define `WEAPON` `" + items.get_type_manager().get_name_or_fallback(player.item_weapon) + "`}"
	text += "{define `ARMOR` `" + items.get_type_manager().get_name_or_fallback(player.item_armor) + "`}"
	text += "{define `GOLD` %d}" % player.gold
	text += boot_.lang.get_string("ui.menu.stat.0", "")
	_statLeft = _make_text(text, Vector2(216.0, 84.0))
	_texts.append(_statLeft)


func _build_stat_right(boot_ : GameBootstrap) -> void:
	var player : PlayerService = boot_.player
	var next : int = PlayerService.get_lv_exp(player.lv + 1)
	var second : String = ""
	second += "{define `EXP` %d}" % player.exp_points
	if next != -1:
		second += "{define `EXP_NEXT` %d}" % (next - player.exp_points)
	else:
		second += "{define `EXP_NEXT` `N/A`}"

	var secondTemplate : String = ""
	secondTemplate += boot_.lang.get_string("ui.menu.stat.1", "")
	if player.kills > 0:
		secondTemplate += "{define `KILLS` %d}" % player.kills
		secondTemplate += boot_.lang.get_string("ui.menu.stat.2", "")
	second += secondTemplate
	_statRight = _make_text(second, Vector2(384.0, 240.0))
	_texts.append(_statRight)


func _build_phone_panel(phones : ItemInventory) -> void:
	var list : String = ""
	var count : int = phones.get_count() if phones != null else 0
	for slot : int in range(count):
		list += phones.get_item_name(slot) + "&"
	_phoneText = _make_text(list, Vector2(232.0, 80.0))
	_texts.append(_phoneText)


func _clear_texts() -> void:
	_statLeft = null
	_statRight = null
	_nameText = null
	_menuText = null
	_itemListText = null
	_itemUseText = null
	_itemInfoText = null
	_itemDropText = null
	_phoneText = null

	for item : Variant in _texts:
		if item == null or not is_instance_valid(item):
			continue
		_destroy(item as Node)

	_texts.clear()
