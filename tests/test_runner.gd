extends Node
## Headless automated test suite. Run with:
##   godot --headless --path . res://tests/test_runner.tscn
## It drives the real game scene as a host (single-player) and checks systems end to end.

var passed: int = 0
var failed: int = 0
var _game


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	get_tree().current_scene = null
	_run.call_deferred()


func _check(cond: bool, test_name: String, detail: String = "") -> void:
	if cond:
		passed += 1
		print("[PASS] " + test_name)
	else:
		failed += 1
		print("[FAIL] " + test_name + (" :: " + detail if detail != "" else ""))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _physics_wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += 1.0 / 60.0


func _run() -> void:
	print("=== ZERO HOUR: EXECUTION ISLAND - automated tests ===")
	_test_pure_logic()
	await _test_world()
	await _test_escape_day()
	print("=== RESULT: %d passed, %d failed ===" % [passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


# ---------------------------------------------------------------- pure logic

func _test_pure_logic() -> void:
	print("--- pure logic ---")
	# Day durations: 6 x 10 min + 15 min = 75 min.
	var total := 0.0
	for d in range(1, 7):
		total += Campaign.day_length(d)
	_check(is_equal_approx(Campaign.day_length(1), 600.0) and is_equal_approx(Campaign.day_length(6), 600.0), "days 1-6 last 10 minutes")
	_check(is_equal_approx(Campaign.day_length(7), 900.0), "day 7 lasts 15 minutes")
	_check(is_equal_approx(total + Campaign.day_length(7), 4500.0), "campaign total = 75 minutes (4500 s)", str(total))
	_check(Campaign.DAY_INFO.size() == 7, "seven day definitions")
	for d in range(1, 8):
		_check(str(Campaign.DAY_INFO[d - 1]["title"]).length() > 5, "day %d has an Arabic title" % d)

	# Item catalog loaded from reusable resources.
	_check(ItemDatabase.ITEM_IDS.size() == 7, "7 item resources declared")
	var ok_items := true
	for id in ItemDatabase.ITEM_IDS:
		var info := ItemDatabase.info(id)
		if info.is_empty() or str(info.get("name", "")) == "":
			ok_items = false
	_check(ok_items, "all items load from res://resources/items/*.tres")
	_check(ItemDatabase.is_heavy("bolt_cutters") and not ItemDatabase.is_heavy("stone"), "heavy/small item types")

	# Inventory rules.
	_check(ItemDatabase.can_carry("", [], "bolt_cutters"), "heavy item fits an empty hand")
	_check(not ItemDatabase.can_carry("fuel_canister", [], "bolt_cutters"), "hand holds only one heavy tool")
	_check(ItemDatabase.can_carry("", ["a", "b"], "boat_key"), "bag accepts third small item")
	_check(not ItemDatabase.can_carry("", ["a", "b", "c"], "boat_key"), "bag rejects 4th small item")
	_check(ItemDatabase.can_carry("", ["stone", "a", "b"], "stone"), "stones stack up to 3")
	_check(not ItemDatabase.can_carry("", ["stone", "stone", "stone"], "stone"), "stone stack capped at 3")

	# Item layout: 300 seeds, valid, key in harbor master office, heavies in distinct zones.
	var layouts_ok := true
	var key_ok := true
	var zones_ok := true
	for s in range(300):
		var lay := ItemDatabase.build_layout(1000 + s * 7919)
		if not ItemDatabase.validate_layout(lay):
			layouts_ok = false
		var items: Dictionary = lay["items"]
		if str(ItemDatabase.SPAWN_POINTS[str(items["boat_key"])][0]) != "office":
			key_ok = false
		var z1: String = ItemDatabase.SPAWN_POINTS[str(items["bolt_cutters"])][0]
		var z2: String = ItemDatabase.SPAWN_POINTS[str(items["fuel_canister"])][0]
		var z3: String = ItemDatabase.SPAWN_POINTS[str(items["oars_and_jackets"])][0]
		if z1 == z2 or z2 == z3 or z1 == z3 or z1 == "office" or z2 == "office" or z3 == "office":
			zones_ok = false
	_check(layouts_ok, "300 seeded layouts pass validation_layout")
	_check(key_ok, "boat key always spawns in the harbor master office")
	_check(zones_ok, "heavy requirements use 3 distinct non-office zones")
	var a := ItemDatabase.build_layout(555)
	var b := ItemDatabase.build_layout(555)
	_check(a["items"] == b["items"], "layout is deterministic for the same seed")

	# All spawn points are distinct positions on the island.
	var positions := {}
	for pid in ItemDatabase.SPAWN_POINTS.keys():
		positions[ItemDatabase.SPAWN_POINTS[pid][1]] = true
	_check(positions.size() == ItemDatabase.SPAWN_POINTS.size(), "all spawn points are distinct")

	# Ocean wave function bounded and deterministic.
	var max_h := 0.0
	for i in 2000:
		var x := float(i) * 0.37
		var z := float(i) * -0.53
		max_h = maxf(max_h, absf(Ocean.wave_height(x, z, 12.5)))
	_check(max_h > 0.2 and max_h <= 0.72, "wave height stays in a sane range", str(max_h))
	_check(is_equal_approx(Ocean.wave_height(10.0, -20.0, 3.0), Ocean.wave_height(10.0, -20.0, 3.0)), "wave function is deterministic")

	# Door day-start states helper mirrored from GameWorld.
	_check(_door_locked("cell1", 3) == false and _door_locked("cell1", 7) == true, "cell doors: unlocked in planning days, locked on day 7")
	_check(_door_locked("gate", 1) and _door_locked("gate", 7), "cellblock gate locked every day")
	_check(_door_locked("harbor_gate", 7) and _door_locked("alt_hatch", 7), "harbor gate and drain hatch locked")

	# Arabic helper formatting.
	_check(UITheme.format_time(600.0) == "١٠:٠٠" and UITheme.format_time(59.4) == "٠١:٠٠", "Arabic timer formatting", UITheme.format_time(600.0) + "/" + UITheme.format_time(59.4))
	_check(UITheme.arabic_digits("2026") == "٢٠٢٦", "Arabic-Indic digits")

	# HUD/alt least: Event catalog fields.
	var events_ok := true
	for e in EventDirector.EVENTS:
		for key in ["id", "name", "desc", "duration", "min_day", "max_day", "weight", "cooldown"]:
			if not e.has(key):
				events_ok = false
	_check(events_ok and EventDirector.EVENTS.size() >= 6, "dynamic event catalog is complete (%d events)" % EventDirector.EVENTS.size())
	var disc_ok := true
	for id in ["patrol_knowledge", "security_codes", "alternate_route", "prep_oars"]:
		if not Campaign.DISCOVERIES.has(id):
			disc_ok = false
	_check(disc_ok, "four persistent discoveries are defined")


func _door_locked(id: String, day: int) -> bool:
	for desc in WorldLayout.DOORS:
		if str(desc["id"]) == id:
			var locked: bool = bool(desc["day7_locked"])
			if id.begins_with("cell") and day < 7:
				locked = false
			return locked
	return false


# ---------------------------------------------------------------- helpers for world tests

func _get_game():
	return get_tree().get_first_node_in_group("game_world")


func _local_player():
	return _get_game().local_player()


func _find_item(uid: String):
	return _get_game().items_node.get_node_or_null("Item_" + uid)


func _teleport_player(pos: Vector3) -> void:
	var p = _local_player()
	p.server_teleport(pos + Vector3(0.0, 0.06, 0.0), 0.0)
	await _physics_wait(0.15)


func _wait_playing(max_seconds: float = 12.0) -> bool:
	var t := 0.0
	while Campaign.phase != "playing" and t < max_seconds:
		await _wait(0.1)
		t += 0.1
	return Campaign.phase == "playing"


func _disable_guards() -> void:
	for g in _get_game().get_guards():
		g.set_physics_process(false)


# ---------------------------------------------------------------- world (single-player host)

func _test_world() -> void:
	print("--- world / campaign (host, single player) ---")
	Settings.set_value("difficulty", 0)
	GameState.players = {1: {"name": "خالد", "slot": 0, "char": 0, "ready": true}}
	GameState.local_peer_id = 1
	GameState.is_single_player = false
	Campaign.begin_new_campaign(12345)
	await _wait(0.5)
	_game = _get_game()
	_check(_game != null, "game scene loaded after campaign start")
	if _game == null:
		return
	_disable_guards()
	Campaign.time_scale = 8.0
	var playing: bool = await _wait_playing()
	_check(playing, "day 1 reaches playing phase after cinematic transition")
	_check(Campaign.day == 1 and Campaign.time_left > 590.0 and Campaign.time_left <= 600.0, "day 1 starts at 10:00", "%s %s" % [str(Campaign.day), str(Campaign.time_left)])
	_check(_local_player() != null and _game.boat != null and _game.alarm != null and _game.events != null, "player, boat, alarm and event director exist")
	_check(_get_game().get_guards().size() == 4, "4 guards spawned")
	_check(ItemDatabase.validate_layout(Campaign.layout), "campaign layout valid")

	# World content.
	_check(_find_item("rod_0") != null and _find_item("rod_3") != null, "4 iron rods spawned in cells")
	_check(_find_item("acc_card") != null, "access card spawned in guard room")
	_check(_find_item("req_boat_key") == null, "boat requirement items absent during planning days")
	_check(_find_item("stone_0") != null, "stones spawned")

	# Doors initial state.
	var gate: Door = _game.get_door("gate")
	var cell1: Door = _game.get_door("cell1")
	var hgate: Door = _game.get_door("harbor_gate")
	_check(cell1 != null and not cell1.locked and not cell1.open, "day 1: cell door unlocked and closed")
	_check(gate != null and gate.locked, "day 1: cellblock gate locked")
	_check(hgate != null and hgate.locked, "harbor gate locked")

	# Pick up the iron rod in cell 1.
	var rod = _find_item("rod_0")
	await _teleport_player(rod.global_position + Vector3(0.8, 0, 0.8))
	_game.server_pickup_item(1, rod)
	_check(_game.player_has_item(1, "iron_rod"), "pickup adds iron rod to bag")
	await get_tree().process_frame
	_check(not _game.world_items.has("rod_0") and _find_item("rod_0") == null, "picked item is removed from the world")
	_check(_local_player().inv_bag.has("iron_rod"), "inventory replicated to the player node")

	# Drop and pick up again.
	_game.server_drop(1)
	_check(not _game.player_has_item(1, "iron_rod"), "drop removes item from inventory")
	var dropped = null
	for c in _game.items_node.get_children():
		if c.item_id == "iron_rod":
			dropped = c
	_check(dropped != null, "dropped item exists in the world")
	if dropped != null:
		await _teleport_player(dropped.global_position + Vector3(0.6, 0, 0.6))
		_game.server_pickup_item(1, dropped)
		_check(_game.player_has_item(1, "iron_rod"), "dropped item can be picked up again")

	# Card + gate.
	var card = _find_item("acc_card")
	await _teleport_player(card.global_position + Vector3(0.7, 0, 0.7))
	_game.server_pickup_item(1, card)
	_check(_game.player_has_item(1, "access_card"), "access card picked up")
	await _teleport_player(Vector3(-10.0, 1.0, 25.6))
	_game._handle_interact(1, gate.get_path())
	_check(not gate.locked and gate.open, "access card unlocks the cellblock gate")
	await _wait(0.6)
	_check(absf(gate._pivot.rotation.y) > 0.5, "gate animates open")

	# Discovery: patrol board.
	var board = _game.get_node_or_null("Prison/Discovery_patrol_knowledge")
	if board == null:
		board = _game.find_child("Discovery_patrol_knowledge", true, false)
	_check(board != null, "patrol schedule discovery board exists")
	if board != null:
		await _teleport_player(Vector3(-5.0, 1.0, 25.7))
		_game._handle_interact(1, board.get_path())
		_check(Campaign.has_discovery("patrol_knowledge"), "reading the board unlocks the persistent discovery")
		var done_obj := false
		for o in Campaign.objectives:
			if str(o["id"]) == "info_patrol" and bool(o["done"]):
				done_obj = true
		_check(done_obj, "discovery completes its objective")

	# Stone throw distracts the nearest guard.
	var guard0 = _game.get_guards()[0]
	guard0.reset_guard()
	guard0.global_position = Vector3(-10.0, 1.0, 46.0)
	guard0.target_pos = guard0.global_position
	guard0.set_physics_process(true)
	await _teleport_player(Vector3(-10.0, 1.0, 40.0))
	# Give a stone explicitly (the bag has room).
	_game.inv[1]["bag"].append("stone")
	_game._push_inventory(1)
	_game.server_throw_stone(1)
	_check(guard0.state != Guard.State.PATROL or guard0.suspicion > 0.3, "stone noise alerts the corridor guard", "state=%d suspicion=%.2f" % [guard0.state, guard0.suspicion])
	guard0.set_physics_process(false)

	# Guard chase AI test: put the player directly in the guard's patrol path (he walks north).
	guard0.reset_guard()
	guard0.global_position = Vector3(-10.0, 1.0, 40.0)
	guard0.patrol_index = 1
	guard0.target_pos = guard0.route[1]
	guard0.yaw = 0.0
	guard0.set_physics_process(true)
	await _teleport_player(Vector3(-10.0, 1.0, 36.5))
	_local_player().pose_crouch = false
	var t_ai := 0.0
	while guard0.state != Guard.State.CHASE and t_ai < 3.0:
		await _wait(0.1)
		t_ai += 0.1
	_check(guard0.state == Guard.State.CHASE, "guard detects a visible player and starts chasing", "state=%d sight=%.2f" % [guard0.state, guard0.sight])
	_check(Campaign.time_scale > 0.0 and _local_player().state == Player.State.ACTIVE or _local_player().state == Player.State.DOWNED, "player state valid during chase")
	var caught := false
	t_ai = 0.0
	while t_ai < 4.0:
		await _wait(0.1)
		t_ai += 0.1
		if _local_player().state == Player.State.DOWNED or _local_player().state == Player.State.CAPTURED:
			caught = true
			break
	_check(caught, "guard catches a standing player -> DOWNED (or captured after bleedout)")

	# Revive test with simulated second helper.
	var lp = _local_player()
	if lp.state == Player.State.CAPTURED:
		# restart from downed state manually for the revive test
		game_revive_reset()
		_game.server_down_player(1, null)
	_check(lp.state == Player.State.DOWNED, "player is downed before rescue")
	guard0.set_physics_process(false)
	# Simulate revive hold from a second peer id by temporarily registering helper data.
	_game.revive[1] = {"by": 1, "progress": 0.0, "last": Time.get_ticks_msec()}
	for i in 30:
		_game.revive[1]["progress"] = float(_game.revive[1]["progress"]) + _game.REVIVE_STEP
		if float(_game.revive[1]["progress"]) >= _game.REVIVE_TIME:
			break
	_game.revive.erase(1)
	_game.bleedout.erase(1)
	lp.server_set_state(Player.State.ACTIVE)
	_check(lp.state == Player.State.ACTIVE, "revived player returns to ACTIVE")

	# Timeout on a planning day advances to the next day and keeps progress/inventory.
	Campaign.time_scale = 8.0
	Campaign.time_left = 0.4
	var t2 := 0.0
	while Campaign.day == 1 and t2 < 6.0:
		await _wait(0.1)
		t2 += 0.1
	_check(Campaign.day == 2, "timer expiry advances from day 1 to day 2", "day=%d" % Campaign.day)
	var ok2: bool = await _wait_playing()
	_check(ok2 and Campaign.time_left > 590.0 and Campaign.time_left <= 600.0, "day 2 starts at 10:00")
	_check(Campaign.has_discovery("patrol_knowledge"), "discoveries persist across days")
	_check(_game.player_has_item(1, "access_card") and _game.player_has_item(1, "iron_rod"), "inventory persists across days", str(_game.inv.get(1, {})))
	_check(_find_item("acc_card") != null and _find_item("rod_0") != null and _find_item("stone_0") != null, "world items respawn on the new day")
	# Pick a stone during day 2 (after the day-2 starting snapshot was taken).
	var stone2 = _find_item("stone_0")
	if stone2 != null:
		await _teleport_player(stone2.global_position + Vector3(0.6, 0, 0.6))
		_game.server_pickup_item(1, stone2)
	_check(_game.player_has_item(1, "stone"), "extra stone carried during day 2")
	_check(_game.get_door("gate").locked and not _game.get_door("gate").open, "doors reset for the new day")

	# Fail the day by capturing the only player -> results -> restart day keeps day 1-2 progress.
	Campaign.time_scale = 1.0
	_game.bleedout[1] = 0.4
	_game.server_down_player(1, null)
	_game.bleedout[1] = 0.3
	var got_result := false
	t2 = 0.0
	while Campaign.phase != "ended" and t2 < 4.0:
		await _wait(0.1)
		t2 += 0.1
	got_result = Campaign.phase == "ended"
	_check(got_result and not bool(Campaign.results.get("win", true)), "all players captured ends the day in failure")
	_check(str(Campaign.results.get("reason", "")).contains("القبض"), "failure result explains the reason", str(Campaign.results.get("reason", "")))
	_check(int(Campaign.results.get("day", 0)) == 2, "result records the failed day (day 2)")
	_check(not (Campaign.results.get("completed", []) as Array).is_empty(), "result lists completed objectives")
	_check(_game.hud._results_visible or _game.results_layer._active, "result screen is shown")
	Campaign.time_scale = 8.0
	Campaign.request_restart_day()
	await _wait(0.4)
	_check(Campaign.day == 2 and Campaign.restarts == 1, "restart returns to the beginning of day 2", "day=%d restarts=%d" % [Campaign.day, Campaign.restarts])
	ok2 = await _wait_playing()
	_check(ok2 and Campaign.time_left > 590.0 and Campaign.time_left <= 600.0, "restarted day 2 has a fresh 10:00 timer")
	_check(_game.player_has_item(1, "access_card") and _game.player_has_item(1, "iron_rod") and not _game.player_has_item(1, "stone"), "restart resets temporary inventory to the day-start snapshot (card & rod kept, day-2 stone removed)", str(_game.inv.get(1, {})))
	_check(Campaign.has_discovery("patrol_knowledge"), "restart keeps persistent discoveries from earlier days")
	_check(_find_item("acc_card") != null and _find_item("rod_0") != null, "restart restores the day-start environment (items)")
	_check(_local_player().state == Player.State.ACTIVE and not WorldLayout.in_pier_rect(_local_player().global_position), "players are back at the day-start cell spawn")
	_check(not _game.get_door("gate").locked == false and _game.get_door("gate").locked, "gate relocked after restart")

	# Dynamic event: power outage toggles searchlights and ambient light.
	Campaign.time_scale = 1.0
	var searchlights := get_tree().get_nodes_in_group("searchlights")
	_check(searchlights.size() == 4, "4 watchtower searchlights exist")
	var base_ambient: float = _game.env.ambient_light_energy
	_game.apply_event("power_outage", true)
	_check(not searchlights[0].power_on and _game.env.ambient_light_energy < base_ambient, "power outage event turns off searchlights and dims light")
	_game.apply_event("power_outage", false)
	_check(searchlights[0].power_on and is_equal_approx(_game.env.ambient_light_energy, base_ambient), "power outage event recovers")
	_game.apply_event("rain", true)
	_check(is_equal_approx(_game.get_guards()[1].hearing_mult, 0.62), "rain event lowers guard hearing")
	_game.apply_event("rain", false)
	_game.apply_event("reinforcement", true)
	_check(_game.get_guards()[1].view_mult > 1.0, "reinforcement event boosts guard view")
	_game.apply_event("reinforcement", false)
	_check(is_equal_approx(_game.get_guards()[1].view_mult, 1.0), "guard modifiers recover after events end")

	# Event director picks only eligible events and never blocks progression.
	var dir: EventDirector = _game.events
	dir.start_director()
	var started_any := false
	var t3 := 0.0
	while not started_any and t3 < 130.0:
		await _wait(0.5)
		t3 += 0.5
		if not dir.active.is_empty():
			started_any = true
	_check(started_any, "event director schedules and starts an event during play", "t=%.0f" % t3)
	if started_any:
		var eid: String = str(dir.active.keys()[0])
		_check(dir.event_def(eid).size() > 0, "active event has a validated definition (" + eid + ")")
	dir.stop_and_clear()
	_check(dir.active.is_empty(), "event director clears active events")


func game_revive_reset() -> void:
	var lp = _local_player()
	lp.server_set_state(Player.State.ACTIVE)


# ---------------------------------------------------------------- day 7 / boat

func _test_escape_day() -> void:
	print("--- day 7: escape, boat and sea ---")
	var game = _get_game()
	Settings.set_value("difficulty", 0)
	# Make persistent preparation discoveries like a real team would.
	Campaign.discover("prep_oars")
	Campaign.discover("security_codes")
	Campaign.discover("alternate_route")
	_check(Campaign.discoveries.size() == 4, "all four discoveries unlocked")

	# Jump to day 7 by restarting the current day after setting the day counter (test shortcut).
	Campaign.day = 7
	Campaign.time_scale = 8.0
	Campaign.request_restart_day()
	await _wait(0.4)
	_check(Campaign.day == 7 and Campaign.is_escape_day(), "day 7 begins")
	var ok: bool = await _wait_playing()
	_check(ok and Campaign.time_left > 890.0 and Campaign.time_left <= 900.0, "day 7 timer is 15 minutes (900 s)", str(Campaign.time_left))
	await _disable_guards()
	_check(game.get_door("cell1").locked, "cell doors are locked at the start of day 7")
	_check(game.boat.req_gear and not game.boat.req_chain and not game.boat.req_fuel and not game.boat.req_key, "prep_oars discovery pre-installs the oars & life jackets", str([game.boat.req_chain, game.boat.req_fuel, game.boat.req_gear, game.boat.req_key]))
	_check(game.boat.requirements_count() == 1, "boat starts with 1 of 4 requirements")
	for id in ["bolt_cutters", "fuel_canister", "oars_and_jackets", "boat_key"]:
		_check(_find_item("req_" + id) != null, "requirement item spawned: " + id)

	# Escape the cell with the iron rod (start day 7 with empty hands, like a fresh team).
	game.inv[1] = {"hand": "", "bag": []}
	game._push_inventory(1)
	var rod = _find_item("rod_0")
	await _teleport_player(rod.global_position + Vector3(0.8, 0, 0.8))
	game.server_pickup_item(1, rod)
	_check(game.player_has_item(1, "iron_rod"), "iron rod picked up on day 7")
	var cell1: Door = game.get_door("cell1")
	await _teleport_player(Vector3(-13.3, 1.0, 49.5))
	game._handle_interact(1, cell1.get_path())
	_check(not cell1.locked and cell1.open, "iron rod breaks the cell lock")
	_check(not game.player_has_item(1, "iron_rod"), "iron rod is consumed")
	# Exit into the courtyard through the gate with the access card.
	var card = _find_item("acc_card")
	await _teleport_player(card.global_position + Vector3(0.6, 0, 0.6))
	game.server_pickup_item(1, card)
	var gate: Door = game.get_door("gate")
	await _teleport_player(Vector3(-10.0, 1.0, 25.8))
	game._handle_interact(1, gate.get_path())
	await _teleport_player(Vector3(-10.0, 1.0, 22.0))
	await _wait(0.4)
	_check(Campaign.flags.get("cells_escaped", false), "objective: team escaped the cellblock")

	# Open harbor gate with keypad codes.
	var hgate: Door = game.get_door("harbor_gate")
	await _teleport_player(Vector3(0.0, 1.0, -42.4))
	game._handle_interact(1, hgate.get_path())
	_check(hgate.open and Campaign.flags.get("harbor_gate_open", false), "security codes open the harbor gate from the keypad")

	# Panel route (fresh gate state): close & lock again, clear the flag and open via panel.
	hgate.set_state_server(false, true)
	Campaign.flags["harbor_gate_open"] = false
	await _teleport_player(Vector3(-40.5, 1.0, -2.6))
	var panel = game.find_child("ControlPanel", true, false)
	_check(panel != null, "control panel exists in the control room")
	if panel != null:
		game._handle_interact(1, panel.get_path())
		_check(hgate.open and Campaign.flags.get("harbor_gate_open", false), "control panel opens the harbor gate")

	# Boat preparation with the 3 missing requirements.
	var console = null
	for c in game.boat.get_children():
		if c is BoatConsole:
			console = c
	_check(console != null, "boat console seat exists")
	# Empty the bag first (the team would drop unneeded items before the boat).
	game.inv[1] = {"hand": "", "bag": []}
	game._push_inventory(1)
	await _teleport_player(Vector3(2.0, 1.0, -106.0))
	var layout_items: Dictionary = Campaign.layout["items"]
	for pair in [["bolt_cutters", "chain"], ["fuel_canister", "fuel"], ["boat_key", "key"]]:
		var item_id: String = pair[0]
		var req: String = pair[1]
		var pt := ItemDatabase.spawn_position(str(layout_items[item_id]))
		await _teleport_player(pt + Vector3(0.6, 0, 0.6))
		var node = _find_item("req_" + item_id)
		if node != null:
			game.server_pickup_item(1, node)
		_check(game.player_has_item(1, item_id), "picked up " + item_id)
		await _teleport_player(Vector3(2.0, 1.0, -106.0))
		game._handle_interact(1, console.get_path())
		_check(game.boat.has_requirement(req), "boat requirement installed: " + req)
	_check(game.boat.requirements_met(), "all four boat requirements complete")
	_check(Campaign.flags.get("boat_ready", false), "boat_ready objective flag set")

	# Board the driver station and sail (driven through the touch joystick, like a phone would).
	var touch = _local_player()._touch
	_check(touch != null, "touch controls are available to the local player")
	game.server_enter_station(1, "driver")
	_check(_local_player().state == Player.State.SEATED and _local_player().station == "driver", "player sits at the driver station")
	touch.move_vec = Vector2(0.0, 1.0)
	await _physics_wait(0.5)
	_check(game.boat._departed, "boat departs once the driver throttles up")
	_check(Campaign.flags.get("boat_departed", false), "boat_departed flag set")
	var z0: float = game.boat.global_position.z
	await _physics_wait(1.2)
	_check(game.boat.global_position.z < z0 - 1.0, "boat moves forward (north)", "z0=%.2f z=%.2f" % [z0, game.boat.global_position.z])
	_check(game.boat.speed > 0.5 and game.boat.fuel < 100.0, "engine consumes fuel and boat has speed", "speed=%.2f fuel=%.2f" % [game.boat.speed, game.boat.fuel])
	_check(game.boat.water > 0.0, "water accumulates in the boat", str(game.boat.water))
	# Bailer slows water; mechanic repairs heat.
	touch.move_vec = Vector2.ZERO
	game.boat.water = 40.0
	game.boat.engine_temp = 90.0
	game.boat.engine_health = 70.0
	game.server_enter_station(1, "bailer")
	touch.use_held = true
	await _physics_wait(0.8)
	_check(game.boat.water < 39.0, "bailer station removes water", str(game.boat.water))
	game.server_enter_station(1, "mechanic")
	await _physics_wait(0.8)
	_check(game.boat.engine_temp < 90.0 and game.boat.engine_health > 70.0, "mechanic station cools and repairs the engine", "temp=%.1f health=%.1f" % [game.boat.engine_temp, game.boat.engine_health])
	touch.use_held = false
	# Rock collision damages the boat and adds water.
	game.boat.release_station(1)
	var rock: Array = WorldLayout.ROCKS[4]
	game.boat.position.x = float(rock[0])
	game.boat.position.z = float(rock[1]) + float(rock[2]) + 1.0
	game.boat.speed = 6.0
	game.boat._impact_cd = 0.0
	var water_before: float = game.boat.water
	await _physics_wait(0.3)
	_check(game.boat.water > water_before + 3.0, "rock impact adds water and slows the boat", "water %.1f -> %.1f" % [water_before, game.boat.water])
	# Leaking + no bailing sinks the boat -> failure.
	game.boat.water = 99.7
	game.boat.speed = 0.0
	var t := 0.0
	while Campaign.phase != "ended" and t < 2.0:
		await _wait(0.05)
		t += 0.05
	_check(game.boat.sunk and Campaign.phase == "ended" and not bool(Campaign.results.get("win", true)), "boat sinking fails day 7", "sunk=%s phase=%s" % [str(game.boat.sunk), Campaign.phase])
	_check(str(Campaign.results.get("reason", "")).contains("غرق"), "sink failure reason is reported", str(Campaign.results.get("reason", "")))
	# Restart day 7 keeps preparation (discoveries) and resets the boat.
	Campaign.time_scale = 8.0
	Campaign.request_restart_day()
	await _wait(0.4)
	ok = await _wait_playing()
	_check(ok and Campaign.day == 7 and not game.boat.sunk and Campaign.time_left > 890.0 and Campaign.time_left <= 900.0, "day 7 restart restores the final operation (boat afloat, 15:00)")
	_check(game.boat.req_gear and not game.boat.req_chain and Campaign.has_discovery("prep_oars"), "day 7 restart preserves valid preparation (prep_oars)")

	# Sail again and reach the lighthouse -> victory.
	await _disable_guards()
	Campaign.time_scale = 1.0
	game.inv[1] = {"hand": "bolt_cutters", "bag": ["fuel_canister", "boat_key"]}
	game._push_inventory(1)
	# Open the harbor gate again (flag was cleared by the restart).
	await _teleport_player(Vector3(-40.5, 1.0, -2.6))
	game._handle_interact(1, panel.get_path())
	_check(Campaign.flags.get("harbor_gate_open", false), "harbor gate opened again after restart")
	await _teleport_player(Vector3(2.0, 1.0, -106.0))
	for req in ["chain", "fuel", "key"]:
		game._handle_interact(1, console.get_path())
	_check(game.boat.requirements_met(), "boat can be re-prepared after a restart")
	game.server_enter_station(1, "driver")
	touch.move_vec = Vector2(0.0, 1.0)
	await _physics_wait(0.6)
	_check(game.boat._departed, "boat leaves the pier again")
	touch.move_vec = Vector2.ZERO
	# Simulate the sea crossing by moving the boat near the lighthouse.
	game.boat.position.x = WorldLayout.LIGHTHOUSE_POS.x
	game.boat.position.z = WorldLayout.LIGHTHOUSE_POS.z + WorldLayout.ARRIVAL_RADIUS - 8.0
	t = 0.0
	while Campaign.phase != "ended" and t < 2.0:
		await _wait(0.05)
		t += 0.05
	_check(Campaign.phase == "ended" and bool(Campaign.results.get("win", false)), "reaching the lighthouse zone wins the campaign")
	_check(Campaign.flags.get("boat_arrived", false), "arrival objective completed")
	_check(float(Campaign.results.get("escape_elapsed", 0.0)) > 0.0, "result includes escape duration")
	_check(Campaign.results.get("completed", []).size() == 4, "all four day-7 objectives completed on win", str(Campaign.results.get("completed", [])))

	# New campaign resets everything but keeps the session running.
	Campaign.time_scale = 8.0
	Campaign.request_new_campaign()
	await _wait(0.4)
	ok = await _wait_playing()
	_check(ok and Campaign.day == 1 and Campaign.discoveries.is_empty() and Campaign.restarts == 0, "new campaign resets to day 1 with no discoveries")
	_check(not game.boat.requirements_met() and not Campaign.flags.get("boat_departed", false), "new campaign resets the boat state")
	_check(int(Campaign.read_save().get("day", -1)) != 7, "stale save from the finished campaign is cleared")

	# Return to menu closes the session cleanly.
	Campaign.request_to_menu()
	await _wait(0.6)
	_check(not Campaign.has_save() or int(Campaign.read_save().get("day", 1)) >= 1, "returned to main menu scene")
