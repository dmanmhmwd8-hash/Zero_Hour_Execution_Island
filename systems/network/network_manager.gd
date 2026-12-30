extends Node
## LAN networking autoload (ENetMultiplayerPeer). Handles hosting, joining, the lobby
## player list and scene changes between the menu and the game.

signal lobby_updated
signal status_changed
signal connection_lost(reason: String)
signal peer_ready(peer_id: int)

enum State { OFFLINE, HOSTING, JOINING, CONNECTED }

const DEFAULT_PORT := 24680
const MAX_PLAYERS := 4

var state: int = State.OFFLINE
var status_text: String = ""
var last_error: String = ""
var ready_peers: Dictionary = {}
var _peer: ENetMultiplayerPeer = null


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_host() -> bool:
	return state == State.HOSTING and multiplayer.is_server()


func is_online() -> bool:
	return state != State.OFFLINE


func _set_status(text: String) -> void:
	status_text = text
	status_changed.emit()


func _shutdown_peer() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func host_game(port: int = DEFAULT_PORT, single_player: bool = false) -> bool:
	leave_silent()
	_peer = ENetMultiplayerPeer.new()
	var max_clients := 1 if single_player else MAX_PLAYERS - 1
	var err := _peer.create_server(port, max_clients)
	if err != OK:
		last_error = "تعذر إنشاء الغرفة على المنفذ %d (الرمز %d). قد يكون المنفذ مستخدماً." % [port, err]
		_set_status(last_error)
		_peer = null
		return false
	multiplayer.multiplayer_peer = _peer
	state = State.HOSTING
	GameState.is_single_player = single_player
	GameState.reset_lobby()
	GameState.local_peer_id = 1
	GameState.players[1] = {"name": _clean_name(GameState.local_name()), "slot": 0, "char": 0, "ready": true}
	GameState.in_lobby = true
	_set_status("أنت مضيف الغرفة. المنفذ: %d" % port)
	lobby_updated.emit()
	GameState.players_changed.emit()
	return true


func join_game(address: String, port: int = DEFAULT_PORT) -> bool:
	leave_silent()
	var ip := address.strip_edges()
	if ip == "":
		ip = "127.0.0.1"
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(ip, port)
	if err != OK:
		last_error = "تعذر بدء الاتصال بالعنوان %s (الرمز %d)." % [ip, err]
		_set_status(last_error)
		_peer = null
		return false
	multiplayer.multiplayer_peer = _peer
	state = State.JOINING
	GameState.is_single_player = false
	GameState.reset_lobby()
	GameState.in_lobby = true
	_set_status("جارٍ الاتصال بـ %s:%d ..." % [ip, port])
	return true


func leave() -> void:
	leave_silent()
	lobby_updated.emit()


func leave_silent() -> void:
	_shutdown_peer()
	ready_peers.clear()
	state = State.OFFLINE
	GameState.is_single_player = false
	GameState.in_lobby = false
	GameState.reset_lobby()


func _clean_name(n: String) -> String:
	var s := n.strip_edges()
	if s == "":
		s = "سجين"
	return s.left(16)


# ---------------------------------------------------------------- signals

func _on_peer_connected(id: int) -> void:
	if not multiplayer.is_server():
		return
	if GameState.is_single_player:
		rpc_id(id, "_rejected", "هذه جلسة لاعب فردي.")
		_kick_later(id)
		return
	if GameState.players.size() >= MAX_PLAYERS:
		rpc_id(id, "_rejected", "الغرفة ممتلئة (٤ لاعبين كحد أقصى).")
		_kick_later(id)
		return
	var slot := GameState.free_slot()
	if slot < 0:
		rpc_id(id, "_rejected", "الغرفة ممتلئة.")
		_kick_later(id)
		return
	GameState.add_player(id, "لاعب %d" % (slot + 1), slot)
	_set_status("انضم لاعب جديد. اللاعبون: %d/%d" % [GameState.players.size(), MAX_PLAYERS])
	rpc("_sync_lobby", GameState.players)
	lobby_updated.emit()


func _kick_later(id: int) -> void:
	await get_tree().create_timer(0.4).timeout
	if _peer != null and multiplayer.is_server():
		_peer.disconnect_peer(id, true)


func _on_peer_disconnected(id: int) -> void:
	ready_peers.erase(id)
	if not multiplayer.is_server():
		return
	if GameState.players.has(id):
		var was_host := int(GameState.players[id]["slot"]) == 0
		GameState.remove_player(id)
		rpc("_sync_lobby", GameState.players)
		lobby_updated.emit()
		_set_status("غادر لاعب. اللاعبون: %d/%d" % [GameState.players.size(), MAX_PLAYERS])
		if was_host:
			pass
		else:
			GameState.notify("غادر لاعب من الفريق.", Color(0.95, 0.75, 0.5))
	elif state == State.HOSTING:
		lobby_updated.emit()


func _on_connected_to_server() -> void:
	state = State.CONNECTED
	GameState.local_peer_id = multiplayer.get_unique_id()
	_set_status("تم الاتصال بالمضيف. بانتظار بيانات الغرفة...")
	rpc_id(1, "_register_name", _clean_name(GameState.local_name()))
	lobby_updated.emit()


func _on_connection_failed() -> void:
	last_error = "فشل الاتصال. تأكد من عنوان IP الخاص بالمضيف ومن أن كلا الجهازين على الشبكة نفسها."
	_shutdown_peer()
	state = State.OFFLINE
	GameState.in_lobby = false
	GameState.reset_lobby()
	_set_status(last_error)
	lobby_updated.emit()


func _on_server_disconnected() -> void:
	var was_online := state != State.OFFLINE
	_shutdown_peer()
	state = State.OFFLINE
	GameState.in_lobby = false
	GameState.reset_lobby()
	last_error = "انقطع الاتصال بالمضيف."
	_set_status(last_error)
	lobby_updated.emit()
	if was_online:
		connection_lost.emit(last_error)


# ---------------------------------------------------------------- RPC

## Called by a client once its game scene is fully in the tree.
@rpc("any_peer", "call_remote", "reliable")
func _client_game_ready() -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	ready_peers[id] = true
	peer_ready.emit(id)


func all_peers_ready() -> bool:
	for id in GameState.players.keys():
		if int(id) != 1 and not ready_peers.has(int(id)):
			return false
	return true


@rpc("any_peer", "call_remote", "reliable")
func _rejected(reason: String) -> void:
	last_error = reason
	_shutdown_peer()
	state = State.OFFLINE
	GameState.in_lobby = false
	GameState.reset_lobby()
	_set_status("رُفض الاتصال: " + reason)
	lobby_updated.emit()


@rpc("any_peer", "call_remote", "reliable")
func _register_name(display_name: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if not GameState.players.has(sender):
		return
	GameState.set_player_name(sender, display_name)
	rpc("_sync_lobby", GameState.players)
	lobby_updated.emit()


@rpc("authority", "call_remote", "reliable")
func _sync_lobby(players: Dictionary) -> void:
	GameState.players = players.duplicate(true)
	if GameState.players.has(multiplayer.get_unique_id()):
		GameState.local_peer_id = multiplayer.get_unique_id()
	lobby_updated.emit()
	GameState.players_changed.emit()
	if state == State.CONNECTED:
		_set_status("متصل. اللاعبون: %d/%d" % [GameState.players.size(), MAX_PLAYERS])


## Host starts the match. Clients receive the scene change through Campaign.
func request_start_game() -> void:
	if not is_host():
		return
	if GameState.players.is_empty():
		_set_status("لا يوجد لاعبون في الغرفة.")
		return
	Campaign.begin_new_campaign()


func request_continue_game() -> void:
	if not is_host():
		return
	Campaign.begin_continue_campaign()


func return_to_menu() -> void:
	if multiplayer.is_server():
		rpc("_load_scene", "res://scenes/main_menu/main_menu.tscn")
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")


func go_to_scene(scene_path: String) -> void:
	if not multiplayer.is_server():
		return
	rpc("_load_scene", scene_path)
	get_tree().change_scene_to_file(scene_path)


@rpc("authority", "call_remote", "reliable")
func _load_scene(scene_path: String) -> void:
	get_tree().change_scene_to_file(scene_path)
