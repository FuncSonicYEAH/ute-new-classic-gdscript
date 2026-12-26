class_name BattleDeathParticleLayer
extends Node2D
## Draw layer for the battle_death_particle particle system. Alarm_0.gml calls
## part_system_depth(_ps, DEPTH_BATTLE.ENEMY), while the source object itself never sets depth.

## Painter installed by the owning BattleDeathParticle (C# Action Painter -> Callable).
var painter : Callable = Callable()


func _draw() -> void:
	if painter.is_valid():
		painter.call()
