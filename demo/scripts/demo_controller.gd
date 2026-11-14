class_name DemoTownController
extends Node3D

## Demo Controller for HexCivil Life Simulation
## Manages world clock, lighting cycle, and interactive UI for testing schedules, needs, and panic

@export var day_speed_multiplier: float = 6.0 ## 1 real sec = 6 game minutes (full day in 4 mins)
@export var sun_light: DirectionalLight3D
@export var world_environment: WorldEnvironment

var current_hour: float = 8.0 # Starts at 8:00 AM
var current_day: int = 1

# UI Elements
@onready var clock_label: Label = $CanvasLayer/Control/TopPanel/ClockLabel
@onready var state_label: Label = $CanvasLayer/Control/TopPanel/StateSummaryLabel
@onready var panic_btn: Button = $CanvasLayer/Control/BottomPanel/PanicButton
@onready var advance_btn: Button = $CanvasLayer/Control/BottomPanel/AdvanceHourButton
@onready var export_btn: Button = $CanvasLayer/Control/BottomPanel/ExportButton
@onready var speed_slider: HSlider = $CanvasLayer/Control/BottomPanel/SpeedSlider
@onready var speed_label: Label = $CanvasLayer/Control/BottomPanel/SpeedLabel

func _ready() -> void:
	if panic_btn:
		panic_btn.pressed.connect(_on_panic_pressed)
	if advance_btn:
		advance_btn.pressed.connect(_on_advance_hour_pressed)
	if export_btn:
		export_btn.pressed.connect(_on_export_pressed)
	if speed_slider:
		speed_slider.value_changed.connect(_on_speed_changed)

func _process(delta: float) -> void:
	# Advance World Clock
	var hour_step: float = (delta * day_speed_multiplier) / 60.0
	current_hour += hour_step
	if current_hour >= 24.0:
		current_hour -= 24.0
		current_day += 1

	# Update Sun DirectionalLight3D
	_update_sun_lighting()

	# Update Civilians with current hour
	var civilians: Array[Node] = get_tree().get_nodes_in_group("hex_civilians")
	for node in civilians:
		if node is HexCivilAgent:
			node.update_schedule(current_hour)

	# Update UI
	_update_ui(civilians)

func _update_sun_lighting() -> void:
	if not sun_light:
		return
	
	# Rotate sun around X-axis: 0h = down, 6h = sunrise (0 deg), 12h = noon (90 deg), 18h = sunset (180 deg)
	var sun_angle_deg: float = ((current_hour - 6.0) / 24.0) * 360.0
	sun_light.rotation_degrees.x = -sun_angle_deg
	sun_light.rotation_degrees.y = 45.0

	# Adjust energy during night
	if current_hour < 5.5 or current_hour > 19.5:
		sun_light.light_energy = 0.05 # Night moonlight
	elif current_hour >= 6.5 and current_hour <= 18.5:
		sun_light.light_energy = 1.0 # Daytime
	else:
		sun_light.light_energy = 0.4 # Dawn/Dusk

func _update_ui(civilians: Array[Node]) -> void:
	if clock_label:
		var hours: int = int(current_hour)
		var mins: int = int(fmod(current_hour, 1.0) * 60.0)
		var am_pm: String = "AM" if hours < 12 else "PM"
		var display_hour: int = hours % 12
		if display_hour == 0: display_hour = 12
		clock_label.text = "World Clock: %02d:%02d %s (Day %d) | Phase: %s" % [
			display_hour, mins, am_pm, current_day, _get_phase_name()
		]

	if state_label:
		var counts: Dictionary = {"IDLE": 0, "WORK": 0, "HOME": 0, "NEED": 0, "PANIC": 0}
		for c in civilians:
			if c is HexCivilAgent:
				match c.current_state:
					HexCivilEnums.AIState.IDLE: counts["IDLE"] += 1
					HexCivilEnums.AIState.GOING_TO_WORK, HexCivilEnums.AIState.WORK: counts["WORK"] += 1
					HexCivilEnums.AIState.HOME: counts["HOME"] += 1
					HexCivilEnums.AIState.DEALING_WITH_NEED: counts["NEED"] += 1
					HexCivilEnums.AIState.INTERRUPTED: counts["PANIC"] += 1

		state_label.text = "Civilians: %d Total | Working: %d | Resting/Home: %d | Idle: %d | Needs: %d | Panicking: %d" % [
			civilians.size(), counts["WORK"], counts["HOME"], counts["IDLE"], counts["NEED"], counts["PANIC"]
		]

func _get_phase_name() -> String:
	if current_hour >= 22.0 or current_hour < 6.0: return "Night (Rest)"
	if current_hour < 8.0: return "Morning (Wake/Breakfast)"
	if current_hour < 17.0: return "Day Shift (Working at POIs)"
	return "Evening (Tavern / Leisure)"

func _on_panic_pressed() -> void:
	# Trigger a simulated combat/monster threat at the town center
	var threat_center: Vector3 = Vector3(0.0, 0.0, 0.0)
	var civilians: Array[Node] = get_tree().get_nodes_in_group("hex_civilians")
	for node in civilians:
		if node is HexCivilAgent:
			var is_guard: bool = (node.profession == HexCivilEnums.Profession.GUARD)
			node.reactive_system.evaluate_threat(threat_center, node.global_position, 25.0, is_guard)
	print("[Demo] Threat triggered at town center! Civilians in 25m radius panicking!")

func _on_advance_hour_pressed() -> void:
	current_hour = fmod(current_hour + 2.0, 24.0)

func _on_speed_changed(val: float) -> void:
	day_speed_multiplier = val
	if speed_label:
		speed_label.text = "Simulation Speed: %dx" % int(val)

func _on_export_pressed() -> void:
	var path: String = "res://export_data/hex_civil_world.json"
	var success: bool = HexCivilExporter.export_world(self, path)
	if success:
		print("[Demo] Exported scene to ", path)

