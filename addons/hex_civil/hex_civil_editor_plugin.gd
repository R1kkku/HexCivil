@tool
extends EditorPlugin

const EXPORT_TOOL_NAME: String = "HexCivil: Export World to SpacetimeDB JSON"

func _enter_tree() -> void:
	# Register custom nodes
	add_custom_type("HexPoi3D", "Node3D", preload("res://addons/hex_civil/core/hex_poi.gd"), preload("res://addons/hex_civil/icons/hex_civil_icon.svg"))
	add_custom_type("HexCivilSpawner3D", "Node3D", preload("res://addons/hex_civil/spawner/hex_civil_spawner_3d.gd"), preload("res://addons/hex_civil/icons/hex_civil_icon.svg"))
	add_custom_type("HexCivilAgent", "CharacterBody3D", preload("res://addons/hex_civil/core/hex_civil_agent.gd"), preload("res://addons/hex_civil/icons/hex_civil_icon.svg"))
	add_custom_type("HexClientCivilian", "Node3D", preload("res://addons/hex_civil/networking/hex_client_civilian.gd"), preload("res://addons/hex_civil/icons/hex_civil_icon.svg"))
	
	# Add tool menu item
	add_tool_menu_item(EXPORT_TOOL_NAME, _on_export_tool_pressed)
	print("[HexCivil] Plugin initialized successfully.")

func _exit_tree() -> void:
	remove_custom_type("HexPoi3D")
	remove_custom_type("HexCivilSpawner3D")
	remove_custom_type("HexCivilAgent")
	remove_custom_type("HexClientCivilian")
	remove_tool_menu_item(EXPORT_TOOL_NAME)

func _on_export_tool_pressed() -> void:
	var edited_root: Node = EditorInterface.get_edited_scene_root()
	if not edited_root:
		printerr("[HexCivil] No active scene open to export.")
		return
	
	var ok: bool = HexCivilExporter.export_world(edited_root, "res://export_data/hex_civil_world.json")
	if ok:
		print("[HexCivil] Exported current scene to res://export_data/hex_civil_world.json")

