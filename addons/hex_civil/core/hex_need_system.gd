class_name HexNeedSystem
extends RefCounted

## Tracks and updates vital needs for a civilian agent (0.0 to 100.0)

signal need_critical(need_type: int, current_val: float)
signal need_satisfied(need_type: int, current_val: float)

var hunger: float = 85.0
var fatigue: float = 90.0
var social: float = 75.0
var fun: float = 70.0

## Degradation rates per real second (at 1x time scale)
var hunger_decay: float = 0.04
var fatigue_decay: float = 0.025
var social_decay: float = 0.03
var fun_decay: float = 0.02

## Critical thresholds below which the civilian must abandon current task to satisfy the need
var critical_hunger_threshold: float = 25.0
var critical_fatigue_threshold: float = 20.0
var critical_social_threshold: float = 15.0
var critical_fun_threshold: float = 15.0

## Weights for prioritization when multiple needs are low
var hunger_weight: float = 1.4
var fatigue_weight: float = 1.6
var social_weight: float = 0.9
var fun_weight: float = 0.7

func tick(delta: float, time_multiplier: float = 1.0) -> void:
	var step: float = delta * time_multiplier
	hunger = maxf(0.0, hunger - hunger_decay * step)
	fatigue = maxf(0.0, fatigue - fatigue_decay * step)
	social = maxf(0.0, social - social_decay * step)
	fun = maxf(0.0, fun - fun_decay * step)

	if hunger <= critical_hunger_threshold:
		need_critical.emit(HexCivilEnums.NeedType.HUNGER, hunger)
	if fatigue <= critical_fatigue_threshold:
		need_critical.emit(HexCivilEnums.NeedType.FATIGUE, fatigue)
	if social <= critical_social_threshold:
		need_critical.emit(HexCivilEnums.NeedType.SOCIAL, social)
	if fun <= critical_fun_threshold:
		need_critical.emit(HexCivilEnums.NeedType.FUN, fun)

func get_most_urgent_need() -> int:
	var most_urgent: int = -1
	var highest_urgency: float = 0.0

	# Urgency is how far below critical threshold the need has dropped, multiplied by weight
	if hunger < critical_hunger_threshold:
		var urgency: float = (critical_hunger_threshold - hunger) * hunger_weight
		if urgency > highest_urgency:
			highest_urgency = urgency
			most_urgent = HexCivilEnums.NeedType.HUNGER

	if fatigue < critical_fatigue_threshold:
		var urgency: float = (critical_fatigue_threshold - fatigue) * fatigue_weight
		if urgency > highest_urgency:
			highest_urgency = urgency
			most_urgent = HexCivilEnums.NeedType.FATIGUE

	if social < critical_social_threshold:
		var urgency: float = (critical_social_threshold - social) * social_weight
		if urgency > highest_urgency:
			highest_urgency = urgency
			most_urgent = HexCivilEnums.NeedType.SOCIAL

	if fun < critical_fun_threshold:
		var urgency: float = (critical_fun_threshold - fun) * fun_weight
		if urgency > highest_urgency:
			highest_urgency = urgency
			most_urgent = HexCivilEnums.NeedType.FUN

	return most_urgent

func satisfy_need(need_type: int, amount: float) -> void:
	match need_type:
		HexCivilEnums.NeedType.HUNGER:
			hunger = minf(100.0, hunger + amount)
			need_satisfied.emit(need_type, hunger)
		HexCivilEnums.NeedType.FATIGUE:
			fatigue = minf(100.0, fatigue + amount)
			need_satisfied.emit(need_type, fatigue)
		HexCivilEnums.NeedType.SOCIAL:
			social = minf(100.0, social + amount)
			need_satisfied.emit(need_type, social)
		HexCivilEnums.NeedType.FUN:
			fun = minf(100.0, fun + amount)
			need_satisfied.emit(need_type, fun)

func get_need_value(need_type: int) -> float:
	match need_type:
		HexCivilEnums.NeedType.HUNGER: return hunger
		HexCivilEnums.NeedType.FATIGUE: return fatigue
		HexCivilEnums.NeedType.SOCIAL: return social
		HexCivilEnums.NeedType.FUN: return fun
		_: return 0.0

func to_dict() -> Dictionary:
	return {
		"hunger": hunger,
		"fatigue": fatigue,
		"social": social,
		"fun": fun
	}

func from_dict(dict: Dictionary) -> void:
	if dict.has("hunger"): hunger = float(dict["hunger"])
	if dict.has("fatigue"): fatigue = float(dict["fatigue"])
	if dict.has("social"): social = float(dict["social"])
	if dict.has("fun"): fun = float(dict["fun"])

