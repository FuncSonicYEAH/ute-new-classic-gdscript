class_name Battle
extends Node2D
## Port of objects/battle (Create_0, Other_4, Step_0, CleanUp_0) plus the state machine scripts
## (scripts/Battle_SetState, Battle_SetMenu, Battle_EndMenu, Battle_EndTurnPreparation,
## Battle_EndTurn, Battle_End, Battle_EndMenuFight*).
##
## The node itself is created by the battle room (room_battle.tscn via RoomHost/RoomLoader) and its
## _ready is the reference Other_4 create event: fader, board, UI, the four menu buttons, the red
## soul, three enemy slots and the BATTLE_START event.

## Reference room that hosts the battle node.
const ScenePath : String = "res://src/game/rooms/room_battle.tscn"

## Group used by other systems to find the running battle.
const BattleGroupName : String = "battle"

## Reference number of enemy slots.
const EnemySlotCount : int = 3

## Turn length used when turn content does not provide one (reference default 0 ends immediately).
const DefaultTurnTime : float = 3.0

## Game over room the soul is sent to when the player dies.
const GameOverScenePath : String = "res://src/game/rooms/room_gameover.tscn"

const Q : String = "`"


## Reference _encounter (FLAG_TEMP_ENCOUNTER).
var encounter_id : int = 0

## Convenience shortcut to the player service.
var player : PlayerService = null

## Board node (reference battle_board).
var board : BattleBoard = null

## Stats UI node (reference battle_ui).
var ui : BattleUi = null

## Current soul (reference battle_soul).
var soul : BattleSoul = null

## Full screen fader (reference battle_fader).
var fader : BattleFader = null

## Per-turn event object (reference battle_turn). The reference creates it from encounter content and
## destroys it in TURN_END; the port re-creates it when a turn's preparation starts so the four turn
## events (Other_10..Other_13) still fire without depending on a persistent instance.
var turn : BattleTurn = null

## Battle_SetTurnInfo / Battle_GetTurnInfo storage (reference battle._turn_info, persists across turns).
var _turn_info : Dictionary = {}

## The four menu buttons indexed by slot.
var buttons : Array[BattleButton] = [null, null, null, null]

## Fight menu background (reference battle_menu_fight).
var fight_menu : BattleMenuFight = null

## Fight knife (reference battle_menu_fight_knife).
var knife : BattleMenuFightKnife = null

## Bullets currently loaded on the board.
var bullets : Array[BattleBullet] = []

## Enemy slots; null means the slot is empty.
var _enemies : Array[BattleEnemy] = [null, null, null]

## Enemy slots; null means the slot is empty (read-only view of _enemies).
var enemies : Array:
	get:
		return _enemies.duplicate()

## Current battle state (reference _state).
var state : int = BattleState.Menu

## State entered by goto_next_state (reference _state_next).
var next_state : int = BattleState.Menu

## Current menu; null is the reference -1 (no menu).
var menu : Variant = null

## Reference _menu_choice_button.
var menu_choice_button : int = 0

## Reference _menu_choice_enemy (index into the living enemy list).
var menu_choice_enemy : int = 0

## Reference _menu_choice_action.
var menu_choice_action : int = 0

## Reference _menu_choice_item.
var menu_choice_item : int = 0

## Reference _menu_choice_item_first.
var menu_choice_item_first : int = 0

## Port of Battle_GetMenuItemUsedLast: item id of the last item used from the menu. The reference
## initialised the field to -1 as a "nothing used yet" sentinel; item ids are strings here.
var menu_item_used_last : String = ""

# Reference accessor scripts replaced by typed members (no code of their own):
#   Battle_GetEnemyName / Battle_SetEnemyName             -> BattleEnemy.name
#   Battle_GetEnemyDEF / Battle_SetEnemyDEF               -> BattleEnemy.def
#   Battle_IsEnemyValid / Battle_IsEnemySlotValid         -> null checks on enemy_at(slot)
#   Battle_IsEnemySpareable / Battle_SetEnemySpareable    -> BattleEnemy.spareable
#   Battle_GetEnemyActionNumber / SetEnemyActionNumber    -> BattleEnemy.get_action_number()
#   Battle_GetEnemyActionName / Battle_SetEnemyActionName -> BattleEnemy.action_name(column)
#   Battle_GetEnemyCenterPosX / Battle_GetEnemyCenterPosY / Battle_SetEnemyCenterPos -> BattleEnemy.center_pos
#   Battle_ConvertEnemySlotToMenuChoiceEnemy              -> Battle.enemy_slot_for_menu_choice
#   Battle_IsBulletValid / Battle_IsSoulValid / Battle_IsTurnValid -> null checks

## Reference _menu_choice_mercy.
var menu_choice_mercy : int = 0

## Reference _menu_choice_mercy_override.
var menu_choice_mercy_override : bool = false

## Reference _menu_choice_mercy_override_number.
var menu_choice_mercy_override_number : int = 1

## Reference _menu_choice_mercy_override_name[] (objects/battle/Create_0.gml: three empty names).
var _menu_choice_mercy_override_names : Array[String] = ["", "", ""]

## Reference _menu_fight_damage.
var menu_fight_damage : int = 0

## Reference _menu_fight_anim_time in seconds.
var menu_fight_anim_time : float = 0.0

## Reference _menu_fight_damage_time in seconds.
var menu_fight_damage_time : float = 0.0

## Reference _turn_number.
var turn_number : int = 0

## Reference _turn_time in seconds.
var turn_time : float = 0.0

## Reference _menu_dialog.
var menu_dialog : String = ""

## Reference _menu_mercy_flee_enabled.
var menu_mercy_flee_enabled : bool = true

## Reference _fleeable.
var fleeable : bool = false

## Reference _turn_preparation_auto_end.
var turn_preparation_auto_end : bool = true

## Reference _dialog_auto_end.
var dialog_auto_end : bool = true

## Reference _dialog_enemy_auto_end.
var dialog_enemy_auto_end : bool = true

## Reference _reward_exp.
var reward_exp : int = 0

## Reference _reward_gold.
var reward_gold : int = 0

## Reference _player_temp_atk.
var player_temp_atk : int = 0

## Reference _player_temp_def.
var player_temp_def : int = 0

## Reference _player_temp_spd.
var player_temp_spd : int = 0

## Reference _player_temp_inv.
var player_temp_inv : int = 0

## Raised whenever the battle state changes.
signal state_changed(state_value : int)

## Raised whenever the menu (or its absence) changes.
signal menu_changed(menu_value : Variant)

## Raised when a turn ends.
signal turn_ended

## Raised when the battle finishes; true means won/spared, false means the player died.
signal battle_ended(won : bool)

## Raised when the living enemy set changes.
signal enemies_changed

var _dialog_typers : Array = [null, null]
var _started : bool = false
var _ended : bool = false
var _end_room_error_logged : bool = false
var _player_died : bool = false

## Number of living enemies (reference Battle_GetEnemyNumber).
var enemy_number : int:
	get:
		return _count_enemies()

## True while the board geometry is being tweened (reference Battle_IsBoardTransforming).
var is_board_transforming : bool:
	get:
		return board.is_transforming if board != null else false

## Draw_0.gml visibility rule of objects/battle_soul.
var is_soul_visible : bool:
	get:
		var in_fight_anim : bool = int(menu) == int(BattleMenu.FightAim) or int(menu) == int(BattleMenu.FightAnim) or int(menu) == int(BattleMenu.FightDamage) if menu != null else false
		return state == BattleState.InTurn or state == BattleState.TurnPreparation \
			or (state == BattleState.Menu and not in_fight_anim)


## Port of Battle_GetMenuChoiceMercyOverrideName(slot): slots outside 0..2 read as empty.
func get_menu_choice_mercy_override_name(slot : int) -> String:
	return _menu_choice_mercy_override_names[slot] if slot >= 0 and slot <= 2 else ""


## Port of Battle_SetMenuChoiceMercyOverrideName(slot, name): false for an invalid slot.
func set_menu_choice_mercy_override_name(slot : int, override_name : String) -> bool:
	if slot < 0 or slot > 2:
		return false

	_menu_choice_mercy_override_names[slot] = override_name
	return true


## The 640x480 bullet canvas (reference Battle_GetBoardSurface).
func get_board_surface() -> SubViewport:
	return board.get_board_surface() if board != null else null


func _ready() -> void:
	# Create_0.gml: this node reads the pending encounter and starts the battle in Other_4.
	add_to_group(BattleGroupName)

	var boot : GameBootstrap = GameBootstrap.instance
	var encounters : EncounterService = null
	if boot != null:
		player = boot.player
		encounters = boot.encounters

	if encounters != null:
		encounter_id = encounters.pending_encounter_id
		menu_dialog = encounters.get_menu_dialog(encounter_id)
		if menu_dialog.is_empty():
			menu_dialog = EncounterService.DefaultMenuDialog
		menu_mercy_flee_enabled = encounters.is_menu_mercy_flee_enabled(encounter_id)
	else:
		encounter_id = 0
		menu_dialog = EncounterService.DefaultMenuDialog
		menu_mercy_flee_enabled = true

	# Other_4.gml: fader, board, UI, buttons, soul.
	fader = BattleFader.new()
	fader.name = "Fader"
	add_child(fader)

	board = BattleBoard.new()
	board.name = "Board"
	add_child(board)

	ui = BattleUi.new()
	ui.name = "Ui"
	add_child(ui)

	var button_fight : BattleButtonFight = BattleButtonFight.new()
	button_fight.name = "ButtonFight"
	button_fight.battle = self
	button_fight.position = Vector2(32.0, 432.0)
	buttons[0] = button_fight
	var button_act : BattleButtonAct = BattleButtonAct.new()
	button_act.name = "ButtonAct"
	button_act.battle = self
	button_act.position = Vector2(185.0, 432.0)
	buttons[1] = button_act
	var button_item : BattleButtonItem = BattleButtonItem.new()
	button_item.name = "ButtonItem"
	button_item.battle = self
	button_item.position = Vector2(345.0, 432.0)
	buttons[2] = button_item
	var button_mercy : BattleButtonMercy = BattleButtonMercy.new()
	button_mercy.name = "ButtonMercy"
	button_mercy.battle = self
	button_mercy.position = Vector2(500.0, 432.0)
	buttons[3] = button_mercy
	for button : BattleButton in buttons:
		add_child(button)

	set_soul("battle_soul_red")

	# Other_4.gml: BGM_Play(5, encounter bgm).
	if encounters != null and boot != null and boot.audio != null:
		var bgm : String = encounters.get_bgm(encounter_id)
		if not bgm.is_empty():
			boot.audio.play_bgm(5, bgm)

	# Three enemy slots, empty ones stay null.
	for slot : int in range(EnemySlotCount):
		var enemy_id : String = encounters.get_enemy(encounter_id, slot) if encounters != null else ""
		set_enemy(enemy_id, slot)

	if player != null:
		player.set_battle_active(true)
		player.clear_battle_temps()
		player.set_battle_temps(player_temp_atk, player_temp_def, player_temp_spd, player_temp_inv)
		player.died.connect(on_player_died)

	# Other_4.gml: SetNextState(MENU), CallEnemyEvent(BATTLE_START), GotoNextState().
	set_next_state(BattleState.Menu)
	call_enemy_event(BattleEnemyEvent.BattleStart)
	_started = true
	goto_next_state()

	# objects/battle/Other_4.gml: show_debug_message("Battle initialized. Encounter ID " + _encounter)
	print("[Battle] initialized. Encounter ID ", encounter_id, ", enemies=", enemy_number, ", state=", state, ", menu=", menu)


## CleanUp_0.gml: unsubscribe from the player service.
func _exit_tree() -> void:
	if player != null and is_instance_valid(player):
		if player.died.is_connected(on_player_died):
			player.died.disconnect(on_player_died)
		# Player_IsInBattle is instance_exists(battle): once the battle leaves the tree the player
		# is no longer in battle even when it left through death / a room change instead of EndBattle.
		player.set_battle_active(false)


func _process(delta : float) -> void:
	if not _started or _ended:
		return

	_update_menu_fight_timers(delta)
	_update_state(delta)
	# The reference places the soul right after the menu input has moved the choice
	# (objects/battle/Step_0.gml), so the refresh runs after the state step.
	_update_menu_soul()

	if state != BattleState.Result and enemy_number == 0:
		_win_result()


# ---------------------------------------------------------------- enemies

## Battle_SetEnemy: instantiates one enemy slot from an encounter enemy id. The reference checks
## Battle_IsEnemyValid (object_exists + GetObjectBase == battle_enemy) before touching the slot, so
## an unknown id is rejected and leaves whatever was in the slot untouched.
func set_enemy(object_name : String, slot : int) -> bool:
	if slot < 0 or slot >= EnemySlotCount:
		return false
	if object_name.is_empty():
		return false

	var script : Script = _resolve_script(object_name)
	var is_custom : bool = script != null and script != BattleEnemy
	var enemy_script : Script = script if is_custom else null
	if is_custom:
		# typeof check that mirrors C# BattleEnemy.IsAssignableFrom(type), without instantiating.
		var base_script : Variant = script
		var derives : bool = false
		while base_script is Script:
			if base_script == BattleEnemy:
				derives = true
				break
			base_script = (base_script as Script).get_base_script()
		is_custom = derives
	var is_default : bool = object_name == EncounterService.DefaultEnemyId
	if not is_custom and not is_default:
		return false

	var existing : BattleEnemy = _enemies[slot]
	if existing != null:
		if existing.defeated.is_connected(_on_enemy_defeated):
			existing.defeated.disconnect(_on_enemy_defeated)
		if is_instance_valid(existing):
			existing.queue_free()
		_enemies[slot] = null

	var enemy : BattleEnemy
	if is_custom and enemy_script != null:
		enemy = enemy_script.new() as BattleEnemy
	else:
		enemy = BattleEnemyDummy.new()
	if enemy == null:
		return false

	enemy.battle = self
	enemy.slot = slot
	enemy.defeated.connect(_on_enemy_defeated)
	_enemies[slot] = enemy

	# Battle_SetEnemy.gml: instance_create_depth(160 * (SLOT + 1), 240, ENEMY, ENEMY) and
	# Battle_SetEnemyCenterPos(SLOT, 160 * (SLOT + 1), 160). Slots are fixed, never centred.
	enemy.position = Vector2(160.0 * (slot + 1), 240.0)
	enemy.center_pos = Vector2(160.0 * (slot + 1), 160.0)

	add_child(enemy)
	enemy.notify(BattleEnemyEvent.Init)
	enemies_changed.emit()
	return true


## Battle_RemoveEnemy: clears the slot data of an enemy. The reference only resets the slot
## fields (slot / enemy / name / spareable / actions / centre / defence); destroying the node is
## the job of the content that removed it (see _on_enemy_defeated).
func remove_enemy(slot : int) -> void:
	if slot < 0 or slot >= EnemySlotCount:
		return
	var enemy : BattleEnemy = _enemies[slot]
	if enemy == null:
		return
	if enemy.defeated.is_connected(_on_enemy_defeated):
		enemy.defeated.disconnect(_on_enemy_defeated)
	enemy.slot = -1
	enemy.center_pos = Vector2.ZERO
	enemy.spareable = false
	_enemies[slot] = null
	enemies_changed.emit()


## Battle_GetEnemy: returns the enemy in a slot (null when empty).
func enemy_at(slot : int) -> BattleEnemy:
	return _enemies[slot] if slot >= 0 and slot < EnemySlotCount else null


## Battle_ConvertMenuChoiceEnemyToEnemySlot: menu index -> enemy slot.
func enemy_slot_for_menu_choice(choice : int) -> int:
	var index : int = 0
	for slot : int in range(EnemySlotCount):
		if _enemies[slot] == null:
			continue
		if index == choice:
			return slot
		index += 1
	return -1


## Living enemy addressed by a menu choice index.
func enemy_for_menu_choice(choice : int) -> BattleEnemy:
	return enemy_at(enemy_slot_for_menu_choice(choice))


func _count_enemies() -> int:
	var count : int = 0
	for enemy : BattleEnemy in _enemies:
		if enemy != null:
			count += 1
	return count


func _on_enemy_defeated(enemy : BattleEnemy) -> void:
	if not is_instance_valid(enemy):
		return
	var slot : int = enemy.slot
	reward_exp += enemy.get_exp_reward()
	reward_gold += enemy.get_gold_reward()

	var particles : BattleDeathParticle = BattleDeathParticle.new()
	particles.name = "DeathParticle"
	particles.battle = self
	particles.sprite_name = enemy.get_sprite_name()
	particles.position = enemy.center_pos
	add_child(particles)

	remove_enemy(slot)
	# The reference base object leaves the instance alive after Battle_RemoveEnemy; the port's
	# built-in content removes the defeated body once its particle burst has been spawned.
	if is_instance_valid(enemy):
		enemy.queue_free()


## Resolves a GameMaker object id ("battle_enemy", "froggit", "froggit_special", ...) to its ported
## GDScript class: the class_name is the PascalCase of the snake id. Falls back to null when no
## script with that global class name exists (C# Type.GetType equivalent).
static func _resolve_script(object_name : String) -> Script:
	if object_name.contains("."):
		return null
	var pascal : String = _to_pascal_case(object_name)
	for entry : Dictionary in ProjectSettings.get_global_class_list():
		if String(entry.get("class", "")) != pascal:
			continue
		return load(String(entry.get("path", ""))) as Script
	return null


static func _to_pascal_case(snake : String) -> String:
	var builder : String = ""
	for part : String in snake.split("_", false):
		builder += part.substr(0, 1).to_upper() + part.substr(1)
	return builder


# ------------------------------------------------------------------- soul

## Battle_SetSoul: replaces the soul with a new soul object. The reference requires
## Battle_IsSoulValid (object_exists + GetObjectBase == battle_soul); an unknown id is rejected
## and the current soul stays.
func set_soul(object_name : String) -> bool:
	var script : Script = _resolve_script(object_name)
	if script == null:
		return false
	# AssignableFrom(BattleSoul) without instantiating.
	var base_script : Variant = script
	var derives : bool = false
	while base_script is Script:
		if base_script == BattleSoul:
			derives = true
			break
		base_script = (base_script as Script).get_base_script()
	if not derives:
		return false

	# Battle_SetSoul.gml: the new soul inherits the old soul's x/y (0,0 when there was none).
	var position_value : Vector2 = Vector2(soul.x, soul.y) if soul != null else Vector2.ZERO
	if soul != null and is_instance_valid(soul):
		soul.queue_free()

	var new_soul : BattleSoul = script.new() as BattleSoul
	if new_soul == null:
		return false

	new_soul.name = "Soul"
	new_soul.battle = self
	soul = new_soul
	add_child(new_soul)
	new_soul.x = position_value.x
	new_soul.y = position_value.y
	return true


# ------------------------------------------------------------------ state

## Battle_EndMenu flee roll: round(value / 100) with GML's banker's rounding (50 fails, 51 succeeds).
static func is_flee_roll_successful(value : int) -> bool:
	return roundf(value / 100.0) != 0.0


## Battle_SetState: performs the entry side effects of a state.
func set_state(state_value : int) -> void:
	state = state_value
	state_changed.emit(state_value)

	match state_value:
		BattleState.Menu:
			# Battle_SetState.gml menu branch.
			set_next_state(BattleState.Dialog)
			set_menu_choice_enemy(0, false)
			set_menu_choice_action(0, false)
			set_menu(BattleMenu.ButtonSlot, false)
			call_enemy_event(BattleEnemyEvent.MenuStart)

		BattleState.Dialog:
			set_next_state(BattleState.TurnPreparation)
			call_enemy_event(BattleEnemyEvent.DialogStart)
			# Reference battle/Step_0 only checks instance_exists(battle_dialog_enemy) here; no code ever
			# creates that object, so no bubble is spawned (parity with the reference's dead object).

		BattleState.TurnPreparation:
			set_next_state(BattleState.InTurn)
			_ensure_turn()
			call_enemy_event(BattleEnemyEvent.TurnPreparationStart)
			_notify_turn(BattleTurnEvent.TurnPreparationStart)

			if soul != null and board != null:
				soul.x = board.x + get_turn_info(BattleTurnIndex.SoulX, 0.0)
				soul.y = board.y + get_turn_info(BattleTurnIndex.SoulY, 0.0)

			# Battle_SetState.gml: Battle_SetTurnTime(Battle_GetTurnInfo(TIME, 0)).
			turn_time = get_turn_info(BattleTurnIndex.TurnTime, 0.0)
			_transform_board(false)
			if player != null:
				player.set_battle_temps(player_temp_atk, player_temp_def, player_temp_spd, player_temp_inv)

		BattleState.InTurn:
			set_next_state(BattleState.BoardResetting)
			call_enemy_event(BattleEnemyEvent.TurnStart)
			_notify_turn(BattleTurnEvent.TurnStart)

		BattleState.BoardResetting:
			set_next_state(BattleState.Menu)
			_transform_board(true)
			call_enemy_event(BattleEnemyEvent.BoardResettingStart)

		BattleState.Result:
			set_next_state(BattleState.Result)


## Battle_SetNextState.
func set_next_state(state_value : int) -> void:
	next_state = state_value


## Battle_GotoNextState.
func goto_next_state() -> void:
	set_state(next_state)


## Battle_SetState board move/size tween block, shared by TURN_PREPARATION and BOARD_RESETTING.
func _transform_board(reset : bool) -> void:
	var battle_board : BattleBoard = board
	var boot : GameBootstrap = GameBootstrap.instance
	var anim : AnimService = boot.anim if boot != null else null
	if battle_board == null or anim == null:
		return

	var x_old : float = battle_board.x
	var y_old : float = battle_board.y
	var up_old : float = battle_board.up
	var down_old : float = battle_board.down
	var left_old : float = battle_board.left
	var right_old : float = battle_board.right

	var x_target : float = get_turn_info(BattleTurnIndex.BoardResetX if reset else BattleTurnIndex.BoardX, BattleBoardDefault.X)
	var y_target : float = get_turn_info(BattleTurnIndex.BoardResetY if reset else BattleTurnIndex.BoardY, BattleBoardDefault.Y)
	var up_target : float = get_turn_info(BattleTurnIndex.BoardResetUp if reset else BattleTurnIndex.BoardUp, BattleBoardDefault.Up)
	var down_target : float = get_turn_info(BattleTurnIndex.BoardResetDown if reset else BattleTurnIndex.BoardDown, BattleBoardDefault.Down)
	var left_target : float = get_turn_info(BattleTurnIndex.BoardResetLeft if reset else BattleTurnIndex.BoardLeft, BattleBoardDefault.Left)
	var right_target : float = get_turn_info(BattleTurnIndex.BoardResetRight if reset else BattleTurnIndex.BoardRight, BattleBoardDefault.Right)

	var move_tween : int = int(get_turn_info(BattleTurnIndex.BoardResetMoveTween if reset else BattleTurnIndex.BoardMoveTween, float(AnimTween.Linear)))
	var move_ease : int = int(get_turn_info(BattleTurnIndex.BoardResetMoveEase if reset else BattleTurnIndex.BoardMoveEase, float(AnimEase.Out)))
	var move_mode : int = int(get_turn_info(BattleTurnIndex.BoardResetMoveMode if reset else BattleTurnIndex.BoardMoveMode, float(BattleTurnBoardTransformMode.Speed)))
	var move_speed : float = get_turn_info(BattleTurnIndex.BoardResetMoveSpeed if reset else BattleTurnIndex.BoardMoveSpeed, 10.0)
	var move_duration_frames : float = get_turn_info(BattleTurnIndex.BoardResetMoveDuration if reset else BattleTurnIndex.BoardMoveDuration, 30.0)

	var size_tween : int = int(get_turn_info(BattleTurnIndex.BoardResetSizeTween if reset else BattleTurnIndex.BoardSizeTween, float(AnimTween.Linear)))
	var size_ease : int = int(get_turn_info(BattleTurnIndex.BoardResetSizeEase if reset else BattleTurnIndex.BoardSizeEase, float(AnimEase.Out)))
	var size_mode : int = int(get_turn_info(BattleTurnIndex.BoardResetSizeMode if reset else BattleTurnIndex.BoardSizeMode, float(BattleTurnBoardTransformMode.Speed)))
	var size_speed : float = get_turn_info(BattleTurnIndex.BoardResetSizeSpeed if reset else BattleTurnIndex.BoardSizeSpeed, 10.0)
	var size_duration_frames : float = get_turn_info(BattleTurnIndex.BoardResetSizeDuration if reset else BattleTurnIndex.BoardSizeDuration, 30.0)

	_tween_board_property(anim, battle_board, "x", x_old, x_target - x_old, move_mode, move_tween, move_ease, move_speed, move_duration_frames)
	_tween_board_property(anim, battle_board, "y", y_old, y_target - y_old, move_mode, move_tween, move_ease, move_speed, move_duration_frames)
	_tween_board_property(anim, battle_board, "up", up_old, up_target - up_old, size_mode, size_tween, size_ease, size_speed, size_duration_frames)
	_tween_board_property(anim, battle_board, "down", down_old, down_target - down_old, size_mode, size_tween, size_ease, size_speed, size_duration_frames)
	_tween_board_property(anim, battle_board, "left", left_old, left_target - left_old, size_mode, size_tween, size_ease, size_speed, size_duration_frames)
	_tween_board_property(anim, battle_board, "right", right_old, right_target - right_old, size_mode, size_tween, size_ease, size_speed, size_duration_frames)


static func _tween_board_property(anim : AnimService, battle_board : BattleBoard, property : String, start : float, change : float,
		mode : int, tween : int, ease : int, speed : float, duration_frames : float) -> void:
	# Battle_SetState.gml:65-82 / 124-140 creates all six tweens unconditionally, with a frame
	# count of round(abs(change/speed)) (banker's rounding, like GML round) or the configured
	# duration. A zero-frame tween still exists until the next Anim_Step (Anim_Create.gml:35 only
	# rejects negative durations), so an unchanged board is still "transforming" for the rest of
	# this frame - TURN_PREPARATION therefore always lasts at least one frame.
	var frames : float = roundf(absf(change / speed)) if mode == BattleTurnBoardTransformMode.Speed else duration_frames
	if frames < 0.0:
		return

	anim.tween(battle_board, property, tween, ease, start, change, frames / GameConstants.FramesPerSecond)


## Battle_SetTurnInfo.
func set_turn_info(slot : int, value : float) -> void:
	_turn_info[slot] = value


## Battle_GetTurnInfo.
func get_turn_info(slot : int, fallback : float = 0.0) -> float:
	if _turn_info.has(slot):
		return float(_turn_info[slot])
	return fallback


## Battle: makes sure a live battle_turn exists for this turn (the reference's TURN_END destroys it).
func _ensure_turn() -> void:
	if turn != null and is_instance_valid(turn):
		return
	turn = BattleTurn.new()
	turn.name = "Turn"
	add_child(turn)


## Battle: with(battle_turn) event_user(event) guarded by instance_exists(battle_turn).
func _notify_turn(battle_turn_event : int) -> void:
	if turn == null or not is_instance_valid(turn):
		return
	turn.notify(battle_turn_event)


## Battle_EndDialog.
func end_dialog() -> bool:
	if state != BattleState.Dialog:
		return false

	_clear_dialogs()
	call_enemy_event(BattleEnemyEvent.DialogEnd)
	goto_next_state()
	return true


## Battle_EndTurnPreparation.
func end_turn_preparation() -> bool:
	if state != BattleState.TurnPreparation:
		return false

	call_enemy_event(BattleEnemyEvent.TurnPreparationEnd)
	_notify_turn(BattleTurnEvent.TurnPreparationEnd)
	goto_next_state()
	return true


## Battle_EndTurn.
func end_turn() -> bool:
	if state != BattleState.InTurn:
		return false

	turn_number += 1
	call_enemy_event(BattleEnemyEvent.TurnEnd)
	_notify_turn(BattleTurnEvent.TurnEnd)

	for item : Variant in bullets.duplicate():
		if is_instance_valid(item):
			(item as BattleBullet).on_turn_end()
	bullets.clear()

	turn_ended.emit()
	goto_next_state()
	return true


## Per-frame state step (objects/battle/Step_0.gml).
func _update_state(delta : float) -> void:
	# objects/battle/Step_0.gml: every state block is an independent if, checked in file order
	# (MENU -> DIALOG -> TURN_PREPARATION -> IN_TURN -> BOARD_RESETTING -> RESULT). A block that
	# ends its state (EndDialog / EndTurnPreparation / EndTurn / GotoNextState / EndBattle) calls
	# Battle_SetState through Battle_GotoNextState, so the blocks after it already see the new
	# state in the same frame; the reference can therefore cross several states in one step.
	if state == BattleState.Menu:
		_handle_menu_input()

	if state == BattleState.Dialog:
		# battle/Step_0.gml: DIALOG only looks at _dialog[0].
		if not has_dialog(0):
			var dialog_empty : bool = true
			var boot : GameBootstrap = GameBootstrap.instance
			if boot != null and boot.dialog != null:
				dialog_empty = boot.dialog.is_empty
			if not dialog_empty:
				var text_value : String = boot.dialog.get_page() if boot != null and boot.dialog != null else ""
				set_dialog(text_value + "{pause}{end}")
			elif dialog_auto_end:
				end_dialog()

	if state == BattleState.TurnPreparation:
		# battle/Step_0.gml: !instance_exists(battle_dialog_enemy) && !Battle_IsBoardTransforming().
		if turn_preparation_auto_end and not BattleDialogEnemy.is_any_alive() and not is_board_transforming:
			end_turn_preparation()

	if state == BattleState.InTurn:
		# battle/Step_0.gml: if(_turn_time>0){ _turn_time-=1 } else if(_turn_time==0){ Battle_EndTurn() }.
		# The clamp keeps the port's seconds timer from going negative after the last tick.
		if turn_time > 0.0:
			turn_time -= delta
			if turn_time < 0.0:
				turn_time = 0.0
		elif turn_time <= 0.0:
			end_turn()

	if state == BattleState.BoardResetting:
		if not is_board_transforming:
			call_enemy_event(BattleEnemyEvent.BoardResettingEnd)
			goto_next_state()

	if state == BattleState.Result:
		# battle/Step_0.gml: RESULT only looks at _dialog[0].
		if not has_dialog(0):
			end_battle(true)

	# objects/battle_bullet/Step_0.gml runs every step for as long as the bullet exists; the
	# bullets are only destroyed on TURN_END. Stepping them outside the IN_TURN branch keeps
	# collision checks alive while the board is resetting or a preparation dialog is open,
	# matching the reference where each instance has its own Step event.
	for item : Variant in bullets.duplicate():
		if item == null or not is_instance_valid(item):
			continue
		var bullet : BattleBullet = item
		if bullet.destroyed:
			continue
		bullet.step(delta)


# ------------------------------------------------------------------- menu

## Battle_SetMenu.
func set_menu(menu_value : Variant = null, call_event : bool = true) -> void:
	menu = menu_value
	menu_changed.emit(menu_value)

	set_dialog("")
	# Battle_SetMenu.gml: Battle_SetDialog("", false, false); Battle_SetDialog("", false, true);
	# - both dialog columns are cleared so a previous right-column ACT list cannot linger.
	set_dialog("", false, true)

	if menu_value == BattleMenu.ButtonSlot:
		set_dialog(menu_dialog)

	if menu_value == BattleMenu.FightTarget or menu_value == BattleMenu.ActTarget:
		if menu_choice_enemy >= enemy_number:
			set_menu_choice_enemy(0, false)

		var text_value : String = ""
		for enemy : BattleEnemy in _enemies:
			if enemy == null:
				continue
			if enemy.spareable:
				text_value += "{color " + Q + "yellow" + Q + "}"
			text_value += enemy.enemy_name + "{color " + Q + "white" + Q + "}&"
		# Battle_SetMenu: Battle_SetDialog(text, true) - the list is instant-typed and
		# shifted right by 40 px to sit inside the target frame.
		set_dialog(text_value, true)

	if menu_value == BattleMenu.FightAim:
		menu_fight_anim_time = 0.0
		menu_fight_damage_time = 0.0
		_spawn_fight_menu()

	if menu_value == BattleMenu.ActAction:
		var slot : int = enemy_slot_for_menu_choice(menu_choice_enemy)
		var enemy : BattleEnemy = enemy_at(slot)
		var number : int = enemy.get_action_number() if enemy != null else 0
		if menu_choice_action >= number:
			set_menu_choice_action(0, false)

		var left_text : String = ""
		var right_text : String = ""
		for i : int in range(number):
			var action : String = enemy.action_name(i) if enemy != null else ""
			# (enemy.name / action_name accessed through typed calls; see BattleEnemy)
			if i % 2 == 0:
				left_text += action + "&"
			else:
				right_text += action + "&"
		set_dialog(left_text, true)
		set_dialog(right_text, true, true)

	if menu_value == BattleMenu.Item:
		set_menu_choice_item(0, false)
		var scrollbar : BattleMenuItemScrollbar = BattleMenuItemScrollbar.new()
		scrollbar.name = "ItemScrollbar"
		scrollbar.battle = self
		add_child(scrollbar)

	if menu_value == BattleMenu.Mercy:
		set_dialog(_mercy_text(), true)

	if call_event:
		call_enemy_event(BattleEnemyEvent.MenuSwitch)

	if menu_value == BattleMenu.FightAnim and knife != null:
		knife.notify(BattleMenuFightEvent.Anim)

	if menu_value == BattleMenu.FightDamage:
		if knife != null:
			knife.notify(BattleMenuFightEvent.Damage)
		apply_fight_damage()


func _mercy_text() -> String:
	# Battle_SetMenu.gml MERCY branch.
	var text_value : String = ""
	var boot : GameBootstrap = GameBootstrap.instance
	if not menu_choice_mercy_override:
		if menu_choice_mercy > (1 if menu_mercy_flee_enabled else 0):
			set_menu_choice_mercy(0, false)

		var any_spareable : bool = false
		for enemy : BattleEnemy in _enemies:
			if enemy != null and enemy.spareable:
				any_spareable = true
				break

		if any_spareable:
			text_value += "{color " + Q + "yellow" + Q + "}"
		var spare_text : String = "* Spare"
		if boot != null and boot.lang != null:
			spare_text = boot.lang.get_string("battle.menu.mercy.spare", "* Spare")
		text_value += spare_text
		if menu_mercy_flee_enabled:
			text_value += "&{color " + Q + "white" + Q + "}"
			var flee_text : String = "* Flee"
			if boot != null and boot.lang != null:
				flee_text = boot.lang.get_string("battle.menu.mercy.flee", "* Flee")
			text_value += flee_text
	else:
		if menu_choice_mercy >= menu_choice_mercy_override_number:
			set_menu_choice_mercy(0, false)
		for i : int in range(menu_choice_mercy_override_number):
			text_value += get_menu_choice_mercy_override_name(i) + "&"

	return text_value


## Battle_EndMenu.
func end_menu() -> bool:
	if state != BattleState.Menu:
		return false

	var button : int = menu_choice_button
	var mercy : int = menu_choice_mercy

	set_menu(null, false)

	var boot : GameBootstrap = GameBootstrap.instance
	if button == BattleMenuChoiceButton.Item:
		# Battle_GetMenuItemUsedLast exposes this id; no shipped content reads it yet.
		var inventory : ItemInventory = boot.items.get_inventory_items() if boot != null and boot.items != null else null
		menu_item_used_last = ""
		if inventory != null:
			# Battle_GetMenuItemUsedLast exposes the raw item id stored in the inventory slot.
			menu_item_used_last = inventory.get_at(menu_choice_item)
			inventory.invoke_item_use(menu_choice_item)

	if button == BattleMenuChoiceButton.Fight and knife != null:
		# Battle_EndMenu.gml: with(battle_menu_fight) event_user(END). The base's Other_12 is
		# empty; only the child knife reacts (its Other_12 fades it out over 30 frames).
		knife.end()

	if button == BattleMenuChoiceButton.Mercy and mercy == BattleMenuChoiceMercy.Flee:
		# Battle_EndMenu.gml: value = irandom(100) + 10 * turn; Battle_SetFleeable(round(value / 100)).
		# GML round is banker's rounding: round(0.5) == 0, so value == 50 is not fleeable.
		var value : int = randi_range(0, 100) + 10 * turn_number
		fleeable = menu_mercy_flee_enabled and is_flee_roll_successful(value)

	call_enemy_event(BattleEnemyEvent.MenuEnd)

	if enemy_number <= 0:
		return true

	if button == BattleMenuChoiceButton.Mercy and mercy == BattleMenuChoiceMercy.Flee and fleeable:
		_start_flee()
		return true

	# No spare win branch here: the reference leaves "spared -> battle over" to the enemy
	# content (MENU_END handler), and a battle whose EnemyNumber reaches 0 ends through the
	# per-frame victory check in objects/battle/Step_0.gml (see _process / _win_result).
	goto_next_state()
	return true


## Step_0.gml menu input block.
func _handle_menu_input() -> void:
	var menu_value : Variant = menu
	if menu_value == null:
		return

	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null or boot.input == null:
		return
	var input_service : InputService = boot.input

	var items : ItemInventory = null
	if boot.items != null:
		items = boot.items.get_inventory_items()
	var action_number : int = 0
	if menu_value == BattleMenu.ActAction or menu_value == BattleMenu.FightTarget or menu_value == BattleMenu.ActTarget:
		var enemy : BattleEnemy = enemy_for_menu_choice(menu_choice_enemy)
		action_number = enemy.get_action_number() if enemy != null else 0

	match int(menu_value):
		BattleMenu.ButtonSlot:
			# The reference plays snd_menu_switch from Step_0 right before the setter; the
			# setters themselves are silent.
			if input_service.is_pressed(UtInput.Left):
				var button : int = menu_choice_button - 1
				if button < 0:
					button = 3
				_play_menu_sound("snd_menu_switch")
				set_menu_choice_button(button, true)
			elif input_service.is_pressed(UtInput.Right):
				var button : int = menu_choice_button + 1
				if button > 3:
					button = 0
				_play_menu_sound("snd_menu_switch")
				set_menu_choice_button(button, true)

			if input_service.is_pressed(UtInput.Confirm):
				_play_menu_sound("snd_menu_confirm")
				match menu_choice_button:
					BattleMenuChoiceButton.Fight:
						set_menu(BattleMenu.FightTarget)
					BattleMenuChoiceButton.Act:
						set_menu(BattleMenu.ActTarget)
					BattleMenuChoiceButton.Item:
						if (items.get_count() if items != null else 0) > 0:
							set_menu(BattleMenu.Item)
						else:
							_stop_menu_sound("snd_menu_confirm")
					BattleMenuChoiceButton.Mercy:
						set_menu(BattleMenu.Mercy)

		BattleMenu.FightTarget, BattleMenu.ActTarget:
			if input_service.is_pressed(UtInput.Up):
				var enemy : int = menu_choice_enemy - 1
				if enemy >= 0:
					_play_menu_sound("snd_menu_switch")
					set_menu_choice_enemy(enemy, true)
			elif input_service.is_pressed(UtInput.Down):
				var enemy : int = menu_choice_enemy + 1
				if enemy < enemy_number:
					_play_menu_sound("snd_menu_switch")
					set_menu_choice_enemy(enemy, true)

			# Step_0.gml: CANCEL and CONFIRM are two independent ifs here (no else-if).
			if input_service.is_pressed(UtInput.Cancel):
				set_menu(BattleMenu.ButtonSlot)
			if input_service.is_pressed(UtInput.Confirm):
				_play_menu_sound("snd_menu_confirm")
				set_menu(BattleMenu.FightAim if menu_value == BattleMenu.FightTarget else BattleMenu.ActAction)

		BattleMenu.ActAction:
			if input_service.is_pressed(UtInput.Up):
				var action : int = menu_choice_action - 2
				if action >= 0:
					_play_menu_sound("snd_menu_switch")
					set_menu_choice_action(action, true)
			elif input_service.is_pressed(UtInput.Down):
				var action : int = menu_choice_action + 2
				if action < action_number:
					_play_menu_sound("snd_menu_switch")
					set_menu_choice_action(action, true)

			if input_service.is_pressed(UtInput.Left):
				if menu_choice_action % 2 == 1:
					var action : int = menu_choice_action - 1
					if action >= 0:
						_play_menu_sound("snd_menu_switch")
						set_menu_choice_action(action, true)
			elif input_service.is_pressed(UtInput.Right):
				if menu_choice_action % 2 == 0:
					var action : int = menu_choice_action + 1
					if action < action_number:
						_play_menu_sound("snd_menu_switch")
						set_menu_choice_action(action, true)

			if input_service.is_pressed(UtInput.Cancel):
				set_menu(BattleMenu.ActTarget)
			elif input_service.is_pressed(UtInput.Confirm):
				_play_menu_sound("snd_menu_confirm")
				end_menu()

		BattleMenu.Item:
			if input_service.is_pressed(UtInput.Up):
				var slot : int = menu_choice_item - 1
				if slot >= 0:
					_play_menu_sound("snd_menu_switch")
					set_menu_choice_item(slot, true)
			elif input_service.is_pressed(UtInput.Down):
				var slot : int = menu_choice_item + 1
				if slot < (items.get_count() if items != null else 0):
					_play_menu_sound("snd_menu_switch")
					set_menu_choice_item(slot, true)
			elif input_service.is_pressed(UtInput.Cancel):
				set_menu(BattleMenu.ButtonSlot)
			elif input_service.is_pressed(UtInput.Confirm):
				_play_menu_sound("snd_menu_confirm")
				end_menu()

		BattleMenu.Mercy:
			if input_service.is_pressed(UtInput.Up):
				var mercy : int = menu_choice_mercy - 1
				if mercy >= 0:
					_play_menu_sound("snd_menu_switch")
					set_menu_choice_mercy(mercy, true)
			elif input_service.is_pressed(UtInput.Down):
				var mercy : int = menu_choice_mercy + 1
				var in_range : bool = mercy < menu_choice_mercy_override_number if menu_choice_mercy_override \
					else mercy <= (1 if menu_mercy_flee_enabled else 0)
				if in_range:
					_play_menu_sound("snd_menu_switch")
					set_menu_choice_mercy(mercy, true)

			if input_service.is_pressed(UtInput.Cancel):
				set_menu(BattleMenu.ButtonSlot)
			elif input_service.is_pressed(UtInput.Confirm):
				_play_menu_sound("snd_menu_confirm")
				end_menu()

		BattleMenu.FightAim, BattleMenu.FightAnim, BattleMenu.FightDamage:
			pass


func _update_menu_soul() -> void:
	if soul == null or board == null or menu == null:
		return
	if state != BattleState.Menu:
		return

	soul.position = _menu_soul_position()


## Step_0.gml soul placement for each menu.
func _menu_soul_position() -> Vector2:
	var battle_board : BattleBoard = board
	if battle_board == null:
		return Vector2.ZERO

	var left_pos : float = battle_board.x - battle_board.left - 5.0 + 40.0
	var top_pos : float = battle_board.y - battle_board.up - 5.0 + 36.0
	var menu_value : Variant = menu

	if menu_value == BattleMenu.FightTarget or menu_value == BattleMenu.ActTarget:
		return Vector2(left_pos, top_pos + 32.0 * max(0, menu_choice_enemy))
	if menu_value == BattleMenu.ActAction:
		return Vector2(left_pos + 256.0 * (menu_choice_action % 2), top_pos + 32.0 * (menu_choice_action / 2))
	if menu_value == BattleMenu.Item:
		return Vector2(left_pos, top_pos + 32.0 * max(0, menu_choice_item - menu_choice_item_first))
	if menu_value == BattleMenu.Mercy:
		return Vector2(left_pos, top_pos + 32.0 * menu_choice_mercy)
	return soul.position if soul != null else Vector2.ZERO


## Battle_SetMenuChoiceButton.
func set_menu_choice_button(value : int, call_event : bool) -> bool:
	# Battle_SetMenuChoiceButton.gml: valid for 0..3 only; silent (the caller plays the switch).
	if value < 0 or value > 3:
		return false
	menu_choice_button = value
	if call_event:
		call_enemy_event(BattleEnemyEvent.MenuChoiceSwitch)
	return true


## Battle_SetMenuChoiceEnemy.
func set_menu_choice_enemy(value : int, call_event : bool) -> bool:
	if value < 0 or value >= enemy_number:
		return false
	menu_choice_enemy = value
	if call_event:
		call_enemy_event(BattleEnemyEvent.MenuChoiceSwitch)
	return true


## Battle_SetMenuChoiceAction.
func set_menu_choice_action(value : int, call_event : bool) -> bool:
	if value < 0 or value > 5:
		return false
	menu_choice_action = value
	if call_event:
		call_enemy_event(BattleEnemyEvent.MenuChoiceSwitch)
	return true


## Battle_SetMenuChoiceItem.
func set_menu_choice_item(value : int, call_event : bool) -> bool:
	var boot : GameBootstrap = GameBootstrap.instance
	var items : ItemInventory = boot.items.get_inventory_items() if boot != null and boot.items != null else null
	var count : int = items.get_count() if items != null else 0
	if value < 0 or value >= count:
		return false

	menu_choice_item = value
	# Battle_SetMenuChoiceItem.gml: scroll the 3-slot window one row at a time.
	while value >= menu_choice_item_first + 3:
		menu_choice_item_first += 1
	while value < menu_choice_item_first:
		menu_choice_item_first -= 1

	# ... and refresh the ITEM dialog with the visible rows ("* name&" for each of up to 3).
	var text_value : String = ""
	var proc : int = menu_choice_item_first
	for i : int in range(min(3, count)):
		text_value += "* " + (items.get_item_name(proc) if items != null else "") + "&"
		proc += 1
	set_dialog(text_value, true)

	if call_event:
		call_enemy_event(BattleEnemyEvent.MenuChoiceSwitch)
	return true


## Battle_SetMenuChoiceMercy.
func set_menu_choice_mercy(value : int, call_event : bool) -> bool:
	var valid : bool = (value >= 0 and value < menu_choice_mercy_override_number) if menu_choice_mercy_override \
		else (value >= 0 and value <= 1)
	if not valid:
		return false
	menu_choice_mercy = value
	if call_event:
		call_enemy_event(BattleEnemyEvent.MenuChoiceSwitch)
	return true


func _play_menu_sound(sound : String) -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot == null or boot.audio == null:
		return
	if boot.audio.has_sound(sound):
		boot.audio.play_sound(sound)


func _stop_menu_sound(sound : String) -> void:
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.audio != null:
		boot.audio.stop_sfx(sound)


# -------------------------------------------------------------- fight menu

func _spawn_fight_menu() -> void:
	if board == null:
		return

	# Battle_SetMenu.gml FIGHT_AIM: obj = Player_GetBattleFightMenuObj();
	# defaultObj = battle_menu_fight_knife; if(!object_exists(obj)){ debug message; obj = defaultObj; }
	# if(GetObjectBase(obj)==battle_menu_fight) instance_create_depth(0,0,0,obj).
	# With no GameMaker object registry the port ships exactly the base and the knife, so the
	# base name spawns the base object and everything else spawns the knife child.
	var boot : GameBootstrap = GameBootstrap.instance
	var obj : String = ""
	if boot != null and boot.player != null:
		obj = boot.player.battle_fight_menu_obj
	if obj.is_empty():
		print("[Battle] Invalid BattleMenuFightObj! Falling back to battle_menu_fight_knife")
		obj = PlayerService.DefaultBattleFightMenuObj

	if obj == "battle_menu_fight":
		fight_menu = BattleMenuFight.new()
		fight_menu.name = "FightMenu"
		fight_menu.battle = self
		board.board_canvas.add_child(fight_menu)
		return

	knife = BattleMenuFightKnife.new()
	knife.name = "FightKnife"
	knife.battle = self
	knife.position = Vector2(board.x, board.y)
	board.board_canvas.add_child(knife)


## Battle_MenuFightEvent.ANIM: spawns the slash animation on the target enemy.
func spawn_fight_anim() -> void:
	# battle_menu_fight_knife/Other_10.gml:2-7: the slash instance is only created when
	# Battle_GetMenuFightDamage() >= 0; a missed strike (damage -1) neither spawns the slash nor
	# plays snd_slice.
	if menu_fight_damage < 0:
		return

	var enemy : BattleEnemy = enemy_for_menu_choice(menu_choice_enemy)
	var center : Vector2 = Vector2(board.x if board != null else 320.0, board.y if board != null else 320.0)
	if enemy != null:
		center = enemy.center_pos

	var anim : BattleMenuFightAnimKnife = BattleMenuFightAnimKnife.new()
	anim.name = "FightAnimKnife"
	anim.battle = self
	anim.position = center
	add_child(anim)


## Applies the stored fight damage to the chosen enemy (reference leaves this to content).
func apply_fight_damage() -> void:
	var enemy : BattleEnemy = enemy_for_menu_choice(menu_choice_enemy)
	if enemy == null:
		return

	var before : float = enemy.hp

	# Battle_RemoveEnemy zeroes battle._enemy_center_pos_* as soon as the killing blow lands, while
	# the damage number stays at the enemy's centre: read the centre before damage() runs the
	# synchronous defeated -> _on_enemy_defeated -> remove_enemy chain.
	var enemy_center : Vector2 = enemy.center_pos

	if menu_fight_damage > 0:
		enemy.damage(float(menu_fight_damage))

	var popup : BattleDamage = BattleDamage.new()
	popup.name = "Damage"
	popup.damage = menu_fight_damage
	popup.position = enemy_center + Vector2(0.0, -32.0)
	popup.bar_hp_max = enemy.hp_max
	popup.bar_hp_original = before
	popup.bar_hp_target = enemy.hp
	add_child(popup)


## Battle_EndMenuFightAim.
func end_menu_fight_aim() -> void:
	if menu != BattleMenu.FightAim:
		return
	# The reference keeps the knife alive (still blinking, input disabled) through FIGHT_ANIM
	# and FIGHT_DAMAGE; it is only faded out by Battle_EndMenu's END event.
	set_menu(BattleMenu.FightAnim)


## Battle_EndMenuFightAnim.
func end_menu_fight_anim() -> void:
	if menu != BattleMenu.FightAnim:
		return
	menu_fight_anim_time = 0.0
	set_menu(BattleMenu.FightDamage)


## Battle_EndMenuFightDamage.
func end_menu_fight_damage() -> void:
	if menu != BattleMenu.FightDamage:
		return
	menu_fight_damage_time = 0.0
	end_menu()


## Battle_SetMenuFightDamage: only DAMAGE >= -1 is accepted.
func set_menu_fight_damage(value : int) -> bool:
	if value < -1:
		return false

	menu_fight_damage = value
	return true


## Battle_SetMenuFightAnimTime: only in FIGHT_AIM / FIGHT_ANIM and TIME >= -1.
func set_menu_fight_anim_time(seconds : float) -> bool:
	if (menu != BattleMenu.FightAim and menu != BattleMenu.FightAnim) or seconds < -1.0:
		return false

	menu_fight_anim_time = seconds
	return true


## Battle_SetMenuFightDamageTime: only in FIGHT_AIM / FIGHT_ANIM / FIGHT_DAMAGE and TIME >= -1.
func set_menu_fight_damage_time(seconds : float) -> bool:
	if (menu != BattleMenu.FightAim and menu != BattleMenu.FightAnim and menu != BattleMenu.FightDamage) or seconds < -1.0:
		return false

	menu_fight_damage_time = seconds
	return true


func _update_menu_fight_timers(delta : float) -> void:
	# Step_0.gml only counts a timer down while its own menu is active:
	#   FIGHT_ANIM   -> _menu_fight_anim_time   -> Battle_EndMenuFightAnim()
	#   FIGHT_DAMAGE -> _menu_fight_damage_time -> Battle_EndMenuFightDamage()
	# Both timers are armed by the knife at the same moment, so counting them down
	# unconditionally would let the (shorter) damage timer expire while the slash animation is
	# still playing, and its end call would then be swallowed by the menu guard.
	# Step_0.gml ends the menu on the frame AFTER the timer reaches exactly 0 (else-if
	# ==0); a knife that misses the target never arms the timers (they stay 0), so that zero
	# branch is also what carries the miss through FIGHT_ANIM -> FIGHT_DAMAGE -> EndMenu.
	if menu == BattleMenu.FightAnim:
		if menu_fight_anim_time > 0.0:
			menu_fight_anim_time -= delta
			if menu_fight_anim_time <= 0.0:
				menu_fight_anim_time = 0.0
		elif menu_fight_anim_time == 0.0:
			end_menu_fight_anim()
	elif menu == BattleMenu.FightDamage:
		if menu_fight_damage_time > 0.0:
			menu_fight_damage_time -= delta
			if menu_fight_damage_time <= 0.0:
				menu_fight_damage_time = 0.0
		elif menu_fight_damage_time == 0.0:
			end_menu_fight_damage()


# ----------------------------------------------------------------- dialogs

## Battle_SetDialog.
## choice: Battle_SetDialog's CHOICE argument: shifts the text 40 px right and types it instantly
## (used by the FIGHT_TARGET / ACT_TARGET / ACT_ACTION / MERCY menus).
## second: Battle_SetDialog's LINE2 argument: targets the second dialog slot (used by the right
## column of the ACT action list).
func set_dialog(text_value : String, choice : bool = false, second : bool = false) -> void:
	var index : int = 1 if second else 0
	_free_typer(_dialog_typers[index])
	_dialog_typers[index] = null

	if text_value.is_empty():
		return

	var battle_board : BattleBoard = board
	# Battle_SetDialog.gml: tx = battle_board.x - battle_board.left - 5 + 28 (+40 CHOICE, +256 LINE2);
	# ty = battle_board.y - battle_board.up - 5 + 20.
	var x : float = (battle_board.x if battle_board != null else 320.0) \
		- (battle_board.left if battle_board != null else 283.0) - 5.0 + 28.0 \
		+ (40.0 if choice else 0.0) + (256.0 if second else 0.0)
	var y : float = (battle_board.y if battle_board != null else 320.0) \
		- (battle_board.up if battle_board != null else 65.0) - 5.0 + 20.0

	# Battle_SetDialog.gml: text_prefix = "{scale 2}{voice 1}{speed 2}{shadow true}{gui false}{depth UI_HIGH}"
	# (+ "{instant true}" when CHOICE). The typer keeps the default font group 0 (dialog =
	# determination_mono). Appending "{pause}{end}" stays the caller's job (the DIALOG state does
	# it so the typer destroys itself after the queue drains).
	# Reference: "{depth " + (int)DepthBattle.UiHigh + "}" where UI_HIGH = -700; the TextTyper
	# depth setter maps depth d to z_index = -d, so this lands at z_index 700 (above the board).
	var prefix : String = "{scale 2}{voice 1}{speed 2}{shadow true}{gui false}{depth %d}" % int(DepthBattle.UiHigh) \
		+ ("{instant true}" if choice else "")
	var typer : TextTyper = TextTyper.create(self, prefix + text_value, Vector2(x, y), TextTyper.FontGroupDialog)
	_dialog_typers[index] = typer


## Battle_GetDialog text of the first dialog typer.
func get_dialog() -> String:
	var typer : TextTyper = _dialog_typers[0]
	if typer != null and _alive(typer):
		return typer.text_value
	return ""


## True while a dialog typer is still running (Battle_GetDialog's typer list).
func has_dialogs() -> bool:
	for i : int in range(_dialog_typers.size()):
		if has_dialog(i):
			return true

	return false


## True while the dialog typer in one slot is still alive (instance_exists(_dialog[i])).
func has_dialog(index : int) -> bool:
	return index >= 0 and index < _dialog_typers.size() and _alive(_dialog_typers[index])


func _clear_dialogs() -> void:
	for typer : Variant in _dialog_typers:
		_free_typer(typer)
	for i : int in range(_dialog_typers.size()):
		_dialog_typers[i] = null


## True when the object still exists in the scene tree and is not disposed.
static func _alive(obj : Variant) -> bool:
	return obj != null and is_instance_valid(obj)


## QueueFrees a possibly already-disposed object (TextTyper frees itself on {end}).
static func _free_typer(node : Variant) -> void:
	if node == null:
		return
	if node is Node and is_instance_valid(node):
		(node as Node).queue_free()


# ---------------------------------------------------------------- results

## Reference end-of-battle block in objects/battle/Step_0.gml.
func _win_result() -> void:
	set_state(BattleState.Result)
	set_next_state(BattleState.Result)

	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.audio != null:
		boot.audio.stop_bgm(5)

	var won_text : String = "* You WON!"
	if boot != null and boot.lang != null:
		won_text = boot.lang.get_string("battle.result.won", "* You WON!")
	var text_value : String = "{define " + Q + "EXP" + Q + " " + str(reward_exp) + "}{define " + Q + "GOLD" + Q + " " + str(reward_gold) + "}" + won_text

	if player != null:
		player.exp_points += reward_exp
		player.gold += reward_gold
		if player.update_lv():
			var lv_up_text : String = "* Your LOVE increased."
			if boot != null and boot.lang != null:
				lv_up_text = boot.lang.get_string("battle.result.lv_up", "* Your LOVE increased.")
			text_value += "&" + lv_up_text
			if boot != null and boot.audio != null:
				boot.audio.play_sound("snd_level_up")

	# objects/battle/Step_0.gml: Battle_SetDialog(text) - no CHOICE, and the trailing
	# {pause}{end} lets the typer destroy itself; the RESULT state then runs Battle_End.
	set_dialog(text_value + "{pause}{end}")
	dialog_auto_end = true


func _start_flee() -> void:
	set_state(BattleState.Result)
	set_next_state(BattleState.Result)

	var flee_node : BattleResultFlee = BattleResultFlee.new()
	flee_node.name = "ResultFlee"
	flee_node.battle = self
	add_child(flee_node)

	# Battle_EndMenu.gml: text = ""; then either the random fled line (no reward) or the
	# reward line with the EXP/GOLD defines and the level-up chime.
	var text_value : String = ""
	var boot : GameBootstrap = GameBootstrap.instance
	if reward_exp == 0 and reward_gold == 0:
		var rand_value : int = randi_range(0, 20)
		var fled : int = 1 if rand_value < 2 else (2 if rand_value == 2 else (3 if rand_value == 3 else 0))
		var fled_text : String = "* Escaped..."
		if boot != null and boot.lang != null:
			fled_text = boot.lang.get_string("battle.result.fled." + str(fled), "* Escaped...")
		text_value += fled_text
	else:
		text_value += "{define " + Q + "EXP" + Q + " " + str(reward_exp) + "}{define " + Q + "GOLD" + Q + " " + str(reward_gold) + "}"
		var reward_text : String = "* Ran away..."
		if boot != null and boot.lang != null:
			reward_text = boot.lang.get_string("battle.result.fled.reward", "* Ran away...")
		text_value += reward_text
		if player != null:
			player.exp_points += reward_exp
			player.gold += reward_gold
			if player.update_lv() and boot != null and boot.audio != null:
				boot.audio.play_sound("snd_level_up")

	# Battle_EndMenu.gml calls Battle_SetDialog(text, true): the flee text is the CHOICE
	# variant (instant + 40 px offset) and carries no {pause}{end} - objects/battle_result_flee
	# Alarm_0 clears the dialog 20 frames after the soul leaves the room.
	set_dialog(text_value, true)
	dialog_auto_end = true


## Port of objects/battle_result_flee/Alarm_0.gml: clears the dialog and stops the BGM slot.
## The RESULT state then sees no dialog and runs Battle_End, exactly like objects/battle/Step_0.gml.
func notify_flee_finished() -> void:
	set_dialog("")
	var boot : GameBootstrap = GameBootstrap.instance
	if boot != null and boot.audio != null:
		boot.audio.stop_bgm(5)


## Battle_End: fades out and returns to the room the encounter was started from.
func end_battle(won : bool) -> bool:
	if _ended:
		return false

	var boot : GameBootstrap = GameBootstrap.instance
	# Battle_End.gml: a return room that does not exist aborts the return (the reference shows
	# a message box); the battle stays in RESULT. An empty return scene is the test-harness
	# convention (headless suites never start from a real room): end without a room change.
	var room : String = ""
	if boot != null and boot.encounters != null:
		room = boot.encounters.battle_return_scene
	if not room.is_empty() and not ResourceLoader.exists(room):
		if not _end_room_error_logged:
			_end_room_error_logged = true
			push_error("Room to return doesn't exist: " + room + "!")
		return false

	_ended = true

	_clear_dialogs()
	battle_ended.emit(won)

	if player != null and is_instance_valid(player):
		player.set_battle_active(false)

	if boot != null and boot.audio != null:
		boot.audio.resume_bgm(0)
		boot.audio.set_bgm_volume(0, 0.0)
		boot.audio.set_bgm_volume(0, 1.0, 50.0 / GameConstants.FramesPerSecond)

	var world : World = boot.world if boot != null else null
	# scripts/Battle_End/Battle_End.gml: fader.alpha=1 (the room fader, not the battle one - that node
	# dies with the scene), room_goto(room_return), then Fader_Fade(-1,0,20) to wipe back in.
	if world != null:
		if world.fader != null:
			world.fader.alpha = 1.0
		# Fader_Fade(-1, 0, 20) only reads the current alpha and never touches the colour.
		OverworldBridge.request_fade_from_current(0.0, 20.0 / GameConstants.FramesPerSecond)

	if not room.is_empty() and world != null:
		world.change_room(room)
	return true


## Port of scripts/Battle_FadeFader/Battle_FadeFader.gml: an Anim_Create tween of the battle fader's
## alpha. The reference never calls it (Battle_End wipes the room fader instead), but it is part of the
## battle API surface and the node's doc comment points here.
func fade_fader(alpha : float, time : float) -> bool:
	if fader == null:
		return false

	var boot : GameBootstrap = GameBootstrap.instance
	var anim : AnimService = boot.anim if boot != null else null
	if anim == null:
		fader.alpha = alpha
		return true

	anim.destroy(fader, "alpha")
	var start : float = fader.alpha
	anim.tween(fader, "alpha", AnimTween.Linear, AnimEase.In, start, alpha - start, time)
	return true


## Step_2.gml death branch: stores the soul position and sends the game to the gameover room.
func on_player_died() -> void:
	if _player_died or _ended:
		return
	_player_died = true
	if player != null and is_instance_valid(player):
		player.set_battle_active(false)

	var boot : GameBootstrap = GameBootstrap.instance
	var temp : SaveZone = null
	if boot != null and boot.save != null:
		temp = boot.save.temp_general
	# battle_soul/Step_2.gml stores x - camera.x / y - camera.y (the camera is at 0,0 in
	# every 640x480 room) without rounding.
	if temp != null:
		temp.set(Flags.TempGameoverSoulX, soul.x if soul != null else 0.0)
		temp.set(Flags.TempGameoverSoulY, soul.y if soul != null else 0.0)

	var world : World = boot.world if boot != null else null
	if world != null and ResourceLoader.exists(GameOverScenePath):
		world.change_room(GameOverScenePath)
		return

	# No gameover room available: report the loss through the normal end path.
	end_battle(false)


# ------------------------------------------------------------- events glue

## Battle_CallEnemyEvent; a slot >= 0 limits the call to one enemy.
func call_enemy_event(enemy_event : int, slot : int = -1) -> void:
	# Battle_CallEnemyEvent.gml:10-34: -1 broadcasts to all three slots; any other value must be
	# a valid slot index (0..EnemySlotCount-1), otherwise the call is ignored and returns false.
	if slot != -1:
		if slot >= 0 and slot < EnemySlotCount and _enemies[slot] != null:
			_enemies[slot].notify(enemy_event)
		return

	for enemy : BattleEnemy in _enemies:
		if enemy != null:
			enemy.notify(enemy_event)


## Battle_CallSoulEventHurt.
func call_soul_event_hurt() -> void:
	if soul != null:
		soul.hurt()


## Battle_CallSoulEventBulletCollision.gml: validates the bullet and runs the soul's
## BULLET_COLLISION event. The soul checks its invulnerability timer and calls back into the
## bullet's SOUL_COLLISION event (battle_soul/Other_10.gml).
func call_soul_event_bullet_collision(bullet : BattleBullet = null) -> bool:
	if bullet != null and (bullet.destroyed or not _alive(bullet)):
		return false

	if soul == null or not _alive(soul):
		return false

	if bullet == null:
		# Caller without a specific bullet: keep the overlap scan but run it through the same
		# soul event so invulnerability and hurt are applied exactly once per hit.
		for item : Variant in bullets.duplicate():
			if item == null or not is_instance_valid(item):
				continue
			var other : BattleBullet = item
			if other.destroyed:
				continue
			if not other.bullet_rect.intersects(soul.soul_rect):
				continue
			soul.on_bullet_collision(other)
		return true

	soul.on_bullet_collision(bullet)
	return true


## Battle_CallBulletEventSoulCollision: the bullet's SOUL_COLLISION event (Other_10).
func call_bullet_event_soul_collision(bullet : BattleBullet) -> bool:
	if soul == null or not _alive(soul) or bullet.destroyed or not _alive(bullet):
		return false

	bullet.on_soul_collision()
	return true


## Adds a bullet to the board canvas and tracks it for step/turn-end dispatch.
func spawn_bullet(bullet : BattleBullet, position_value : Vector2) -> BattleBullet:
	bullet.battle = self
	bullet.position = position_value
	bullets.append(bullet)
	var parent : Node = board.board_canvas if board != null and board.board_canvas != null else self
	parent.add_child(bullet)
	return bullet
