class_name BattleMenuItemScrollbar
extends Node2D
## Port of objects/battle_menu_item_scrollbar (Create_0, Draw_0, Step_0): the item menu dots and
## scroll arrows.

## Reference _arrow: the 0..5 px bounce tween of the scroll arrows.
var arrow_offset : float = 0.0

## Owning battle.
var battle : Battle = null

var _alarm : float = 0.0


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.UI_HIGH; x=battle_board.x+battle_board.right-16; y=battle_board.y;
	# _arrow=0; alarm[0]=1.
	z_index = 700  # -(DEPTH_BATTLE.UI_HIGH)
	if battle != null and battle.board != null:
		var board : BattleBoard = battle.board
		position = Vector2(board.x + board.right - 16.0, board.y)
	arrow_offset = 0.0
	_alarm = BattleTime.from_frames(1.0)


func _process(delta : float) -> void:
	# Step_0.gml: destroy when the menu is no longer ITEM.
	if battle == null or battle.menu != BattleMenu.Item:
		queue_free()
		return

	# Alarm_0.gml: Anim_Create(id, "_arrow", SINE, OUT, 0, 5, 25); alarm[0] = 60.
	# The arrow eases 0 -> 5 px over 25 frames, holds, then restarts when the 60 frame alarm fires.
	_alarm -= delta
	if _alarm <= 0.0:
		_alarm += BattleTime.from_frames(60.0)
		arrow_offset = 0.0
	else:
		var duration : float = BattleTime.from_frames(25.0)
		var elapsed : float = clampf(BattleTime.from_frames(60.0) - _alarm, 0.0, duration)
		var t : float = elapsed / duration
		arrow_offset = 5.0 * sin(t * PI / 2.0)
	queue_redraw()


func _draw() -> void:
	var battle_ref : Battle = battle
	if battle_ref == null:
		return

	# Draw_0.gml: NUMBER=items count, CURRENT=_menu_choice_item, repeat(NUMBER):
	# draw_sprite(spr_battle_menu_item_scrollbar_dot, proc==CURRENT, x, y - 10*floor(NUMBER/2) + 10*proc).
	var number : int = 0
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.items != null:
		var inventory : ItemInventory = boot.items.get_inventory_items()
		if inventory != null:
			number = inventory.get_count()
	var current : int = battle_ref.menu_choice_item
	var first : int = battle_ref.menu_choice_item_first
	var base_y : float = -10.0 * floor(number / 2.0)

	for proc in range(number):
		var dot : Texture2D = BattleSprites.frame_texture("spr_battle_menu_item_scrollbar_dot", 1 if proc == current else 0)
		if dot == null:
			break
		draw_texture(dot, Vector2(-dot.get_width() / 2.0, base_y + 10.0 * proc - dot.get_height() / 2.0))

	# if(NUMBER>3){ if(first!=0) up arrow at y-10*floor(NUMBER/2)-10-_arrow;
	#   if(first!=NUMBER-3) flipped down arrow at y-10*floor(NUMBER/2)+10*NUMBER+_arrow }
	if number <= 3:
		return

	var arrow : Texture2D = BattleSprites.frame_texture("spr_battle_menu_item_scrollbar_arrow", 0)
	if arrow == null:
		return

	if first != 0:
		var y : float = base_y - 10.0 - arrow_offset
		draw_texture(arrow, Vector2(-arrow.get_width() / 2.0, y - arrow.get_height() / 2.0))

	if first != number - 3:
		# draw_sprite_ext(arrow, 0, x, y - 10*floor(NUMBER/2) + 10*NUMBER + _arrow, 1, -1, 0, c_white, 1).
		var y : float = base_y + 10.0 * number + arrow_offset
		draw_set_transform(Vector2(0.0, y), 0.0, Vector2(1.0, -1.0))
		draw_texture(arrow, Vector2(-arrow.get_width() / 2.0, -arrow.get_height() / 2.0))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
