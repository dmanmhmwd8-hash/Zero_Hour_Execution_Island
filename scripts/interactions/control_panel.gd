class_name ControlPanel
extends Area3D
## Electrical control panel in the courtyard control room. Opens the harbor gate
## (loud: raises alarm heat). Not a blocker: the gate can also be opened with the
## security codes discovered during planning days.


func setup() -> void:
	name = "ControlPanel"
	position = WorldLayout.CONTROL_PANEL_POS
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 1.1, 1.2)
	shape.shape = box
	add_child(shape)
	MeshKit.add_box(self, Vector3.ZERO, Vector3(0.18, 0.9, 1.0), "metal_dark", false)
	MeshKit.add_box(self, Vector3(0.1, 0.22, 0.28), Vector3(0.04, 0.1, 0.16), "lamp", false, 0.0, false)
	MeshKit.add_box(self, Vector3(0.1, 0.22, 0.0), Vector3(0.04, 0.1, 0.16), "red_lamp", false, 0.0, false)
	MeshKit.add_box(self, Vector3(0.1, -0.1, 0.1), Vector3(0.05, 0.22, 0.22), "yellow", false)
	MeshKit.add_omni(self, Vector3(0.4, 0.2, 0.0), Color(0.4, 0.8, 1.0), 0.5, 3.0)


func get_prompt(_actor) -> String:
	return "اضغط E لتشغيل لوحة التحكم (فتح بوابة الميناء)"


func can_interact(_actor) -> bool:
	return not Campaign.flags.get("harbor_gate_open", false)


func handle_interact(peer_id: int, _action: String) -> void:
	var game = get_tree().get_first_node_in_group("game_world")
	if game == null:
		return
	if Campaign.flags.get("harbor_gate_open", false):
		game.feedback(peer_id, "البوابة مفتوحة بالفعل.")
		return
	if game.open_harbor_gate_from_panel(peer_id):
		rpc("_fx")
		game.feedback_all("تم فتح بوابة الميناء من لوحة التحكم... بصوت عالٍ!", Color(1.0, 0.65, 0.35))


@rpc("authority", "call_remote", "reliable")
func _fx() -> void:
	Audio.play_sfx("bolt_cut", global_position, 2.0)
	Audio.play_sfx("alarm", global_position, -6.0)
