class_name UiDialog
extends UiScreen
## Port of objects/ui_dialog (Create_0, Step_0, Draw_0 - empty in the reference -, Draw_64,
## CleanUp_0): the dialog box that drains DialogService one line at a time. Each line becomes
## a TextTyper created at (60, top ? 30 : 340) carrying the reference prefix plus "{pause}{end}";
## when the queue is empty and no typer is alive the box destroys itself.

## Reference dialog box rectangle (top placement, y = 10).
static var TopBox : Rect2 = Rect2(32.0, 10.0, 578.0, 152.0)

## Reference dialog box rectangle (bottom placement, y = 320).
static var BottomBox : Rect2 = Rect2(32.0, 320.0, 578.0, 152.0)

var _typer : TextTyper = null
var _closed : bool = false
var _isTop : bool = false
var _lastChoice : int = -1

## Raised when the player confirms a choice block (0 left / 1 right).
signal choice_confirmed(choice : int)

## The dialog box currently owned by the tree, if any.
static var active : UiDialog = null


## Reference _top: the box sits at the top when the player is low on screen.
var is_top : bool:
	get:
		return _isTop


## True while this dialog box exists; the presenter's is_busy maps onto it.
var is_open : bool:
	get:
		return not _closed and is_inside_tree()


## Last choice confirmed while this box was open (reference Player_GetTextTyperChoice).
var last_choice : int:
	get:
		return _lastChoice


## Number of lines still queued in the dialog service.
func queue_count() -> int:
	var boot_ : GameBootstrap = boot
	if boot_ == null:
		return 0
	return boot_.dialog.count


## True while a TextTyper child is alive (reference instance_exists(_inst)).
func has_typer() -> bool:
	return _typer != null and is_instance_valid(_typer)


## Text of the live typer (mirrors _inst.text).
func current_text() -> String:
	return _typer.text_value if has_typer() else ""


## Measured width of the live paragraph, 0 before the first layout pass.
func text_width() -> float:
	return _typer.text_width if has_typer() else 0.0


## Reference text_typer pause state.
func typer_paused() -> bool:
	return has_typer() and _typer.paused


## True once the live typer has revealed the whole paragraph.
func typer_done() -> bool:
	return has_typer() and _typer.is_done


## Reference Dialog_Start: create the box when none exists and the player is not in battle.
static func open(boot : GameBootstrap = null) -> UiDialog:
	if boot == null:
		boot = GameBootstrap.instance
	if boot == null:
		return null

	if active != null and is_instance_valid(active) and active.is_open:
		return active

	if boot.player.is_in_battle:
		# TODO(battle): the battle screen owns its own dialog box in the reference engine.
		return null

	var dialog : UiDialog = UiDialog.new()
	dialog.name = "UiDialog"
	# Active is set before add_child so the box is already discoverable (is_open) when its _ready runs.
	active = dialog
	boot.world.ui_layer.add_child(dialog)
	return dialog


func _on_init() -> void:
	active = self
	_isTop = _is_player_low()

	# Create_0.gml: char_player._moveable_dialog = false
	var player : CharPlayer = _find_player()
	if player != null:
		player.moveable_dialog = false


func _on_update(_delta : float) -> void:
	var boot_ : GameBootstrap = boot
	if boot_ == null or _closed:
		return

	if _typer != null and not is_instance_valid(_typer):
		_typer = null

	if _typer != null:
		return

	# Step_0.gml: pull the next queued line, or destroy the box when the queue is empty.
	if boot_.dialog.count > 0:
		_spawn_typer(boot_.dialog.get_page())
		return

	close()


## Destroys the box (reference instance_destroy).
func close() -> void:
	if _closed:
		return
	_closed = true
	if is_inside_tree():
		queue_free()


func _draw_view(view : UiView) -> void:
	# Draw_64.gml: white frame + 6 px inset, top or bottom placement.
	view.draw_frame(TopBox if _isTop else BottomBox)


func _exit_tree() -> void:
	# CleanUp_0.gml restores char_player._moveable_dialog when the box is destroyed. QueueFree
	# defers that to the end of the frame, so a dialog opened again in the same frame (active
	# already points at the new box) must not be unlocked by the outgoing one.
	var wasActive : bool = active == self
	if active == self:
		active = null

	if _view != null and is_instance_valid(_view) and not _view.is_queued_for_deletion():
		_view.queue_free()
	_created = false

	var player : CharPlayer = _find_player()
	if player != null and wasActive:
		# CleanUp_0.gml: char_player._moveable_dialog = true
		player.moveable_dialog = true
		player.swallow_confirm_until_release()


func _spawn_typer(text : String) -> void:
	# Step_0.gml: instance_create_depth(60, (_top ? 30 : 340), 0, text_typer)
	var typer : TextTyper = TextTyper.new()
	typer.name = "DialogText"
	typer.position = Vector2(60.0, 30.0 if _isTop else 340.0)
	typer.text_value = UiStyle.DialogPrefix + text + "{pause}{end}"
	typer.choice_confirmed.connect(_on_typer_choice_confirmed)

	_view.add_child(typer)
	_typer = typer
	_redraw()


func _on_typer_choice_confirmed(choice : int) -> void:
	_lastChoice = choice
	choice_confirmed.emit(choice)
