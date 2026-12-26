class_name BattleFader
extends Node2D
## Port of objects/battle_fader (Create_0, Draw_0): a full-screen coloured quad whose
## alpha is tweened by Battle.fade_fader().

## Reference color variable (c_black in Create_0).
var color : Color = Color.BLACK

var _alpha : float = 0.0

## Reference alpha variable, written by scripts/Fader_Fade.
var alpha : float:
	get:
		return _alpha
	set(value):
		_alpha = clampf(value, 0.0, 1.0)
		queue_redraw()


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.FADER.
	z_index = 400  # -(DEPTH_BATTLE.FADER)


func _draw() -> void:
	# Draw_0.gml: draw_sprite_ext(spr_pixel, 0, camera.x, camera.y, 640, 480, 0, color, alpha).
	BattleDraw.pixel_rect(self, Rect2(0.0, 0.0, GameConstants.ViewWidth, GameConstants.ViewHeight), color, _alpha)
