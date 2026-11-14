@tool
class_name HexCivilSpawner3D
extends Node3D

## In-Editor Spawner for generating civilian populations and jobs in MMORPG zones

@export_group("Population Configuration")
@export var spawner_id: String = ""
@export var population_count: int = 3
@export var profession: HexCivilEnums.Profession = HexCivilEnums.Profession.COMMONER
@export var spawn_radius: float = 6.0:
	set(value):
		spawn_radius = maxf(0.5, value)
		queue_redraw_gizmo()

@export_group("POI Assignments")
@export var assigned_home_poi: NodePath
@export var assigned_work_poi: NodePath

@export_group("Prefab / Scene")
@export var civilian_prefab: PackedScene

const NAME_POOLS: Dictionary = {
	"common": ["Rowan", "Elspeth", "Cedric", "Althea", "Gareth", "Maeve", "Tobias", "Lyra", "Bram", "Nora"],
	"blacksmith": ["Torvald", "Iron-Arm Thrum", "Vulcan", "Brant", "Derrick"],
	"merchant": ["Barnaby", "Silas", "Corvus", "Greta", "Milo"],
	"farmer": ["Hayward", "Otis", "Flora", "Grover", "Anselm"],
	"guard": ["Captain Vane", "Sentry Kael", "Warden Roderick", "Brutus"]
}

func _ready() -> void:
	if spawner_id.is_empty():
		spawner_id = "spawner_" + str(get_instance_id())
	add_to_group("hex_civil_spawners")
	
	# If running in game and we have a prefab, spawn instances
	if not Engine.is_editor_hint() and civilian_prefab:
		spawn_local_population()

func spawn_local_population() -> void:
	var home_node: HexPoi3D = get_node_or_null(assigned_home_poi) as HexPoi3D
	var work_node: HexPoi3D = get_node_or_null(assigned_work_poi) as HexPoi3D

	for i in range(population_count):
		var inst: Node3D = civilian_prefab.instantiate() as Node3D
		if not inst:
			continue
		
		# Scatter inside radius
		var angle: float = randf() * TAU
		var dist: float = randf() * spawn_radius
		var spawn_pos: Vector3 = global_position + Vector3(cos(angle) * dist, 0.0, sin(angle) * dist)
		
		get_parent().add_child(inst)
		inst.global_position = spawn_pos
		
		if inst is HexCivilAgent:
			inst.agent_id = "%s_agent_%d" % [spawner_id, i]
			inst.civilian_name = _get_random_name()
			inst.profession = profession
			inst.home_poi = home_node
			inst.work_poi = work_node

func _get_random_name() -> String:
	var pool_key: String = "common"
	match profession:
		HexCivilEnums.Profession.BLACKSMITH: pool_key = "blacksmith"
		HexCivilEnums.Profession.MERCHANT: pool_key = "merchant"
		HexCivilEnums.Profession.FARMER: pool_key = "farmer"
		HexCivilEnums.Profession.GUARD: pool_key = "guard"
	var names: Array = NAME_POOLS.get(pool_key, NAME_POOLS["common"])
	return names[randi() % names.size()]

func to_export_dict() -> Dictionary:
	var home_node: HexPoi3D = get_node_or_null(assigned_home_poi) as HexPoi3D
	var work_node: HexPoi3D = get_node_or_null(assigned_work_poi) as HexPoi3D
	
	var home_id: String = home_node.poi_id if home_node else ""
	var work_id: String = work_node.poi_id if work_node else ""

	return {
		"id": spawner_id,
		"profession": HexCivilEnums.profession_to_string(profession),
		"profession_int": int(profession),
		"count": population_count,
		"radius": spawn_radius,
		"position": {
			"x": global_position.x,
			"y": global_position.y,
			"z": global_position.z
		},
		"assigned_home_poi_id": home_id,
		"assigned_work_poi_id": work_id
	}

# In-Editor Gizmo
var _immediate_mesh: ImmediateMesh
var _mesh_instance: MeshInstance3D

func queue_redraw_gizmo() -> void:
	if not Engine.is_editor_hint():
		return
	if not _mesh_instance:
		_mesh_instance = MeshInstance3D.new()
		_immediate_mesh = ImmediateMesh.new()
		_mesh_instance.mesh = _immediate_mesh
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.2, 0.8, 1.0, 0.7)
		mat.no_depth_test = true
		_mesh_instance.material_override = mat
		add_child(_mesh_instance)

	_immediate_mesh.clear_surfaces()
	_immediate_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	
	var segments: int = 32
	for i in range(segments):
		var theta1: float = (float(i) / float(segments)) * TAU
		var theta2: float = (float(i + 1) / float(segments)) * TAU
		var p1: Vector3 = Vector3(cos(theta1) * spawn_radius, 0.1, sin(theta1) * spawn_radius)
		var p2: Vector3 = Vector3(cos(theta2) * spawn_radius, 0.1, sin(theta2) * spawn_radius)
		_immediate_mesh.surface_add_vertex(p1)
		_immediate_mesh.surface_add_vertex(p2)
	
	_immediate_mesh.surface_end()

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw_gizmo()

