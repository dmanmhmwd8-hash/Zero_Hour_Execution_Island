class_name Player
extends CharacterBody3D
## First-person prisoner controlled by touch (virtual joystick + drag look + buttons).
## Movement is simulated on the owning device and synchronized to other players.
## Health-like states (downed / captured / seated) and inventories are decided by the host.

enum State { ACTIVE, DOWNED, CAPTURED, SEATED }

const WALK_SPEED := 4.1
const RUN_SPEED := 6.2
const CROUCH_SPEED := 2.0
const DOWNED_SPEED := 0.9
const JUMP_VELOCITY := 6.4
const GRAVITY := 22.0
const HEAVY_SLOWDOWN := 0.74
const REVIVE_HOLD_INTERVAL := 0.12
const LOOK_RADIANS_PER_PX := 0.0075

# --- replicated by the owner's MultiplayerSynchronizer
var yaw_sync := 0.0
var head_pitch := 0.0
var pose_crouch := false
var noise := 0.0
var running := false

# --- replicated by host RPCs (server authoritative)
var state: int = State.ACTIVE
var station: String = ""
var inv_hand: String = ""
var inv_bag: Array = []

# --- identity
var peer_id: int = 1
var slot: int = 0
var char_info: Dictionary = {}
var player_label: String = "سجين"
var is_local: bool = false

# --- local control state
var yaw: float = 0.0
var pitch: float = 0.0
var prompt_text: String = ""
var prompt_target = null
var _touch = null
var _look_accum: Vector2 = Vector2.ZERO
var _step_timer: float = 0.0
var _revive_send_t: float = 0.0
var _station_send_t: float = 0.0
var _hand_node: Node3D = null
var _bob_t: float = 0.0
var _was_on_floor: bool = true
var _built: bool = false

var head: Node3D
var camera: Camera3D
var ray: RayCast3D
var body_mesh: Node3D
var name_tag: Label3D
var hand_anchor: Node3D
var sync_node: MultiplayerSynchronizer
var zone: PlayerZone


func _enter_tree() -> void:
	_build()
	if peer_id == 0:
		peer_id = get_multiplayer_authority()
	is_local = (peer_id == multiplayer.get_unique_id())


func setup_identity(all_players: Dictionary) -> void:
	if all_players.has(peer_id):
		var info: Dictionary = all_players[peer_id]
		slot = int(info["slot"])
		char_info = GameState.CHARACTERS[int(info["char"]) % GameState.CHARACTERS.size()]
		player_label = str(info["name"])
	else:
		char_info = GameState.get_player_char(peer_id)
		player_label = GameState.get_player_name(peer_id)
	_build()


func _build() -> void:
	if _built:
		return
	_built = true
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0, 0.9, 0)
	add_child(col)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.6, 0)
	add_child(head)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 80.0
	camera.near = 0.07
	camera.far = 950.0
	head.add_child(camera)

	ray = RayCast3D.new()
	ray.name = "RayCast3D"
	ray.target_position = Vector3(0, 0, -3.4)
	ray.collide_with_areas = true
	ray.collide_with_bodies = true
	ray.collision_mask = 5
	ray.enabled = true
	camera.add_child(ray)

	hand_anchor = Node3D.new()
	hand_anchor.name = "HandAnchor"
	hand_anchor.position = Vector3(0.3, -0.28, -0.55)
	hand_anchor.rotation = Vector3(deg_to_rad(-12), deg_to_rad(-20), deg_to_rad(6))
	camera.add_child(hand_anchor)

	body_mesh = Node3D.new()
	body_mesh.name = "Body"
	add_child(body_mesh)

	name_tag = Label3D.new()
	name_tag.name = "NameTag"
	name_tag.position = Vector3(0, 2.12, 0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.no_depth_test = true
	name_tag.fixed_size = true
	name_tag.pixel_size = 0.0016
	name_tag.font_size = 30
	name_tag.outline_size = 8
	name_tag.modulate = Color(1, 1, 1)
	var font = load("res://assets/fonts/Cairo.ttf")
	if font != null:
		name_tag.font = font
	add_child(name_tag)

	zone = PlayerZone.new()
	zone.setup(self)
	add_child(zone)

	sync_node = MultiplayerSynchronizer.new()
	sync_node.name = "Sync"
	sync_node.delta_interval = 0.05
	var cfg := SceneReplicationConfig.new()
	for prop in [".:position", ".:yaw_sync", ".:head_pitch", ".:pose_crouch", ".:noise", ".:running"]:
		var path := NodePath(prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, prop == ".:position" or prop == ".:yaw_sync")
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS if (prop == ".:position" or prop == ".:yaw_sync") else SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync_node.replication_config = cfg
	add_child(sync_node)


func _ready() -> void:
	add_to_group("players")
	if char_info.is_empty():
		setup_identity(GameState.players)
	_style_body()
	name_tag.text = player_label
	camera.current = is_local
	body_mesh.visible = not is_local
	name_tag.visible = not is_local
	ray.add_exception(self)
	if is_local:
		yaw = rotation.y
		yaw_sync = yaw
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if not Settings.is_mobile() else Input.MOUSE_MODE_VISIBLE
	else:
		rotation.y = yaw_sync


func _style_body() -> void:
	if body_mesh == null:
		return
	for c in body_mesh.get_children():
		c.queue_free()
	var accent: Color = char_info.get("accent", Color(0.2, 0.2, 0.2))
	# Custom accent materials per character.
	var m_accent := StandardMaterial3D.new()
	m_accent.albedo_color = accent
	m_accent.roughness = 0.85
	var m_skin := StandardMaterial3D.new()
	m_skin.albedo_color = Color(0.62, 0.45, 0.33)
	m_skin.roughness = 0.8
	var m_dark := StandardMaterial3D.new()
	m_dark.albedo_color = Color(0.1, 0.1, 0.11)
	m_dark.roughness = 0.9

	_add_body_box(Vector3(-0.12, 0.42, 0), Vector3(0.17, 0.84, 0.2), MeshKit.mat("orange"))
	_add_body_box(Vector3(0.12, 0.42, 0), Vector3(0.17, 0.84, 0.2), MeshKit.mat("orange"))
	_add_body_box(Vector3(0, 1.12, 0), Vector3(0.48, 0.68, 0.27), MeshKit.mat("orange"))
	_add_body_box(Vector3(0, 1.36, 0), Vector3(0.5, 0.12, 0.29), m_accent)
	_add_body_box(Vector3(-0.31, 1.1, 0), Vector3(0.13, 0.62, 0.15), MeshKit.mat("orange"))
	_add_body_box(Vector3(0.31, 1.1, 0), Vector3(0.13, 0.62, 0.15), MeshKit.mat("orange"))
	_add_body_box(Vector3(-0.31, 0.8, 0), Vector3(0.12, 0.14, 0.14), m_skin)
	_add_body_box(Vector3(0.31, 0.8, 0), Vector3(0.12, 0.14, 0.14), m_skin)
	_add_body_box(Vector3(0, 1.66, 0), Vector3(0.26, 0.28, 0.26), m_skin)
	_add_body_box(Vector3(0, 1.82, 0.01), Vector3(0.28, 0.1, 0.28), m_dark)
	# Character specific headwear so the four prisoners are easy to tell apart.
	match int(char_info.get("id", 0)):
		0:
			_add_body_box(Vector3(0, 1.84, -0.02), Vector3(0.3, 0.07, 0.34), m_accent)
		1:
			_add_body_box(Vector3(0, 1.86, 0), Vector3(0.3, 0.12, 0.3), m_accent)
		2:
			_add_body_box(Vector3(0, 1.84, 0), Vector3(0.32, 0.06, 0.32), m_accent)
			_add_body_box(Vector3(0, 1.79, -0.17), Vector3(0.3, 0.04, 0.16), m_accent)
		3:
			_add_body_box(Vector3(0, 1.84, 0), Vector3(0.34, 0.1, 0.34), m_accent)


func _add_body_box(pos: Vector3, size: Vector3, mat) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if Settings.graphics_quality() == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body_mesh.add_child(mi)


# ---------------------------------------------------------------- frame update

func _physics_process(delta: float) -> void:
	if is_local:
		_local_update(delta)
	else:
		# Remote players: smooth the synchronized transform.
		rotation.y = lerp_angle(rotation.y, yaw_sync, clampf(delta * 14.0, 0.0, 1.0))
	_update_visuals(delta)


func _process(delta: float) -> void:
	if is_local:
		_update_prompt()
		if _hand_node != null:
			_hand_node.rotation.y += delta * 0.6


func _local_update(delta: float) -> void:
	if _touch == null or not is_instance_valid(_touch):
		_touch = get_tree().get_first_node_in_group("touch_controls")
	if GameState.ui_lock:
		# A menu overlay (pause / results / transition) blocks local control.
		_look_accum = Vector2.ZERO
		if _touch != null and is_instance_valid(_touch):
			_touch.take_look()
		velocity.x = 0.0
		velocity.z = 0.0
		noise = 0.0
		running = false
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		return
	var look := _consume_look(delta)
	if state == State.SEATED:
		_seated_update(delta, look)
		return
	if state == State.CAPTURED:
		velocity = Vector3.ZERO
		noise = 0.0
		pose_crouch = false
		running = false
		return

	var move_in := _read_move()
	var downed := state == State.DOWNED
	var want_crouch := _read_crouch() and not downed
	var want_run := _read_run() and not downed and not want_crouch and move_in.length() > 0.3
	pose_crouch = want_crouch
	running = want_run

	var speed := WALK_SPEED
	if want_crouch:
		speed = CROUCH_SPEED
	elif want_run:
		speed = RUN_SPEED
	if downed:
		speed = DOWNED_SPEED
	if inv_hand != "":
		speed *= HEAVY_SLOWDOWN

	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var dir := right * move_in.x + fwd * move_in.y
	if dir.length() > 1.0:
		dir = dir.normalized()
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		if not _was_on_floor:
			Audio.play_sfx("footstep", global_position, -10.0) if not downed else Audio.play_sfx("drop", global_position, -8.0)
		if _consume_jump() and not downed and not want_crouch:
			velocity.y = JUMP_VELOCITY
			noise = maxf(noise, 0.5)
	else:
		velocity.y -= GRAVITY * delta
	_was_on_floor = is_on_floor()
	move_and_slide()

	# Noise level for guards and the HUD indicator.
	var speed_now := Vector2(velocity.x, velocity.z).length()
	if speed_now < 0.2:
		noise = 0.0
	elif downed:
		noise = 0.18
	elif want_crouch:
		noise = 0.08
	elif want_run:
		noise = 0.85
	else:
		noise = 0.36
	if inv_hand != "" and speed_now > 0.2:
		noise = minf(noise + 0.08, 1.0)

	# Footstep sound + pacing.
	if speed_now > 0.5 and is_on_floor():
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.33 if want_run else (0.62 if want_crouch else 0.48)
			Audio.play_sfx("run_step" if want_run else "footstep", global_position, -9.0)
		yaw_sync = yaw
		if not downed:
			_bob_t += delta * (11.0 if want_run else 7.5)
	else:
		_step_timer = 0.0

	_handle_actions(delta)


func _seated_update(delta: float, look: Vector2) -> void:
	noise = 0.0
	pose_crouch = false
	running = false
	pitch = clampf(pitch + look.y, deg_to_rad(-75), deg_to_rad(75))
	yaw_sync = yaw
	var game = get_tree().get_first_node_in_group("game_world")
	var boat = game.boat if game != null else null
	if boat != null and is_instance_valid(boat):
		var seat: Vector3 = boat.get_seat_global(station)
		global_position = global_position.lerp(seat, clampf(delta * 12.0, 0.0, 1.0))
		yaw = boat.rotation.y
		rotation.y = yaw
		head_pitch = pitch
		# Station input (driver steering/throttle, mechanic/bailer work, navigator binoculars).
		_station_send_t -= delta
		if _station_send_t <= 0.0:
			_station_send_t = 0.1
			var move_in := _read_move()
			var use_held := _read_use_held()
			var payload := {"throttle": move_in.y, "steer": -move_in.x, "active": use_held}
			game.client_send_station_input(station, payload)
		if _read_leave_pressed():
			game.client_leave_station()
		# Navigator binoculars zoom.
		if station == "navigator" and _read_use_held():
			camera.fov = lerpf(camera.fov, 26.0, clampf(delta * 10.0, 0.0, 1.0))
		else:
			camera.fov = lerpf(camera.fov, float(Settings.get_value("fov")), clampf(delta * 10.0, 0.0, 1.0))


func _handle_actions(delta: float) -> void:
	if _read_interact_pressed():
		if prompt_target != null and is_instance_valid(prompt_target):
			if prompt_target is PlayerZone:
				var mate = prompt_target.target
				if mate != null and mate != self:
					if mate.state == Player.State.DOWNED:
						_send_revive(mate.peer_id)
					elif mate.state == Player.State.ACTIVE:
						_game_call("client_transfer", [mate.peer_id])
			else:
				_game_call("client_interact", [prompt_target.get_path()])
	if _read_use_pressed():
		if inv_bag.has("stone"):
			_game_call("client_throw_stone", [])
		elif inv_hand != "":
			_game_call("client_use_hand", [])
	if _read_drop_pressed():
		_game_call("client_drop", [])
	# Hold interact (or the drop/rescue button) on a downed teammate to revive.
	var holding := _read_interact_held() or _read_drop_held()
	if holding and prompt_target != null and is_instance_valid(prompt_target) and prompt_target is PlayerZone:
		var mate = prompt_target.target
		if mate != null and mate.state == Player.State.DOWNED:
			_revive_send_t -= delta
			if _revive_send_t <= 0.0:
				_revive_send_t = REVIVE_HOLD_INTERVAL
				_send_revive(mate.peer_id)


func _send_revive(target_peer: int) -> void:
	_game_rpc("_rpc_revive", [target_peer])


func _game_call(method: String, args: Array) -> void:
	var game = get_tree().get_first_node_in_group("game_world")
	if game != null:
		game.callv(method, args)


func _game_rpc(rpc_name: String, args: Array) -> void:
	var game = get_tree().get_first_node_in_group("game_world")
	if game != null:
		game.callv(rpc_name, args)


func _consume_look(delta: float) -> Vector2:
	var delta_px := _look_accum
	_look_accum = Vector2.ZERO
	if _touch != null and is_instance_valid(_touch):
		delta_px += _touch.take_look()
	var sens := float(Settings.get_value("touch_sensitivity"))
	if absf(delta_px.x) > 0.01 or absf(delta_px.y) > 0.01:
		yaw -= delta_px.x * LOOK_RADIANS_PER_PX * sens
		var invert := -1.0 if bool(Settings.get_value("invert_y")) else 1.0
		pitch -= delta_px.y * LOOK_RADIANS_PER_PX * sens * invert
		pitch = clampf(pitch, deg_to_rad(-80), deg_to_rad(80))
	rotation.y = yaw
	head.rotation.x = pitch
	head_pitch = pitch
	return Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if not is_local or state == State.SEATED:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look_accum += event.relative


func _update_visuals(delta: float) -> void:
	if not is_local:
		head.rotation.x = head_pitch
	# Crouch / downed pose and camera height.
	var target_h := 1.6
	if state == State.SEATED:
		target_h = 0.72
		head.position.y = lerpf(head.position.y, target_h, clampf(delta * 12.0, 0.0, 1.0))
	elif state == State.DOWNED:
		target_h = 0.55
		head.position.y = lerpf(head.position.y, target_h, clampf(delta * 8.0, 0.0, 1.0))
	elif pose_crouch:
		target_h = 1.05
		head.position.y = lerpf(head.position.y, target_h, clampf(delta * 12.0, 0.0, 1.0))
	else:
		head.position.y = lerpf(head.position.y, target_h, clampf(delta * 12.0, 0.0, 1.0))
	if body_mesh != null:
		body_mesh.scale.y = 0.72 if pose_crouch else 1.0
		body_mesh.rotation.x = deg_to_rad(-72.0) if state == State.DOWNED else 0.0
		body_mesh.visible = not is_local and state != State.SEATED
	if name_tag != null:
		name_tag.visible = not is_local and state != State.SEATED
		name_tag.text = player_label + (" — مصاب!" if state == State.DOWNED else (" — مقبوض" if state == State.CAPTURED else ""))
	if is_local:
		var base_fov := float(Settings.get_value("fov"))
		if state != State.SEATED:
			camera.fov = base_fov
			if bool(Settings.get_value("head_bob")) and is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.5:
				head.position.x = sin(_bob_t) * 0.02
				camera.position.y = absf(sin(_bob_t)) * 0.035
			else:
				head.position.x = lerpf(head.position.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
				camera.position.y = lerpf(camera.position.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))


func _update_prompt() -> void:
	if state == State.SEATED or state == State.CAPTURED:
		prompt_text = ""
		prompt_target = null
		return
	ray.force_raycast_update()
	var col = ray.get_collider()
	if col != null and col.has_method("get_prompt") and col != zone:
		var txt: String = str(col.get_prompt(self))
		if txt != "" and col.can_interact(self):
			prompt_text = txt
			prompt_target = col
			return
		elif txt != "" and not col.can_interact(self):
			prompt_text = txt
			prompt_target = null
			return
	prompt_text = ""
	prompt_target = null


# ---------------------------------------------------------------- input helpers

func _read_move() -> Vector2:
	var v := Vector2.ZERO
	if _touch != null and is_instance_valid(_touch):
		v = _touch.move_vec
	if not Settings.is_mobile():
		var kb := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_back", "move_forward"))
		if kb.length() > 0.1:
			v = kb
	return v.limit_length(1.0)


func _kb_touch(action: String) -> bool:
	return Input.is_action_pressed(action)


func _read_run() -> bool:
	var held := false
	if _touch != null and is_instance_valid(_touch):
		held = _touch.run_held
	return held or _kb_touch("run")


func _read_crouch() -> bool:
	var on := false
	if _touch != null and is_instance_valid(_touch):
		on = _touch.crouch_on
	return on or _kb_touch("crouch")


func _consume_jump() -> bool:
	var t := false
	if _touch != null and is_instance_valid(_touch):
		t = _touch.consume_jump()
	return t or Input.is_action_just_pressed("jump")


func _read_interact_pressed() -> bool:
	var t := false
	if _touch != null and is_instance_valid(_touch):
		t = _touch.consume_interact()
	return t or Input.is_action_just_pressed("interact")


func _read_interact_held() -> bool:
	var h := false
	if _touch != null and is_instance_valid(_touch):
		h = _touch.interact_held
	return h or _kb_touch("interact")


func _read_use_pressed() -> bool:
	var t := false
	if _touch != null and is_instance_valid(_touch):
		t = _touch.consume_use()
	return t or Input.is_action_just_pressed("use_item")


func _read_use_held() -> bool:
	var h := false
	if _touch != null and is_instance_valid(_touch):
		h = _touch.use_held
	return h or _kb_touch("use_item")


func _read_drop_pressed() -> bool:
	var t := false
	if _touch != null and is_instance_valid(_touch):
		t = _touch.consume_drop()
	return t or Input.is_action_just_pressed("drop_item")


func _read_drop_held() -> bool:
	var h := false
	if _touch != null and is_instance_valid(_touch):
		h = _touch.drop_held
	return h or _kb_touch("drop_item")


func _read_leave_pressed() -> bool:
	var t := false
	if _touch != null and is_instance_valid(_touch):
		t = _touch.consume_leave()
	return t or Input.is_action_just_pressed("leave_station")


# ---------------------------------------------------------------- server-authoritative API

func apply_inventory(new_hand: String, new_bag: Array) -> void:
	inv_hand = new_hand
	inv_bag = new_bag.duplicate()
	_refresh_hand_visual()


func _refresh_hand_visual() -> void:
	if hand_anchor == null:
		return
	if _hand_node != null and is_instance_valid(_hand_node):
		_hand_node.queue_free()
		_hand_node = null
	if inv_hand != "":
		_hand_node = Node3D.new()
		_hand_node.name = "HandItem"
		hand_anchor.add_child(_hand_node)
		ItemVisuals.build(_hand_node, inv_hand, 0.8)


func server_set_state(new_state: int, new_station: String = "") -> void:
	if not multiplayer.is_server():
		return
	_apply_state_local(new_state, new_station)
	rpc("apply_state", new_state, new_station)


func _apply_state_local(new_state: int, new_station: String) -> void:
	var old := state
	state = new_state
	station = new_station
	if state == State.SEATED:
		velocity = Vector3.ZERO
	if is_local:
		if old == State.DOWNED and state == State.ACTIVE:
			Audio.play_sfx("revive", null, -4.0)
		elif state == State.DOWNED:
			Audio.play_sfx("hit", null, -3.0)
		if state == State.DOWNED and old == State.ACTIVE and old != State.DOWNED:
			pitch = clampf(pitch, deg_to_rad(-30), deg_to_rad(30))


func boat_ref():
	var game = get_tree().get_first_node_in_group("game_world")
	return game.boat if game != null else null


@rpc("any_peer", "call_remote", "reliable")
func apply_state(new_state: int, new_station: String) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	_apply_state_local(new_state, new_station)


## Teleport used by host on day start/restart. Host updates its copy and tells the owner to snap.
func server_teleport(pos: Vector3, new_yaw: float) -> void:
	if not multiplayer.is_server():
		return
	global_position = pos
	yaw_sync = new_yaw
	rotation.y = new_yaw
	velocity = Vector3.ZERO
	rpc("apply_teleport", pos, new_yaw)


@rpc("any_peer", "call_remote", "reliable")
func apply_teleport(pos: Vector3, new_yaw: float) -> void:
	if multiplayer.get_remote_sender_id() != 1:
		return
	global_position = pos
	yaw_sync = new_yaw
	rotation.y = new_yaw
	yaw = new_yaw
	velocity = Vector3.ZERO


# ---------------------------------------------------------------- teammate interaction

func get_prompt(actor) -> String:
	if actor == null or actor == self or not ("inv_hand" in actor):
		return ""
	match state:
		State.DOWNED:
			if actor.state == State.ACTIVE:
				return "اضغط باستمرار (تفاعل) لمساعدة " + player_label
			return ""
		State.CAPTURED:
			return player_label + " — تم القبض عليه"
		State.SEATED:
			return ""
	if actor.state != State.ACTIVE:
		return ""
	if actor.inv_hand != "" and inv_hand == "":
		return "اضغط E لتسليم %s إلى %s" % [ItemDatabase.display_name(actor.inv_hand), player_label]
	if actor.inv_hand == "" and inv_hand != "":
		return "اضغط E لاستلام %s من %s" % [ItemDatabase.display_name(inv_hand), player_label]
	return ""


func can_interact(actor) -> bool:
	if actor == null or actor == self or not ("inv_hand" in actor):
		return false
	if state == State.DOWNED:
		return actor.state == State.ACTIVE
	if state != State.ACTIVE or actor.state != State.ACTIVE:
		return false
	return (actor.inv_hand != "" and inv_hand == "") or (actor.inv_hand == "" and inv_hand != "")


func handle_interact(peer_id_from: int, _action: String) -> void:
	var game = get_tree().get_first_node_in_group("game_world")
	if game == null:
		return
	if state == State.ACTIVE and peer_id_from != peer_id:
		game.server_transfer(peer_id_from, peer_id)
