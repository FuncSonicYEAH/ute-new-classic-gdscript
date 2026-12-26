class_name UiView
extends Node2D
## Screen-space canvas for one UI object. The owner node stays in the room (RoomLoader only
## instantiates Node2D scripts there) while this node lives under World.ui_layer and
## draws in reference GUI coordinates (0..640, 0..480).

static var _soulTexture : Texture2D = null
static var _sliceTexture : Texture2D = null
static var _soulLoaded : bool = false
static var _sliceLoaded : bool = false

## Draw callback installed by the owning screen.
var painter : Callable = Callable()


func _init() -> void:
	z_index = 100  # reference -(DEPTH_UI.PANEL); set by the owning UiScreen as well


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)


## Reference Draw_64 pattern: white rectangle with a 6 px black inset.
func draw_frame(outer : Rect2, border : float = 6.0) -> void:
	draw_rect(outer, UiStyle.White, true)
	var inner : Rect2 = Rect2(
		outer.position + Vector2(border, border),
		outer.size - Vector2(border * 2.0, border * 2.0))
	draw_rect(inner, UiStyle.Black, true)


## Red soul cursor (spr_battle_soul_red, drawn through its origin like draw_sprite).
func draw_soul(position_ : Vector2) -> void:
	var texture : Texture2D = _get_soul_texture()
	if texture == null:
		return
	var origin : Vector2 = SpriteLibrary.origin("spr_battle_soul_red")
	draw_texture(texture, position_ - origin)


## True when the soul artwork could be resolved.
func has_soul_art() -> bool:
	return _get_soul_texture() != null


## One frame of an arbitrary sprite, drawn through its origin.
func draw_sprite_frame(sprite : String, frame : int, position_ : Vector2, scale_ : float = 1.0) -> void:
	var frames : SpriteFrames = SpriteLibrary.frames(sprite)
	var texture : Texture2D = null
	if frames != null:
		texture = frames.get_frame_texture("default", frame)
	if texture == null:
		return
	var origin : Vector2 = SpriteLibrary.origin(sprite) * scale_
	if absf(scale_ - 1.0) < 0.001:
		draw_texture(texture, position_ - origin)
		return
	draw_texture_rect(texture, Rect2(position_ - origin, texture.get_size() * scale_), false)


## A one-pixel bar (reference spr_pixel + draw_sprite_ext with width/height scale).
func draw_bar(rect : Rect2, color : Color) -> void:
	draw_rect(rect, color, true)


static func _get_soul_texture() -> Texture2D:
	if not _soulLoaded:
		_soulLoaded = true
		var frames : SpriteFrames = SpriteLibrary.frames("spr_battle_soul_red")
		if frames != null:
			_soulTexture = frames.get_frame_texture("default", 0)
	return _soulTexture


## Reference spr_battle_soul_slice frame 0, used by the game-over shards.
static func slice_texture() -> Texture2D:
	if not _sliceLoaded:
		_sliceLoaded = true
		var frames : SpriteFrames = SpriteLibrary.frames("spr_battle_soul_slice")
		if frames != null:
			_sliceTexture = frames.get_frame_texture("default", 0)
	return _sliceTexture
