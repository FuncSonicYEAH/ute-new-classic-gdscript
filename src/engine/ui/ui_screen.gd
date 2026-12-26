class_name UiScreen
extends Node2D
## Base class for the ported GUI objects. Keeps the instance itself in the room (so RoomLoader
## can create it from the room manifest) while the view node and every text typer live under
## World.ui_layer in screen coordinates.

## ZIndex that maps reference DEPTH_UI.PANEL (-100) inside the UI CanvasLayer.
const PanelZIndex : int = -int(DepthUi.PanelDepth)

var _created : bool = false

## Screen-space canvas owned by this object (created in _ready).
var _view : UiView = null


var boot : GameBootstrap:
	get:
		return GameBootstrap.instance


## True once the view node exists.
func has_view() -> bool:
	return _created and _view != null and is_instance_valid(_view)


func _ready() -> void:
	_create_view()
	_on_init()


## Reference Create_0 of the derived object.
func _on_init() -> void:
	pass


## Reference Draw_64 of the derived object.
func _draw_view(_view_arg : UiView) -> void:
	pass


## Per-frame logic (reference Step_0).
func _on_update(_delta : float) -> void:
	pass


func _process(delta : float) -> void:
	if not has_view():
		return
	_on_update(delta)
	_view.queue_redraw()


## Forces a redraw of the screen-space canvas.
func _redraw() -> void:
	if has_view():
		_view.queue_redraw()


## Creates a text typer under the screen-space canvas at reference GUI coordinates.
func _make_text(text : String, position_ : Vector2, prefix : String = "") -> TextTyper:
	var typer : TextTyper = TextTyper.new()
	typer.name = "Text"
	typer.position = position_
	typer.text_value = (prefix if not prefix.is_empty() else UiStyle.MenuPrefix) + text
	_view.add_child(typer)
	return typer


## Frees a child safely (reference instance_destroy).
func _destroy(node : Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()


## Re-centres a typer around center_x once its width is measured.
func _centre_x(typer : TextTyper, center_x : float) -> void:
	if typer == null or not is_instance_valid(typer):
		return
	if typer.text_width <= 0.0:
		return
	typer.position = Vector2(center_x - typer.text_width * 0.5, typer.position.y)


## Reference char_player lookup; null when the room has no player.
func _find_player() -> CharPlayer:
	if not is_inside_tree():
		return null
	for node : Node in get_tree().get_nodes_in_group(Char.GroupName):
		if node is CharPlayer and is_instance_valid(node):
			return node as CharPlayer
	return null


## Reference char_player.y - camera.y > 130 + sprite_height dialog/e menu placement.
func _is_player_low() -> bool:
	var boot_ : GameBootstrap = boot
	var player : CharPlayer = _find_player()
	if boot_ == null or player == null:
		return false
	var camera : UtCamera = boot_.world.camera
	var view_height : float = camera.view_height / maxf(camera.view_scale_y, 0.0001)
	var view_top : float = camera.get_screen_center_position().y - view_height * 0.5
	var sprite_height : float = SpriteLibrary.size(player.sprite_name).y
	return player.global_position.y - view_top > 130.0 + sprite_height


func _exit_tree() -> void:
	if _view != null and is_instance_valid(_view) and not _view.is_queued_for_deletion():
		_view.queue_free()
	_created = false


## C# GetType().Name equivalent (class_name of the concrete script).
func _type_name() -> String:
	var script_ : Script = get_script()
	if script_ != null:
		var global_name : StringName = script_.get_global_name()
		if not String(global_name).is_empty():
			return String(global_name)
	return String(name)


func _create_view() -> void:
	var boot_ : GameBootstrap = boot
	if boot_ == null:
		push_warning("%s: GameBootstrap is missing, UI view not created" % _type_name())
		return
	_view = UiView.new()
	_view.name = _type_name() + "View"
	_view.z_index = -DepthUi.PanelDepth
	_view.painter = _draw_view
	boot_.world.ui_layer.add_child(_view)
	_created = true
	# Any ported GUI object guarantees the persistent presenter exists (Dialog_Add/Start parity).
	UiRuntime.ensure(boot_)
