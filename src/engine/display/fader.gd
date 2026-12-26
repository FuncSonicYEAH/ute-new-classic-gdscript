class_name Fader
extends CanvasLayer
## Port of objects/fader (Create_0, Draw_0, Draw_64): a full-screen colour wipe used for room
## transitions (reference DEPTH_UI.FADER, color, alpha). Create_0 sets the depth/color/alpha, the two
## draw events splat spr_pixel over the camera rect - the ColorRect in _ready covers both.

## Reference depth (DEPTH_UI.FADER = -400, i.e. in front of panels and text).
const Depth : int = -400

var color : Color = Color.BLACK

var alpha : float = 0.0

var _rect : ColorRect = null


func _ready() -> void:
	layer = 400
	_rect = ColorRect.new()
	_rect.name = "Covers"
	_rect.color = color
	_rect.anchor_right = 1.0
	_rect.anchor_bottom = 1.0
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)


func _process(_delta : float) -> void:
	if _rect == null:
		return

	var rect_color : Color = color
	rect_color.a = clampf(alpha, 0.0, 1.0)
	_rect.color = rect_color
	_rect.visible = alpha > 0.001
