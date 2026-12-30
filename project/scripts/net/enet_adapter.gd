class_name ENetAdapter
extends NetworkAdapter
## ENet 雙人聯機實作（支援區域網 IP 自動偵測、遠端互動 RPC、日夜狀態同步與雙人默契合奏）

@export var player1_path: NodePath
@export var player2_path: NodePath
@export var world_path: NodePath
@export var customer_ai_path: NodePath
@export var day_cycle_path: NodePath

signal status_message(msg: String)

var _peer: ENetMultiplayerPeer
var _p1: PlayerController
var _p2: PlayerController
var _world: BistroWorld
var _customer_ai: CustomerAI
var _day_cycle: DayCycle
var _sync_timer: float = 0.0
var _last_emote_p1: float = -10.0
var _last_emote_p2: float = -10.0
var _harmony_cd: float = 0.0


func _ready() -> void:
	if not player1_path.is_empty():
		_p1 = get_node_or_null(player1_path)
	if not player2_path.is_empty():
		_p2 = get_node_or_null(player2_path)
	if not world_path.is_empty():
		_world = get_node_or_null(world_path)
	if not customer_ai_path.is_empty():
		_customer_ai = get_node_or_null(customer_ai_path)
	if not day_cycle_path.is_empty():
		_day_cycle = get_node_or_null(day_cycle_path)

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)

	EventBus.player_emoted.connect(_on_player_emoted)
	EventBus.furniture_changed.connect(_on_furniture_changed)
	EventBus.day_phase_changed.connect(_on_day_phase_changed)
	EventBus.order_served.connect(_on_order_served)


static func get_local_lan_ip() -> String:
	var addrs := IP.get_local_addresses()
	for a in addrs:
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			return a
	return "127.0.0.1"


func host_room(port: int = 7777, max_players: int = 2) -> Error:
	leave_room()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, max_players)
	if err != OK:
		status_message.emit("建立房間失敗（Port %d 可能被佔用）" % port)
		return err

	multiplayer.multiplayer_peer = _peer
	is_host = true
	is_online = true
	if _p1:
		_p1.remote_controlled = false
	if _p2:
		_p2.remote_controlled = true
	room_created.emit(str(port))
	var lan_ip := get_local_lan_ip()
	status_message.emit("房間已開！區域網 IP：%s（Port %d）｜本機雙開用 127.0.0.1" % [lan_ip, port])
	return OK


func join_room(address: String = "127.0.0.1", port: int = 7777) -> Error:
	leave_room()
	var clean_addr := address.strip_edges()
	if clean_addr.is_empty():
		clean_addr = "127.0.0.1"
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(clean_addr, port)
	if err != OK:
		status_message.emit("無法連線至 %s:%d" % [clean_addr, port])
		return err

	multiplayer.multiplayer_peer = _peer
	is_host = false
	is_online = true
	if _p1:
		_p1.remote_controlled = true
	if _p2:
		_p2.remote_controlled = false
	status_message.emit("正在敲門連線至 %s:%d..." % [clean_addr, port])
	return OK


func leave_room() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null
	is_online = false
	is_host = true
	if _p1:
		_p1.remote_controlled = false
	if _p2:
		_p2.remote_controlled = false
	status_message.emit("已回到本機單人／同機雙人模式")


func send_remote_interact(player_index: int) -> void:
	if not is_online or is_host or _peer == null:
		return
	_rpc_request_interact.rpc_id(1, player_index)


func _process(delta: float) -> void:
	_harmony_cd = maxf(0.0, _harmony_cd - delta)
	if not is_online or _peer == null:
		return

	_sync_timer += delta
	if _sync_timer >= 0.05:
		_sync_timer = 0.0
		_send_local_chef_transform()


func _send_local_chef_transform() -> void:
	var local_chef := _p1 if is_host else _p2
	if local_chef == null:
		return
	var slot := 1 if is_host else 2
	_rpc_sync_chef.rpc(slot, local_chef.global_position, local_chef.get_visual_yaw(), local_chef.held_item)


@rpc("any_peer", "unreliable")
func _rpc_sync_chef(slot: int, pos: Vector3, yaw: float, held: Dictionary) -> void:
	var target := _p1 if slot == 1 else _p2
	if target != null and target.remote_controlled:
		target.apply_remote_state(pos, yaw, held)


@rpc("any_peer", "reliable")
func _rpc_request_interact(player_index: int) -> void:
	if not is_host:
		return
	var actor := _p2 if player_index == 2 else _p1
	if actor == null or _world == null:
		return
	var near := _world.find_nearest_station(actor.global_position, actor.get_facing_dir())
	if near == null:
		return
	var msg := near.interact(actor, _customer_ai)
	if not msg.is_empty():
		_rpc_feedback.rpc(msg)
	_rpc_sync_state.rpc(GameState.to_dict(), GameState.day_phase)


@rpc("authority", "reliable")
func _rpc_feedback(msg: String) -> void:
	status_message.emit(msg)


@rpc("authority", "reliable")
func _rpc_sync_state(state_dict: Dictionary, phase: String) -> void:
	if is_host:
		return
	GameState.from_dict(state_dict)
	if GameState.day_phase != phase:
		GameState.set_day_phase(phase)
	if _world != null:
		_world.rebuild_stations_from_state()
	EventBus.furniture_changed.emit("net_sync", {})


@rpc("authority", "reliable")
func _rpc_sync_phase(phase: String, day_num: int) -> void:
	if is_host:
		return
	GameState.day = day_num
	GameState.set_day_phase(phase)


func _on_peer_connected(id: int) -> void:
	peer_connected.emit(id, {})
	if is_host:
		status_message.emit("夥伴推門進來了！雙人小館正式連線（Peer %d）" % id)
		_rpc_sync_state.rpc_id(id, GameState.to_dict(), GameState.day_phase)


func _on_peer_disconnected(id: int) -> void:
	peer_disconnected.emit(id)
	status_message.emit("夥伴暫時離開了小館")


func _on_connected_to_server() -> void:
	room_joined.emit("connected")
	status_message.emit("已加入夥伴的小館！你扮演 P2 夥伴（方向鍵移動・Enter 互動・'/' 比心）")


func _on_connection_failed() -> void:
	leave_room()
	status_message.emit("連線失敗，請確認房主已開房且 IP/Port 7777 正確")


func _on_furniture_changed(action: String, _data: Dictionary) -> void:
	if is_online and is_host and action != "net_sync":
		_rpc_sync_state.rpc(GameState.to_dict(), GameState.day_phase)


func _on_day_phase_changed(new_phase: String, day_num: int) -> void:
	if is_online and is_host:
		_rpc_sync_phase.rpc(new_phase, day_num)


func _on_order_served(_cust_id: String, _recipe_id: String, _prefs: Array, _tips: int) -> void:
	if is_online and is_host:
		_rpc_sync_state.rpc(GameState.to_dict(), GameState.day_phase)


func _on_player_emoted(player_id: String, _emote_id: String) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if player_id == "p1":
		_last_emote_p1 = now
	elif player_id == "p2":
		_last_emote_p2 = now

	if absf(_last_emote_p1 - _last_emote_p2) <= 3.0 and _harmony_cd <= 0.0:
		_harmony_cd = 12.0
		GameState.coins += 20
		GameState.hearts += 1
		CozyAudio.play_perk()
		status_message.emit("雙人默契合奏！額外獲得 +20 金幣・+1 愛心！")
		SaveManager.save_slot()
