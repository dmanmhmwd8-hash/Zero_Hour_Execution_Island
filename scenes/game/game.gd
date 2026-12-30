extends Node3D
## GameWorld: builds the night environment, hosts player/guard spawners, owns the
## interaction + inventory hub, and applies the host-authoritative rules.

const PLAYER_SCENE_PATH := "res://scenes/players/player.tscn"
const GUARD_SCENE_PATH := "res://scenes/guards/guard.tscn"
const REVIVE_TIME := 3.0
const REVIVE_STEP := 0.12
const INTERACT_BASE_DISTANCE := 4.4
const BLEEDOUT_TIME: Array = [40.0, 30.0, 22.0]

var boat: Boat
var alarm: AlarmSystem
var events: EventDirector
var env: Environment
var moon: DirectionalLight3D
var transition_layer
var results_layer
var hud

@onready var players_node: Node3D = $Players
@onready var guards_node: Node3D = $Guards
@onready var items_node: Node3D = $WorldItems
@onready var player_spawner: MultiplayerSpawner = $Players/PlayerSpawner
@onready var guard_spawner: MultiplayerSpawner = $Guards/GuardSpawner

# ---- host authoritative runtime data
var inv: Dictionary = {}          # peer_id -> {"hand": String, "bag": Array}
var day_start_inventory: Dictionary = {}
var bleedout: Dictionary = {}     # peer_id -> seconds left while DOWNED
var revive: Dictionary = {}       # target_peer -> {"by": int, "progress": float, "last": int}
var world_items: Dictionary = {}  # uid -> ItemPickup (host registry)
var _drop_counter: int = 0
var _shake: float = 0.0
var _event_state: Dictionary = {}
var _spotlights_powered: bool = true
var _spotlight_nodes: Array = []
var _world_ready_sent: bool = false


func _enter_tree() -> void:
	add_to_group("game_world")


func _ready() -> void:
	GameState.game_active = true
	GameState.ui_lock = true
	_setup_environment()
	boat = $Boat
	alarm = $Alarm
	events = $Events
	hud = $HUD
	transition_layer = $Transition
	results_layer = $Results
	_setup_spawners()
	_connect_signals()
	for n in get_tree().get_nodes_in_group("searchlights"):
		_spotlight_nodes.append(n)
	_build_dock_chain()

	if multiplayer.is_server():
		for pid in GameState.players.keys():
			inv[int(pid)] = {"hand": "", "bag": []}
		_spawn_all_players()
		_spawn_guards()
		call_deferred("_host_begin")
	else:
		Net.rpc_id(1, "_client_game_ready")
		if Campaign.phase != "idle":
			Campaign.client_apply_current()


func _connect_signals() -> void:
	Campaign.day_started.connect(_on_day_started)
	Campaign.day_transition.connect(_on_day_transition)
	Campaign.phase_changed.connect(_on_phase_changed)
	Campaign.state_changed.connect(_on_campaign_state)
	Campaign.toast.connect(func(text: String, color: Color): GameState.notify(text, color))
	Campaign.results_shown.connect(_on_results_shown)
	events.event_started.connect(_on_event_started)
	events.event_ended.connect(_on_event_ended)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Net.connection_lost.connect(_on_connection_lost)


func _host_begin() -> void:
	# Wait until every client reports that its game scene is ready.
	var waited := 0.0
	while not Net.all_peers_ready() and waited < 20.0:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
		if not is_inside_tree():
			return
	if not is_inside_tree():
		return
	Campaign.notify_world_ready()


func _setup_environment() -> void:
	var gq := Settings.graphics_quality()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.022, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.38, 0.56)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.055, 0.085, 0.13)
	env.fog_density = [0.0055, 0.0065, 0.0075][gq]
	env.fog_sky_affect = 0.4
	env.glow_enabled = false
	env.ssao_enabled = false
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-46.0, 34.0, 0.0)
	moon.light_color = Color(0.6, 0.72, 1.0)
	moon.light_energy = 0.34
	moon.shadow_enabled = Settings.shadow_quality() >= 1
	moon.directional_shadow_max_distance = [40.0, 55.0, 80.0][Settings.shadow_quality()]
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(moon)


func _build_dock_chain() -> void:
	# Visual chain between the pier bollard and the boat stern.
	var harbor := get_node_or_null("Harbor")
	if harbor == null:
		return
	var chain := MeshInstance3D.new()
	chain.name = "DockChain"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 0.1, 1.5)
	chain.mesh = bm
	chain.material_override = MeshKit.mat("chain")
	chain.position = Vector3(2.0, 0.95, -108.1)
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	harbor.add_child(chain)


func _setup_spawners() -> void:
	player_spawner.spawn_function = Callable(self, "_spawn_player")
	player_spawner.add_spawnable_scene(PLAYER_SCENE_PATH)
	guard_spawner.spawn_function = Callable(self, "_spawn_guard")
	guard_spawner.add_spawnable_scene(GUARD_SCENE_PATH)


func _spawn_player(data) -> Node:
	var pid := int(data)
	var p = load(PLAYER_SCENE_PATH).instantiate()
	p.peer_id = pid
	p.name = str(pid)
	p.setup_identity(GameState.players)
	p.set_multiplayer_authority(pid)
	return p


func _spawn_guard(data) -> Node:
	var idx := int(data)
	var g = load(GUARD_SCENE_PATH).instantiate()
	g.name = "Guard_%d" % idx
	g.setup(idx)
	return g


func _spawn_all_players() -> void:
	for pid in GameState.players.keys():
		player_spawner.spawn(int(pid))


func _spawn_guards() -> void:
	for i in WorldLayout.PATROLS.size():
		guard_spawner.spawn(i)


# ---------------------------------------------------------------- helpers

func is_server() -> bool:
	return multiplayer.is_server()


func get_player_node(peer: int):
	return players_node.get_node_or_null(str(peer))


func local_player():
	return get_player_node(multiplayer.get_unique_id())


func get_guards() -> Array:
	var out: Array = []
	for c in guards_node.get_children():
		if c is Guard:
			out.append(c)
	return out


func get_door(door_id: String) -> Door:
	var n := find_child("Door_" + door_id, true, false)
	return n as Door


func is_in_spotlight(pos: Vector3) -> bool:
	if not _spotlights_powered:
		return false
	for sl in _spotlight_nodes:
		if sl.power_on and sl.is_illuminating(pos):
			return true
	return false


func is_walkable(pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 3.0, 0), pos + Vector3(0, -3.0, 0), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	return absf(hit.position.y - 1.0) < 0.6


func add_camera_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func feedback(peer: int, text: String, color: Color = Color(1.0, 0.92, 0.7)) -> void:
	if not is_server():
		return
	if peer == 1:
		GameState.notify(text, color)
	rpc("_client_feedback", peer, text, color)


func feedback_all(text: String, color: Color = Color(1.0, 0.92, 0.7)) -> void:
	if not is_server():
		return
	GameState.notify(text, color)
	rpc("_client_feedback", 0, text, color)


@rpc("authority", "call_remote", "reliable")
func _client_feedback(peer: int, text: String, color: Color) -> void:
	if peer == 0 or peer == multiplayer.get_unique_id():
		GameState.notify(text, color)


@rpc("authority", "call_remote", "reliable")
func _client_sfx(sfx_name: String, pos: Vector3, vol: float) -> void:
	Audio.play_sfx(sfx_name, pos, vol)


# ---------------------------------------------------------------- frame update

func _physics_process(delta: float) -> void:
	if not is_server():
		return
	# Bleedout timers for downed players.
	for peer in bleedout.keys():
		bleedout[peer] = float(bleedout[peer]) - delta
		if float(bleedout[peer]) <= 0.0:
			bleedout.erase(peer)
			capture_player(int(peer), "انتهت مهلة الإنقاذ")
			if Campaign.phase == "ended":
				return
	# Revive timeouts (hold interrupted).
	var now := Time.get_ticks_msec()
	for target in revive.keys():
		if now - int(revive[target]["last"]) > 450:
			rpc("_client_revive_progress", int(target), 0.0)
			revive.erase(target)
	# Objective: all players out of the cellblock.
	if Campaign.day >= Campaign.TOTAL_DAYS and not Campaign.flags.get("cells_escaped", false) and Campaign.phase == "playing":
		_check_cells_escaped()


func _process(delta: float) -> void:
	# Local camera shake.
	if _shake > 0.001:
		_shake = maxf(0.0, _shake - delta * 2.2)
		var lp = local_player()
		if lp != null and lp.camera != null:
			lp.camera.h_offset = randf_range(-1.0, 1.0) * _shake * 0.09
			lp.camera.v_offset = randf_range(-1.0, 1.0) * _shake * 0.09
	# Dock chain visibility follows the synced requirement flag.
	if boat != null:
		var harbor := get_node_or_null("Harbor")
		if harbor != null:
			var chain := harbor.get_node_or_null("DockChain")
			if chain != null:
				chain.visible = not boat.req_chain
	# Audio ambience.
	Audio.set_ambience("ocean", true)
	Audio.set_ambience("wind", true)


func _check_cells_escaped() -> void:
	var any_outside := false
	var any_playing := false
	for node in get_tree().get_nodes_in_group("players"):
		var p = node
		if p.state == Player.State.CAPTURED or p.state == Player.State.SEATED:
			continue
		any_playing = true
		if not WorldLayout.is_inside_prison(p.global_position):
			any_outside = true
		else:
			return
	if any_playing and any_outside:
		Campaign.set_flag("cells_escaped", true)
		feedback_all("خرج الفريق من عنبر السجن! الطريق إلى الساحة مفتوح.", Color(0.6, 0.95, 0.6))


# ---------------------------------------------------------------- day lifecycle

func _on_day_started(day: int, reset_type: String) -> void:
	if is_server():
		_reset_world(reset_type)
	else:
		_reset_world_client()


func _door_day_start_state(desc: Dictionary) -> Dictionary:
	var locked: bool = bool(desc["day7_locked"])
	var id := str(desc["id"])
	if id.begins_with("cell") and Campaign.day < Campaign.TOTAL_DAYS:
		locked = false
	return {"open": false, "locked": locked}


func _reset_world(reset_type: String) -> void:
	if not is_server():
		return
	# Clear dynamic items everywhere.
	for uid in world_items.keys():
		rpc("_client_remove_item", str(uid))
		var n = world_items[uid]
		if is_instance_valid(n):
			n.free()
	world_items.clear()
	# Doors.
	for desc in WorldLayout.DOORS:
		var door := get_door(str(desc["id"]))
		if door != null:
			var st := _door_day_start_state(desc)
			door.set_state_server(bool(st["open"]), bool(st["locked"]))
	# Players.
	for pid in GameState.players.keys():
		var peer := int(pid)
		var p = get_player_node(peer)
		if p == null:
			continue
		if p.state == Player.State.SEATED:
			boat.release_station(peer)
		if reset_type == "new_campaign":
			inv[peer] = {"hand": "", "bag": []}
		elif reset_type == "restart_day":
			var snap: Dictionary = day_start_inventory.get(peer, {"hand": "", "bag": []})
			inv[peer] = {"hand": str(snap["hand"]), "bag": (snap["bag"] as Array).duplicate()}
		elif not inv.has(peer):
			inv[peer] = {"hand": "", "bag": []}
		p.server_set_state(Player.State.ACTIVE)
		var slot: int = GameState.get_slot(peer)
		var spawn_pos: Vector3 = WorldLayout.CELL_SPAWNS[slot % WorldLayout.CELL_SPAWNS.size()]
		var face := -PI * 0.5 if spawn_pos.x < -10.0 else PI * 0.5
		p.server_teleport(spawn_pos, face)
		_push_inventory(peer)
	# Snapshot day-start inventory.
	day_start_inventory.clear()
	for pid in GameState.players.keys():
		var cur: Dictionary = inv.get(int(pid), {"hand": "", "bag": []})
		day_start_inventory[int(pid)] = {"hand": str(cur["hand"]), "bag": (cur["bag"] as Array).duplicate()}
	# Guards, alarm, events, boat.
	for g in get_guards():
		g.reset_guard()
	bleedout.clear()
	revive.clear()
	alarm.reset()
	events.stop_and_clear()
	boat.reset_boat()
	_shake = 0.0
	for id in _event_state.keys():
		_apply_visual_event(str(id), false)
	_event_state.clear()
	_spawn_day_items()


func _reset_world_client() -> void:
	if is_server():
		return
	for c in items_node.get_children():
		c.free()
	world_items.clear()
	for desc in WorldLayout.DOORS:
		var door := get_door(str(desc["id"]))
		if door != null:
			var st := _door_day_start_state(desc)
			door.reset_visual(bool(st["open"]), bool(st["locked"]))
	bleedout.clear()
	revive.clear()


func _spawn_day_items() -> void:
	# Iron rods (one per cell), access card and stones exist every day.
	for i in WorldLayout.ROD_SPOTS.size():
		_spawn_item_all("rod_%d" % i, "iron_rod", WorldLayout.ROD_SPOTS[i])
	_spawn_item_all("acc_card", "access_card", WorldLayout.ACC_CARD_SPOT)
	for i in WorldLayout.STONE_SPOTS.size():
		_spawn_item_all("stone_%d" % i, "stone", WorldLayout.STONE_SPOTS[i])
	# Boat requirement items only appear on the escape day, per the campaign layout.
	if Campaign.day >= Campaign.TOTAL_DAYS:
		var layout_items: Dictionary = Campaign.layout.get("items", {})
		for item_id in layout_items.keys():
			var point_id := str(layout_items[item_id])
			_spawn_item_all("req_" + str(item_id), str(item_id), ItemDatabase.spawn_position(point_id))


func _spawn_item_all(uid: String, item_id: String, pos: Vector3) -> void:
	_create_item_node(uid, item_id, pos)
	rpc("_client_spawn_item", uid, item_id, pos)


func _create_item_node(uid: String, item_id: String, pos: Vector3) -> ItemPickup:
	var node := ItemPickup.new()
	items_node.add_child(node)
	node.setup(item_id, uid, pos)
	world_items[uid] = node
	return node


@rpc("authority", "call_remote", "reliable")
func _client_spawn_item(uid: String, item_id: String, pos: Vector3) -> void:
	_create_item_node(uid, item_id, pos)


@rpc("authority", "call_remote", "reliable")
func _client_remove_item(uid: String) -> void:
	var n = items_node.get_node_or_null("Item_" + uid)
	if n != null:
		n.free()
	world_items.erase(uid)


# ---------------------------------------------------------------- inventory (host)

func _push_inventory(peer: int) -> void:
	var data: Dictionary = inv.get(peer, {"hand": "", "bag": []})
	var hand := str(data["hand"])
	var bag: Array = (data["bag"] as Array).duplicate()
	var p = get_player_node(peer)
	if p != null:
		p.apply_inventory(hand, bag)
	rpc("_client_inventory", peer, hand, bag)


@rpc("authority", "call_remote", "reliable")
func _client_inventory(peer: int, hand: String, bag: Array) -> void:
	var p = get_player_node(peer)
	if p != null:
		p.apply_inventory(hand, bag)


func player_has_item(peer: int, item_id: String) -> bool:
	var data: Dictionary = inv.get(peer, {"hand": "", "bag": []})
	return str(data["hand"]) == item_id or (data["bag"] as Array).has(item_id)


func consume_item(peer: int, item_id: String, prefer_bag: bool = true) -> bool:
	var data: Dictionary = inv.get(peer, {"hand": "", "bag": []})
	var bag: Array = data["bag"]
	if prefer_bag and bag.has(item_id):
		bag.remove_at(bag.find(item_id))
		inv[peer] = {"hand": str(data["hand"]), "bag": bag}
		_push_inventory(peer)
		return true
	if str(data["hand"]) == item_id:
		inv[peer] = {"hand": "", "bag": bag}
		_push_inventory(peer)
		return true
	if bag.has(item_id):
		bag.remove_at(bag.find(item_id))
		inv[peer] = {"hand": str(data["hand"]), "bag": bag}
		_push_inventory(peer)
		return true
	return false


func server_pickup_item(peer: int, node: ItemPickup) -> void:
	if not is_server() or node == null or not is_instance_valid(node):
		return
	var p = get_player_node(peer)
	if p == null or p.state != Player.State.ACTIVE:
		return
	if p.global_position.distance_to(node.global_position) > 4.2:
		feedback(peer, "الغرض بعيد جداً.")
		return
	var data: Dictionary = inv.get(peer, {"hand": "", "bag": []})
	var hand := str(data["hand"])
	var bag: Array = (data["bag"] as Array).duplicate()
	var item_id := node.item_id
	if not ItemDatabase.can_carry(hand, bag, item_id):
		feedback(peer, ItemDatabase.pickup_prompt(hand, bag, item_id), Color(1.0, 0.6, 0.5))
		return
	if ItemDatabase.is_heavy(item_id):
		inv[peer] = {"hand": item_id, "bag": bag}
	else:
		bag.append(item_id)
		inv[peer] = {"hand": hand, "bag": bag}
	var uid := node.uid
	var pos := node.global_position
	world_items.erase(uid)
	rpc("_client_remove_item", uid)
	node.queue_free()
	_push_inventory(peer)
	feedback(peer, "التقاط: " + ItemDatabase.display_name(item_id))
	rpc("_client_sfx", "pickup", pos, -4.0)


func server_drop(peer: int) -> void:
	if not is_server():
		return
	var p = get_player_node(peer)
	if p == null or p.state != Player.State.ACTIVE:
		return
	var data: Dictionary = inv.get(peer, {"hand": "", "bag": []})
	var hand := str(data["hand"])
	var bag: Array = (data["bag"] as Array).duplicate()
	var item_id := ""
	if hand != "":
		item_id = hand
		hand = ""
	elif bag.size() > 0:
		item_id = str(bag.pop_back())
	else:
		feedback(peer, "لا تحمل أي غرض.")
		return
	inv[peer] = {"hand": hand, "bag": bag}
	_push_inventory(peer)
	var ppos: Vector3 = p.global_position
	var fwd: Vector3 = Vector3(-sin(float(p.yaw)), 0.0, -cos(float(p.yaw)))
	var drop_pos: Vector3 = ppos + fwd * 0.9
	drop_pos.y = ppos.y
	if not is_walkable(drop_pos):
		drop_pos = p.global_position + fwd * 0.4
	_drop_counter += 1
	_spawn_item_all("drop_%d" % _drop_counter, item_id, drop_pos)
	feedback(peer, "أسقطت: " + ItemDatabase.display_name(item_id))
	rpc("_client_sfx", "drop", drop_pos, -3.0)


func server_transfer(from_peer: int, to_peer: int) -> void:
	if not is_server() or from_peer == to_peer:
		return
	var a = get_player_node(from_peer)
	var b = get_player_node(to_peer)
	if a == null or b == null:
		return
	if a.state != Player.State.ACTIVE or b.state != Player.State.ACTIVE:
		return
	if a.global_position.distance_to(b.global_position) > 3.6:
		feedback(from_peer, "زميلك بعيد جداً.")
		return
	var ia: Dictionary = inv.get(from_peer, {"hand": "", "bag": []})
	var ib: Dictionary = inv.get(to_peer, {"hand": "", "bag": []})
	var hand_a := str(ia["hand"])
	var hand_b := str(ib["hand"])
	if hand_a != "" and hand_b == "":
		inv[from_peer] = {"hand": "", "bag": (ia["bag"] as Array).duplicate()}
		inv[to_peer] = {"hand": hand_a, "bag": (ib["bag"] as Array).duplicate()}
		_push_inventory(from_peer)
		_push_inventory(to_peer)
		feedback(from_peer, "سلّمت %s إلى %s" % [ItemDatabase.display_name(hand_a), b.player_label])
		feedback(to_peer, "استلمت %s من %s" % [ItemDatabase.display_name(hand_a), a.player_label])
		rpc("_client_sfx", "pickup", b.global_position, -4.0)
	elif hand_b != "" and hand_a == "":
		inv[to_peer] = {"hand": "", "bag": (ib["bag"] as Array).duplicate()}
		inv[from_peer] = {"hand": hand_b, "bag": (ia["bag"] as Array).duplicate()}
		_push_inventory(from_peer)
		_push_inventory(to_peer)
		feedback(to_peer, "سلّمت %s إلى %s" % [ItemDatabase.display_name(hand_b), a.player_label])
		feedback(from_peer, "استلمت %s من %s" % [ItemDatabase.display_name(hand_b), b.player_label])
		rpc("_client_sfx", "pickup", a.global_position, -4.0)


func server_throw_stone(peer: int) -> void:
	if not is_server():
		return
	var p = get_player_node(peer)
	if p == null or p.state != Player.State.ACTIVE:
		return
	var data: Dictionary = inv.get(peer, {"hand": "", "bag": []})
	var bag: Array = (data["bag"] as Array).duplicate()
	if not bag.has("stone"):
		feedback(peer, "لا تحمل حجراً.")
		return
	bag.remove_at(bag.find("stone"))
	inv[peer] = {"hand": str(data["hand"]), "bag": bag}
	_push_inventory(peer)
	var ppos: Vector3 = p.global_position
	var fwd: Vector3 = Vector3(-sin(float(p.yaw)), 0.0, -cos(float(p.yaw)))
	var landing: Vector3 = ppos + fwd * 9.0
	landing.y = ppos.y
	rpc("_client_sfx", "drop", landing, 2.0)
	for g in get_guards():
		if g.global_position.distance_to(landing) < 20.0:
			g.alert_nearby_sound(landing)
	alarm.report_activity(4.0, landing)
	feedback(peer, "رميت حجراً! قد يشتت انتباه الحراس.", Color(0.9, 0.9, 0.7))


func server_use_hand(peer: int) -> void:
	if not is_server():
		return
	var p = get_player_node(peer)
	if p == null:
		return
	var hand := str(inv.get(peer, {"hand": ""})["hand"])
	if hand == "":
		feedback(peer, "لا تحمل غرضاً في يدك. (الأحجار تُرمى بزر الاستخدام)")
	else:
		feedback(peer, "%s يُستخدم عند الباب أو القارب المحدد." % ItemDatabase.display_name(hand))


# ---------------------------------------------------------------- boat & stations (host)

func server_install_on_boat(peer: int, req: String) -> void:
	if not is_server():
		return
	var p = get_player_node(peer)
	if p == null or p.state != Player.State.ACTIVE:
		return
	if p.global_position.distance_to(boat.global_position) > 7.5:
		feedback(peer, "اقترب من القارب أكثر.")
		return
	if req == "" or boat.has_requirement(req):
		return
	var item_id: String = BoatConsole.REQ_ITEMS[req]
	if not player_has_item(peer, item_id):
		feedback(peer, "تحتاج: " + ItemDatabase.display_name(item_id), Color(1.0, 0.6, 0.5))
		return
	if Campaign.flags.get("boat_departed", false):
		return
	consume_item(peer, item_id, not ItemDatabase.is_heavy(item_id))
	boat.set_requirement(req, true)
	var msg := "تم: %s (%d/4)" % [str(BoatConsole.REQ_ACTIONS[req]), boat.requirements_count()]
	rpc("_client_sfx", "bolt_cut" if req == "chain" else "pickup", boat.global_position, 0.0)
	if boat.requirements_met():
		Campaign.set_flag("boat_ready", true)
		feedback_all("اكتمل تجهيز القارب! اجلس في محطات القارب الأربع وابدأ الإبحار.", Color(0.6, 0.95, 0.6))
	else:
		feedback_all("تجهيز القارب: " + msg, Color(0.8, 0.92, 1.0))


func server_enter_station(peer: int, station: String) -> void:
	if not is_server():
		return
	var p = get_player_node(peer)
	if p == null or (p.state != Player.State.ACTIVE and p.state != Player.State.SEATED):
		return
	if p.global_position.distance_to(boat.global_position) > 8.0:
		feedback(peer, "اقترب من القارب أكثر.")
		return
	if not boat.requirements_met() or boat.sunk or boat.arrived:
		feedback(peer, "القارب غير جاهز للإبحار." if not boat.requirements_met() else "لا يمكن استخدام المحطات الآن.", Color(1.0, 0.6, 0.5))
		return
	if boat.is_station_busy(station):
		feedback(peer, "هذه المحطة مشغولة.", Color(1.0, 0.6, 0.5))
		return
	# A seated player switching stations releases his previous one first.
	boat.release_station(peer)
	if not boat.assign_station(peer, station):
		return
	p.server_set_state(Player.State.SEATED, station)
	feedback(peer, "أنت الآن على محطة: %s" % str(WorldLayout.STATION_NAMES[station]), Color(0.75, 0.95, 0.75))


func server_leave_station(peer: int) -> void:
	if not is_server():
		return
	var p = get_player_node(peer)
	if p == null or p.state != Player.State.SEATED:
		return
	if Campaign.flags.get("boat_departed", false) and not boat.arrived:
		feedback(peer, "لا يمكن ترك المحطة في عرض البحر!", Color(1.0, 0.6, 0.5))
		return
	boat.release_station(peer)
	p.server_set_state(Player.State.ACTIVE)
	if boat.arrived:
		p.server_teleport(Vector3(WorldLayout.LIGHTHOUSE_POS.x, 1.06, WorldLayout.LIGHTHOUSE_POS.z + 42.0), 0.0)
	else:
		p.server_teleport(WorldLayout.PIER_DISEMBARK, PI)


func on_boat_sunk() -> void:
	if not is_server():
		return
	feedback_all("غرق القارب! انتهت محاولة الهروب.", Color(1.0, 0.4, 0.35))
	Campaign.fail_day("غرق القارب في البحر الهائج.")


func on_boat_arrived() -> void:
	if not is_server():
		return
	Campaign.set_flag("boat_arrived", true)
	Campaign.win_campaign()


func on_harbor_gate_opened() -> void:
	if not is_server():
		return
	if not Campaign.flags.get("harbor_gate_open", false):
		Campaign.set_flag("harbor_gate_open", true)
		feedback_all("فُتحت بوابة الميناء! الطريق إلى الرصيف سالك.", Color(0.6, 0.95, 0.6))


func open_harbor_gate_from_panel(peer: int) -> bool:
	if not is_server():
		return false
	if Campaign.flags.get("harbor_gate_open", false):
		return false
	var door := get_door("harbor_gate")
	if door == null:
		return false
	var p = get_player_node(peer)
	if p == null or p.global_position.distance_to(Vector3(WorldLayout.CONTROL_PANEL_POS.x, 1.0, WorldLayout.CONTROL_PANEL_POS.z)) > 6.0:
		feedback(peer, "اقترب من لوحة التحكم.")
		return false
	door.unlock_and_open()
	on_harbor_gate_opened()
	alarm.add_heat(22.0)
	return true


# ---------------------------------------------------------------- downed / captured / revive (host)

func server_down_player(peer: int, _guard) -> void:
	if not is_server():
		return
	var p = get_player_node(peer)
	if p == null or p.state != Player.State.ACTIVE:
		return
	p.server_set_state(Player.State.DOWNED)
	bleedout[peer] = float(BLEEDOUT_TIME[Settings.difficulty()])
	feedback_all("%s سقط! ساعدوه خلال المهلة!" % p.player_label, Color(1.0, 0.55, 0.4))
	rpc("_client_sfx", "hit", p.global_position, 2.0)


func capture_player(peer: int, reason: String) -> void:
	if not is_server():
		return
	var p = get_player_node(peer)
	if p == null or p.state == Player.State.CAPTURED:
		return
	if p.state == Player.State.SEATED:
		boat.release_station(peer)
	p.server_set_state(Player.State.CAPTURED)
	bleedout.erase(peer)
	feedback_all("%s — %s" % [p.player_label, reason], Color(1.0, 0.5, 0.4))
	_check_all_captured()


func _check_all_captured() -> void:
	if not is_server() or Campaign.phase != "playing":
		return
	var any_free := false
	for node in get_tree().get_nodes_in_group("players"):
		var p = node
		if p.state != Player.State.CAPTURED:
			any_free = true
			break
	if not any_free:
		Campaign.fail_day("تم القبض على جميع أفراد الفريق.")


func _rpc_revive(target_peer: int) -> void:
	if is_server():
		_revive_hold(1, target_peer)
	else:
		rpc_id(1, "_rpc_revive", target_peer)


func _revive_hold(by_peer: int, target_peer: int) -> void:
	if not is_server() or by_peer == target_peer:
		return
	var a = get_player_node(by_peer)
	var b = get_player_node(target_peer)
	if a == null or b == null:
		return
	if a.state != Player.State.ACTIVE or b.state != Player.State.DOWNED:
		return
	if a.global_position.distance_to(b.global_position) > 3.4:
		return
	var now := Time.get_ticks_msec()
	var entry: Dictionary = revive.get(target_peer, {"by": by_peer, "progress": 0.0, "last": now})
	if int(entry["by"]) != by_peer or now - int(entry["last"]) > 500:
		entry = {"by": by_peer, "progress": 0.0, "last": now}
	entry["progress"] = float(entry["progress"]) + REVIVE_STEP
	entry["last"] = now
	revive[target_peer] = entry
	var ratio := clampf(float(entry["progress"]) / REVIVE_TIME, 0.0, 1.0)
	rpc("_client_revive_progress", target_peer, ratio)
	if ratio >= 1.0:
		revive.erase(target_peer)
		bleedout.erase(target_peer)
		b.server_set_state(Player.State.ACTIVE)
		feedback_all("تم إنقاذ %s!" % b.player_label, Color(0.6, 0.95, 0.6))
		rpc("_client_revive_progress", target_peer, 0.0)


@rpc("authority", "call_remote", "unreliable")
func _client_revive_progress(target_peer: int, ratio: float) -> void:
	if ratio <= 0.0:
		revive.erase(target_peer)
	else:
		revive[target_peer] = {"by": 0, "progress": ratio * REVIVE_TIME, "last": Time.get_ticks_msec()}


# ---------------------------------------------------------------- client -> host RPCs

func client_interact(area_path: NodePath) -> void:
	if is_server():
		_handle_interact(1, area_path)
	else:
		rpc_id(1, "_rpc_interact", area_path)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_interact(area_path: NodePath) -> void:
	if not is_server():
		return
	_handle_interact(multiplayer.get_remote_sender_id(), area_path)


func _handle_interact(peer: int, area_path: NodePath) -> void:
	if not is_server() or Campaign.phase == "ended":
		return
	var p = get_player_node(peer)
	if p == null or p.state != Player.State.ACTIVE:
		return
	var area = get_node_or_null(area_path)
	if area == null or not area.has_method("handle_interact"):
		return
	if not (area is Node3D):
		return
	var limit := INTERACT_BASE_DISTANCE
	if area is Door:
		limit += area.panel_width * 0.8
	elif area is BoatConsole:
		limit = 7.5 if not area.can_interact(p) else 7.5
	elif area is BoatStation:
		limit = 6.5
	elif area is PlayerZone:
		limit = 3.4
	if p.global_position.distance_to(area.global_position) > limit:
		feedback(peer, "اقترب أكثر للتفاعل.")
		return
	area.handle_interact(peer, "interact")


func client_transfer(target_peer: int) -> void:
	if is_server():
		server_transfer(1, target_peer)
	else:
		rpc_id(1, "_rpc_transfer", target_peer)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_transfer(target_peer: int) -> void:
	if is_server():
		server_transfer(multiplayer.get_remote_sender_id(), target_peer)


func client_drop() -> void:
	if is_server():
		server_drop(1)
	else:
		rpc_id(1, "_rpc_drop")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_drop() -> void:
	if is_server():
		server_drop(multiplayer.get_remote_sender_id())


func client_use_hand() -> void:
	if is_server():
		server_use_hand(1)
	else:
		rpc_id(1, "_rpc_use_hand")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_use_hand() -> void:
	if is_server():
		server_use_hand(multiplayer.get_remote_sender_id())


func client_throw_stone() -> void:
	if is_server():
		server_throw_stone(1)
	else:
		rpc_id(1, "_rpc_throw_stone")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_throw_stone() -> void:
	if is_server():
		server_throw_stone(multiplayer.get_remote_sender_id())


func client_send_station_input(station: String, payload: Dictionary) -> void:
	if is_server():
		_server_station_input(1, station, payload)
	else:
		rpc_id(1, "_rpc_station_input", station, payload)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_station_input(station: String, payload: Dictionary) -> void:
	if is_server():
		_server_station_input(multiplayer.get_remote_sender_id(), station, payload)


func _server_station_input(peer: int, station: String, payload: Dictionary) -> void:
	var p = get_player_node(peer)
	if p == null or p.state != Player.State.SEATED or p.station != station:
		return
	boat.set_station_input(peer, station, payload)


func client_leave_station() -> void:
	if is_server():
		server_leave_station(1)
	else:
		rpc_id(1, "_rpc_leave_station")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_leave_station() -> void:
	if is_server():
		server_leave_station(multiplayer.get_remote_sender_id())


# ---------------------------------------------------------------- events

func _on_event_started(id: String, display_name: String, description: String, duration: float) -> void:
	_event_state[id] = true
	_apply_visual_event(id, true)
	GameState.notice.emit("حدث: %s — %s" % [display_name, description], Color(1.0, 0.8, 0.45))


func _on_event_ended(id: String, _display_name: String) -> void:
	_event_state.erase(id)
	_apply_visual_event(id, false)


func apply_event(id: String, active: bool) -> void:
	if not is_server():
		return
	_event_state[id] = active
	_apply_visual_event(id, active)
	if id == "surprise_inspection" and active:
		for g in get_guards():
			if g.patrol_id == "corridor":
				var z := 32.0 + fmod(absf(float(Campaign.campaign_seed + Campaign.day * 7)), 18.0)
				g.force_investigate(Vector3(-10.0, 1.0, z))
	if id == "harbor_patrol" and active:
		for g in get_guards():
			if g.patrol_id == "harbor":
				g.force_investigate(Vector3(2.0, 1.0, -98.0))
	# Recompute host-side modifiers.
	var view_mult := 1.0
	var hearing_mult := 1.0
	if _event_state.get("power_outage", false):
		view_mult *= 0.78
	if _event_state.get("reinforcement", false):
		view_mult *= 1.1
	if _event_state.get("fog", false):
		view_mult *= 0.85
	if _event_state.get("rain", false):
		hearing_mult *= 0.62
	for g in get_guards():
		g.view_mult = view_mult
		g.hearing_mult = hearing_mult
	alarm.sensitivity = 1.35 if _event_state.get("generator_test", false) else 1.0
	boat.water_rate_mult = 1.6 if _event_state.get("storm_warning", false) else 1.0
	boat.temp_rate_mult = 1.0


func _apply_visual_event(id: String, active: bool) -> void:
	# Runs on every peer (the host's EventDirector emits, clients receive RPCs).
	var gq := Settings.graphics_quality()
	var base_density: float = [0.0055, 0.0065, 0.0075][gq]
	match id:
		"power_outage":
			if is_server():
				_spotlights_powered = not active
			for sl in _spotlight_nodes:
				sl.set_power(not active)
			if env != null:
				env.ambient_light_energy = 0.16 if active else 0.42
				env.background_color = Color(0.008, 0.01, 0.02) if active else Color(0.012, 0.022, 0.045)
		"rain":
			Audio.set_ambience("rain", active)
			if env != null and not _event_state.get("fog", false):
				env.fog_density = base_density * 1.35 if active else base_density
		"fog":
			if env != null and not _event_state.get("rain", false):
				env.fog_density = base_density * 1.9 if active else base_density
		"generator_test":
			pass
		"storm_warning":
			pass
		"surprise_inspection", "reinforcement", "harbor_patrol":
			pass


# ---------------------------------------------------------------- campaign signals

func _on_day_transition(day: int, reset_type: String, title: String, subtitle: String, lines: Array, duration: float) -> void:
	if transition_layer != null:
		transition_layer.show_transition(day, reset_type, title, subtitle, lines, duration)


func _on_phase_changed(new_phase: String) -> void:
	if new_phase == "playing" and is_server():
		events.start_director()
	_update_music()


func _on_campaign_state() -> void:
	_update_music()


func _update_music() -> void:
	if Campaign.phase == "ended":
		var win := bool(Campaign.results.get("win", false))
		Audio.play_music("victory" if win else "defeat")
	elif Campaign.day >= Campaign.TOTAL_DAYS:
		if Campaign.flags.get("boat_departed", false):
			Audio.play_music("sea")
		else:
			Audio.play_music("escape")
	elif Campaign.day >= 5:
		Audio.play_music("tension")
	else:
		Audio.play_music("planning")


func _on_results_shown(result: Dictionary) -> void:
	GameState.ui_lock = true
	if results_layer != null:
		results_layer.show_result(result)


# ---------------------------------------------------------------- disconnect handling

func _on_peer_disconnected(id: int) -> void:
	if not is_server():
		return
	if inv.has(id):
		inv.erase(id)
	bleedout.erase(id)
	revive.erase(id)
	day_start_inventory.erase(id)
	if GameState.players.has(id):
		GameState.remove_player(id)
	var p = get_player_node(id)
	if p != null and is_instance_valid(p):
		if p.state == Player.State.SEATED:
			boat.release_station(id)
		# Freeing a node spawned by MultiplayerSpawner replicates the despawn to all peers.
		p.queue_free()
	feedback_all("انقطع اتصال أحد اللاعبين وغادر الجزيرة.", Color(1.0, 0.7, 0.45))
	if Campaign.phase == "playing":
		_check_all_captured()


func _on_connection_lost(reason: String) -> void:
	if reason == "" or not is_inside_tree():
		return
	GameState.game_active = false
	GameState.ui_lock = true
	Audio.stop_music()
	Audio.stop_all_ambience()
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")
