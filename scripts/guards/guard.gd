class_name Guard
extends CharacterBody3D
## Security guard with a finite state machine. The host simulates perception,
## memory, patrol variation and chasing; other peers only display the synchronized result.

enum State { PATROL, SUSPICIOUS, INVESTIGATE, SEARCH, CHASE, RETURN }

const CHASE_SPEED := 5.3
const CATCH_DISTANCE := 1.75
const VIEW_ANGLE_DEG := 68.0
const SIGHT_DECAY := 0.45
const LOST_TIMEOUT := 3.5
const SEARCH_TIME := 7.0
const SUSPICIOUS_TIME := 0.9
const MEMORY_SIZE := 4

enum AlertStage { NORMAL, SUSPICIOUS, SEARCH, ALARM, CHASE }

var guard_id: int = 0
var patrol_id: String = ""
var route: Array = []
var pingpong: bool = false
var base_speed: float = 2.6
var patrol_index: int = 0
var patrol_dir: int = 1
var speed_mult: float = 1.0
var view_mult: float = 1.0
var hearing_mult: float = 1.0
var state: int = State.PATROL
var state_sync: int = 0
var yaw: float = 0.0
var yaw_sync: float = 0.0
var target_pos: Vector3 = Vector3.ZERO
var home_pos: Vector3 = Vector3.ZERO
var chase_peer: int = 0
var last_seen_pos: Vector3 = Vector3.ZERO
var suspicion: float = 0.0
var sight: float = 0.0
var state_time: float = 0.0
var lost_timer: float = 0.0
var wait_timer: float = 0.0
var memory: Array = []
var alert_level: float = 0.0

var _rng := RandomNumberGenerator.new()
var _step_t: float = 0.0
var _last_pos_client: Vector3 = Vector3.ZERO
var _built: bool = false
var _body: Node3D
var flashlight: SpotLight3D
var sync_node: MultiplayerSynchronizer


func setup(idx: int) -> void:
	guard_id = idx
	_build()
	_apply_patrol(idx)
	position = home_pos
	target_pos = home_pos
	_last_pos_client = position
	yaw = _facing_to(_next_point())
	yaw_sync = yaw


func _apply_patrol(idx: int) -> void:
	var p: Dictionary = WorldLayout.PATROLS[idx % WorldLayout.PATROLS.size()]
	patrol_id = str(p["id"])
	route = p["route"].duplicate()
	pingpong = bool(p["pingpong"])
	base_speed = float(p["speed"])
	patrol_index = 0
	patrol_dir = 1
	home_pos = route[0]
	position = home_pos
	target_pos = home_pos
	_rng.seed = hash(str(Campaign.campaign_seed) + ":" + patrol_id + ":" + str(guard_id))


func _enter_tree() -> void:
	_build()
	if guard_id < 0:
		guard_id = 0


func _build() -> void:
	if _built:
		return
	_built = true
	collision_layer = 8
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.85
	col.shape = cap
	col.position = Vector3(0, 0.92, 0)
	add_child(col)

	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	MeshKit.add_box(_body, Vector3(-0.12, 0.45, 0), Vector3(0.18, 0.9, 0.22), "metal_dark", false)
	MeshKit.add_box(_body, Vector3(0.12, 0.45, 0), Vector3(0.18, 0.9, 0.22), "metal_dark", false)
	MeshKit.add_box(_body, Vector3(0, 1.15, 0), Vector3(0.52, 0.7, 0.3), "container_green", false)
	MeshKit.add_box(_body, Vector3(0, 1.22, -0.16), Vector3(0.4, 0.42, 0.06), "metal_dark", false)
	MeshKit.add_box(_body, Vector3(-0.33, 1.1, 0), Vector3(0.14, 0.66, 0.16), "container_green", false)
	MeshKit.add_box(_body, Vector3(0.33, 1.1, 0), Vector3(0.14, 0.66, 0.16), "container_green", false)
	MeshKit.add_box(_body, Vector3(0, 1.7, 0), Vector3(0.27, 0.28, 0.27), "white", false)
	MeshKit.add_box(_body, Vector3(0, 1.88, 0), Vector3(0.32, 0.1, 0.34), "metal_dark", false)
	MeshKit.add_box(_body, Vector3(0, 1.84, -0.17), Vector3(0.3, 0.05, 0.12), "metal_dark", false)

	flashlight = SpotLight3D.new()
	flashlight.name = "Flashlight"
	flashlight.position = Vector3(0.25, 1.35, -0.35)
	flashlight.rotation.x = deg_to_rad(-6.0)
	flashlight.spot_range = [11.0, 14.0, 17.0][Settings.graphics_quality()]
	flashlight.spot_angle = 24.0
	flashlight.spot_attenuation = 1.1
	flashlight.light_energy = 2.6
	flashlight.light_color = Color(1.0, 0.93, 0.78)
	flashlight.light_specular = 0.15
	flashlight.shadow_enabled = false
	_body.add_child(flashlight)
	MeshKit.add_sphere(flashlight, Vector3(0, 0, -0.05), 0.06, "lamp", false, false)

	sync_node = MultiplayerSynchronizer.new()
	sync_node.name = "Sync"
	sync_node.delta_interval = 0.08
	var cfg := SceneReplicationConfig.new()
	for prop in [".:position", ".:yaw_sync", ".:state_sync"]:
		var path := NodePath(prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync_node.replication_config = cfg
	add_child(sync_node)


func _ready() -> void:
	add_to_group("guards")
	rotation.y = yaw_sync
	if not multiplayer.is_server():
		_last_pos_client = position


# ---------------------------------------------------------------- helpers

func _next_point() -> Vector3:
	if route.is_empty():
		return home_pos
	return route[clampi(patrol_index, 0, route.size() - 1)]


func _facing_to(p: Vector3) -> float:
	var d := p - position
	if Vector2(d.x, d.z).length() < 0.05:
		return yaw
	return atan2(-d.x, -d.z)


func _game():
	return get_tree().get_first_node_in_group("game_world")


func _alarm():
	var g = _game()
	return g.alarm if g != null else null


func difficulty_view() -> float:
	return [0.88, 1.0, 1.12][Settings.difficulty()]


func difficulty_hear() -> float:
	return [0.85, 1.0, 1.15][Settings.difficulty()]


func set_alert(state_value: int, pos: Vector3 = Vector3.ZERO) -> void:
	if state_value == State.CHASE or state == State.CHASE:
		return
	state = state_value
	state_sync = state
	state_time = 0.0
	if pos != Vector3.ZERO:
		target_pos = pos


func force_investigate(pos: Vector3) -> void:
	if state == State.CHASE:
		return
	if state == State.PATROL or state == State.RETURN or state == State.SUSPICIOUS:
		suspicion = maxf(suspicion, 0.7)
		set_alert(State.INVESTIGATE, pos)
		memory.append({"pos": pos, "time": 18.0})
		if memory.size() > MEMORY_SIZE:
			memory.pop_front()


func reset_guard() -> void:
	state = State.PATROL
	state_sync = state
	state_time = 0.0
	suspicion = 0.0
	sight = 0.0
	lost_timer = 0.0
	wait_timer = 0.0
	chase_peer = 0
	memory.clear()
	speed_mult = 1.0
	view_mult = 1.0
	hearing_mult = 1.0
	_patrol_reset()
	if global_position != home_pos:
		global_position = home_pos
	velocity = Vector3.ZERO
	patrol_index = 1 if route.size() > 1 else 0
	target_pos = _next_point()


func _patrol_reset() -> void:
	patrol_index = 0
	patrol_dir = 1


# ---------------------------------------------------------------- main loop

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var alarm = _alarm()
	if alarm != null:
		speed_mult = alarm.guard_speed_factor()
	state_time += delta
	if wait_timer > 0.0:
		wait_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		_rotate_towards(target_pos, delta)
		_apply_gravity_and_move(delta, false)
		_update_state_visual()
		return
	var desired_speed := base_speed
	var has_target := true
	var target := target_pos

	match state:
		State.PATROL:
			target = _next_point()
			desired_speed = base_speed
			if _flat_dist(global_position, target) < 0.75:
				_advance_patrol()
				target = _next_point()
			_perceive(delta)
		State.SUSPICIOUS:
			desired_speed = 0.0
			_rotate_towards(target_pos, delta, 2.2)
			if state_time > SUSPICIOUS_TIME:
				set_alert(State.INVESTIGATE, target_pos)
			_perceive(delta)
		State.INVESTIGATE:
			desired_speed = base_speed * 1.25 * speed_mult
			if _flat_dist(global_position, target_pos) < 1.0:
				set_alert(State.SEARCH)
				wait_timer = 0.0
			_perceive(delta)
		State.SEARCH:
			desired_speed = base_speed * 1.05 * speed_mult
			# Move between the last known position and remembered suspicious points.
			if _flat_dist(global_position, target_pos) < 1.0:
				var picked := _pick_search_point(delta)
				if picked != Vector3.INF:
					target_pos = picked
					target = target_pos
				else:
					target = global_position
			_update_memory(delta)
			_perceive(delta)
			if state_time > SEARCH_TIME and _flat_dist(global_position, target_pos) < 1.2:
				_begin_return()
		State.CHASE:
			desired_speed = CHASE_SPEED * speed_mult
			_chase_update(delta)
		State.RETURN:
			desired_speed = base_speed * 1.15 * speed_mult
			target = _next_point()
			if _flat_dist(global_position, target) < 0.8:
				state = State.PATROL
				state_sync = state
				state_time = 0.0
			_perceive(delta, 0.7)

	# Movement.
	var to := target - global_position
	to.y = 0.0
	var moving := false
	if desired_speed > 0.01 and to.length() > 0.1:
		var dir := to.normalized()
		velocity.x = dir.x * desired_speed
		velocity.z = dir.z * desired_speed
		moving = true
		yaw = atan2(-dir.x, -dir.z)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		rotation.y = yaw
	yaw_sync = yaw
	_apply_gravity_and_move(delta, moving)
	_update_state_visual()


func _apply_gravity_and_move(delta: float, moving: bool) -> void:
	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	# Footsteps + small body bob.
	if moving and is_on_floor():
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.52 if state != State.CHASE else 0.38
			Audio.play_sfx("guard_step", global_position, -6.0, 0.92 + _rng.randf() * 0.12)
		if _body != null:
			_body.position.y = absf(sin(Time.get_ticks_msec() * 0.009)) * 0.04
	elif _body != null:
		_body.position.y = 0.0


func _rotate_towards(p: Vector3, delta: float, rate: float = 1.0) -> void:
	var want := _facing_to(p)
	yaw = lerp_angle(yaw, want, clampf(delta * 6.0 * rate, 0.0, 1.0))
	rotation.y = yaw
	yaw_sync = yaw


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _advance_patrol() -> void:
	if route.size() <= 1:
		return
	if pingpong:
		patrol_index += patrol_dir
		if patrol_index >= route.size() - 1:
			patrol_index = route.size() - 1
			patrol_dir = -1
		elif patrol_index <= 0:
			patrol_index = 0
			patrol_dir = 1
	else:
		# Dynamic patrol variation: occasionally skip a waypoint (never breaks coverage).
		var step := 1
		if route.size() > 4 and _rng.randf() < 0.28:
			step = 2
		patrol_index = (patrol_index + step) % route.size()
	target_pos = _next_point()


func _begin_return() -> void:
	# Return to the closest patrol waypoint, then resume patrol.
	var best := 0
	var best_d := 1e9
	for i in route.size():
		var d := _flat_dist(global_position, route[i])
		if d < best_d:
			best_d = d
			best = i
	patrol_index = best
	state = State.RETURN
	state_sync = state
	state_time = 0.0
	target_pos = route[best]


func _update_memory(delta: float) -> void:
	for m in memory:
		m["time"] -= delta
	while not memory.is_empty() and float(memory[0]["time"]) <= 0.0:
		memory.pop_front()


func _pick_search_point(delta: float) -> Vector3:
	_update_memory(delta)
	if memory.is_empty():
		# Small deterministic sweep around the last seen position.
		if state_time < SEARCH_TIME * 0.55:
			var off := Vector3(_rng.randf_range(-4.0, 4.0), 0.0, _rng.randf_range(-4.0, 4.0))
			var p := target_pos + off
			if _game() != null and _game().is_walkable(p):
				return p
		return Vector3.INF
	var m: Dictionary = memory[0]
	return m["pos"]


var delta_memory: float = 0.0


# ---------------------------------------------------------------- perception

func _perceive(delta: float, gain: float = 1.0) -> void:
	if state == State.CHASE:
		return
	var g = _game()
	if g == null:
		return
	var eye := global_position + Vector3(0, 1.65, 0)
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var space := get_world_3d().direct_space_state
	var max_sight := 0.0
	var noise_seen := 0.0
	for node in get_tree().get_nodes_in_group("players"):
		var p = node
		if p.state == Player.State.CAPTURED or p.state == Player.State.SEATED:
			continue
		var ppos: Vector3 = p.global_position
		var to: Vector3 = ppos - global_position
		to.y = 0.0
		var dist := to.length()
		if dist > 30.0:
			continue
		var diff_view: float = [0.88, 1.0, 1.12][Settings.difficulty()]
		var view_range := 13.5 * diff_view * view_mult * gain
		if p.pose_crouch:
			view_range *= 0.62
		if p.running:
			view_range *= 1.18
		if p.state == Player.State.DOWNED:
			view_range *= 0.8
		var lit := false
		if g.is_in_spotlight(ppos):
			lit = true
			view_range *= 1.4
		# Vision cone (close proximity is felt in all directions).
		var can_see := false
		if dist < view_range and dist > 0.05:
			var dir_n := to / dist
			var cos_ang := fwd.dot(dir_n)
			var half_angle := deg_to_rad(VIEW_ANGLE_DEG * 0.5)
			if cos_ang >= cos(half_angle) or dist < 2.0:
				var head_y: float = 1.0 if p.pose_crouch or p.state == Player.State.DOWNED else 1.5
				var query := PhysicsRayQueryParameters3D.create(eye, ppos + Vector3(0, head_y, 0), 1)
				query.exclude = [get_rid()]
				var hit := space.intersect_ray(query)
				if hit.is_empty():
					can_see = true
		if can_see:
			var rate := 1.15 * gain
			rate *= 1.0 - 0.55 * (dist / maxf(view_range, 0.1))
			if p.running:
				rate *= 1.45
			if lit:
				rate *= 1.35
			if p.state == Player.State.DOWNED:
				rate *= 0.8
			rate *= [0.8, 1.0, 1.2][Settings.difficulty()]
			max_sight = maxf(max_sight, rate)
			sight += delta * rate
			suspicion = maxf(suspicion, minf(1.0, sight))
			last_seen_pos = ppos
			if sight >= 1.0:
				_start_chase(p.peer_id, ppos)
				return
		# Hearing (noise is 0..1 and synced by the player).
		var hear_range: float = 11.0 * float([0.85, 1.0, 1.15][Settings.difficulty()]) * hearing_mult
		if p.noise > 0.1 and dist < hear_range * p.noise * 1.5:
			noise_seen = maxf(noise_seen, p.noise)
	if max_sight <= 0.0:
		sight = maxf(0.0, sight - delta * SIGHT_DECAY)
		if state == State.PATROL or state == State.RETURN:
			suspicion = maxf(0.0, suspicion - delta * 0.25)
	if noise_seen > 0.0 and (state == State.PATROL or state == State.RETURN or state == State.SEARCH):
		suspicion = minf(1.0, suspicion + delta * noise_seen * 1.4)
		if suspicion >= 0.55:
			var noisy_pos := last_seen_pos
			for node in get_tree().get_nodes_in_group("players"):
				if node.state != Player.State.CAPTURED and node.noise > 0.1 and _flat_dist(node.global_position, global_position) < 14.0:
					noisy_pos = node.global_position
			suspicion = 0.5
			alert_nearby_sound(noisy_pos)


func alert_nearby_sound(pos: Vector3) -> void:
	if state == State.PATROL or state == State.RETURN:
		set_alert(State.SUSPICIOUS, pos + Vector3(_rng.randf_range(-1.5, 1.5), 0.0, _rng.randf_range(-1.5, 1.5)))
		memory.append({"pos": pos, "time": 20.0})
		if memory.size() > MEMORY_SIZE:
			memory.pop_front()
		var alarm = _alarm()
		if alarm != null:
			alarm.report_activity(6.0, global_position)


func _start_chase(peer_id: int, pos: Vector3) -> void:
	state = State.CHASE
	state_sync = state
	state_time = 0.0
	chase_peer = peer_id
	last_seen_pos = pos
	target_pos = pos
	lost_timer = 0.0
	sight = 1.0
	rpc("_chase_fx")
	var alarm = _alarm()
	if alarm != null:
		alarm.report_spotted(global_position, pos)
	alert_nearby(pos)


func alert_nearby(pos: Vector3, radius: float = 34.0) -> void:
	for node in get_tree().get_nodes_in_group("guards"):
		if node == self:
			continue
		if _flat_dist(node.global_position, global_position) <= radius:
			node.force_investigate(pos)


func _chase_update(delta: float) -> void:
	var g = _game()
	if g == null:
		_begin_return()
		return
	var p = g.get_player_node(chase_peer)
	if p == null or p.state == Player.State.CAPTURED or p.state == Player.State.SEATED:
		_begin_return()
		return
	var ppos: Vector3 = p.global_position
	var sees := _can_chase_see(p, ppos)
	if sees:
		last_seen_pos = ppos
		lost_timer = 0.0
	else:
		lost_timer += delta
	target_pos = last_seen_pos
	var dist := _flat_dist(global_position, ppos)
	if dist < CATCH_DISTANCE and absf(ppos.y - global_position.y) < 1.6 and p.state == Player.State.ACTIVE:
		g.server_down_player(chase_peer, self)
		set_alert(State.SEARCH)
		memory.append({"pos": last_seen_pos, "time": 14.0})
		state_time = 0.0
		return
	if lost_timer > LOST_TIMEOUT:
		set_alert(State.SEARCH)
		memory.append({"pos": last_seen_pos, "time": 18.0})
		state_time = 0.0


func _can_chase_see(p, ppos: Vector3) -> bool:
	var eye := global_position + Vector3(0, 1.65, 0)
	var to: Vector3 = ppos - global_position
	to.y = 0.0
	var dist := to.length()
	if dist > 24.0:
		return false
	if dist > 3.0 and dist > 0.05:
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		if fwd.dot(to / dist) < cos(deg_to_rad(60.0)):
			return false
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(eye, ppos + Vector3(0, 1.3, 0), 1)
	query.exclude = [get_rid()]
	return space.intersect_ray(query).is_empty()


func _update_state_visual() -> void:
	if flashlight == null:
		return
	var target_color := Color(1.0, 0.93, 0.78)
	if state == State.CHASE:
		target_color = Color(1.0, 0.42, 0.32)
	elif state == State.SEARCH or state == State.INVESTIGATE:
		target_color = Color(1.0, 0.78, 0.55)
	flashlight.light_color = flashlight.light_color.lerp(target_color, 0.08)


@rpc("authority", "call_remote", "reliable")
func _chase_fx() -> void:
	Audio.play_sfx("whistle", global_position, 0.0)


func state_name(state_value: int) -> String:
	return ["دورية", "اشتباه", "تحقيق", "بحث", "مطاردة", "عودة"][clampi(state_value, 0, 5)]


# ---------------------------------------------------------------- client display

func _process(delta: float) -> void:
	if multiplayer.is_server():
		return
	rotation.y = lerp_angle(rotation.y, yaw_sync, clampf(delta * 12.0, 0.0, 1.0))
	if state_sync != state:
		state = state_sync
	if _body != null:
		var moved := _flat_dist(global_position, _last_pos_client)
		_last_pos_client = global_position
		if moved > 0.004:
			_step_t -= delta
			if _step_t <= 0.0:
				_step_t = 0.55
				Audio.play_sfx("guard_step", global_position, -9.0)
			_body.position.y = absf(sin(Time.get_ticks_msec() * 0.009)) * 0.04
		else:
			_body.position.y = 0.0
	if flashlight != null:
		_update_state_visual()
