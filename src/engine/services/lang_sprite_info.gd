class_name LangSpriteInfo
extends RefCounted
## One localised sprite loaded by LangService (port of the sprite_add branch of
## scripts/Lang_LoadSprite/Lang_LoadSprite.gml). GameMaker's runtime sprite keeps image_number
## sub-images; the port keeps a SpriteFrames with the same frames plus the .ini drawing parameters.

## Port of the sprite handle returned by sprite_add.
var frames : SpriteFrames = null

## The whole imported PNG, before it is split into image_number frames.
var texture : Texture2D = null

## Port of the "image_number" entry passed to sprite_add.
var image_number : int = 1

## Port of origin_x/origin_y passed to sprite_add.
var origin : Vector2 = Vector2.ZERO

## Port of the "is_smooth" entry passed to sprite_add.
var smooth : bool = false

## Port of the "remove_background" entry passed to sprite_add.
var remove_background : bool = false


func _init(p_frames : SpriteFrames = null, p_texture : Texture2D = null, p_image_number : int = 1,
		p_origin : Vector2 = Vector2.ZERO, p_smooth : bool = false, p_remove_background : bool = false) -> void:
	frames = p_frames
	texture = p_texture
	image_number = p_image_number
	origin = p_origin
	smooth = p_smooth
	remove_background = p_remove_background
