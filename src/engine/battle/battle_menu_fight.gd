class_name BattleMenuFight
extends Node2D
## Port of objects/battle_menu_fight (Create_0, Draw_0; Other_10, Other_11 and Other_12 are empty
## in the reference): the fight menu background drawn into the board surface at the board position.
## The knife is a child object with the same sprite; it is the object Battle_SetMenu actually spawns
## by default (Player_GetBattleFightMenuObj). The bare base is only instantiated when a save selects
## battle_menu_fight itself.

## Owning battle.
var battle : Battle = null


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.UI; x=battle_board.x; y=battle_board.y; sprite bg.
	z_index = 300  # -(DEPTH_BATTLE.UI)
	if battle != null and battle.board != null:
		position = Vector2(battle.board.x, battle.board.y)


## Battle_MenuFightEvent dispatch for the base object: Other_10 (Anim), Other_11 (Damage) and
## Other_12 (End) are empty in the reference, so the base ignores the events (only the child
## knife reacts - see BattleMenuFightKnife.notify).
func notify(_menu_fight_event : int) -> void:
	pass


func _draw() -> void:
	# Draw_0.gml: surface_set_target(Battle_GetBoardSurface()); draw_self(); surface_reset_target().
	# The port draws into board_canvas, which renders into the board surface.
	var bg : Texture2D = BattleSprites.frame_texture("spr_battle_menu_fight_bg", 0)
	if bg == null:
		return
	draw_texture(bg, -BattleSprites.origin("spr_battle_menu_fight_bg"))
