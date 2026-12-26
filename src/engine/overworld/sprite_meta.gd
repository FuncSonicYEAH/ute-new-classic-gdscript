class_name SpriteMeta
extends RefCounted
## One sprite entry of the GmImport output generated/manifest.json. Mirrors the GameMaker sprite
## metadata the reference objects rely on: size, origin (kept by the importer), collision bbox and
## the imported SpriteFrames path.

## GameMaker sprite name, e.g. spr_char_frisk_down.
var name : String = ""

## sprite_width in pixels.
var width : int = 0

## sprite_height in pixels.
var height : int = 0

## sprite_get_xoffset; the imported SpriteFrames resource does not store it.
var origin_x : float = 0.0

## sprite_get_yoffset.
var origin_y : float = 0.0

## sprite_get_bbox_left (inclusive, sprite-local).
var bbox_left : int = 0

## sprite_get_bbox_top (inclusive, sprite-local).
var bbox_top : int = 0

## sprite_get_bbox_right (inclusive, sprite-local).
var bbox_right : int = 0

## sprite_get_bbox_bottom (inclusive, sprite-local).
var bbox_bottom : int = 0

## res:// path of the imported SpriteFrames resource.
var sprite_frames_res : String = ""


## GameMaker origin as a Godot offset (used with AnimatedSprite2D.centered = false).
var origin : Vector2:
	get:
		return Vector2(origin_x, origin_y)

## Collision bounds relative to the node origin. GameMaker bounding boxes are inclusive, so the
## size is bbox_right - bbox_left + 1.
var bounds : Rect2:
	get:
		return Rect2(
			Vector2(float(bbox_left) - origin_x, float(bbox_top) - origin_y),
			Vector2(float(bbox_right - bbox_left + 1), float(bbox_bottom - bbox_top + 1)))
