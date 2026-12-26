class_name Logo
extends UiScreen
## Port of objects/logo (Create_0, Alarm_0, Alarm_1, Step_0, Draw_64): the boot logo that
## waits 200 frames before showing the "[PRESS Z OR ENTER]" hint and advances to the menu room on
## Confirm. Reference room_goto_next() is NextRoomScene (room_logo -> room_menu).

## Reference room_goto_next() destination (room order: init, logo, menu, ...).
const NextRoomScene : String = "res://src/game/rooms/room_menu.tscn"

## Reference alarm[0] = 200 frames, expressed in seconds.
const HintSeconds : float = 200.0 / 60.0

## Reference alarm[1] = 1200 frames; the GML body is a TODO, kept here for parity.
const SecondAlarmSeconds : float = 1200.0 / 60.0

var _elapsed : float = 0.0
var _hintCreated : bool = false
var _advanced : bool = false
var _hintVisible : bool = false

## Raised when Confirm advances the logo (before the room change is requested).
signal advance_requested()


## Reference _hint: true once alarm[0] fired and the prompt is visible.
func hint_visible() -> bool:
	return _hintVisible


## Reference room_goto_next(): true once Confirm has advanced past the logo.
func advanced() -> bool:
	return _advanced


func _on_init() -> void:
	# Create_0.gml: audio_play_sound(snd_logo, 0, false)
	var boot_ : GameBootstrap = boot
	if boot_ != null:
		boot_.audio.play_sound("snd_logo")


func _on_update(delta : float) -> void:
	var boot_ : GameBootstrap = boot
	if boot_ == null:
		return

	_elapsed += delta

	# Alarm_0.gml: _hint = true; Draw_64 then adds the prompt line.
	if not _hintCreated and _elapsed >= HintSeconds:
		_hintCreated = true
		_hintVisible = true

	if _advanced:
		return

	# Step_0.gml: Input_IsPressed(INPUT.CONFIRM) -> room_goto_next()
	if boot_.input.is_pressed(UtInput.Confirm):
		_advanced = true
		advance_requested.emit()
		boot_.world.change_room(NextRoomScene)


func _draw_view(view : UiView) -> void:
	# Draw_64.gml: draw_sprite_ext(spr_logo, 0, 320, 240, 2, 2, 0, c_white, 1)
	view.draw_sprite_frame("spr_logo", 0, Vector2(320.0, 240.0), 2.0)

	# Draw_64.gml: if _hint { draw_set_font(font_crypt_of_tomorrow); draw_set_halign(fa_center);
	# draw_set_valign(fa_top); draw_set_color(c_gray); draw_text(320, 360, "[PRESS Z OR ENTER]") }
	if _hintVisible:
		GameFonts.draw_crypt(view, "[PRESS Z OR ENTER]", Vector2(320.0, 360.0), GameFonts.FontAlignX.Center,
			GameFonts.FontAlignY.Top, UiStyle.Gray)
