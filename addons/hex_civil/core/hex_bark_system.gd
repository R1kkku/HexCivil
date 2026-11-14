class_name HexBarkSystem
extends RefCounted

## Manages contextual dialogue lines, speech bubbles, and cooldowns for civilian agents

signal bark_emitted(speaker_name: String, text: String, duration: float, is_urgent: bool)

var min_cooldown: float = 12.0
var max_cooldown: float = 24.0
var current_cooldown_timer: float = 5.0
var last_bark_text: String = ""

const BARK_POOLS: Dictionary = {
	"greeting": [
		"Good day to you, traveler!",
		"Fine weather in the realm today.",
		"Peace be upon your travels.",
		"Hail, friend!",
		"Mind your purse around the alleys."
	],
	"blacksmith": [
		"Striking while the iron is hot!",
		"Need to stoke the embers higher.",
		"Nothing beats honest steel and cold water.",
		"Another horseshoe finished."
	],
	"merchant": [
		"Fresh wares straight from the caravan!",
		"Best prices north of the capital!",
		"Coins clinking is music to my ears.",
		"Come, see what exotic goods I carry!"
	],
	"farmer": [
		"A bountiful harvest this season, gods willing.",
		"Tending the soil is honest toil.",
		"Rain tomorrow would do the barley wonders."
	],
	"guard": [
		"Keep your blades sheathed in the town square.",
		"All quiet on my patrol.",
		"No funny business under my watch.",
		"Citizen, report any suspicious travelers."
	],
	"tavern": [
		"Pour me another flagon of dark ale!",
		"Did you hear the rumors from the mountain pass?",
		"Ah, nothing warms the bones like the hearth!",
		"Lute player, play that tavern jig again!"
	],
	"tired": [
		"My bones ache... I need my bed.",
		"*Yawns* It has been a grueling shift.",
		"I can barely keep my eyes open."
	],
	"hungry": [
		"My stomach is rumbling fiercely.",
		"I could devour a roasted boar right now.",
		"Need to grab a bite to eat."
	],
	"panic": [
		"Guards! Protect us!",
		"Weapons! Run for your lives!",
		"Monsters in the town! Flee!",
		"Mercy, have mercy!",
		"Get inside and lock the doors!"
	]
}

func tick(delta: float, agent_state: int, profession: int, most_urgent_need: int, speaker_name: String) -> void:
	if current_cooldown_timer > 0.0:
		current_cooldown_timer -= delta
		return

	# Reset timer
	current_cooldown_timer = randf_range(min_cooldown, max_cooldown)

	# Pick appropriate line
	var category: String = "greeting"
	
	if agent_state == HexCivilEnums.AIState.INTERRUPTED:
		trigger_panic_bark(speaker_name)
		return
	elif agent_state == HexCivilEnums.AIState.DEALING_WITH_NEED:
		if most_urgent_need == HexCivilEnums.NeedType.FATIGUE:
			category = "tired"
		elif most_urgent_need == HexCivilEnums.NeedType.HUNGER:
			category = "hungry"
	elif agent_state == HexCivilEnums.AIState.WORK:
		match profession:
			HexCivilEnums.Profession.BLACKSMITH: category = "blacksmith"
			HexCivilEnums.Profession.MERCHANT: category = "merchant"
			HexCivilEnums.Profession.FARMER: category = "farmer"
			HexCivilEnums.Profession.GUARD: category = "guard"
			_: category = "greeting"
	elif agent_state == HexCivilEnums.AIState.IDLE:
		category = "tavern" if randf() < 0.5 else "greeting"

	say_random_from_category(category, speaker_name, false)

func trigger_panic_bark(speaker_name: String) -> void:
	# Panic barks bypass the standard ambient timer
	say_random_from_category("panic", speaker_name, true)
	current_cooldown_timer = randf_range(4.0, 7.0)

func say_random_from_category(cat: String, speaker_name: String, is_urgent: bool) -> void:
	if not BARK_POOLS.has(cat):
		return
	var lines: Array = BARK_POOLS[cat]
	if lines.is_empty():
		return
	var idx: int = randi() % lines.size()
	var line: String = lines[idx]
	last_bark_text = line
	var duration: float = 3.5 if not is_urgent else 2.5
	bark_emitted.emit(speaker_name, line, duration, is_urgent)

