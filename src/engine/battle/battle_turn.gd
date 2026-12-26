class_name BattleTurn
extends Node2D
## Port of objects/battle_turn: the per-turn event object created by encounter/enemy content
## (reference instance_create_depth(..., battle_turn)) and destroyed on turn end (Other_13
## instance_destroy()). Reference Create_0 and Step_0 are both empty files. The 37 BattleTurn
## slots live on Battle.set_turn_info()'s map (reference battle._turn_info), NOT on this node;
## the node only forwards the four turn events.

## Raised for Other_10 (TURN_PREPARATION_START).
signal turn_preparation_start

## Raised for Other_11 (TURN_PREPARATION_END).
signal turn_preparation_end

## Raised for Other_12 (TURN_START).
signal turn_start

## Raised for Other_13 (TURN_END) before the node destroys itself.
signal turn_end


## Dispatches one of the four turn events (Battle_CallTurnEvent equivalent).
func notify(battle_turn_event : int) -> void:
	match battle_turn_event:
		BattleTurnEvent.TurnPreparationStart:
			turn_preparation_start.emit()
		BattleTurnEvent.TurnPreparationEnd:
			turn_preparation_end.emit()
		BattleTurnEvent.TurnStart:
			turn_start.emit()
		BattleTurnEvent.TurnEnd:
			turn_end.emit()
			# Other_13.gml: instance_destroy().
			queue_free()
