class_name Door
extends Area3D
## Interactive metal door / gate. The host is authoritative for open/locked state.

var door_id: String = ""
var title: String = "باب"
var axis: String = "z"
var panel_width: float = 1.6
var panel_height: float = 2.6
var swing_deg: float = 95.0
var lock_type: String = "none"
var open: bool = false
var locked: bool = false

var _pivot: Node3D
var _open_t: float = 0.0
var _mat_name: String = "door"
var _built: bool = false


func setup(desc: Dictionary) -> void:
	door_id = str(desc["id"])
	title = str(desc["title"])
	axis = str(desc["axis"])
	panel_width = float(desc["width"])
	panel_height = float(desc["height"])
	swing_deg = float(desc["swing"])
	lock_type = str(desc["lock"])
	name = "Door_" + door_id
	position = desc["hinge"]
	_build()


func _build() -> void:
	if _built:
		return
	_built = true
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true
	_pivot = Node3D.new()
	_pivot.name = "Pivot"
	add_child(_pivot)
	var mat_name := "door"
	if door_id.begins_with("cell") or door_id == "storage" or door_id == "guard_room":
		mat_name = "door_rust"
	elif door_id == "harbor_gate" or door_id == "gate":
		mat_name = "metal_dark"
	_mat_name = mat_name
	var psize: Vector3
	var pcenter: Vector3
	if axis == "z":
		psize = Vector3(0.14, panel_height, panel_width)
		pcenter = Vector3(0.0, panel_height * 0.5, panel_width * 0.5)
	else:
		psize = Vector3(panel_width, panel_height, 0.14)
		pcenter = Vector3(panel_width * 0.5, panel_height * 0.5, 0.0)
	MeshKit.add_box(_pivot, pcenter, psize, mat_name, true)
	# Handle bar and small sign plate for readability.
	if axis == "z":
		MeshKit.add_box(_pivot, Vector3(0.12, 1.15, panel_width - 0.22), Vector3(0.08, 0.1, 0.3), "metal", false)
	else:
		MeshKit.add_box(_pivot, Vector3(panel_width - 0.22, 1.15, 0.12), Vector3(0.3, 0.1, 0.08), "metal", false)
	# Lock light indicator (green open / red locked) for the keypad or lock.
	if lock_type != "none":
		var col := "red_lamp" if locked else "lamp"
		if axis == "z":
			MeshKit.add_cylinder(_pivot, Vector3(0.13, 1.6, panel_width - 0.25), 0.06, 0.04, col, false, Vector3(0, 0, deg_to_rad(90)), false)
		else:
			MeshKit.add_cylinder(_pivot, Vector3(panel_width - 0.25, 1.6, 0.13), 0.06, 0.04, col, false, Vector3(deg_to_rad(90), 0, 0), false)
	var area_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(psize.x, 0.5), panel_height, maxf(psize.z, 0.5))
	area_shape.shape = box
	area_shape.position = pcenter
	add_child(area_shape)
	_pivot.rotation.y = deg_to_rad(swing_deg) * _open_t


func _process(delta: float) -> void:
	var target := 1.0 if open else 0.0
	if absf(_open_t - target) > 0.001:
		_open_t = move_toward(_open_t, target, delta * (2.6 if open else 3.4))
		_pivot.rotation.y = deg_to_rad(swing_deg) * smoothstep(0.0, 1.0, _open_t)
		if absf(_open_t - target) <= 0.001:
			_pivot.rotation.y = deg_to_rad(swing_deg) * target


func snap_open() -> void:
	_open_t = 1.0 if open else 0.0
	if _pivot != null:
		_pivot.rotation.y = deg_to_rad(swing_deg) * _open_t


# ---------------------------------------------------------------- interaction interface

func get_prompt(actor) -> String:
	if locked:
		match lock_type:
			"access_card":
				return "مقفل — اضغط E لاستخدام بطاقة المرور" if _actor_has(actor, "access_card") else "مقفل — يتطلب بطاقة مرور (غرفة الحراس)"
			"iron_rod":
				return "مقفل — اضغط E لكسر القفل بالقضيب الحديدي" if _actor_has(actor, "iron_rod") else "مقفل — يتطلب قضيباً حديدياً"
			"alt_route":
				if Campaign.has_discovery("alternate_route"):
					return "اضغط E لفتح فتحة الصرف"
				return "مقفل بإحكام — يبدو أن له مخرجاً آخر (غرفة التخزين)"
			"harbor_gate":
				if Campaign.has_discovery("security_codes"):
					return "بوابة الميناء — اضغط E لإدخال الرموز"
				return "مقفل — افتحها من لوحة غرفة التحكم الكهربائية"
		return "مقفل"
	return ("اضغط E لإغلاق " + title) if open else ("اضغط E لفتح " + title)


func can_interact(actor) -> bool:
	return true


func _actor_has(actor, item_id: String) -> bool:
	if actor == null:
		return false
	if not ("inv_hand" in actor):
		return true
	return str(actor.inv_hand) == item_id or (actor.inv_bag is Array and actor.inv_bag.has(item_id))


func handle_interact(peer_id: int, _action: String) -> void:
	var game = get_tree().get_first_node_in_group("game_world")
	if game == null:
		return
	if locked:
		var unlocked := false
		match lock_type:
			"access_card":
				if game.player_has_item(peer_id, "access_card"):
					unlocked = true
			"iron_rod":
				if game.player_has_item(peer_id, "iron_rod"):
					game.consume_item(peer_id, "iron_rod", true)
					unlocked = true
			"alt_route":
				unlocked = Campaign.has_discovery("alternate_route")
			"harbor_gate":
				unlocked = Campaign.has_discovery("security_codes")
				if unlocked:
					game.on_harbor_gate_opened()
		if not unlocked:
			rpc("_deny_fx")
			game.feedback(peer_id, "الباب مقفل.")
			return
		locked = false
		open = true
		_broadcast_state()
		return
	open = not open
	_broadcast_state()


func _broadcast_state() -> void:
	rpc("_apply_state", open, locked)


func unlock_and_open() -> void:
	if not multiplayer.is_server():
		return
	locked = false
	open = true
	_broadcast_state()


func set_state_server(new_open: bool, new_locked: bool) -> void:
	if not multiplayer.is_server():
		return
	open = new_open
	locked = new_locked
	rpc("_apply_state", open, locked)


@rpc("authority", "call_remote", "reliable")
func _apply_state(new_open: bool, new_locked: bool) -> void:
	open = new_open
	locked = new_locked
	var sfx := "door_open" if open else "door_close"
	Audio.play_sfx(sfx, global_position, -2.0)


@rpc("authority", "call_remote", "reliable")
func _deny_fx() -> void:
	Audio.play_sfx("door_locked", global_position, -1.0)


## Client side visual refresh after the host resets the day.
func reset_visual(new_open: bool, new_locked: bool) -> void:
	open = new_open
	locked = new_locked
	snap_open()
