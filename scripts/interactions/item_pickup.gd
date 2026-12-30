class_name ItemPickup
extends Area3D
## World item that can be picked up. Spawned and removed on all peers by GameWorld.

var item_id: String = ""
var uid: String = ""


func setup(id: String, item_uid: String, pos: Vector3) -> void:
	item_id = id
	uid = item_uid
	name = "Item_" + uid
	position = pos
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 0.9, 0.8)
	shape.shape = box
	shape.position = Vector3(0, 0.3, 0)
	add_child(shape)
	var vis := Node3D.new()
	vis.name = "Visual"
	add_child(vis)
	ItemVisuals.build(vis, item_id)


func set_highlight(on: bool) -> void:
	# Soft glint when the local player aims at this item.
	var v := get_node_or_null("Visual")
	if v != null:
		v.rotation.y = 0.7 if on else 0.0


func get_prompt(actor) -> String:
	if actor == null or not ("inv_hand" in actor):
		return "اضغط E لالتقاط " + ItemDatabase.display_name(item_id)
	return ItemDatabase.pickup_prompt(str(actor.inv_hand), actor.inv_bag, item_id)


func can_interact(actor) -> bool:
	if actor == null or not ("inv_hand" in actor):
		return true
	return ItemDatabase.can_carry(str(actor.inv_hand), actor.inv_bag, item_id)


func handle_interact(peer_id: int, _action: String) -> void:
	var game = get_tree().get_first_node_in_group("game_world")
	if game != null:
		game.server_pickup_item(peer_id, self)
