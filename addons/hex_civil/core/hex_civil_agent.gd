class_name HexCivilAgent
extends CharacterBody3D

## Full civilian agent controller managing Needs, Schedules, POI Claims, and Reactions

signal state_changed(old_state: int, new_state: int)
signal bark_triggered(text: String, duration: float)

@export_group("Identity")
@export var agent_id: String = ""
@export var civilian_name: String = "Citizen"
@export var profession: HexCivilEnums.Profession = HexCivilEnums.Profession.COMMONER

@export_group("Assigned POIs")
@export var home_poi: HexPoi3D
@export var work_poi: HexPoi3D

@export_group("Movement Settings")
@export var walk_speed: float = 2.2
@export var run_speed: float = 5.0
@export var rotation_speed: float = 8.0

@export_group("Awareness & Panic")
@export var awareness_radius: float = 14.0

# Subsystems
var need_system: HexNeedSystem
var schedule_system: HexScheduleSystem
var bark_system: HexBarkSystem
var reactive_system: HexReactiveSystem

# State
var current_state: int = HexCivilEnums.AIState.IDLE
var target_destination: Vector3 = Vector3.ZERO
var active_poi: HexPoi3D = null
var is_using_poi: bool = false
var poi_interaction_timer: float = 0.0

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D if has_node("NavigationAgent3D") else null

func _ready() -> void:
	if agent_id.is_empty():
		agent_id = "civ_" + str(get_instance_id())
	
	need_system = HexNeedSystem.new()
	schedule_system = HexScheduleSystem.new(profession)
	bark_system = HexBarkSystem.new()
	reactive_system = HexReactiveSystem.new()

	# Connect bark signal
	bark_system.bark_emitted.connect(_on_bark_emitted)
	reactive_system.threat_detected.connect(_on_threat_detected)
	reactive_system.panic_started.connect(_on_panic_started)
	reactive_system.panic_ended.connect(_on_panic_ended)

	add_to_group("hex_civilians")

func _physics_process(delta: float) -> void:
	# Tick reactive system
	reactive_system.tick(delta)

	# If interrupted by threat, prioritize panic
	if reactive_system.is_panicking():
		if current_state != HexCivilEnums.AIState.INTERRUPTED:
			_change_state(HexCivilEnums.AIState.INTERRUPTED)
		_process_flee_movement(delta)
		bark_system.tick(delta, current_state, profession, -1, civilian_name)
		return

	# Tick needs
	need_system.tick(delta)

	# Evaluate urgent needs
	var urgent_need: int = need_system.get_most_urgent_need()
	if urgent_need != -1 and current_state != HexCivilEnums.AIState.INTERRUPTED:
		if current_state != HexCivilEnums.AIState.DEALING_WITH_NEED:
			_handle_urgent_need(urgent_need)

	# Process active state logic
	match current_state:
		HexCivilEnums.AIState.IDLE:
			_process_idle(delta)
		HexCivilEnums.AIState.GOING_TO_WORK:
			_process_travel_to_poi(work_poi, HexCivilEnums.AIState.WORK, delta)
		HexCivilEnums.AIState.WORK:
			_process_poi_interaction(work_poi, delta)
		HexCivilEnums.AIState.HOME:
			_process_poi_interaction(home_poi, delta)
		HexCivilEnums.AIState.DEALING_WITH_NEED:
			_process_poi_interaction(active_poi, delta)

	# Tick barks
	bark_system.tick(delta, current_state, profession, urgent_need, civilian_name)

func _change_state(new_state: int) -> void:
	if current_state == new_state:
		return
	var old: int = current_state
	current_state = new_state
	state_changed.emit(old, new_state)

func update_schedule(current_hour: float) -> void:
	if reactive_system.is_panicking() or current_state == HexCivilEnums.AIState.DEALING_WITH_NEED:
		return
	
	var desired_state: int = schedule_system.get_scheduled_state(current_hour)
	if desired_state == HexCivilEnums.AIState.WORK and work_poi:
		_change_state(HexCivilEnums.AIState.GOING_TO_WORK)
		_set_destination(work_poi.global_position)
	elif desired_state == HexCivilEnums.AIState.HOME and home_poi:
		_change_state(HexCivilEnums.AIState.HOME)
		_set_destination(home_poi.global_position)
	elif desired_state == HexCivilEnums.AIState.IDLE:
		_release_active_poi()
		_change_state(HexCivilEnums.AIState.IDLE)

func _handle_urgent_need(need_type: int) -> void:
	var target_poi_type: int = HexCivilEnums.PoiType.CHAIR
	match need_type:
		HexCivilEnums.NeedType.FATIGUE:
			target_poi_type = HexCivilEnums.PoiType.BED
		HexCivilEnums.NeedType.HUNGER:
			target_poi_type = HexCivilEnums.PoiType.MARKET_STALL
		HexCivilEnums.NeedType.SOCIAL, HexCivilEnums.NeedType.FUN:
			target_poi_type = HexCivilEnums.PoiType.TAVERN_TABLE

	var found_poi: HexPoi3D = _find_closest_poi(target_poi_type)
	if found_poi and found_poi.claim(agent_id):
		_release_active_poi()
		active_poi = found_poi
		_change_state(HexCivilEnums.AIState.DEALING_WITH_NEED)
		_set_destination(active_poi.global_position)

func _find_closest_poi(type: int) -> HexPoi3D:
	var pois: Array[Node] = get_tree().get_nodes_in_group("hex_civil_pois")
	var best: HexPoi3D = null
	var best_dist: float = 99999.0
	for node in pois:
		if node is HexPoi3D and node.poi_type == type and node.can_claim():
			var d: float = global_position.distance_to(node.global_position)
			if d < best_dist:
				best_dist = d
				best = node
	return best

func _process_idle(_delta: float) -> void:
	# Idle wander or stand near POI
	if velocity.length_squared() > 0.01:
		velocity = velocity.move_toward(Vector3.ZERO, 5.0 * _delta)
		move_and_slide()

func _process_travel_to_poi(poi: HexPoi3D, arrival_state: int, delta: float) -> void:
	if not poi:
		_change_state(HexCivilEnums.AIState.IDLE)
		return
	
	var dist: float = global_position.distance_to(poi.global_position)
	if dist <= poi.interaction_radius:
		# Arrived at POI
		_change_state(arrival_state)
		active_poi = poi
		poi.claim(agent_id)
		is_using_poi = true
		if poi.snap_to_transform:
			global_position = poi.global_position
			global_rotation.y = poi.global_rotation.y
		velocity = Vector3.ZERO
	else:
		_move_towards(poi.global_position, walk_speed, delta)

func _process_poi_interaction(poi: HexPoi3D, delta: float) -> void:
	if not poi:
		_change_state(HexCivilEnums.AIState.IDLE)
		return

	# Satisfy need benefit if POI offers one
	if poi.benefit_rate_per_sec > 0.0:
		need_system.satisfy_need(poi.benefit_need, poi.benefit_rate_per_sec * delta)

	# If civilian was satisfying a need and it is now filled, resume routine
	if current_state == HexCivilEnums.AIState.DEALING_WITH_NEED:
		var current_val: float = need_system.get_need_value(poi.benefit_need)
		if current_val >= 90.0:
			_release_active_poi()
			_change_state(HexCivilEnums.AIState.IDLE)

func _process_flee_movement(delta: float) -> void:
	_move_towards(target_destination, run_speed, delta)

func _move_towards(target: Vector3, speed: float, delta: float) -> void:
	var dir: Vector3 = (target - global_position)
	dir.y = 0.0
	if dir.length() > 0.2:
		var move_dir: Vector3 = dir.normalized()
		velocity = move_dir * speed
		
		# Rotate smoothly towards movement direction
		var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, rotation_speed * delta)
		move_and_slide()
	else:
		velocity = Vector3.ZERO

func _set_destination(pos: Vector3) -> void:
	target_destination = pos
	if nav_agent:
		nav_agent.target_position = pos

func _release_active_poi() -> void:
	if active_poi:
		active_poi.release(agent_id)
		active_poi = null
	is_using_poi = false

func _on_threat_detected(_pos: Vector3, _level: int) -> void:
	_release_active_poi()

func _on_panic_started(flee_target: Vector3) -> void:
	target_destination = flee_target

func _on_panic_ended() -> void:
	_change_state(HexCivilEnums.AIState.IDLE)

func _on_bark_emitted(_speaker: String, text: String, duration: float, _urgent: bool) -> void:
	bark_triggered.emit(text, duration)

