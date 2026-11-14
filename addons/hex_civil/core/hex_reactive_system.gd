class_name HexReactiveSystem
extends RefCounted

## Handles threat detection, interrupts, fleeing vectors, and guard alert reactions

signal threat_detected(threat_source_pos: Vector3, threat_level: int)
signal panic_started(flee_target: Vector3)
signal panic_ended()

var threat_level: int = HexCivilEnums.ThreatLevel.NONE
var panic_duration_remaining: float = 0.0
var panic_total_duration: float = 10.0
var last_threat_pos: Vector3 = Vector3.ZERO
var flee_direction: Vector3 = Vector3.ZERO

func evaluate_threat(threat_pos: Vector3, civilian_pos: Vector3, awareness_radius: float, is_guard: bool) -> bool:
	var dist: float = civilian_pos.distance_to(threat_pos)
	if dist <= awareness_radius:
		last_threat_pos = threat_pos
		threat_level = HexCivilEnums.ThreatLevel.PANIC
		panic_duration_remaining = panic_total_duration
		
		# Compute flee direction away from threat
		var away_dir: Vector3 = (civilian_pos - threat_pos).normalized()
		if away_dir.length_squared() < 0.001:
			away_dir = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
		flee_direction = Vector3(away_dir.x, 0.0, away_dir.z).normalized()
		
		threat_detected.emit(threat_pos, threat_level)
		if not is_guard:
			var flee_target: Vector3 = civilian_pos + flee_direction * 15.0
			panic_started.emit(flee_target)
		return true
	return false

func tick(delta: float) -> void:
	if panic_duration_remaining > 0.0:
		panic_duration_remaining -= delta
		if panic_duration_remaining <= 0.0:
			threat_level = HexCivilEnums.ThreatLevel.NONE
			panic_ended.emit()

func is_panicking() -> bool:
	return panic_duration_remaining > 0.0 and threat_level == HexCivilEnums.ThreatLevel.PANIC

