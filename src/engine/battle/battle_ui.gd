class_name BattleUi
extends Node2D
## Port of objects/battle_ui (Create_0, Draw_0): the player name / LV / HP HUD at (30, 401).

## Reference x (Create_0.gml).
var x : float = 30.0

## Reference y (Create_0.gml).
var y : float = 401.0


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.UI.
	z_index = 300  # -(DEPTH_BATTLE.UI)


func _process(_delta : float) -> void:
	queue_redraw()


func _draw() -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null:
		return
	var player : PlayerService = boot.player
	if player == null:
		return

	# Draw_0.gml: draw_set_font(font_mars_needs_cunnilingus); draw_text(x, y, name + "   LV " + lv).
	GameFonts.draw_mars(self, player.player_name + "   LV " + str(player.lv), Vector2(x, y),
		GameFonts.FontAlignX.Left, GameFonts.FontAlignY.Top, Color.WHITE)

	# Draw_0.gml: draw_sprite(spr_battle_ui_hp, 0, x + 214, y + 4).
	var hp_label : Texture2D = BattleSprites.frame_texture("spr_battle_ui_hp", 0)
	if hp_label != null:
		draw_texture(hp_label, Vector2(x + 214.0, y + 4.0))

	# Draw_0.gml: red backing bar then the yellow hp bar (both 1.25 px per hp, 21 px tall).
	BattleDraw.pixel_rect(self, Rect2(x + 245.0, y - 1.0, player.hp_max * 1.25, 21.0), Color(192.0 / 255.0, 0.0, 0.0))
	BattleDraw.pixel_rect(self, Rect2(x + 245.0, y - 1.0, player.hp * 1.25, 21.0), Color(1.0, 1.0, 0.0))

	# Draw_0.gml: draw_text(x + 245 + hp_max * 1.25 + 14, y, hp + " / " + hp_max).
	GameFonts.draw_mars(self,
		str(player.hp) + " / " + str(player.hp_max),
		Vector2(x + 245.0 + player.hp_max * 1.25 + 14.0, y),
		GameFonts.FontAlignX.Left, GameFonts.FontAlignY.Top, Color.WHITE)
