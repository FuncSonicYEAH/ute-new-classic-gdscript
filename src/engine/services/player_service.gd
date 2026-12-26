class_name PlayerService
extends GameService
## Port of scripts/Player_*: the persistent player record (HP/LV/EXP/GOLD/ATK/DEF/SPD/INV, inventory
## identifiers, plot flags) plus the side-effecting helpers (damage, healing, level ups).
## The reference keeps all of it in <c>Storage_GetStaticGeneral()</c> (static.json, "general" unit) and every
## getter/setter is a single flag read/write; here the flags are typed properties and the whole record can be
## marshalled with to_static_general() / from_static_general().
## NOTE: <c>player_name</c> is the canonical name. The C# <c>Name</c> property (which shadowed Godot's
## Node.Name) is NOT ported: on a Node, <c>name</c> is the scene-tree node name (the service node is
## named "Player"). Use <c>player_name</c>, <c>get_player_name()</c> or <c>set_player_name()</c>.

signal hp_changed(previous : int, current : int)
signal level_up(level : int)
signal died
signal initial_data_applied(player : PlayerService)

## Port of ITEM_EMPTY (scripts/ItemType/ItemType.gml): the "no item" id every item setter accepts.
const ItemEmpty : String = ""

## Port of the level cap implied by Player_GetLvHpMax / Player_GetLvExp (1..20).
const MaxLv : int = 20

## Port of the object name stored by Player_CustomInitialData (battle_menu_fight_knife).
const DefaultBattleFightMenuObj : String = "battle_menu_fight_knife"

## Port of ITEM_STICK (Player_CustomInitialData's starting weapon).
const ItemStick : String = "stick"

## Port of ITEM_BANDAGE (Player_CustomInitialData's starting armor).
const ItemBandage : String = "bandage"

## Port of ITEM_DICE (seeded into the "items" inventory by Item_Custom).
const ItemDice : String = "dice"

## Port of ITEM_TOY_KNIFE (seeded into the "items" inventory by Item_Custom).
const ItemToyKnife : String = "toy_knife"

## Port of ITEM_FADED_RIBBON (seeded into the "items" inventory by Item_Custom).
const ItemFadedRibbon : String = "faded_ribbon"

## Port of ITEM_PHONE_TML (seeded into the "phones" inventory by Item_Custom).
const ItemPhoneTml : String = "phone_tml"

## Group the battle room nodes are expected to be in (reference <c>instance_exists(battle)</c>).
const BattleGroupName : String = "battle"

## Inventory ids created by Item_Custom, seeded through initial_data_applied.
const DefaultItemInventory : Array[String] = [ItemToyKnife, ItemFadedRibbon, ItemDice]

## Phone inventory ids created by Item_Custom, seeded through initial_data_applied.
const DefaultPhoneInventory : Array[String] = [ItemPhoneTml]

static var _room_names : Dictionary = {
	"-1": "--",
	"room_area_0": "Area 0",
}

var _hp : int = 0
var _hp_max : int = 0
var _lv : int = 0
var _atk : int = 0
var _def : int = 0
var _spd : int = 0
var _inv : int = 0
var _exp : int = 0
var _gold : int = 0
var _kills : int = 0
var _plot : int = 0
var _atk_item : int = 0
var _def_item : int = 0
var _spd_item : int = 0
var _inv_item : int = 0
var _player_name : String = "???"
var _item_weapon : String = ""
var _item_armor : String = ""
var _battle_fight_menu_obj : String = DefaultBattleFightMenuObj
var _text_typer_choice : int = -1
var _battle_active : bool = false
var _present_keys : Dictionary = {}  # String -> true (HashSet<string>)

## Port of Battle_GetPlayerTempAtk (the battle object's temporary attack bonus, 0 outside battle).
var battle_temp_atk : int = 0

## Port of Battle_GetPlayerTempDef.
var battle_temp_def : int = 0

## Port of Battle_GetPlayerTempSpd.
var battle_temp_spd : int = 0

## Port of Battle_GetPlayerTempInv.
var battle_temp_inv : int = 0

## Optional item-registry hook used by Player_SetItemWeapon / Player_SetItemArmor, standing in for
## <c>Item_GetTypeManager().IsEmptyOrValid(item)</c> (ITEM_EMPTY or a registered item id). A Callable(String) -> bool.
var item_validator : Callable = Callable()

## Optional hook standing in for the reference's <c>GetObjectBase(obj) == battle_menu_fight</c> check
## (the only C# side way to know which fight-menu objects exist). A Callable(String) -> bool.
var fight_menu_obj_validator : Callable = Callable()

## Port of Player_GetHp / Player_SetHp (FLAG_STATIC_HP). The reference setter is a bare flag write; the
## hp_changed and died notifications are this port's addition so the UI/HUD can react without polling
## (objects/battle_soul/Step_2.gml polls <c>Player_GetHp() &lt;= 0</c> in the reference).
var hp : int:
	get:
		return _hp
	set(value):
		var previous : int = _hp
		_hp = value
		_present_keys[Flags.StaticHp] = true
		if previous != _hp:
			hp_changed.emit(previous, _hp)
		if previous > 0 and _hp <= 0:
			died.emit()

## Port of Player_GetHpMax / Player_SetHpMax (FLAG_STATIC_HP_MAX).
var hp_max : int:
	get:
		return _hp_max
	set(value):
		_hp_max = value
		_present_keys[Flags.StaticHpMax] = true

## Port of Player_GetLv / Player_SetLv (FLAG_STATIC_LV).
var lv : int:
	get:
		return _lv
	set(value):
		_lv = value
		_present_keys[Flags.StaticLv] = true

## Port of Player_GetAtk / Player_SetAtk (FLAG_STATIC_ATK), the base attack before equipment.
var atk : int:
	get:
		return _atk
	set(value):
		_atk = value
		_present_keys[Flags.StaticAtk] = true

## Port of Player_GetDef / Player_SetDef (FLAG_STATIC_DEF), the base defense before equipment.
var def : int:
	get:
		return _def
	set(value):
		_def = value
		_present_keys[Flags.StaticDef] = true

## Port of Player_GetSpd / Player_SetSpd (FLAG_STATIC_SPD), the base speed before equipment.
var spd : int:
	get:
		return _spd
	set(value):
		_spd = value
		_present_keys[Flags.StaticSpd] = true

## Port of Player_GetInv / Player_SetInv (FLAG_STATIC_INV), the base inventory count.
var inv : int:
	get:
		return _inv
	set(value):
		_inv = value
		_present_keys[Flags.StaticInv] = true

## Port of Player_GetExp / Player_SetExp (FLAG_STATIC_EXP).
var exp_points : int:
	get:
		return _exp
	set(value):
		_exp = value
		_present_keys[Flags.StaticExp] = true

## Port of Player_GetGold / Player_SetGold (FLAG_STATIC_GOLD).
var gold : int:
	get:
		return _gold
	set(value):
		_gold = value
		_present_keys[Flags.StaticGold] = true

## Port of Player_GetKills / Player_SetKills (FLAG_STATIC_KILLS).
var kills : int:
	get:
		return _kills
	set(value):
		_kills = value
		_present_keys[Flags.StaticKills] = true

## Port of Player_GetPlot / Player_SetPlot (FLAG_STATIC_PLOT), the story progress index.
var plot : int:
	get:
		return _plot
	set(value):
		_plot = value
		_present_keys[Flags.StaticPlot] = true

## Port of Player_GetAtkItem / Player_SetAtkItem (FLAG_STATIC_ATK_ITEM), the weapon's attack bonus.
var atk_item : int:
	get:
		return _atk_item
	set(value):
		_atk_item = value
		_present_keys[Flags.StaticAtkItem] = true

## Port of Player_GetDefItem / Player_SetDefItem (FLAG_STATIC_DEF_ITEM), the armor's defense bonus.
var def_item : int:
	get:
		return _def_item
	set(value):
		_def_item = value
		_present_keys[Flags.StaticDefItem] = true

## Port of Player_GetSpdItem / Player_SetSpdItem (FLAG_STATIC_SPD_ITEM).
var spd_item : int:
	get:
		return _spd_item
	set(value):
		_spd_item = value
		_present_keys[Flags.StaticSpdItem] = true

## Port of Player_GetInvItem / Player_SetInvItem (FLAG_STATIC_INV_ITEM).
var inv_item : int:
	get:
		return _inv_item
	set(value):
		_inv_item = value
		_present_keys[Flags.StaticInvItem] = true

## Port of Player_GetName / Player_SetName (FLAG_STATIC_NAME, default "???").
var player_name : String:
	get:
		return _player_name
	set(value):
		_player_name = value
		_present_keys[Flags.StaticName] = true

## Port of Player_GetItemWeapon (FLAG_STATIC_ITEM_WEAPON, default "").
var item_weapon : String:
	get:
		return _item_weapon
	set(value):
		_item_weapon = value
		_present_keys[Flags.StaticItemWeapon] = true

## Port of Player_GetItemArmor (FLAG_STATIC_ITEM_ARMOR, default "").
var item_armor : String:
	get:
		return _item_armor
	set(value):
		_item_armor = value
		_present_keys[Flags.StaticItemArmor] = true

## Port of Player_GetBattleFightMenuObj (FLAG_STATIC_BATTLE_MENU_FIGHT_OBJ): the fight-menu object name.
## The reference returns -1 when the object's base is not <c>battle_menu_fight</c>; with no C# object
## registry the stored name is returned and fight_menu_obj_validator (when set) decides validity,
## returning "" for an invalid entry so callers can compare against ItemEmpty.
var battle_fight_menu_obj : String:
	get:
		if fight_menu_obj_validator.is_valid() and not fight_menu_obj_validator.call(_battle_fight_menu_obj):
			return ""
		return _battle_fight_menu_obj
	set(value):
		_battle_fight_menu_obj = value
		_present_keys[Flags.StaticBattleMenuFightObj] = true

## Port of Player_GetTextTyperChoice (FLAG_TEMP_TEXT_TYPER_CHOICE, default -1).
var text_typer_choice : int:
	get:
		return _text_typer_choice
	set(value):
		_text_typer_choice = value

## Port of Player_IsInBattle (reference <c>instance_exists(battle)</c>). True while a battle node is in
## BattleGroupName or the battle layer explicitly marked the battle active.
var is_in_battle : bool:
	get:
		return _battle_active or (is_inside_tree() and not get_tree().get_nodes_in_group(BattleGroupName).is_empty())

## Port of Player_GetAtkTotal: base + weapon + the battle's temporary bonus while a battle is running.
var atk_total : int:
	get:
		return _atk + _atk_item + (battle_temp_atk if is_in_battle else 0)

## Port of Player_GetDefTotal: base + armor + the battle's temporary bonus while in battle.
var def_total : int:
	get:
		return _def + _def_item + (battle_temp_def if is_in_battle else 0)

## Port of Player_GetSpdTotal: base + item + the battle's temporary bonus while in battle.
var spd_total : int:
	get:
		return _spd + _spd_item + (battle_temp_spd if is_in_battle else 0)

## Port of Player_GetInvTotal: base + item + the battle's temporary bonus while in battle.
var inv_total : int:
	get:
		return _inv + _inv_item + (battle_temp_inv if is_in_battle else 0)


## Port of the Storage_Custom -> Player_CustomInitialData call: initialise, then seed defaults.
func init() -> void:
	# The reference setters validate against live registries (Item_GetTypeManager in
	# Player_SetItemWeapon/Armor, GetObjectBase(obj)==battle_menu_fight in
	# Player_SetBattleFightMenuObj). Resolve them lazily so service init order stays irrelevant.
	item_validator = Callable(self, "_is_known_item_id")
	fight_menu_obj_validator = Callable(self, "_is_known_fight_menu_obj")
	reset()


## Resets the record to Player_CustomInitialData and clears battle-only state, then raises
## initial_data_applied.
func reset() -> void:
	_battle_active = false
	battle_temp_atk = 0
	battle_temp_def = 0
	battle_temp_spd = 0
	battle_temp_inv = 0
	_text_typer_choice = -1
	custom_initial_data()
	initial_data_applied.emit(self)


## Port of scripts/Player_CustomInitialData/Player_CustomInitialData.gml: name PLAYER, LV 1, HP 20/20,
## ATK 10, DEF 10, SPD 2, INV 40, fight menu object battle_menu_fight_knife, weapon stick, armor bandage.
## The reference also fills the items/phones inventories; that belongs to Item_Custom and is signalled
## through DefaultItemInventory, DefaultPhoneInventory and initial_data_applied.
func custom_initial_data() -> void:
	# scripts/Player_CustomInitialData writes exactly eleven flags through the Player_Set*
	# setters: Name/Lv/HpMax/Hp/Atk/Def/Spd/Inv/BattleFightMenuObj/ItemWeapon/ItemArmor.
	# Exp/Gold/Kills/Plot and the four item bonuses are never written here: their getters fall
	# back to 0 while the zone has no key, so the cached fields reset without marking the keys.
	_present_keys.clear()
	_player_name = "PLAYER"
	_present_keys[Flags.StaticName] = true
	_lv = 1
	_present_keys[Flags.StaticLv] = true
	_hp_max = 20
	_present_keys[Flags.StaticHpMax] = true
	_hp = 20
	_present_keys[Flags.StaticHp] = true
	_atk = 10
	_present_keys[Flags.StaticAtk] = true
	_def = 10
	_present_keys[Flags.StaticDef] = true
	_spd = 2
	_present_keys[Flags.StaticSpd] = true
	_inv = 40
	_present_keys[Flags.StaticInv] = true
	_exp = 0
	_gold = 0
	_kills = 0
	_plot = 0
	_atk_item = 0
	_def_item = 0
	_spd_item = 0
	_inv_item = 0
	_battle_fight_menu_obj = DefaultBattleFightMenuObj
	_present_keys[Flags.StaticBattleMenuFightObj] = true
	_item_weapon = ItemEmpty
	_present_keys[Flags.StaticItemWeapon] = true
	_item_armor = ItemEmpty
	_present_keys[Flags.StaticItemArmor] = true
	set_item_weapon(ItemStick)
	set_item_armor(ItemBandage)

	# scripts/Player_CustomInitialData/Player_CustomInitialData.gml:12-18 also seeds the
	# inventories (items: toy knife, faded ribbon, dice; phones: TML phone). Item_Custom only
	# registers the inventory containers, so Player_CustomInitialData is the sole owner of
	# the starting items at boot (Storage_Custom) and on New Game (menu/Alarm_0).
	if ItemService.instance != null:
		ItemService.instance.apply_initial_inventory()


## Port of scripts/Player_GetName/Player_GetName.gml, kept for GML traceability. Named get_player_name
## because Node.get_name() already exists and overriding it would break code that asks for the node name.
func get_player_name() -> String:
	return _player_name


## Port of scripts/Player_SetName/Player_SetName.gml (renamed; see get_player_name()).
func set_player_name(new_name : String) -> void:
	_player_name = new_name


## Port of scripts/Player_GetTextTyperChoice/Player_GetTextTyperChoice.gml.
func get_text_typer_choice() -> int:
	return _text_typer_choice


## Port of the FLAG_TEMP_TEXT_TYPER_CHOICE write done by the text typer.
func set_text_typer_choice(choice : int) -> void:
	_text_typer_choice = choice


## Port of scripts/Player_SetItemWeapon/Player_SetItemWeapon.gml: rejects ids the item registry does not
## know (empty id always allowed), otherwise stores the weapon id and returns true.
func set_item_weapon(item : String) -> bool:
	if not _is_valid_item(item):
		return false

	item_weapon = item
	return true


## Port of scripts/Player_SetItemArmor/Player_SetItemArmor.gml: same validation as the weapon setter.
func set_item_armor(item : String) -> bool:
	if not _is_valid_item(item):
		return false

	item_armor = item
	return true


## Port of scripts/Player_SetBattleFightMenuObj/Player_SetBattleFightMenuObj.gml: accepts only objects whose
## base is battle_menu_fight. Without a validator the non-empty name is accepted; "" is always rejected,
## matching GetObjectBase(-1) failing the reference check.
func set_battle_fight_menu_obj(obj : String) -> bool:
	if obj.is_empty():
		return false

	if fight_menu_obj_validator.is_valid() and not fight_menu_obj_validator.call(obj):
		return false

	_battle_fight_menu_obj = obj
	return true


## Port of scripts/Player_Hurt/Player_Hurt.gml: negative damage heals, otherwise HP drops to a minimum of
## zero (no death handling here -- the reference lets objects/battle_soul poll for HP &lt;= 0).
func hurt(damage : int) -> bool:
	if damage < 0:
		return heal(-damage)

	if damage > 0:
		hp = maxi(0, hp - damage)

	return true


## Port of scripts/Player_Heal/Player_Heal.gml: negative healing hurts; HP never exceeds HpMax.
func heal(heal_amount : int) -> bool:
	if heal_amount < 0:
		return hurt(-heal_amount)

	if heal_amount > 0:
		hp = mini(hp_max, hp + heal_amount)

	return true


## Port of scripts/Player_LvUp/Player_LvUp.gml: sets LV, then recomputes HP max / ATK / DEF from the level
## curves. Current HP is deliberately not healed (the reference does not restore HP on level up).
## Raises level_up (port addition).
func lv_up(new_lv : int) -> bool:
	lv = new_lv
	hp_max = get_lv_hp_max(new_lv)
	atk = get_lv_atk(new_lv)
	def = get_lv_def(new_lv)
	level_up.emit(new_lv)
	return true


## Port of scripts/Player_UpdateLv/Player_UpdateLv.gml: levels up while the next level's EXP threshold
## exists and the current EXP reaches it. Returns true if at least one level was gained.
func update_lv() -> bool:
	var result : bool = false
	while get_lv_exp(lv + 1) != -1 and exp_points >= get_lv_exp(lv + 1):
		lv_up(lv + 1)
		result = true

	return result


## Port of scripts/Player_CalculateDamage/Player_CalculateDamage.gml:
## <c>damage += hp &gt;= 20 ? ceil((hp-20)/10) : 0; damage -= def/5; round; clamp(min, max)</c>.
## GameMaker's round is banker's rounding (C# MidpointRounding.ToEven); round() here uses half away from
## zero, so _round_to_even reproduces the reference's MidpointRounding.ToEven.
func calculate_damage(base_damage : float, min_damage : float = 0.0, max_damage : float = INF) -> int:
	var damage : float = base_damage
	if hp >= 20:
		damage += ceil(float(hp - 20) / 10.0)

	damage -= float(def_total) / 5.0
	var rounded : float = _round_to_even(damage)
	var clamped : float = clampf(rounded, min_damage, max_damage)
	return int(_round_to_even(clamped))


## Port of scripts/Player_GetLvHpMax/Player_GetLvHpMax.gml: <c>LV &gt;= 20 ? 99 : 20+(LV-1)*4</c>.
static func get_lv_hp_max(level : int) -> int:
	return 99 if level >= MaxLv else 20 + ((level - 1) * 4)


## Port of scripts/Player_GetLvAtk/Player_GetLvAtk.gml: <c>10+(LV-1)*2</c>.
static func get_lv_atk(level : int) -> int:
	return 10 + ((level - 1) * 2)


## Port of scripts/Player_GetLvDef/Player_GetLvDef.gml: <c>10+ceil((LV-4)/4)</c> (LV 1..4 -> 10, LV 5 -> 11).
static func get_lv_def(level : int) -> int:
	return 10 + int(ceil(float(level - 4) / 4.0))


## Port of scripts/Player_GetLvExp/Player_GetLvExp.gml: EXP needed to reach <paramref name="level"/>,
## or -1 when the level is not in the table (which stops Player_UpdateLv).
static func get_lv_exp(level : int) -> int:
	match level:
		2: return 10
		3: return 30
		4: return 70
		5: return 120
		6: return 200
		7: return 300
		8: return 500
		9: return 800
		10: return 1200
		11: return 1700
		12: return 2500
		13: return 3500
		14: return 5000
		15: return 7000
		16: return 10000
		17: return 15000
		18: return 25000
		19: return 50000
		20: return 99999
		_: return -1


## Port of scripts/Player_GetRoomName/Player_GetRoomName.gml: -1 -> "--", room_area_0 -> "Area 0",
## anything else -> "". Room keys are registered with register_room_name().
static func get_room_name(room : String) -> String:
	if room.is_empty():
		return ""
	return String(_room_names.get(room, ""))


## Adds a room display name for get_room_name() (the reference switch hard-codes its rooms;
## later ports register theirs here instead of editing this file).
static func register_room_name(room : String, display_name : String) -> void:
	_room_names[room] = display_name


## Tells the record a battle is running when no battle node carries BattleGroupName.
func set_battle_active(active : bool) -> void:
	_battle_active = active


## Port of the battle object's per-battle stat bonuses: sets the four temporary values at once.
func set_battle_temps(p_atk : int, p_def : int, p_spd : int, p_inv : int) -> void:
	battle_temp_atk = p_atk
	battle_temp_def = p_def
	battle_temp_spd = p_spd
	battle_temp_inv = p_inv


## Port of the battle creation defaults (<c>_player_temp_atk/def/spd/inv = 0</c>).
func clear_battle_temps() -> void:
	set_battle_temps(0, 0, 0, 0)


## Marshals the record into the static "general" storage unit using the FLAG_STATIC_* keys, so SaveService
## can persist it (reference: every Player_Set* writes into Storage_GetStaticGeneral(), and
## Player_CustomInitialData writes only eleven of the keys). Only the keys the record currently
## holds are returned; the rest stay absent so the zone matches the reference's key set.
func to_static_general() -> Dictionary:
	var all : Dictionary = {
		Flags.StaticName: _player_name,
		Flags.StaticLv: _lv,
		Flags.StaticHpMax: _hp_max,
		Flags.StaticHp: _hp,
		Flags.StaticAtk: _atk,
		Flags.StaticAtkItem: _atk_item,
		Flags.StaticDef: _def,
		Flags.StaticDefItem: _def_item,
		Flags.StaticSpd: _spd,
		Flags.StaticSpdItem: _spd_item,
		Flags.StaticInv: _inv,
		Flags.StaticInvItem: _inv_item,
		Flags.StaticExp: _exp,
		Flags.StaticGold: _gold,
		Flags.StaticKills: _kills,
		Flags.StaticPlot: _plot,
		Flags.StaticItemWeapon: _item_weapon,
		Flags.StaticItemArmor: _item_armor,
		Flags.StaticBattleMenuFightObj: _battle_fight_menu_obj,
	}
	var present : Dictionary = {}
	for key : String in all.keys():
		if _present_keys.has(key):
			present[key] = all[key]

	return present


## Restores the record from a static "general" unit keyed with FLAG_STATIC_* (accepts plain values or
## Godot Variants, so either storage representation loads). Missing keys read their reference getter
## defaults (Player_GetName "???", Player_GetLv 1, every other numeric getter 0; the set-less Hp/HpMax/
## Atk/Def/Spd/Inv read undefined in GML and are represented as 0 here; item ids read "").
func from_static_general(source : Dictionary) -> void:
	if source == null:
		return

	var previous_hp : int = _hp

	# Fields are written directly so loading a save does not fire spurious died / level_up notifications;
	# only a real HP change is reported to the HUD. A missing key falls back to the reference getter
	# default instead of keeping the previous record's value.
	var name_value : Variant = _read_string(source, Flags.StaticName)
	_player_name = name_value if name_value != null else "???"
	_lv = _read_int_or(source, Flags.StaticLv, 1)
	_hp_max = _read_int_or(source, Flags.StaticHpMax, 0)
	_hp = _read_int_or(source, Flags.StaticHp, 0)
	_atk = _read_int_or(source, Flags.StaticAtk, 0)
	_atk_item = _read_int_or(source, Flags.StaticAtkItem, 0)
	_def = _read_int_or(source, Flags.StaticDef, 0)
	_def_item = _read_int_or(source, Flags.StaticDefItem, 0)
	_spd = _read_int_or(source, Flags.StaticSpd, 0)
	_spd_item = _read_int_or(source, Flags.StaticSpdItem, 0)
	_inv = _read_int_or(source, Flags.StaticInv, 0)
	_inv_item = _read_int_or(source, Flags.StaticInvItem, 0)
	_exp = _read_int_or(source, Flags.StaticExp, 0)
	_gold = _read_int_or(source, Flags.StaticGold, 0)
	_kills = _read_int_or(source, Flags.StaticKills, 0)
	_plot = _read_int_or(source, Flags.StaticPlot, 0)
	var weapon_value : Variant = _read_string(source, Flags.StaticItemWeapon)
	_item_weapon = weapon_value if weapon_value != null else ""
	var armor_value : Variant = _read_string(source, Flags.StaticItemArmor)
	_item_armor = armor_value if armor_value != null else ""
	var fight_obj_value : Variant = _read_string(source, Flags.StaticBattleMenuFightObj)
	_battle_fight_menu_obj = fight_obj_value if fight_obj_value != null else ""

	_present_keys.clear()
	for key : Variant in source.keys():
		_present_keys[String(key)] = true

	if previous_hp != _hp:
		hp_changed.emit(previous_hp, _hp)


## Port of Player_SetBattleFightMenuObj's validator: the C# object registry is replaced with a check for
## global script classes named like a fight-menu object ("BattleMenuFight", "BattleMenuFightKnife").
func _is_known_fight_menu_obj(obj : String) -> bool:
	if obj == "battle_menu_fight" or obj == "battle_menu_fight_knife":
		return true
	var pascal : String = ""
	for part : String in obj.split("_", false):
		pascal += part.substr(0, 1).to_upper() + part.substr(1)
	for entry : Dictionary in ProjectSettings.get_global_class_list():
		if String(entry.get("class", "")) == pascal:
			return true
	return false


func _is_valid_item(item : String) -> bool:
	if item == ItemEmpty:
		return true
	return not item_validator.is_valid() or bool(item_validator.call(item))


## Port of Item_GetTypeManager().IsEmptyOrValid(item), the check inside Player_SetItemWeapon /
## Player_SetItemArmor: empty resets the slot, any other id must be a registered item type.
func _is_known_item_id(item : String) -> bool:
	if GameBootstrap.instance == null or GameBootstrap.instance.items == null:
		return true
	return GameBootstrap.instance.items.get_type_manager().is_empty_or_valid(item)


## C# Math.Round(value, MidpointRounding.ToEven): round half to even, like banker's rounding.
static func _round_to_even(value : float) -> float:
	# C# Math.Round keeps the sign of zero for values in (-0.5, 0]; GDScript floor() would give -1.
	if value == 0.0:
		return value
	return snappedf(value, 1.0)


func _read_int_or(source : Dictionary, key : String, default_value : int) -> int:
	var parsed : Variant = _read_int(source, key)
	return default_value if parsed == null else int(parsed)


## Returns int or null (C# int? ReadInt).
static func _read_int(source : Dictionary, key : String) -> Variant:
	if not source.has(key):
		return null

	var raw : Variant = source[key]
	match typeof(raw):
		TYPE_INT:
			return int(raw)
		TYPE_FLOAT:
			return int(_round_to_even(float(raw)))
		TYPE_BOOL:
			return 1 if raw else 0
		_:
			return null


## Returns String or null.
static func _read_string(source : Dictionary, key : String) -> Variant:
	if not source.has(key):
		return null

	var raw : Variant = source[key]
	match typeof(raw):
		TYPE_STRING, TYPE_STRING_NAME:
			return String(raw)
		_:
			return null
