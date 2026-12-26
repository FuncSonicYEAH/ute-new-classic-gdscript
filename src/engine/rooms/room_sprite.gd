class_name RoomSprite
extends Node2D
## Plain sprite stand-in used for objects that have no ported GDScript class yet: it shows the
## first frame of the object's GameMaker sprite so room layouts stay visually faithful while the
## gameplay classes are ported one by one.


static func for_sprite(sprite_name: String) -> RoomSprite:
	if sprite_name.is_empty():
		return null

	var path : String = "res://assets/sprites/" + sprite_name + "/f0.png"
	if not ResourceLoader.exists(path):
		return null

	var texture : Texture2D = load(path) as Texture2D
	if texture == null:
		return null

	var node : RoomSprite = RoomSprite.new()
	node.name = sprite_name + "_stub"
	var sprite : Sprite2D = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = texture
	sprite.centered = false

	var def : ManifestSprite = RoomManifest.get_sprite(sprite_name)
	if def != null:
		sprite.offset = Vector2(-def.origin_x, -def.origin_y)

	node.add_child(sprite)
	return node
