class_name HexCivilEnums
extends RefCounted

## State of civilian life simulation matching Civil AI architecture
enum AIState {
	IDLE = 0,
	GOING_TO_WORK = 1,
	WORK = 2,
	HOME = 3,
	DEALING_WITH_NEED = 4,
	INTERRUPTED = 5
}

## Smart Object / POI interaction types
enum PoiType {
	NONE = 0,
	BED = 1,
	CHAIR = 2,
	ANVIL_FORGE = 3,
	MARKET_STALL = 4,
	TAVERN_TABLE = 5,
	FARM_CROP = 6,
	GUARD_POST = 7,
	CAMPFIRE = 8,
	WELL_WATER = 9
}

## Civilian vital needs that degrade over time
enum NeedType {
	HUNGER = 0,
	FATIGUE = 1,
	SOCIAL = 2,
	FUN = 3
}

## Townsfolk professions / job roles
enum Profession {
	COMMONER = 0,
	BLACKSMITH = 1,
	MERCHANT = 2,
	FARMER = 3,
	GUARD = 4,
	TAVERN_KEEPER = 5
}

## Time of day phases based on a 24-hour world clock
enum TimeOfDayPhase {
	NIGHT = 0,           ## 22:00 - 06:00 (Sleep at home/bed)
	MORNING = 1,         ## 06:00 - 08:00 (Wake up, breakfast, wander)
	DAY_WORK = 2,        ## 08:00 - 17:00 (Job routine at workplace POI)
	EVENING_LEISURE = 3  ## 17:00 - 22:00 (Tavern, socializing, fun)
}

## Panic and threat severity levels
enum ThreatLevel {
	NONE = 0,
	SUSPICIOUS = 1,
	PANIC = 2
}

static func state_to_string(state: AIState) -> String:
	match state:
		AIState.IDLE: return "IDLE"
		AIState.GOING_TO_WORK: return "GOING_TO_WORK"
		AIState.WORK: return "WORK"
		AIState.HOME: return "HOME"
		AIState.DEALING_WITH_NEED: return "DEALING_WITH_NEED"
		AIState.INTERRUPTED: return "INTERRUPTED"
		_: return "UNKNOWN"

static func poi_type_to_string(type: PoiType) -> String:
	match type:
		PoiType.BED: return "BED"
		PoiType.CHAIR: return "CHAIR"
		PoiType.ANVIL_FORGE: return "ANVIL_FORGE"
		PoiType.MARKET_STALL: return "MARKET_STALL"
		PoiType.TAVERN_TABLE: return "TAVERN_TABLE"
		PoiType.FARM_CROP: return "FARM_CROP"
		PoiType.GUARD_POST: return "GUARD_POST"
		PoiType.CAMPFIRE: return "CAMPFIRE"
		PoiType.WELL_WATER: return "WELL_WATER"
		_: return "NONE"

static func profession_to_string(prof: Profession) -> String:
	match prof:
		Profession.BLACKSMITH: return "BLACKSMITH"
		Profession.MERCHANT: return "MERCHANT"
		Profession.FARMER: return "FARMER"
		Profession.GUARD: return "GUARD"
		Profession.TAVERN_KEEPER: return "TAVERN_KEEPER"
		_: return "COMMONER"

