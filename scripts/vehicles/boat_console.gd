class_name BoatConsole
extends Area3D
## Preparation console at the stern of the RHIB. Installs the four requirements
## (chain cutters, fuel, oars & life jackets, boat key) one by one.

const REQ_ORDER: Array = ["chain", "fuel", "gear", "key"]
const REQ_ITEMS := {
	"chain": "bolt_cutters", "fuel": "fuel_canister", "gear": "oars_and_jackets", "key": "boat_key",
}
const REQ_ACTIONS := {
	"chain": "قصّ السلسلة الحديدية", "fuel": "تعبئة الوقود", "gear": "تركيب المجاديف وسترات النجاة", "key": "إدخال مفتاح التشغيل",
}

var boat = null


func setup(boat_node, local_pos: Vector3) -> void:
	boat = boat_node
	name = "BoatConsole"
	position = local_pos
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.4, 1.4)
	shape.shape = box
	add_child(shape)


func _missing_req() -> String:
	if boat == null:
		return ""
	for r in REQ_ORDER:
		if not boat.has_requirement(r):
			return r
	return ""


func _actor_has(actor, item_id: String) -> bool:
	if actor == null or not ("inv_hand" in actor):
		return false
	if str(actor.inv_hand) == item_id:
		return true
	return actor.inv_bag is Array and actor.inv_bag.has(item_id)


func get_prompt(actor) -> String:
	var missing := _missing_req()
	if missing == "":
		return "القارب جاهز للإبحار — اجلس في محطة السائق"
	var item_id: String = REQ_ITEMS[missing]
	if _actor_has(actor, item_id):
		return "اضغط E لـ: %s (%s)" % [REQ_ACTIONS[missing], ItemDatabase.display_name(item_id)]
	return "القارب يحتاج: %s" % ItemDatabase.display_name(item_id)


func can_interact(actor) -> bool:
	var missing := _missing_req()
	if missing == "" or actor == null or actor.state != Player.State.ACTIVE:
		return false
	if Campaign.flags.get("boat_departed", false):
		return false
	return _actor_has(actor, REQ_ITEMS[missing])


func handle_interact(peer_id: int, _action: String) -> void:
	var missing := _missing_req()
	if missing == "":
		return
	var game = get_tree().get_first_node_in_group("game_world")
	if game != null:
		game.server_install_on_boat(peer_id, missing)
