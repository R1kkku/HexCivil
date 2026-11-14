@tool
class_name HexCivilExporter
extends RefCounted

## Utility to export all HexPoi3D and HexCivilSpawner3D nodes to SpacetimeDB compatible JSON

static func export_world(scene_root: Node, output_path: String = "res://export_data/hex_civil_world.json") -> bool:
	if not scene_root:
		push_error("[HexCivilExporter] Scene root is null.")
		return false

	var pois: Array[Dictionary] = []
	var spawners: Array[Dictionary] = []

	# Traverse scene tree recursively
	_collect_nodes(scene_root, pois, spawners)

	var export_data: Dictionary = {
		"format_version": "1.0",
		"engine": "HexCivil-Godot4",
		"timestamp": Time.get_datetime_string_from_system(),
		"world_settings": {
			"day_cycle_minutes": 24.0,
			"default_start_hour": 8.0,
			"hibernation_radius": 75.0
		},
		"pois": pois,
		"spawners": spawners
	}

	var json_str: String = JSON.stringify(export_data, "\t")
	
	# Ensure directory exists
	var dir_path: String = output_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir_path)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))

	var file: FileAccess = FileAccess.open(output_path, FileAccess.WRITE)
	if not file:
		push_error("[HexCivilExporter] Failed to open export path: " + output_path)
		return false

	file.store_string(json_str)
	file.close()

	print("[HexCivilExporter] Export successful: %d POIs, %d Spawners -> %s" % [pois.size(), spawners.size(), output_path])
	return true

static func _collect_nodes(node: Node, pois: Array[Dictionary], spawners: Array[Dictionary]) -> void:
	if node is HexPoi3D:
		pois.append(node.to_export_dict())
	elif node is HexCivilSpawner3D:
		spawners.append(node.to_export_dict())

	for child in node.get_children():
		_collect_nodes(child, pois, spawners)

