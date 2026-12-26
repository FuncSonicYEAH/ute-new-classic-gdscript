class_name UiBox
extends UiScreen
## Port of objects/ui_box (Create_0, Step_0, Other_10, Other_11, Draw_0 - empty in the
## reference -, Draw_64, CleanUp_0): the INVENTORY / BOX transfer screen used by char_box.

## Reference Draw_64 frame: outer (16,16,610,450) with a 6 px black inset.
static var Frame : Rect2 = Rect2(16.0, 16.0, 610.0, 450.0)

## Box slot queried with ItemService.get_inventory_boxes(index) (Create_0 box_slot = 0).
var boxSlot : int = 0

var _state : int = -1
var _choiceMode : int = 0
var _choiceItem : int = 0

var _titleItems : TextTyper = null
var _titleBox : TextTyper = null
var _finish : TextTyper = null
var _itemList : TextTyper = null
var _boxList : TextTyper = null
var _closed : bool = false


## Reference _state: -1 waits for ui_dialog, 0 is the live transfer screen.
func state() -> int:
	return _state


## Reference _choice_mode: 0 = left column (items), 1 = right column (box).
func choice_mode() -> int:
	return _choiceMode


## Reference _choice_item: row cursor inside the active column.
func choice_item() -> int:
	return _choiceItem


## True while the screen is alive.
var is_open : bool:
	get:
		return not _closed and is_inside_tree()


## Reference instance_create of ui_box; an open screen is reused.
static func open(boot : GameBootstrap = null) -> UiBox:
	if boot == null:
		boot = GameBootstrap.instance
	if boot == null:
		return null

	var existing : UiBox = boot.world.ui_layer.get_node_or_null("UiBox") as UiBox
	if existing != null and existing.is_open:
		return existing

	var screen : UiBox = UiBox.new()
	screen.name = "UiBox"
	boot.world.ui_layer.add_child(screen)
	return screen


func _on_init() -> void:
	# Create_0.gml: char_player._moveable_box = false
	var player : CharPlayer = _find_player()
	if player != null:
		player.moveable_box = false


func _on_update(_delta : float) -> void:
	var boot_ : GameBootstrap = boot
	if boot_ == null or _closed:
		return

	if _state < 0:
		# Step_0.gml: wait for ui_dialog, then build the titles/lists (event_user(0)).
		var dialog : UiDialog = UiDialog.active
		if dialog == null or not is_instance_valid(dialog) or not dialog.is_open:
			_state = 0
			_build_titles(boot_)
			_build_lists(boot_)
		return

	var items : ItemInventory = boot_.items.get_inventory_items()
	var box : ItemInventory = boot_.items.get_inventory_boxes(boxSlot)
	if items == null or box == null:
		push_warning("UiBox: items/box inventory is missing")
		close()
		return

	var input : InputService = boot_.input

	if input.is_pressed(UtInput.Up) and _choiceItem > 0:
		_choiceItem -= 1
	elif input.is_pressed(UtInput.Down):
		var limit : int = 7 if _choiceMode == 0 else 9
		if _choiceItem < limit:
			_choiceItem += 1
	elif input.is_pressed(UtInput.Right):
		_choiceMode = 1
	elif input.is_pressed(UtInput.Left):
		_choiceMode = 0
		if _choiceItem > 7:
			_choiceItem = 7
	elif input.is_pressed(UtInput.Confirm):
		transfer(items, box, boot_)
		return
	elif input.is_pressed(UtInput.Cancel):
		close()


## Destroys the screen (reference instance_destroy).
func close() -> void:
	if _closed:
		return
	_closed = true
	queue_free()


## Reference Confirm branch: move the highlighted stack between items and box, honouring both
## capacities and the item type check.
func transfer(items : ItemInventory, box : ItemInventory, boot_ : GameBootstrap = null) -> bool:
	if boot_ == null:
		boot_ = boot
	if _choiceMode == 0:
		var target : String = items.get_or_empty(_choiceItem)
		if items.is_item_type_valid(target) and box.get_count() < box.get_capacity():
			items.remove(_choiceItem)
			box.add(target)
			_build_lists(boot_)
			return true
		return false

	var fromBox : String = box.get_or_empty(_choiceItem)
	if box.is_item_type_valid(fromBox) and items.get_count() < items.get_capacity():
		box.remove(_choiceItem)
		items.add(fromBox)
		_build_lists(boot_)
		return true
	return false


func _draw_view(view : UiView) -> void:
	# Draw_64.gml wraps the whole frame, separators, slot bars and soul in if(_state==0);
	# while the box waits for the prompt dialog to close (_state == -1) nothing is drawn.
	if _state < 0:
		return

	# Draw_64.gml: white frame, black inset, the split line and the empty-slot bars.
	view.draw_frame(Frame)

	var boot_ : GameBootstrap = boot
	var items : ItemInventory = null
	var box : ItemInventory = null
	if boot_ != null:
		items = boot_.items.get_inventory_items()
		box = boot_.items.get_inventory_boxes(boxSlot)

	# Two white one-pixel columns separate the panes.
	view.draw_bar(Rect2(321.0, 94.0, 1.0, 300.0), UiStyle.White)
	view.draw_bar(Rect2(323.0, 94.0, 1.0, 300.0), UiStyle.White)

	var itemCount : int = items.get_count() if items != null else 0
	for slot : int in range(itemCount, 8):
		view.draw_bar(Rect2(80.0, 93.0 + 32.0 * slot, 180.0, 1.0), UiStyle.Red)

	var boxCount : int = box.get_count() if box != null else 0
	for slot : int in range(boxCount, 10):
		view.draw_bar(Rect2(382.0, 93.0 + 32.0 * slot, 180.0, 1.0), UiStyle.Red)

	if _state == 0:
		view.draw_soul(Vector2(49.0 + 302.0 * _choiceMode, 91.0 + 32.0 * _choiceItem))


func _exit_tree() -> void:
	_destroy_texts()

	if _view != null and is_instance_valid(_view) and not _view.is_queued_for_deletion():
		_view.queue_free()
	_created = false

	var player : CharPlayer = _find_player()
	if player != null:
		# CleanUp_0.gml: char_player._moveable_box = true
		player.moveable_box = true
		player.swallow_confirm_until_release()


func _build_titles(boot_ : GameBootstrap) -> void:
	# Other_10.gml: ui.box.inventory / ui.box.box / ui.box.finish.
	_titleItems = _make_text(
		boot_.lang.get_string("ui.box.inventory", "INVENTORY"),
		Vector2(104.0, 30.0))
	_titleBox = _make_text(
		boot_.lang.get_string("ui.box.box", "BOX"),
		Vector2(448.0, 30.0))
	_finish = _make_text(
		boot_.lang.get_string("ui.box.finish", "Press [X] to finish"),
		Vector2(200.0, 406.0))


func _build_lists(boot_ : GameBootstrap) -> void:
	if boot_ == null:
		boot_ = boot
	if boot_ == null:
		return

	# Other_11.gml: one typer per column, each line = item name + "&".
	_destroy(_itemList)
	_destroy(_boxList)

	var items : ItemInventory = boot_.items.get_inventory_items()
	var box : ItemInventory = boot_.items.get_inventory_boxes(boxSlot)

	_itemList = _make_column(boot_, items, Vector2(68.0, 72.0))
	_boxList = _make_column(boot_, box, Vector2(370.0, 72.0))
	_redraw()


func _make_column(_boot : GameBootstrap, inventory : ItemInventory, position_ : Vector2) -> TextTyper:
	var text : String = ""
	var count : int = inventory.get_count() if inventory != null else 0
	for slot : int in range(count):
		text += inventory.get_item_name(slot) + "&"
	return _make_text(text, position_)


func _destroy_texts() -> void:
	_destroy(_titleItems)
	_destroy(_titleBox)
	_destroy(_finish)
	_destroy(_itemList)
	_destroy(_boxList)
	_titleItems = null
	_titleBox = null
	_finish = null
	_itemList = null
	_boxList = null
