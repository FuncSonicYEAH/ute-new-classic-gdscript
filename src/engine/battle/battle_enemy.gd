class_name BattleEnemy
extends Node2D
## Port of objects/battle_enemy (Create_0 + the fourteen Other_10..Other_23 event stubs).
##
## The reference base object declares one empty event per BattleEnemyEvent and content objects
## override/connect the ones they need. The port keeps that shape with fourteen signals plus
## fourteen hook methods, dispatched through notify(). Concrete enemies (for example
## BattleEnemyDummy) only override the hooks they care about.

## Owning battle (assigned by Battle.set_enemy).
var battle : Battle = null

## Reference _enemy_slot.
var slot : int = -1

## Enemy display name, e.g. "Dummy" (C# BattleEnemy.name; renamed because Node.name is built-in).
var enemy_name : String = ""

## Current HP (reference _enemy_hp).
var hp : float = 0.0

## Maximum HP.
var hp_max : float = 20.0

## Attack stat used by enemy damage calculations.
var atk : float = 5.0

## Defence stat used by the fight damage formula.
var def : float = 0.0

## Reference _enemy_spareable: can be spared through the mercy menu.
var spareable : bool = false

## Reference _enemy_center_pos: centre of the body, used by the fight animation.
var center_pos : Vector2 = Vector2.ZERO

## Raised when HP changes (current, maximum).
signal hp_changed(current : float, maximum : float)

## Raised once when HP reaches 0.
signal defeated(enemy : BattleEnemy)

# The fourteen reference enemy events (Other_10 .. Other_23).
signal on_init
signal on_battle_start
signal on_menu_start
signal on_menu_switch
signal on_menu_choice_switch
signal on_menu_end
signal on_dialog_start
signal on_dialog_end
signal on_turn_preparation_start
signal on_turn_preparation_end
signal on_turn_start
signal on_turn_end
signal on_board_resetting_start
signal on_board_resetting_end

var _body : AnimatedSprite2D = null

## True once notify() dispatched the INIT event.
var initialised : bool = false

## True when this enemy has been defeated and must be removed.
var is_dead : bool:
	get:
		return hp <= 0.0


## Number of ACT actions offered for this enemy (reference _enemy_action_number).
func get_action_number() -> int:
	return 0


## ACT action labels, row/column order of the reference _enemy_action_names.
func action_name(_column : int) -> String:
	return ""


## Sprite used for the battle body; empty means the enemy draws nothing. The reference
## battle_enemy object has no sprite at all, so the base default is empty.
func get_sprite_name() -> String:
	return ""


## EXP awarded when this enemy is defeated.
func get_exp_reward() -> int:
	return 0


## GOLD awarded when this enemy is defeated.
func get_gold_reward() -> int:
	return 0


## Line shown in a speech bubble during the DIALOG state (empty means no bubble).
func get_dialog_text() -> String:
	return ""


func _ready() -> void:
	# Create_0.gml: depth=DEPTH_BATTLE.ENEMY.
	z_index = 200  # -(DEPTH_BATTLE.ENEMY)

	var sprite_name : String = get_sprite_name()
	if not sprite_name.is_empty():
		_body = BattleSprites.create(self, sprite_name)


## Battle_CallEnemyEvent equivalent: dispatches one of the fourteen events.
func notify(enemy_event : int) -> void:
	if enemy_event == BattleEnemyEvent.Init:
		initialised = true

	match enemy_event:
		BattleEnemyEvent.Init:
			on_init.emit()
			reference_init()
		BattleEnemyEvent.BattleStart:
			on_battle_start.emit()
			reference_battle_start()
		BattleEnemyEvent.MenuStart:
			on_menu_start.emit()
			reference_menu_start()
		BattleEnemyEvent.MenuSwitch:
			on_menu_switch.emit()
			reference_menu_switch()
		BattleEnemyEvent.MenuChoiceSwitch:
			on_menu_choice_switch.emit()
			reference_menu_choice_switch()
		BattleEnemyEvent.MenuEnd:
			on_menu_end.emit()
			reference_menu_end()
		BattleEnemyEvent.DialogStart:
			on_dialog_start.emit()
			reference_dialog_start()
		BattleEnemyEvent.DialogEnd:
			on_dialog_end.emit()
			reference_dialog_end()
		BattleEnemyEvent.TurnPreparationStart:
			on_turn_preparation_start.emit()
			reference_turn_preparation_start()
		BattleEnemyEvent.TurnPreparationEnd:
			on_turn_preparation_end.emit()
			reference_turn_preparation_end()
		BattleEnemyEvent.TurnStart:
			on_turn_start.emit()
			reference_turn_start()
		BattleEnemyEvent.TurnEnd:
			on_turn_end.emit()
			reference_turn_end()
		BattleEnemyEvent.BoardResettingStart:
			on_board_resetting_start.emit()
			reference_board_resetting_start()
		BattleEnemyEvent.BoardResettingEnd:
			on_board_resetting_end.emit()
			reference_board_resetting_end()


## Applies fight/act damage. Returns the amount actually removed.
func damage(amount : float) -> float:
	if amount <= 0.0 or is_dead:
		return 0.0

	var before : float = hp
	hp = max(0.0, hp - amount)
	hp_changed.emit(hp, hp_max)

	if hp <= 0.0:
		defeated.emit(self)
		_on_defeated()

	return before - hp


## Heals the enemy (ACT/mercy content hook).
func heal(amount : float) -> void:
	if amount <= 0.0:
		return
	hp = min(hp_max, hp + amount)
	hp_changed.emit(hp, hp_max)


# Reference hook methods (objects/battle_enemy/Other_10..Other_23); all empty in the base object.
## Other_10.gml (INIT).
func reference_init() -> void:
	pass


## Other_11.gml (BATTLE_START).
func reference_battle_start() -> void:
	pass


## Other_12.gml (MENU_START).
func reference_menu_start() -> void:
	pass


## Other_13.gml (MENU_SWITCH).
func reference_menu_switch() -> void:
	pass


## Other_14.gml (MENU_CHOICE_SWITCH).
func reference_menu_choice_switch() -> void:
	pass


## Other_15.gml (MENU_END).
func reference_menu_end() -> void:
	pass


## Other_16.gml (DIALOG_START).
func reference_dialog_start() -> void:
	pass


## Other_17.gml (DIALOG_END).
func reference_dialog_end() -> void:
	pass


## Other_18.gml (TURN_PREPARATION_START).
func reference_turn_preparation_start() -> void:
	pass


## Other_19.gml (TURN_PREPARATION_END).
func reference_turn_preparation_end() -> void:
	pass


## Other_20.gml (TURN_START).
func reference_turn_start() -> void:
	pass


## Other_21.gml (TURN_END).
func reference_turn_end() -> void:
	pass


## Other_22.gml (BOARD_RESETTING_START).
func reference_board_resetting_start() -> void:
	pass


## Other_23.gml (BOARD_RESETTING_END).
func reference_board_resetting_end() -> void:
	pass


## Called after the HP reached 0 (death particles, rewards).
func _on_defeated() -> void:
	pass
