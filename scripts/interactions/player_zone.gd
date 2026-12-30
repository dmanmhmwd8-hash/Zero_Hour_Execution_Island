class_name PlayerZone
extends Area3D
## Interaction proxy around a player so teammates can target each other
## (revive, hand an item over). Logic lives in player.gd.

var target = null


func setup(player_node) -> void:
	target = player_node
	name = "InteractZone"
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.55
	cap.height = 1.8
	shape.shape = cap
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)


func get_prompt(actor) -> String:
	return target.get_prompt(actor) if target != null else ""


func can_interact(actor) -> bool:
	return target.can_interact(actor) if target != null else false


func handle_interact(peer_id: int, action: String) -> void:
	if target != null:
		target.handle_interact(peer_id, action)
