class_name BattleEnemyDummy
extends BattleEnemy
## Built-in demo enemy used by the fallback encounter: a small dummy that can be fought, acted on,
## spared and killed through the normal battle flow.


func _init() -> void:
	enemy_name = "Dummy"


func get_exp_reward() -> int:
	return 10


func get_gold_reward() -> int:
	return 5


func get_dialog_text() -> String:
	return "* Dummy is just standing there."


func get_action_number() -> int:
	return 1


func action_name(column : int) -> String:
	return "Check" if column == 0 else ""


## Create_0 equivalent: 30 HP, 4 ATK, 0 DEF, spareable.
func _ready() -> void:
	hp_max = 30.0
	hp = hp_max
	atk = 4.0
	def = 0.0
	spareable = true
	super._ready()


## TURN_PREPARATION_START: three second turn with a small board.
func reference_turn_preparation_start() -> void:
	if battle == null:
		return
	battle.set_turn_info(BattleTurnIndex.TurnTime, 3.0)
	battle.set_turn_info(BattleTurnIndex.BoardX, 320.0)
	battle.set_turn_info(BattleTurnIndex.BoardY, 320.0)
	battle.set_turn_info(BattleTurnIndex.BoardUp, 60.0)
	battle.set_turn_info(BattleTurnIndex.BoardDown, 60.0)
	battle.set_turn_info(BattleTurnIndex.BoardLeft, 60.0)
	battle.set_turn_info(BattleTurnIndex.BoardRight, 60.0)
	battle.set_turn_info(BattleTurnIndex.SoulX, 0.0)
	battle.set_turn_info(BattleTurnIndex.SoulY, 0.0)


## TURN_START: drops one slow bullet through the board.
func reference_turn_start() -> void:
	if battle == null:
		return
	var bx : float = 320.0
	var by : float = 320.0
	if battle.board != null:
		bx = battle.board.x
		by = battle.board.y
	var origin_pos : Vector2 = Vector2(bx, by - 40.0)
	var bullet : BattleBulletTest = BattleBulletTest.new()
	bullet.name = "DummyBullet"
	bullet.velocity = Vector2(0.0, 70.0)
	battle.spawn_bullet(bullet, origin_pos)


## MENU_END: the content-side "spared" outcome. Battle_EndMenu.gml leaves removing a spared
## enemy to the enemy content; the dummy (spareable from the start) accepts SPARE and its HP
## drops to 0, so the battle's per-frame victory check (EnemyNumber == 0) ends the fight.
func reference_menu_end() -> void:
	if battle == null or battle.state != BattleState.Menu:
		return
	if battle.menu_choice_button != BattleMenuChoiceButton.Mercy:
		return
	if battle.menu_choice_mercy != BattleMenuChoiceMercy.Spare:
		return
	if not spareable:
		return
	damage(hp)
