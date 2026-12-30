class_name NetworkAdapter
extends Node
## 聯機抽象層（M5 實作 ENet / Steam P2P / 雲端中繼）
## 遊戲本體只呼叫此介面，日後切換連線方式不影響核心邏輯。

signal room_created(room_code: String)
signal room_joined(room_code: String)
signal peer_connected(peer_id: int, info: Dictionary)
signal peer_disconnected(peer_id: int)
signal state_received(sender_id: int, packet: Dictionary)

var is_host: bool = true
var is_online: bool = false


func host_room(_port: int = 7777, _max_players: int = 2) -> Error:
	push_warning("NetworkAdapter.host_room() should be overridden in subclass")
	return ERR_UNAVAILABLE


func join_room(_address: String, _port: int = 7777) -> Error:
	push_warning("NetworkAdapter.join_room() should be overridden in subclass")
	return ERR_UNAVAILABLE


func leave_room() -> void:
	is_online = false


func send_player_state(_state: Dictionary) -> void:
	pass


func send_action_request(_action: Dictionary) -> void:
	pass


func broadcast_world_snapshot(_snapshot: Dictionary) -> void:
	pass
