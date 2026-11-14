@tool
class_name HexPoi3D
extends Node3D

## Smart Object Point of Interest (POI) for civilian life simulation

@export_group("POI Identification")
@export var poi_id: String = ""
@export var poi_name: String = "Smart Object"
@export var poi_type: HexCivilEnums.PoiType = HexCivilEnums.PoiType.CHAIR:
	set(value):
		poi_type = value
		_update_type_defaults()
		update_gizmos()

@export_group("Capacity & Access")
@export var max_slots: int = 1
@export var interaction_radius: float = 1.5
@export var interaction_duration: float = 8.0 ## -1.0 for indefinite until schedule/need changes
@export var required_profession: HexCivilEnums.Profession = HexCivilEnums.Profession.COMMONER

@export_group("Need Benefits")
@export var benefit_need: HexCivilEnums.NeedType = HexCivilEnums.NeedType.FATIGUE
@export var benefit_rate_per_sec: float = 10.0

@export_group("Animation & Interaction")
@export var interact_animation: String = "sit"
@export var snap_to_transform: bool = true ## Snaps civilian to this POI's position & rotation when using

## Active civilian IDs currently claiming or using this POI
var current_users: Array[String] = []

func _ready() -> void:
	if poi_id.is_empty():
		poi_id = "poi_" + str(get_instance_id())
	add_to_group("hex_civil_pois")
	_update_type_defaults()

func _update_type_defaults() -> void:
	match poi_type:
		HexCivilEnums.PoiType.BED:
			poi_name = "Bed"
			benefit_need = HexCivilEnums.NeedType.FATIGUE
			benefit_rate_per_sec = 12.0
			interact_animation = "sleep"
			max_slots = 1
		HexCivilEnums.PoiType.CHAIR:
			poi_name = "Chair"
			benefit_need = HexCivilEnums.NeedType.FATIGUE
			benefit_rate_per_sec = 5.0
			interact_animation = "sit"
			max_slots = 1
		HexCivilEnums.PoiType.ANVIL_FORGE:
			poi_name = "Blacksmith Forge"
			benefit_need = HexCivilEnums.NeedType.FUN
			benefit_rate_per_sec = 4.0
			interact_animation = "hammer_anvil"
			required_profession = HexCivilEnums.Profession.BLACKSMITH
			max_slots = 1
		HexCivilEnums.PoiType.MARKET_STALL:
			poi_name = "Market Stall"
			benefit_need = HexCivilEnums.NeedType.SOCIAL
			benefit_rate_per_sec = 6.0
			interact_animation = "tend_counter"
			required_profession = HexCivilEnums.Profession.MERCHANT
			max_slots = 2
		HexCivilEnums.PoiType.TAVERN_TABLE:
			poi_name = "Tavern Table"
			benefit_need = HexCivilEnums.NeedType.FUN
			benefit_rate_per_sec = 8.0
			interact_animation = "drink"
			max_slots = 4
		HexCivilEnums.PoiType.FARM_CROP:
			poi_name = "Crop Field"
			benefit_need = HexCivilEnums.NeedType.FUN
			benefit_rate_per_sec = 3.0
			interact_animation = "farming"
			required_profession = HexCivilEnums.Profession.FARMER
			max_slots = 2
		HexCivilEnums.PoiType.GUARD_POST:
			poi_name = "Guard Post"
			benefit_need = HexCivilEnums.NeedType.FUN
			benefit_rate_per_sec = 2.0
			interact_animation = "guard_idle"
			required_profession = HexCivilEnums.Profession.GUARD
			max_slots = 1
		HexCivilEnums.PoiType.CAMPFIRE:
			poi_name = "Campfire"
			benefit_need = HexCivilEnums.NeedType.SOCIAL
			benefit_rate_per_sec = 7.0
			interact_animation = "warm_hands"
			max_slots = 6
		HexCivilEnums.PoiType.WELL_WATER:
			poi_name = "Water Well"
			benefit_need = HexCivilEnums.NeedType.HUNGER
			benefit_rate_per_sec = 15.0
			interact_animation = "draw_water"
			max_slots = 1

func can_claim() -> bool:
	return current_users.size() < max_slots

func claim(agent_id: String) -> bool:
	if can_claim() and not current_users.has(agent_id):
		current_users.append(agent_id)
		return true
	return false

func release(agent_id: String) -> void:
	current_users.erase(agent_id)

func to_export_dict() -> Dictionary:
	return {
		"id": poi_id,
		"name": poi_name,
		"type": HexCivilEnums.poi_type_to_string(poi_type),
		"type_int": int(poi_type),
		"position": {
			"x": global_position.x,
			"y": global_position.y,
			"z": global_position.z
		},
		"rotation_y": global_rotation.y,
		"max_slots": max_slots,
		"interaction_radius": interaction_radius,
		"benefit_need": int(benefit_need),
		"benefit_rate": benefit_rate_per_sec,
		"interact_animation": interact_animation,
		"required_profession": int(required_profession)
	}

# In-Editor Gizmo Drawing
func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw_gizmo()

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
		mat.albedo_color = _get_type_color()
		mat.no_depth_test = true
		_mesh_instance.material_override = mat
		add_child(_mesh_instance)

	_draw_gizmo_ring()

func _draw_gizmo_ring() -> void:
	if not _immediate_mesh:
		return
	_immediate_mesh.clear_surfaces()
	_immediate_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	
	var segments: int = 24
	var col: Color = _get_type_color()
	for i in range(segments):
		var theta1: float = (float(i) / float(segments)) * TAU
		var theta2: float = (float(i + 1) / float(segments)) * TAU
		var p1: Vector3 = Vector3(cos(theta1) * interaction_radius, 0.05, sin(theta1) * interaction_radius)
		var p2: Vector3 = Vector3(cos(theta2) * interaction_radius, 0.05, sin(theta2) * interaction_radius)
		_immediate_mesh.surface_set_color(col)
		_immediate_mesh.surface_add_vertex(p1)
		_immediate_mesh.surface_add_vertex(p2)
	
	# Forward direction indicator
	var fwd: Vector3 = Vector3(0.0, 0.05, -interaction_radius * 1.2)
	_immediate_mesh.surface_add_vertex(Vector3(0.0, 0.05, 0.0))
	_immediate_mesh.surface_add_vertex(fwd)
	
	_immediate_mesh.surface_end()

func _get_type_color() -> Color:
	match poi_type:
		HexCivilEnums.PoiType.BED: return Color(0.3, 0.6, 1.0, 0.8) # Blue
		HexCivilEnums.PoiType.CHAIR: return Color(0.9, 0.7, 0.2, 0.8) # Gold
		HexCivilEnums.PoiType.ANVIL_FORGE: return Color(1.0, 0.3, 0.2, 0.8) # Red-orange
		HexCivilEnums.PoiType.MARKET_STALL: return Color(0.2, 0.9, 0.4, 0.8) # Emerald
		HexCivilEnums.PoiType.TAVERN_TABLE: return Color(0.9, 0.5, 0.8, 0.8) # Magenta
		HexCivilEnums.PoiType.GUARD_POST: return Color(0.8, 0.2, 0.9, 0.8) # Purple
		_: return Color(0.7, 0.7, 0.7, 0.8)

