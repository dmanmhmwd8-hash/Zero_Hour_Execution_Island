class_name DiscoveryPoint
extends Area3D
## Wall board / poster / stash. Reading it unlocks a persistent campaign discovery.

var disc_id: String = ""
var title: String = ""
var size_hint: Vector3 = Vector3(0.1, 1.0, 1.4)


func setup(desc: Dictionary) -> void:
	disc_id = str(desc["id"])
	title = str(desc["label"])
	size_hint = desc["size"]
	name = "Discovery_" + disc_id
	position = desc["pos"]
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(size_hint.x, 0.5), maxf(size_hint.y, 0.6), maxf(size_hint.z, 0.5))
	shape.shape = box
	add_child(shape)
	var vis_size := Vector3(maxf(size_hint.x, 0.06), size_hint.y * 0.85, size_hint.z * 0.9)
	MeshKit.add_box(self, Vector3.ZERO, vis_size, "poster", false, 0.0, false)
	MeshKit.add_omni(self, Vector3(0, 0, 0.6) if size_hint.y > 0.6 else Vector3(0, 0.7, 0), Color(1.0, 0.85, 0.55), 0.55, 3.0)


func get_prompt(_actor) -> String:
	if Campaign.has_discovery(disc_id):
		return title + " — تمت قراءته"
	return "اضغط E لقراءة: " + title


func can_interact(_actor) -> bool:
	return not Campaign.has_discovery(disc_id)


func handle_interact(peer_id: int, _action: String) -> void:
	if Campaign.discover(disc_id):
		rpc("_fx")
		var game = get_tree().get_first_node_in_group("game_world")
		if game != null:
			game.feedback(peer_id, "اكتشاف جديد: " + title)


@rpc("authority", "call_remote", "reliable")
func _fx() -> void:
	Audio.play_sfx("discovery", global_position, 0.0)
