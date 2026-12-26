class_name BattleButton
extends Node2D
## Port of objects/battle_button (Create_0, Step_0): one of the four MENU buttons. The selected
## button uses image_index 1; while the menu is BUTTON the soul parks at (x+16, y+22).

## Owning battle.
var battle : Battle = null

## Reference _button_slot (0 FIGHT, 1 ACT, 2 ITEM, 3 MERCY).
var slot : int = -1

## Locale sprite key of the button (battle.button.*).
var sprite_key : String = "battle.button.fight"

var _body : Sprite2D = null
var _frame : int = -1
var _texture_key : String = ""


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.UI, image_speed=0.
	z_index = 300  # -(DEPTH_BATTLE.UI)

	# Create_0.gml: sprite_index = Lang_GetSprite("battle.button.fight", spr_default) - a locale
	# that ships no button image falls back to the reference's own default sprite.
	var boot : GameBootstrap = GameBootstrap.instance
	var first : Texture2D = null
	if boot != null and boot.lang != null:
		first = boot.lang.get_sprite_frame(sprite_key, 0, _default_texture())
	_body = Sprite2D.new()
	_body.name = "Sprite"
	_body.centered = false
	_body.texture = first
	add_child(_body)


func _process(_delta : float) -> void:
	var battle_ref : Battle = battle
	if battle_ref == null:
		return

	# Step_0.gml: buttons only react in the MENU state and outside the fight animations.
	var active : bool = battle_ref.state == BattleState.Menu and \
		battle_ref.menu != BattleMenu.FightAim and battle_ref.menu != BattleMenu.FightAnim and battle_ref.menu != BattleMenu.FightDamage

	if active and battle_ref.menu_choice_button == slot:
		_set_frame(1)
		if battle_ref.menu == BattleMenu.ButtonSlot and battle_ref.soul != null:
			battle_ref.soul.x = position.x + 16.0
			battle_ref.soul.y = position.y + 22.0
	else:
		_set_frame(0)


func _set_frame(frame : int) -> void:
	if _body == null:
		return
	# battle_button_item/Step_0.gml sets sprite_index every step from the inventory count, so the
	# texture must also refresh when sprite_key changes while the frame stays the same.
	if _frame == frame and _texture_key == sprite_key:
		return
	_frame = frame
	_texture_key = sprite_key
	var boot : GameBootstrap = GameBootstrap.instance
	var texture : Texture2D = null
	if boot != null and boot.lang != null:
		texture = boot.lang.get_sprite_frame(sprite_key, frame, _default_texture())
	if texture != null:
		_body.texture = texture


## The reference spr_default sprite: the fallback GameMaker uses when a localised button
## image is missing (objects/battle_button_*/Create_0.gml).
static func _default_texture() -> Texture2D:
	var path : String = "res://assets/sprites/spr_default/f0.png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
