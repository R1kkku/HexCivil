class_name HexClientCivilian
extends Node3D

## Visual client puppet for SpacetimeDB civilian entities
## Features transform interpolation, animation switching, overhead speech barks,
## and a Cardboard Impostor LOD system for extreme MMORPG crowd performance.

@export_group("Entity Info")
@export var civilian_id: String = ""
@export var civilian_name: String = "Citizen"
@export var profession: HexCivilEnums.Profession = HexCivilEnums.Profession.COMMONER
@export var current_state: HexCivilEnums.AIState = HexCivilEnums.AIState.IDLE

@export_group("Network Interpolation")
@export var interpolation_speed: float = 12.0
@export var snap_distance: float = 10.0

@export_group("LOD & Cardboard Impostor")
@export var enable_impostor_lod: bool = true
@export var impostor_distance: float = 22.0 ## Distance threshold to switch from 3D mesh to 2D cardboard billboard
@export var culling_distance: float = 75.0  ## Distance threshold to completely hide far NPCs

# Node References
var full_mesh_node: Node3D = null
var impostor_sprite: Sprite3D = null
var speech_bubble_label: Label3D = null
var animation_player: AnimationPlayer = null

# Network interpolation targets
var target_pos: Vector3 = Vector3.ZERO
var target_yaw: float = 0.0
var move_velocity: Vector3 = Vector3.ZERO
var is_impostor_active: bool = false

# Bark speech bubble timer
var speech_timer: float = 0.0

func _ready() -> void:
	target_pos = global_position
	target_yaw = global_rotation.y
	_setup_visual_hierarchy()

func _setup_visual_hierarchy() -> void:
	# Find or create 3D mesh node
	if has_node("MeshContainer"):
		full_mesh_node = get_node("MeshContainer")
	if has_node("AnimationPlayer"):
		animation_player = get_node("AnimationPlayer")
	
	# Create Cardboard Impostor Sprite3D if not present
	if not has_node("ImpostorSprite"):
		impostor_sprite = Sprite3D.new()
		impostor_sprite.name = "ImpostorSprite"
		impostor_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		impostor_sprite.pixel_size = 0.01
		impostor_sprite.position.y = 1.0
		impostor_sprite.visible = false
		# Create a procedural cardboard placeholder texture
		impostor_sprite.texture = _create_cardboard_texture()
		add_child(impostor_sprite)
	else:
		impostor_sprite = get_node("ImpostorSprite")

	# Create Speech Bubble Label3D if not present
	if not has_node("SpeechBubble"):
		speech_bubble_label = Label3D.new()
		speech_bubble_label.name = "SpeechBubble"
		speech_bubble_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		speech_bubble_label.position.y = 2.2
		speech_bubble_label.font_size = 32
		speech_bubble_label.outline_size = 8
		speech_bubble_label.modulate = Color(1.0, 1.0, 0.8)
		speech_bubble_label.outline_modulate = Color(0.1, 0.1, 0.1, 0.9)
		speech_bubble_label.visible = false
		add_child(speech_bubble_label)
	else:
		speech_bubble_label = get_node("SpeechBubble")

func _process(delta: float) -> void:
	# Interpolate position smoothly
	var dist_to_target: float = global_position.distance_to(target_pos)
	if dist_to_target > snap_distance:
		global_position = target_pos
	else:
		global_position = global_position.lerp(target_pos, minf(1.0, interpolation_speed * delta))

	# Interpolate rotation
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, interpolation_speed * delta))

	# Update Speech Bubble timer
	if speech_timer > 0.0:
		speech_timer -= delta
		if speech_timer <= 0.0 and speech_bubble_label:
			speech_bubble_label.visible = false

	# Update Impostor LOD based on camera distance
	_update_lod()

func _update_lod() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if not cam:
		return
	
	var dist_sq: float = global_position.distance_squared_to(cam.global_position)
	var cull_sq: float = culling_distance * culling_distance
	var imp_sq: float = impostor_distance * impostor_distance

	if dist_sq > cull_sq:
		# Completely culled
		visible = false
		return
	else:
		visible = true

	if not enable_impostor_lod:
		return

	if dist_sq > imp_sq:
		# Far: Switch to 2D Cardboard Impostor
		if not is_impostor_active:
			is_impostor_active = true
			if full_mesh_node:
				full_mesh_node.visible = false
			if impostor_sprite:
				impostor_sprite.visible = true
	else:
		# Near: Switch to full 3D mesh
		if is_impostor_active:
			is_impostor_active = false
			if full_mesh_node:
				full_mesh_node.visible = true
			if impostor_sprite:
				impostor_sprite.visible = false

## Updates state from SpacetimeDB server packet
func apply_server_state(pos: Vector3, yaw: float, state: int, anim_override: String = "") -> void:
	target_pos = pos
	target_yaw = yaw
	current_state = state as HexCivilEnums.AIState
	_update_animation(anim_override)

func _update_animation(anim_override: String) -> void:
	if not animation_player:
		return
	
	if not anim_override.is_empty() and animation_player.has_animation(anim_override):
		if animation_player.current_animation != anim_override:
			animation_player.play(anim_override)
		return

	# Fallback by state
	var target_anim: String = "idle"
	match current_state:
		HexCivilEnums.AIState.IDLE:
			target_anim = "idle"
		HexCivilEnums.AIState.GOING_TO_WORK, HexCivilEnums.AIState.HOME:
			target_anim = "walk"
		HexCivilEnums.AIState.WORK:
			match profession:
				HexCivilEnums.Profession.BLACKSMITH: target_anim = "hammer_anvil"
				HexCivilEnums.Profession.MERCHANT: target_anim = "tend_counter"
				HexCivilEnums.Profession.GUARD: target_anim = "guard_idle"
				_: target_anim = "idle"
		HexCivilEnums.AIState.INTERRUPTED:
			target_anim = "run"
		HexCivilEnums.AIState.DEALING_WITH_NEED:
			target_anim = "sit"

	if animation_player.has_animation(target_anim) and animation_player.current_animation != target_anim:
		animation_player.play(target_anim)

## Displays speech bubble overhead
func show_bark(text: String, duration: float = 3.5) -> void:
	if not speech_bubble_label:
		return
	speech_bubble_label.text = text
	speech_bubble_label.visible = true
	speech_timer = duration

## Creates procedural cardboard billboard texture with silhouette
func _create_cardboard_texture() -> ImageTexture:
	var img: Image = Image.create(64, 128, false, Image.FORMAT_RGBA8)
	var fill_color: Color = Color(0.72, 0.58, 0.42, 1.0) # Cardboard craft brown
	var border_color: Color = Color(0.35, 0.25, 0.15, 1.0)
	
	# Draw rough human silhouette on cardboard
	for y in range(128):
		for x in range(64):
			# Head
			var dx: float = float(x - 32)
			var dy_head: float = float(y - 24)
			var in_head: bool = (dx * dx + dy_head * dy_head) <= 144.0
			
			# Body
			var in_body: bool = (y >= 36 and y <= 85 and abs(dx) <= 16.0)
			
			# Legs
			var in_legs: bool = (y > 85 and y <= 122 and abs(dx) <= 14.0 and abs(dx) >= 3.0)

			if in_head or in_body or in_legs:
				img.set_pixel(x, y, fill_color)
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	
	return ImageTexture.create_from_image(img)

