class_name HexScheduleSystem
extends RefCounted

## Manages 24-hour daily routine schedules for civilian agents

var profession: int = HexCivilEnums.Profession.COMMONER

# Standard shift boundaries (in 24-hour float format)
var wake_up_hour: float = 6.0
var work_start_hour: float = 8.0
var work_end_hour: float = 17.0
var sleep_hour: float = 22.0

func _init(p_profession: int = HexCivilEnums.Profession.COMMONER) -> void:
	profession = p_profession
	apply_profession_defaults()

func apply_profession_defaults() -> void:
	match profession:
		HexCivilEnums.Profession.GUARD:
			# Guards have staggered/vigilant shifts
			wake_up_hour = 5.0
			work_start_hour = 6.0
			work_end_hour = 20.0
			sleep_hour = 23.0
		HexCivilEnums.Profession.TAVERN_KEEPER:
			# Tavern keepers wake later, work into the night
			wake_up_hour = 10.0
			work_start_hour = 12.0
			work_end_hour = 23.5
			sleep_hour = 1.0
		HexCivilEnums.Profession.FARMER:
			# Farmers wake up at dawn
			wake_up_hour = 5.0
			work_start_hour = 6.0
			work_end_hour = 18.0
			sleep_hour = 21.0
		_:
			wake_up_hour = 6.0
			work_start_hour = 8.0
			work_end_hour = 17.0
			sleep_hour = 22.0

## Returns the expected AIState based on current 24-hour clock
func get_scheduled_state(current_hour: float) -> int:
	var phase: int = get_phase_for_hour(current_hour)
	match phase:
		HexCivilEnums.TimeOfDayPhase.NIGHT:
			return HexCivilEnums.AIState.HOME
		HexCivilEnums.TimeOfDayPhase.MORNING:
			return HexCivilEnums.AIState.IDLE
		HexCivilEnums.TimeOfDayPhase.DAY_WORK:
			return HexCivilEnums.AIState.WORK
		HexCivilEnums.TimeOfDayPhase.EVENING_LEISURE:
			return HexCivilEnums.AIState.IDLE
		_:
			return HexCivilEnums.AIState.IDLE

## Returns the current time phase for an hour
func get_phase_for_hour(hour: float) -> int:
	# Normalize hour to 0.0 - 24.0
	hour = fmod(hour, 24.0)
	if hour < 0.0:
		hour += 24.0

	# Night check (wraps past midnight)
	if sleep_hour > wake_up_hour:
		if hour >= sleep_hour or hour < wake_up_hour:
			return HexCivilEnums.TimeOfDayPhase.NIGHT
	else:
		if hour >= sleep_hour and hour < wake_up_hour:
			return HexCivilEnums.TimeOfDayPhase.NIGHT

	# Morning check
	if hour >= wake_up_hour and hour < work_start_hour:
		return HexCivilEnums.TimeOfDayPhase.MORNING

	# Work check
	if hour >= work_start_hour and hour < work_end_hour:
		return HexCivilEnums.TimeOfDayPhase.DAY_WORK

	# Leisure check
	return HexCivilEnums.TimeOfDayPhase.EVENING_LEISURE

