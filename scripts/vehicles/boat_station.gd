class_name BoatStation
extends Area3D
## One of the four cooperative boat stations. Interaction area sits on the seat.

var boat = null
var station_key: String = ""


func setup(boat_node, key: String, local_pos: Vector3) -> void:
	boat = boat_node
	station_key = key
	name = "Station_" + key
	position = local_pos
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.0, 0.9)
	shape.shape = box
	add_child(shape)


func get_prompt(actor) -> String:
	if boat == null or actor == null:
		return ""
	if actor.state == Player.State.SEATED:
		return ""
	if Campaign.flags.get("boat_departed", false) and not WorldLayout.in_pier_rect(actor.global_position):
		return ""
	if not boat.requirements_met():
		return "القارب غير جاهز للإبحار بعد (%d/4)" % boat.requirements_count()
	if boat.sunk or boat.arrived:
		return ""
	if not multiplayer.is_server() and boat.is_station_busy(station_key):
		return "المحطة مشغولة: " + WorldLayout.STATION_NAMES[station_key]
	return "اضغط E لشغل محطة: " + WorldLayout.STATION_NAMES[station_key]


func can_interact(actor) -> bool:
	return boat != null and actor != null and actor.state == Player.State.ACTIVE and boat.requirements_met() and not boat.sunk and not boat.arrived


func handle_interact(peer_id: int, _action: String) -> void:
	if boat == null:
		return
	var game = get_tree().get_first_node_in_group("game_world")
	if game != null:
		game.server_enter_station(peer_id, station_key)
