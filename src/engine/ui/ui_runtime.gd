class_name UiRuntime
extends Node
## Port of the Dialog_Add / Dialog_Start pair (scripts/Dialog_Add, scripts/Dialog_Start)
## exposed as the text presenter the overworld characters talk to.
##
## The reference has no persistent presenter object: char_sign calls Dialog_Add + Dialog_Start,
## which creates ui_dialog when none exists. The port needs a long-lived presenter because
## TextPresenterHook.presenter is read by CharPlayer/CharBox between frames and after the box closes
## (last_choice). This node is therefore created once under the UI layer and
## forwards to DialogService plus UiDialog.

const RuntimeNodeName : String = "UiRuntime"

var _lastChoice : int = -1
var _wired : Dictionary = {}
var _scanRequested : bool = true
var _scanTimer : float = 0.0

## The live presenter, if ensure() has run.
static var instance : UiRuntime = null


## Installs the presenter once and returns it (null when no GameBootstrap exists).
static func ensure(boot : GameBootstrap = null) -> UiRuntime:
	if instance != null and is_instance_valid(instance):
		if TextPresenterHook.presenter != instance:
			TextPresenterHook.presenter = instance
		return instance

	if boot == null:
		boot = GameBootstrap.instance
	if boot == null:
		return null

	var runtime : UiRuntime = UiRuntime.new()
	runtime.name = RuntimeNodeName
	boot.world.ui_layer.add_child(runtime)
	instance = runtime
	TextPresenterHook.presenter = runtime
	return runtime


## Reference Dialog_Add(text) + Dialog_Start().
func show_text(text : String) -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null:
		return
	boot.dialog.add(text)
	UiDialog.open(boot)


## True while a dialog line is queued or the dialog box is still on screen.
var is_busy : bool:
	get:
		var boot : GameBootstrap = GameBootstrap.instance
		if boot == null:
			return false
		if boot.dialog.count > 0:
			return true
		var active : UiDialog = UiDialog.active
		return active != null and is_instance_valid(active) and active.is_open


## Last confirmed choice, kept after the box closes so CharBox can read it once the grace period ends
## (reference Player_GetTextTyperChoice reads the persisted FLAG_TEMP_TEXT_TYPER_CHOICE).
var last_choice : int:
	get:
		return _lastChoice


## Clears the cached choice (called when a fresh question starts), including the reference's
## FLAG_TEMP_TEXT_TYPER_CHOICE value that Player_GetTextTyperChoice reads.
func reset_choice() -> void:
	_lastChoice = -1
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.player != null:
		boot.player.set_text_typer_choice(-1)
	OverworldBridge.temp_set(Flags.TempTextTyperChoice, -1.0)


func _ready() -> void:
	# The reference wires every GUI object open call through the room objects themselves; here the
	# room instances cannot reference the UI classes, so the runtime listens to the character signals.
	var tree : SceneTree = get_tree()
	if tree != null:
		tree.node_added.connect(_on_tree_changed)
		tree.node_removed.connect(_on_tree_changed)
	_ensure_wired()


func _on_tree_changed(_node : Node) -> void:
	_scanRequested = true


func _process(delta : float) -> void:
	var active : UiDialog = UiDialog.active
	if active != null and is_instance_valid(active) and active.is_open:
		if active.last_choice >= 0:
			_lastChoice = active.last_choice
		return

	# The box is gone; the dialog service may still hold the last line, but the choice stays cached.
	var boot : GameBootstrap = GameBootstrap.instance
	var stored : int = -1
	if boot != null and boot.player != null:
		stored = boot.player.get_text_typer_choice()
	if (active == null or not is_instance_valid(active)) and stored >= 0:
		_lastChoice = stored

	_scanTimer += delta
	if _scanRequested or _scanTimer >= 0.5:
		_scanTimer = 0.0
		_scanRequested = false
		_ensure_wired()


## Connects the character request signals once per instance: char_player opens ui_menu,
## char_save opens ui_save and char_box opens ui_box (reference menu / ui_save / ui_box call sites).
func _ensure_wired() -> void:
	if not is_inside_tree():
		return
	var stale : Array = []
	for id : Variant in _wired:
		if not is_instance_valid(_wired[id]):
			stale.append(id)
	for id : Variant in stale:
		_wired.erase(id)

	for node : Node in get_tree().get_nodes_in_group(Char.GroupName):
		if not is_instance_valid(node):
			continue
		var id : int = int(node.get_instance_id())
		if _wired.has(id):
			continue
		if node is CharPlayer:
			var player : CharPlayer = node as CharPlayer
			if not player.menu_requested.is_connected(_on_menu_requested):
				player.menu_requested.connect(_on_menu_requested)
		elif node is CharSave:
			var save : CharSave = node as CharSave
			if not save.save_menu_requested.is_connected(_on_save_menu_requested):
				save.save_menu_requested.connect(_on_save_menu_requested)
		elif node is CharBox:
			var box : CharBox = node as CharBox
			if not box.box_requested.is_connected(_on_box_requested):
				box.box_requested.connect(_on_box_requested)
		_wired[id] = node


func _on_menu_requested() -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null or boot.player.is_in_battle:
		return
	reset_choice()
	UiMenu.open(boot)


func _on_save_menu_requested() -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null:
		return
	reset_choice()
	UiSave.open(boot)


func _on_box_requested() -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null:
		return
	UiBox.open(boot)


func _exit_tree() -> void:
	var tree : SceneTree = get_tree()
	if tree != null:
		if tree.node_added.is_connected(_on_tree_changed):
			tree.node_added.disconnect(_on_tree_changed)
		if tree.node_removed.is_connected(_on_tree_changed):
			tree.node_removed.disconnect(_on_tree_changed)

	if instance == self:
		instance = null
	if TextPresenterHook.presenter == self:
		TextPresenterHook.presenter = null
