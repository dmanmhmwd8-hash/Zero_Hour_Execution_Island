class_name Boat
extends Node3D
## RHIB escape boat. The host simulates buoyancy, engine, fuel, water, rocks and
## arrival. Four cooperative stations (driver / navigator / mechanic / bailer) are
## driven by the players seated there. Synced to all peers by a MultiplayerSynchronizer.

signal requirements_changed

const MAX_SPEED := 11.0
const ACCEL := 2.8
const TURN_RATE := 0.8
const FUEL_MAX := 100.0
const WATER_SINK := 100.0
const OVERHEAT_TEMP := 104.0
const ROCK_HALF_WIDTH := 1.5
const IMPACT_COOLDOWN := 0.9
const REQ_ORDER: Array = ["chain", "fuel", "gear", "key"]

# ---- synchronized by the host's MultiplayerSynchronizer
var yaw: float = 0.0
var water: float = 0.0
var fuel: float = FUEL_MAX
var engine_temp: float = 30.0
var engine_health: float = 100.0
var speed: float = 0.0
var engine_on: bool = false
var sunk: bool = false
var arrived: bool = false
var req_chain: bool = false
var req_fuel: bool = false
var req_gear: bool = false
var req_key: bool = false
var vis_pitch: float = 0.0
var vis_roll: float = 0.0

# ---- host-only state
var station_players: Dictionary = {"driver": 0, "navigator": 0, "mechanic": 0, "bailer": 0}
var water_rate_mult: float = 1.0
var temp_rate_mult: float = 1.0
var _inputs: Dictionary = {"throttle": 0.0, "steer": 0.0, "mechanic": false, "bailer": false, "navigator": false}
var _impact_cd: float = 0.0
var _departed: bool = false
var _t: float = 0.0
var _station_input_t: float = 0.0

var _visual: Node3D
var _gear_oars: Node3D
var _gear_fuel: Node3D
var _gear_key: Node3D
var _water_plane: MeshInstance3D
var _engine_player: AudioStreamPlayer3D
var _stations: Dictionary = {}
var sync_node: MultiplayerSynchronizer
var _built: bool = false


func _enter_tree() -> void:
	_build()


func _ready() -> void:
	add_to_group("boat")
	if multiplayer.is_server():
		position = _docked_pos()
		rotation.y = yaw
	else:
		rotation.y = yaw


func _docked_pos() -> Vector3:
	var d := WorldLayout.BOAT_DOCK_POS
	d.y = Ocean.wave_height(d.x, d.z, Ocean.time_now()) * 0.85 + 0.25
	return d


func _build() -> void:
	if _built:
		return
	_built = true
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var no_shadow := Settings.graphics_quality() == 0
	# Hull and pontoons.
	MeshKit.add_box(_visual, Vector3(0, 0.3, 0.05), Vector3(1.9, 0.2, 7.0), "rhib_hull", false, 0.0, not no_shadow)
	MeshKit.add_box(_visual, Vector3(-1.05, 0.55, 0.0), Vector3(0.62, 0.6, 7.2), "rhib", false, 0.0, not no_shadow)
	MeshKit.add_box(_visual, Vector3(1.05, 0.55, 0.0), Vector3(0.62, 0.6, 7.2), "rhib", false, 0.0, not no_shadow)
	MeshKit.add_box(_visual, Vector3(0, 0.52, -3.5), Vector3(1.6, 0.5, 0.9), "rhib", false, 0.0, false)
	MeshKit.add_box(_visual, Vector3(0, 0.5, 3.48), Vector3(2.05, 0.56, 0.3), "rhib_hull", false, 0.0, false)
	# Console + windscreen + wheel.
	MeshKit.add_box(_visual, Vector3(0, 0.76, 0.25), Vector3(0.95, 0.72, 0.45), "metal_dark", false, 0.0, false)
	MeshKit.add_box(_visual, Vector3(0, 1.22, 0.1), Vector3(0.9, 0.3, 0.06), "glass_dark", false, 0.0, false)
	MeshKit.add_cylinder(_visual, Vector3(0, 1.0, 0.55), 0.16, 0.05, "metal", false, Vector3(deg_to_rad(65.0), 0.0, 0.0), false)
	# Benches.
	MeshKit.add_box(_visual, Vector3(0.55, 0.5, 1.95), Vector3(0.42, 0.16, 0.6), "metal_dark", false, 0.0, false)
	MeshKit.add_box(_visual, Vector3(0, 0.5, 3.05), Vector3(1.2, 0.16, 0.5), "metal_dark", false, 0.0, false)
	MeshKit.add_box(_visual, Vector3(0, 0.5, -0.35), Vector3(1.2, 0.14, 0.9), "metal_dark", false, 0.0, false)
	# Outboard motor base (cowl appears with the key).
	MeshKit.add_box(_visual, Vector3(0, 0.42, 3.74), Vector3(0.28, 0.9, 0.2), "metal_dark", false, 0.0, false)

	_gear_oars = Node3D.new()
	_gear_oars.name = "GearOars"
	_visual.add_child(_gear_oars)
	for p in WorldLayout.BOAT_GEAR_POINTS["oars"]:
		MeshKit.add_box(_gear_oars, p + Vector3(0.0, 0.0, 0.0), Vector3(0.08, 0.08, 3.6), "wood", false, 0.0, false)
		MeshKit.add_box(_gear_oars, p + Vector3(signf(p.x) * 0.0, 0.0, -1.9), Vector3(0.26, 0.05, 0.7), "wood", false, 0.0, false)
	for p in WorldLayout.BOAT_GEAR_POINTS["jackets"]:
		MeshKit.add_box(_gear_oars, p + Vector3(0.0, -0.02, 0.0), Vector3(0.4, 0.15, 0.42), "orange", false, 0.0, false)

	_gear_fuel = Node3D.new()
	_gear_fuel.name = "GearFuel"
	_visual.add_child(_gear_fuel)
	for p in WorldLayout.BOAT_GEAR_POINTS["fuel_cans"]:
		MeshKit.add_box(_gear_fuel, p + Vector3(0.0, 0.05, 0.0), Vector3(0.32, 0.44, 0.24), "red", false, 0.0, false)
		MeshKit.add_box(_gear_fuel, p + Vector3(0.05, 0.31, 0.0), Vector3(0.1, 0.08, 0.1), "metal_dark", false, 0.0, false)

	_gear_key = Node3D.new()
	_gear_key.name = "GearKey"
	_visual.add_child(_gear_key)
	MeshKit.add_box(_gear_key, Vector3(0, 0.98, 3.74), Vector3(0.52, 0.72, 0.5), "metal_dark", false, 0.0, false)
	MeshKit.add_box(_gear_key, Vector3(0, 1.36, 3.74), Vector3(0.56, 0.08, 0.54), "red", false, 0.0, false)
	MeshKit.add_box(_gear_key, Vector3(0.3, 0.95, 0.25), Vector3(0.05, 0.14, 0.1), "lamp", false, 0.0, false)
	MeshKit.add_sphere(_gear_key, Vector3(0.0, 1.1, 0.3), 0.07, "lamp", false, false)

	_water_plane = MeshInstance3D.new()
	_water_plane.name = "WaterPlane"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.45, 5.6)
	_water_plane.mesh = pm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.16, 0.4, 0.58, 0.62)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_water_plane.material_override = wm
	_water_plane.position = Vector3(0, 0.32, 0.0)
	_water_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(_water_plane)

	for key in WorldLayout.STATION_KEYS:
		var st := BoatStation.new()
		st.setup(self, key, WorldLayout.SEATS[key])
		add_child(st)
		_stations[key] = st
	var console := BoatConsole.new()
	console.setup(self, Vector3(0, 1.05, 2.2))
	add_child(console)

	_engine_player = AudioStreamPlayer3D.new()
	_engine_player.name = "EngineAudio"
	_engine_player.bus = "SFX"
	_engine_player.stream = Audio.get_sfx("engine")
	_engine_player.position = Vector3(0, 0.7, 3.8)
	_engine_player.unit_size = 4.0
	_engine_player.max_distance = 55.0
	_engine_player.volume_db = -6.0
	add_child(_engine_player)

	sync_node = MultiplayerSynchronizer.new()
	sync_node.name = "Sync"
	sync_node.delta_interval = 0.08
	var cfg := SceneReplicationConfig.new()
	for prop in [".:position", ".:yaw", ".:water", ".:fuel", ".:engine_temp", ".:engine_health", ".:speed", ".:engine_on", ".:sunk", ".:arrived", ".:req_chain", ".:req_fuel", ".:req_gear", ".:req_key", ".:vis_pitch", ".:vis_roll"]:
		var path := NodePath(prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync_node.replication_config = cfg
	add_child(sync_node)


# ---------------------------------------------------------------- requirements

func has_requirement(req: String) -> bool:
	match req:
		"chain":
			return req_chain
		"fuel":
			return req_fuel
		"gear":
			return req_gear
		"key":
			return req_key
	return false


func requirements_count() -> int:
	var n := 0
	for r in REQ_ORDER:
		if has_requirement(r):
			n += 1
	return n


func requirements_met() -> bool:
	return requirements_count() == REQ_ORDER.size()


func next_requirement() -> String:
	for r in REQ_ORDER:
		if not has_requirement(r):
			return r
	return ""


func set_requirement(req: String, done: bool) -> void:
	if not multiplayer.is_server():
		return
	_apply_requirement(req, done)
	rpc("_client_req", req, done)


func _apply_requirement(req: String, done: bool) -> void:
	match req:
		"chain":
			req_chain = done
		"fuel":
			req_fuel = done
		"gear":
			req_gear = done
		"key":
			req_key = done
	requirements_changed.emit()
	_refresh_gear()


func _refresh_gear() -> void:
	if _gear_oars == null:
		return
	_gear_oars.visible = req_gear
	_gear_fuel.visible = req_fuel
	_gear_key.visible = req_key


@rpc("authority", "call_remote", "reliable")
func _client_req(req: String, done: bool) -> void:
	_apply_requirement(req, done)


# ---------------------------------------------------------------- stations (host)

func is_station_busy(key: String) -> bool:
	return int(station_players.get(key, 0)) != 0


func occupant(key: String) -> int:
	return int(station_players.get(key, 0))


func assign_station(peer: int, key: String) -> bool:
	if not station_players.has(key):
		return false
	if is_station_busy(key):
		return false
	if not requirements_met() or sunk or arrived:
		return false
	release_station(peer)
	station_players[key] = peer
	return true


func release_station(peer: int) -> void:
	for key in station_players.keys():
		if int(station_players[key]) == peer:
			station_players[key] = 0
	_inputs["throttle"] = 0.0
	_inputs["steer"] = 0.0
	_inputs["mechanic"] = false
	_inputs["bailer"] = false
	_inputs["navigator"] = false


func set_station_input(peer: int, key: String, data: Dictionary) -> void:
	if int(station_players.get(key, 0)) != peer:
		return
	match key:
		"driver":
			_inputs["throttle"] = clampf(float(data.get("throttle", 0.0)), -0.4, 1.0)
			_inputs["steer"] = clampf(float(data.get("steer", 0.0)), -1.0, 1.0)
		"navigator":
			_inputs["navigator"] = bool(data.get("active", false))
		_:
			_inputs[key] = bool(data.get("active", false))


func get_seat_global(key: String) -> Vector3:
	var local: Vector3 = WorldLayout.SEATS.get(key, Vector3.ZERO)
	return global_transform * local


# ---------------------------------------------------------------- host simulation

func _game():
	return get_tree().get_first_node_in_group("game_world")


func water_base_rate() -> float:
	return [0.22, 0.32, 0.46][Settings.difficulty()] * water_rate_mult


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_t += delta
	_impact_cd = maxf(0.0, _impact_cd - delta)
	if Campaign.phase == "ended":
		engine_on = false
		speed = move_toward(speed, 0.0, ACCEL * delta)
	var driver := int(station_players["driver"])
	var has_driver := driver != 0
	var mechanic_active := bool(_inputs["mechanic"]) and int(station_players["mechanic"]) != 0
	var bailer_active := bool(_inputs["bailer"]) and int(station_players["bailer"]) != 0
	var thr := float(_inputs["throttle"]) if has_driver else 0.0
	var steer := float(_inputs["steer"]) if has_driver else 0.0
	var ready := requirements_met()

	if not _departed:
		# Docked at the pier: bobbing only, until a seated driver throttles up.
		if ready and has_driver and thr > 0.05 and not sunk and not arrived and Campaign.phase == "playing":
			_departed = true
			Campaign.set_flag("boat_departed", true)
			return
		yaw = 0.0
		speed = 0.0
		engine_on = false
		var dock := _docked_pos()
		position.x = dock.x
		position.z = dock.z
		position.y = dock.y
		rotation.y = yaw
		vis_pitch = lerpf(vis_pitch, 0.0, clampf(delta * 3.0, 0.0, 1.0))
		vis_roll = lerpf(vis_roll, 0.0, clampf(delta * 3.0, 0.0, 1.0))
		return

	if ready and has_driver and thr > 0.05 and not sunk and not arrived:
		if fuel > 0.0 and engine_health > 20.0 and engine_temp < OVERHEAT_TEMP:
			engine_on = true
	if fuel <= 0.0 or engine_health <= 15.0 or engine_temp >= OVERHEAT_TEMP:
		engine_on = false
	var target := 0.0
	if engine_on and not sunk and not arrived:
		target = thr * MAX_SPEED
		if water > 80.0:
			target *= 0.4
		elif water > 60.0:
			target *= 0.7
	speed = move_toward(speed, target, ACCEL * delta)
	if absf(speed) > 0.2:
		var factor := clampf(absf(speed) / 3.5, 0.3, 1.0)
		yaw -= steer * TURN_RATE * factor * delta
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var np := position + fwd * speed * delta
	np.x = clampf(np.x, -280.0, 180.0)
	if np.z > -107.2:
		np.z = -107.2
		speed = minf(speed, 0.0)
	if np.z < -704.0:
		np.z = -704.0
		speed = 0.0
	# Sea rocks.
	for r in WorldLayout.ROCKS:
		var d := Vector2(np.x - float(r[0]), np.z - float(r[1]))
		var min_d := float(r[2]) + ROCK_HALF_WIDTH
		if d.length() < min_d:
			var n := d.normalized() if d.length() > 0.01 else Vector2(0.0, 1.0)
			np.x = float(r[0]) + n.x * min_d
			np.z = float(r[1]) + n.y * min_d
			speed *= 0.3
			if _impact_cd <= 0.0:
				_impact_cd = IMPACT_COOLDOWN
				water = minf(100.0, water + 9.0)
				engine_health = maxf(0.0, engine_health - 10.0)
				rpc("_impact_fx")
	position.x = np.x
	position.z = np.z
	# Fuel, heat, maintenance.
	if engine_on:
		fuel = maxf(0.0, fuel - delta * (0.32 + 0.7 * maxf(thr, 0.0)))
		engine_temp += delta * (0.3 + 0.55 * maxf(thr, 0.0)) * temp_rate_mult
	else:
		engine_temp = maxf(25.0, engine_temp - delta * 0.3)
	if mechanic_active:
		engine_temp = maxf(25.0, engine_temp - delta * 1.5)
		engine_health = minf(100.0, engine_health + delta * 4.5)
	# Water ingress and bailing.
	water = clampf(water + delta * water_base_rate(), 0.0, 100.0)
	if bailer_active:
		water = maxf(0.0, water - delta * 3.8)
	# Fail / win conditions.
	if water >= WATER_SINK and not sunk:
		sunk = true
		engine_on = false
		speed = 0.0
		rpc("_sink_fx")
		var g = _game()
		if g != null:
			g.on_boat_sunk()
	if not arrived and not sunk:
		var dist_lh := Vector2(position.x - WorldLayout.LIGHTHOUSE_POS.x, position.z - WorldLayout.LIGHTHOUSE_POS.z).length()
		if dist_lh < WorldLayout.ARRIVAL_RADIUS:
			arrived = true
			engine_on = false
			speed = 0.0
			var g2 = _game()
			if g2 != null:
				g2.on_boat_arrived()
	if not Campaign.flags.get("boat_departed", false) and absf(speed) > 0.6:
		_departed = true
		Campaign.set_flag("boat_departed", true)
	# Buoyancy + attitude.
	var t_now := Ocean.time_now()
	position.y = Ocean.wave_height(position.x, position.z, t_now) * 0.85 + 0.25
	var slope := Ocean.wave_slope(position.x, position.z, t_now)
	var wf := water / 100.0
	var target_pitch := -slope.y * 0.9 + clampf(speed * 0.012, 0.0, 0.08) + sin(_t * 2.3) * 0.015 * (1.0 + wf * 3.0)
	var target_roll := slope.x * 0.8 - steer * 0.12 * clampf(absf(speed) / MAX_SPEED, 0.0, 1.0) + sin(_t * 1.7) * 0.02 * (1.0 + wf * 3.0)
	if bailer_active:
		target_roll *= 0.55
		target_pitch *= 0.7
	vis_pitch = lerpf(vis_pitch, target_pitch, clampf(delta * 3.0, 0.0, 1.0))
	vis_roll = lerpf(vis_roll, target_roll, clampf(delta * 3.0, 0.0, 1.0))
	rotation.y = yaw


## Host: restore the boat to its day-start state. `prep_oars` keeps the gear installed.
func reset_boat() -> void:
	if not multiplayer.is_server():
		return
	_departed = false
	yaw = 0.0
	speed = 0.0
	engine_on = false
	water = 0.0
	fuel = FUEL_MAX
	engine_temp = 30.0
	engine_health = 100.0
	sunk = false
	arrived = false
	vis_pitch = 0.0
	vis_roll = 0.0
	water_rate_mult = 1.0
	temp_rate_mult = 1.0
	_impact_cd = 0.0
	_inputs = {"throttle": 0.0, "steer": 0.0, "mechanic": false, "bailer": false, "navigator": false}
	for key in station_players.keys():
		station_players[key] = 0
	var d := _docked_pos()
	position = d
	rotation.y = 0.0
	_apply_requirement("chain", false)
	_apply_requirement("fuel", false)
	_apply_requirement("gear", Campaign.has_discovery("prep_oars"))
	_apply_requirement("key", false)
	rpc("_client_reset", req_gear)


@rpc("authority", "call_remote", "reliable")
func _client_reset(gear_preinstalled: bool) -> void:
	req_chain = false
	req_fuel = false
	req_key = false
	req_gear = gear_preinstalled
	_apply_requirement("gear", gear_preinstalled)


@rpc("authority", "call_remote", "reliable")
func _impact_fx() -> void:
	Audio.play_sfx("impact", global_position, 2.0)
	var g = _game()
	if g != null:
		g.add_camera_shake(0.6)


@rpc("authority", "call_remote", "reliable")
func _sink_fx() -> void:
	Audio.play_sfx("splash", global_position, 2.0)


# ---------------------------------------------------------------- client display

func _process(delta: float) -> void:
	if not multiplayer.is_server():
		rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 8.0, 0.0, 1.0))
	if _visual != null:
		_visual.rotation.x = vis_pitch
		_visual.rotation.z = vis_roll
	_refresh_gear()
	if _water_plane != null:
		var wf := clampf(water / 100.0, 0.0, 1.0)
		_water_plane.visible = water > 3.0
		_water_plane.position.y = 0.3 + wf * 0.32
		_water_plane.scale = Vector3(1.0, 1.0, 0.2 + wf * 0.8)
	if _engine_player != null:
		var want_play := engine_on and not sunk and not Settings.is_headless()
		if want_play and not _engine_player.playing:
			_engine_player.play()
		elif not want_play and _engine_player.playing:
			_engine_player.stop()
		if _engine_player.playing:
			_engine_player.pitch_scale = 0.72 + clampf(absf(speed) / MAX_SPEED, 0.0, 1.0) * 0.72
			_engine_player.volume_db = -8.0 + clampf(absf(speed) / MAX_SPEED, 0.0, 1.0) * 5.0
