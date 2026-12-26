class_name BattleTurnIndex
extends RefCounted
## Indices into the 37-slot turn parameter array (reference BATTLE_TURN enum).
## C# named this enum BattleTurn; in GDScript the global class name BattleTurn is the battle_turn node
## (battle/battle_turn.gd), so the enum is called BattleTurnIndex here.

enum {
	TurnTime,
	BoardX,
	BoardY,
	BoardUp,
	BoardDown,
	BoardLeft,
	BoardRight,
	BoardMoveTween,
	BoardMoveEase,
	BoardMoveMode,
	BoardMoveSpeed,
	BoardMoveDuration,
	BoardSizeTween,
	BoardSizeEase,
	BoardSizeMode,
	BoardSizeSpeed,
	BoardSizeDuration,
	BoardResetX,
	BoardResetY,
	BoardResetUp,
	BoardResetDown,
	BoardResetLeft,
	BoardResetRight,
	BoardResetMoveTween,
	BoardResetMoveEase,
	BoardResetMoveMode,
	BoardResetMoveSpeed,
	BoardResetMoveDuration,
	BoardResetSizeTween,
	BoardResetSizeEase,
	BoardResetSizeMode,
	BoardResetSizeSpeed,
	BoardResetSizeDuration,
	SoulX,
	SoulY,
}
