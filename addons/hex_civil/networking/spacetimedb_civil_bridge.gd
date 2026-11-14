class_name SpacetimeDBCivilBridge
extends Node

## WebSocket Network Client connecting Godot to the SpacetimeDB Authoritative Civil Server

signal connected_to_server()
signal disconnected_from_server()
signal world_clock_updated(hour: float, day: int)
signal civilian_updated(civilian_id: String, state_dict: Dictionary)
signal threat_alert_received(pos: Vector3, radius: float)

@export var server_url: String = "ws://127.0.0.1:3000/database/hex_civil/ws"
@export var auto_connect: bool = false
@export var civilian_puppet_scene: PackedScene

var ws_peer: WebSocketPeer = WebSocketPeer.new()
var is_connected_to_db: bool = false
var spawned_puppets: Dictionary = {} ## [civilian_id, HexClientCivilian]

func _ready() -> void:
	if auto_connect:
		connect_to_spacetimedb(server_url)

func connect_to_spacetimedb(url: String) -> Error:
	server_url = url
	var err: Error = ws_peer.connect_to_url(server_url)
	if err != OK:
		push_error("[HexCivil Bridge] Failed to initiate connection to " + url)
		return err
	print("[HexCivil Bridge] Connecting to SpacetimeDB at " + url)
	return OK

func disconnect_from_spacetimedb() -> void:
	ws_peer.close()
	is_connected_to_db = false
	disconnected_from_server.emit()

func _process(_delta: float) -> void:
	ws_peer.poll()
	var state: WebSocketPeer.State = ws_peer.get_ready_state()
	
	if state == WebSocketPeer.STATE_OPEN:
		if not is_connected_to_db:
			is_connected_to_db = true
			connected_to_server.emit()
			_send_initial_subscriptions()
		
		# Receive pending incoming packets
		while ws_peer.get_available_packet_count() > 0:
			var packet: PackedByteArray = ws_peer.get_packet()
			_handle_packet(packet)
			
	elif state == WebSocketPeer.STATE_CLOSED:
		if is_connected_to_db:
			is_connected_to_db = false
			disconnected_from_server.emit()

func _send_initial_subscriptions() -> void:
	var sub_msg: Dictionary = {
		"action": "subscribe",
		"tables": ["WorldClock", "CivilianEntity", "PoiEntity", "ThreatEvent"]
	}
	send_json(sub_msg)

func _handle_packet(packet: PackedByteArray) -> void:
	var json_str: String = packet.get_string_from_utf8()
	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(json_str)
	if parse_err != OK:
		return
	
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return
	
	var dict: Dictionary = data as Dictionary
	var msg_type: String = dict.get("type", "")

	match msg_type:
		"world_clock":
			var hour: float = float(dict.get("hour", 8.0))
			var day: int = int(dict.get("day", 1))
			world_clock_updated.emit(hour, day)

		"civilian_update":
			_process_civilian_update(dict)

		"civilian_despawn":
			var cid: String = dict.get("id", "")
			if spawned_puppets.has(cid):
				var puppet: Node = spawned_puppets[cid]
				if is_instance_valid(puppet):
					puppet.queue_free()
				spawned_puppets.erase(cid)

		"threat_alert":
			var px: float = float(dict.get("x", 0.0))
			var py: float = float(dict.get("y", 0.0))
			var pz: float = float(dict.get("z", 0.0))
			var rad: float = float(dict.get("radius", 15.0))
			threat_alert_received.emit(Vector3(px, py, pz), rad)

func _process_civilian_update(dict: Dictionary) -> void:
	var cid: String = dict.get("id", "")
	if cid.is_empty():
		return
	
	var pos: Vector3 = Vector3(
		float(dict.get("pos_x", 0.0)),
		float(dict.get("pos_y", 0.0)),
		float(dict.get("pos_z", 0.0))
	)
	var yaw: float = float(dict.get("yaw", 0.0))
	var state_int: int = int(dict.get("state", 0))
	var anim_override: String = dict.get("anim", "")
	var bark_text: String = dict.get("bark", "")

	var puppet: HexClientCivilian = null
	if spawned_puppets.has(cid) and is_instance_valid(spawned_puppets[cid]):
		puppet = spawned_puppets[cid]
	else:
		# Spawn new puppet
		if civilian_puppet_scene:
			puppet = civilian_puppet_scene.instantiate() as HexClientCivilian
		else:
			puppet = HexClientCivilian.new()
		
		puppet.name = "Civ_" + cid
		puppet.civilian_id = cid
		puppet.civilian_name = dict.get("name", "Citizen")
		puppet.profession = int(dict.get("profession", 0)) as HexCivilEnums.Profession
		add_child(puppet)
		puppet.global_position = pos
		puppet.global_rotation.y = yaw
		spawned_puppets[cid] = puppet

	puppet.apply_server_state(pos, yaw, state_int, anim_override)
	
	if not bark_text.is_empty():
		puppet.show_bark(bark_text, 3.5)

	civilian_updated.emit(cid, dict)

func send_json(dict: Dictionary) -> void:
	if ws_peer.get_ready_state() == WebSocketPeer.STATE_OPEN:
		var json_str: String = JSON.stringify(dict)
		ws_peer.send_text(json_str)

## Reducer caller: player interacts with civilian
func call_player_interact(civilian_id: String) -> void:
	var call_dict: Dictionary = {
		"action": "call_reducer",
		"reducer": "player_interact_civilian",
		"args": [civilian_id]
	}
	send_json(call_dict)

## Reducer caller: player triggers a threat (e.g. combat/crime/monster sighting)
func call_report_threat(pos: Vector3, radius: float, threat_type: String = "combat") -> void:
	var call_dict: Dictionary = {
		"action": "call_reducer",
		"reducer": "report_threat",
		"args": [pos.x, pos.y, pos.z, radius, threat_type]
	}
	send_json(call_dict)

