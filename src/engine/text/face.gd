class_name Face
extends Node2D
## Port of <c>objects/face</c> (Create_0, Step_2, Draw_0, Draw_64, Other_10): the character
## portrait drawn next to a dialog typer. GameMaker picked the sprite, the start frame and the
## playback speed from two parallel per-emotion arrays (idle and talking); this port keeps the
## same arrays and forwards them to an AnimatedSprite2D child.
##
## Both reference draw events end in event_user(0) -> draw_self() (Draw_0.gml when gui is false,
## Draw_64.gml when it is true), so there is one draw path here and gui is only a layer flag,
## exactly like TextTyper.gui: the owner decides whether the face is parented under a CanvasLayer.

const DefaultAnimation : String = "default"

var _sprite : AnimatedSprite2D = null
var _emotion : int = 0
var _talking : bool = false

## face_id: identifier matched by a typer's {face_link id} (reference face_id, -1 = none).
var face_id : int = -1

## emotion: index into the idle/talk arrays (reference emotion). An out-of-range emotion falls
## back to the reference's spr_default, which is a missing sprite in this port, so nothing is drawn.
var emotion : int:
	get:
		return _emotion
	set(value):
		# Step_2.gml: only a change re-picks the sprite, the frame and the speed.
		if _emotion == value:
			return
		_emotion = value
		refresh()

## talking: use the talk arrays instead of the idle ones (reference talking).
var talking : bool:
	get:
		return _talking
	set(value):
		if _talking == value:
			return
		_talking = value
		refresh()

## gui: draw on the GUI layer (reference gui); only meaningful inside a CanvasLayer.
var gui : bool = false

## GameMaker depth, mapped onto Godot z_index with the sign inverted (reference depth).
var depth : int:
	get:
		return -z_index
	set(value):
		z_index = -value

## idle_sprite: sprite name per emotion (reference idle_sprite; "" = missing sprite).
var idle_sprites : Array[String] = [""]

## idle_image: start frame per emotion (reference idle_image).
var idle_images : Array[int] = [0]

## idle_speed: playback speed per emotion (reference idle_speed, in GameMaker frames per step).
var idle_speeds : Array[float] = [0.0]

## talk_sprite: sprite name per emotion while talking (reference talk_sprite; "" = missing sprite).
var talk_sprites : Array[String] = [""]

## talk_image: start frame per emotion while talking (reference talk_image).
var talk_images : Array[int] = [1]

## talk_speed: playback speed per emotion while talking (reference talk_speed, default 1/2).
var talk_speeds : Array[float] = [0.5]


func _init() -> void:
	# Create_0.gml: image_xscale = 2; image_yscale = 2.
	scale = Vector2(2.0, 2.0)


func _ready() -> void:
	# Other_10.gml: draw_self() - the sprite sheet is drawn through an AnimatedSprite2D child,
	# centred on the sprite origin like GameMaker's draw_self().
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Sprite"
	_sprite.centered = false
	_sprite.visible = false
	add_child(_sprite)

	refresh()


## Re-applies the sprite, frame and animation speed from the arrays; changing
## emotion or talking already does this. Call it after editing the lists in place.
## GameMaker's image_speed is expressed in frames per 1/60 s step, while the imported
## SpriteFrames animation speed is frames per second, so the reference speed maps onto
## <c>AnimatedSprite2D.speed_scale = image_speed * 60 / frames.get_animation_speed("default")</c>.
## A speed of 0 stops the animation on the configured start frame, like image_speed 0.
func refresh() -> void:
	var sprite : AnimatedSprite2D = _sprite
	if sprite == null:
		return

	var sprites : Array[String] = talk_sprites if _talking else idle_sprites
	var images : Array[int] = talk_images if _talking else idle_images
	var speeds : Array[float] = talk_speeds if _talking else idle_speeds

	# Step_2.gml: an out-of-range emotion falls back to spr_default with frame 0 and speed 0.
	var sprite_name : String = sprites[_emotion] if _emotion >= 0 and _emotion < sprites.size() else ""
	var image : int = images[_emotion] if _emotion >= 0 and _emotion < images.size() else 0
	var speed : float = speeds[_emotion] if _emotion >= 0 and _emotion < speeds.size() else 0.0

	var frames : SpriteFrames = null if sprite_name.is_empty() else SpriteLibrary.frames(sprite_name)
	var frame_count : int = frames.get_frame_count(DefaultAnimation) \
		if frames != null and frames.has_animation(DefaultAnimation) else 0
	if frames == null or frame_count == 0:
		sprite.sprite_frames = null
		sprite.visible = false
		return

	sprite.sprite_frames = frames
	sprite.offset = -SpriteLibrary.origin(sprite_name)
	sprite.animation = DefaultAnimation

	# GameMaker advances image_index once per 1/60 s step, so image_speed is frames per 1/60 s;
	# the imported animation speed is frames per second (manifest "Speed"), hence the * 60.
	# A speed of 0 keeps the configured start frame static.
	var animation_speed : float = float(frames.get_animation_speed(DefaultAnimation))
	var speed_scale : float = speed * 60.0 / animation_speed if speed > 0.0 and animation_speed > 0.0 else 0.0

	if speed_scale > 0.0:
		sprite.play()
	else:
		sprite.stop()

	sprite.frame = clampi(image, 0, frame_count - 1)
	sprite.speed_scale = speed_scale
	sprite.visible = true
