class_name EncounterDefinition
extends RefCounted
## Port of one global._encounter entry: the ten fields written by scripts/Encounter_Set/Encounter_Set.gml
## (enemy_0, enemy_1, enemy_2, menu_dialog, bgm, menu_mercy_flee_enabled, quick, soul_x, soul_y).

## Encounter id (ds_map key).
var id : int = 0

## Port of enemy_0 (reference default -1; null here).
var enemy0 : String = ""

## Port of enemy_1 (reference default -1; null here).
var enemy1 : String = ""

## Port of enemy_2 (reference default -1; null here).
var enemy2 : String = ""

## Port of menu_dialog, shown by the battle menu.
var menu_dialog : String = ""

## Port of bgm (reference default -1; null here).
var bgm : String = ""

## Port of menu_mercy_flee_enabled (reference default true).
var menu_mercy_flee_enabled : bool = true

## Port of pause_bgm (reference default true): Encounter_Start pauses music slot 0.
var pause_bgm : bool = true

## Port of quick (reference default false): halves the encounter animation timings.
var quick : bool = false

## Port of soul_x (reference default 48).
var soul_x : float = EncounterService.DefaultSoulX

## Port of soul_y (reference default 454).
var soul_y : float = EncounterService.DefaultSoulY


## Port of Encounter_GetEnemy's slot switch; null when the slot is empty or out of range.
## (Slots are stored as "" for "no enemy", which is the port's stand-in for the reference -1.)
func get_enemy(slot : int) -> String:
	match slot:
		0:
			return enemy0
		1:
			return enemy1
		2:
			return enemy2
		_:
			return ""
