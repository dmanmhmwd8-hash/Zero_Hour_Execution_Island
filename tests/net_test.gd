extends Node
## Multi-process LAN test (run by tests/run_net_test.sh).
## Host:   Godot --headless --path . res://tests/net_test.tscn -- --mode=host --port=24790
## Client: Godot --headless --path . res://tests/net_test.tscn -- --mode=client --port=24790 --name=لاعب
## Uses the real ENetMultiplayerPeer over 127.0.0.1, the real lobby, the real host-ready
## handshake and the real game scene. Prints "[NET] ..." lines and a final NET_RESULT line.

const SLOT_DOOR: Array = ["cell1", "cell3", "cell2", "cell4"]
const SLOT_NEAR: Array = [
	Vector3(-13.3, 1.0, 49.5),
	Vector3(-6.6, 1.0, 49.5),
	Vector3(-13.3, 1.0, 37.5),
	Vector3(-6.6, 1.0, 37.5),
]

var mode: String = "host"
var port: int = 24790
var display_name: String = "لاعب"
var passed: int = 0
var failed: int = 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			mode = a.substr(7)
		elif a.begins_with("--port="):
			port = int(a.substr(7))
		elif a.begins_with("--name="):
			display_name = a.substr(7)
	Settings.set_value("player_name", display_name)
	_boot.call_deferred()


func _boot() -> void:
	# Move this test node to the root so the scene changes (menu -> game) do not free it.
	var root := get_tree().root
	get_parent().remove_child(self)
	root.add_child(self)
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_run.call_deferred()


func _check(cond: bool, label: String, info: String = "") -> void:
	if cond:
		passed += 1
		print("[NET][PASS] ", label)
	else:
		failed += 1
		print("[NET][FAIL] ", label, " :: ", info)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _wait_until(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await _wait(0.1)
		t += 0.1
	return bool(cond.call())


func _game():
	return get_tree().get_first_node_in_group("game_world")


func _all_players_present(game) -> bool:
	if game == null or GameState.players.is_empty():
		return false
	for pid in GameState.players.keys():
		if game.get_player_node(int(pid)) == null:
			return false
	return true


func _run() -> void:
	print("[NET] mode=", mode, " port=", port, " name=", display_name)
	if mode == "host":
		await _run_host()
	else:
		await _run_client()
	print("NET_RESULT ", ("PASS" if failed == 0 else "FAIL"), " passed=", passed, " failed=", failed, " mode=", mode)
	await _wait(0.2)
	Net.leave_silent()
	await _wait(0.1)
	get_tree().quit(0 if failed == 0 else 1)


# ---------------------------------------------------------------- host

func _run_host() -> void:
	var ok := Net.host_game(port, false)
	_check(ok, "host opens an ENet server on port %d" % port, Net.last_error)
	if not ok:
		return
	var all_joined: bool = await _wait_until(func(): return GameState.players.size() == 4, 25.0)
	_check(all_joined, "all 4 players joined the lobby", "players=%d" % GameState.players.size())
	if not all_joined:
		return
	await _wait(0.8)
	var names: int = 0
	for pid in GameState.players.keys():
		if str(GameState.players[pid]["name"]) != "":
			names += 1
	_check(names == 4, "all 4 player names are registered on the host")
	Net.request_start_game()
	var started: bool = await _wait_until(func(): return Campaign.phase == "playing" and _game() != null, 35.0)
	var game = _game()
	_check(started, "host reaches the game scene and playing phase (all clients reported ready)", "phase=%s" % Campaign.phase)
	if not started:
		return
	_check(Campaign.day == 1, "campaign starts on day 1")
	_check(_all_players_present(game), "host spawned 4 player nodes (spawner)")
	_check(game.get_guards().size() == 4, "host spawned 4 guards", str(game.get_guards().size()))
	_check(game.world_items.size() > 0, "host spawned the day items", str(game.world_items.size()))

	# Move the host player with the touch joystick (owner-simulated + synchronizer).
	var host_player = game.local_player()
	var spawn: Vector3 = WorldLayout.CELL_SPAWNS[0]
	var touch = host_player._touch
	_check(touch != null, "host player has touch controls")
	touch.move_vec = Vector2(1.0, 0.0)
	await _wait(1.0)
	touch.move_vec = Vector2.ZERO
	await _wait(0.2)
	var moved: float = host_player.global_position.distance_to(spawn)
	_check(moved > 1.0, "host player moved from the cell spawn", "moved=%.2f" % moved)

	# Host-authoritative door: open cell1 for the host.
	host_player.server_teleport(SLOT_NEAR[0] + Vector3(0.0, 0.06, 0.0), 0.0)
	await _wait(0.5)
	game._handle_interact(1, game.get_door("cell1").get_path())
	await _wait(0.4)
	_check(game.get_door("cell1").open, "host opened cell1 via server interaction")

	# Teleport each client next to his own cell door so he can interact from his phone.
	for pid in GameState.players.keys():
		if int(pid) == 1:
			continue
		var slot: int = GameState.get_slot(int(pid))
		var p = game.get_player_node(int(pid))
		if p != null:
			p.server_teleport(SLOT_NEAR[slot] + Vector3(0.0, 0.06, 0.0), 0.0)
		await _wait(0.4)
	# Clients now interact with their own cell doors (client -> host RPC -> host -> all clients).
	var all_open: bool = await _wait_until(func():
		for id in SLOT_DOOR:
			if not game.get_door(id).open:
				return false
		return true, 12.0)
	var open_names: Array = []
	for id in SLOT_DOOR:
		open_names.append("%s=%s" % [id, str(game.get_door(id).open)])
	_check(all_open, "all 4 cell doors open on the host after client interactions", ", ".join(open_names))
	await _wait(1.0)


# ---------------------------------------------------------------- client

func _run_client() -> void:
	var ok := Net.join_game("127.0.0.1", port)
	_check(ok, "client starts joining 127.0.0.1:%d" % port, Net.last_error)
	if not ok:
		return
	# Wait until the client is connected AND has received all four lobby entries.
	var connected: bool = await _wait_until(func(): return Net.state == Net.State.CONNECTED and GameState.players.size() == 4, 25.0)
	_check(connected, "client sees 4 players in the lobby", "state=%d players=%d" % [Net.state, GameState.players.size()])
	if not connected:
		return
	var me: int = multiplayer.get_unique_id()
	_check(me >= 2 and GameState.players.has(me), "client got a player slot from the host", "id=%d" % me)
	var started: bool = await _wait_until(func(): return Campaign.phase == "playing" and _game() != null, 40.0)
	var game = _game()
	_check(started, "client loads the game scene and receives the day start", "phase=%s" % Campaign.phase)
	if not started:
		return
	await _wait(0.5)
	_check(Campaign.day == 1, "client is on day 1", str(Campaign.day))
	_check(Campaign.time_left > 500.0 and Campaign.time_left <= 600.0, "client timer is synced (10:00 countdown)", "time_left=%.1f" % Campaign.time_left)
	var present: bool = await _wait_until(func(): return _all_players_present(game), 8.0)
	_check(present, "client sees 4 player nodes", "players=%d" % GameState.players.size())
	var my_char: Dictionary = GameState.get_player_char(me)
	var owner_ok: bool = game.local_player() != null and game.local_player().peer_id == me
	_check(owner_ok, "client controls its own character (%s)" % str(my_char["name"]))
	_check(game.get_guards().size() == 4, "client sees 4 guards", str(game.get_guards().size()))
	# Synchronizer: the host walked away from his spawn.
	var host_moved: bool = await _wait_until(func():
		var hp = game.get_player_node(1)
		return hp != null and hp.global_position.distance_to(WorldLayout.CELL_SPAWNS[0]) > 1.0, 12.0)
	_check(host_moved, "host player movement is replicated to the client")
	# Host-authoritative door state reaches the client.
	var door1_open: bool = await _wait_until(func():
		var d = game.get_door("cell1")
		return d != null and d.open, 12.0)
	_check(door1_open, "host opening cell1 is replicated to the client")

	# Client interacts with his own cell door (client -> host -> all clients).
	var slot: int = GameState.get_slot(me)
	var my_door_id: String = SLOT_DOOR[slot]
	var my_door = game.get_door(my_door_id)
	_check(my_door != null and not my_door.open, "client's own door (%s) is closed before the interaction" % my_door_id)
	var near: bool = await _wait_until(func():
		var lp = game.local_player()
		return lp != null and lp.global_position.distance_to(my_door.global_position) < 3.5, 14.0)
	_check(near, "host teleported the client player near his door", "player=%s door=%s" % [str(game.local_player().global_position), str(my_door.global_position)])
	game.client_interact(my_door.get_path())
	var opened: bool = await _wait_until(func(): return my_door.open, 8.0)
	_check(opened, "client interaction opens his door via host RPC")
	# Other clients' doors (opened by them) also replicate here.
	var others: int = 0
	for i in SLOT_DOOR.size():
		if i != slot and game.get_door(SLOT_DOOR[i]).open:
			others += 1
	var all_others: bool = await _wait_until(func():
		for i in SLOT_DOOR.size():
			if i != slot and not game.get_door(SLOT_DOOR[i]).open:
				return false
		return true, 10.0)
	_check(all_others and others >= 0, "doors opened by the other players are replicated to the client")
	await _wait(1.0)
