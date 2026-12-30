extends Node3D
## Builds the island land mass, military courtyard walls, watchtowers,
## searchlights, vehicles, containers, lamps and the electrical control room.

var _built: bool = false


func _ready() -> void:
	if _built:
		return
	_built = true
	_build()


func _build() -> void:
	var gq := Settings.graphics_quality()
	# Island land (top at y = 1.0) covering courtyard, harbor and prison footing.
	MeshKit.add_box(self, Vector3(-10.0, 0.5, -14.0), Vector3(72.0, 1.0, 142.0), "ground")
	# Sandy edges around the land to read as an island shore.
	MeshKit.add_box(self, Vector3(-10.0, 0.22, -85.6), Vector3(72.0, 0.5, 2.0), "sand", false)
	MeshKit.add_box(self, Vector3(-46.4, 0.22, -14.0), Vector3(2.0, 0.5, 142.0), "sand", false)
	MeshKit.add_box(self, Vector3(26.4, 0.22, -14.0), Vector3(2.0, 0.5, 142.0), "sand", false)
	MeshKit.add_box(self, Vector3(-10.0, 0.22, 57.6), Vector3(72.0, 0.5, 2.0), "sand", false)

	# Courtyard perimeter walls (y 1..7).
	MeshKit.add_multi_wall_z(self, -44.7, -44.0, 24.0, 1.0, 6.0, 0.6, "concrete_dark", [])
	MeshKit.add_multi_wall_z(self, 24.7, -44.0, 24.0, 1.0, 6.0, 0.6, "concrete_dark", [])
	MeshKit.add_multi_wall_x(self, -44.7, -45.0, 25.0, 1.0, 6.0, 0.6, "concrete_dark", [[-3.0, 3.0]], 4.5)
	MeshKit.add_multi_wall_x(self, 24.3, -45.0, 25.0, 1.0, 5.0, 0.6, "concrete_dark", [[-24.0, 4.0]])

	# Courtyard obstacles: containers, trucks, crates, solid shed.
	for b in WorldLayout.COURTYARD_BOXES:
		var cx: float = b[0]
		var cz: float = b[1]
		var sx: float = b[2]
		var sy: float = b[3]
		var sz: float = b[4]
		var mat_name: String = b[5]
		var rot: float = b[6]
		MeshKit.add_box(self, Vector3(cx, 1.0 + sy * 0.5, cz), Vector3(sx, sy, sz), mat_name, true, rot)
		if mat_name == "truck":
			# Cab + wheels for readability.
			var along_z := sz > sx
			var cab_off := (sz * 0.5 - 0.7) if along_z else 0.0
			var cab_off_x := (sx * 0.5 - 0.9) if not along_z else 0.0
			MeshKit.add_box(self, Vector3(cx + cab_off_x, 1.0 + sy + 0.35, cz + cab_off), Vector3(sx * 0.8 if along_z else sx * 0.85, 0.7, sz * 0.8 if not along_z else sz * 0.8), "metal_dark", false, rot, false)
			MeshKit.add_cylinder(self, Vector3(cx - sx * 0.5, 1.45, cz - sz * 0.32), 0.45, 0.3, "rubber", false, Vector3(0, 0, deg_to_rad(90)), false)
			MeshKit.add_cylinder(self, Vector3(cx + sx * 0.5, 1.45, cz - sz * 0.32), 0.45, 0.3, "rubber", false, Vector3(0, 0, deg_to_rad(90)), false)
			MeshKit.add_cylinder(self, Vector3(cx - sx * 0.5, 1.45, cz + sz * 0.32), 0.45, 0.3, "rubber", false, Vector3(0, 0, deg_to_rad(90)), false)
			MeshKit.add_cylinder(self, Vector3(cx + sx * 0.5, 1.45, cz + sz * 0.32), 0.45, 0.3, "rubber", false, Vector3(0, 0, deg_to_rad(90)), false)
		elif mat_name.begins_with("container"):
			MeshKit.add_box(self, Vector3(cx, 1.0 + sy + 0.04, cz), Vector3(sx + 0.1, 0.1, sz + 0.1), "metal_dark", false, rot, false)
		elif mat_name == "concrete_dark":
			MeshKit.add_box(self, Vector3(cx, 1.0 + sy + 0.15, cz), Vector3(sx + 0.8, 0.3, sz + 0.8), "roof", false, 0.0, false)
			MeshKit.add_box(self, Vector3(cx, 1.0 + 1.3, cz + sz * 0.5 + 0.06), Vector3(3.2, 2.6, 0.12), "door_rust", false, 0.0, false)

	# Watchtowers + searchlights.
	var shadows_used := 0
	for t in WorldLayout.TOWERS:
		var tx: float = t[0]
		var tz: float = t[1]
		MeshKit.add_box(self, Vector3(tx, 5.0, tz), Vector3(3.2, 8.0, 3.2), "tower")
		MeshKit.add_box(self, Vector3(tx, 9.2, tz), Vector3(5.4, 0.4, 5.4), "tower")
		for corner in [Vector3(-2.4, 0, -2.4), Vector3(2.4, 0, -2.4), Vector3(-2.4, 0, 2.4), Vector3(2.4, 0, 2.4)]:
			MeshKit.add_box(self, Vector3(tx, 10.5, tz) + corner, Vector3(0.16, 2.2, 0.16), "metal_dark", false, 0.0, false)
		MeshKit.add_box(self, Vector3(tx, 11.75, tz), Vector3(5.8, 0.22, 5.8), "roof", false, 0.0, false)
		MeshKit.add_box(self, Vector3(tx, 10.6, tz + 2.5), Vector3(5.2, 0.5, 0.1), "tower", false, 0.0, false)
	for s in WorldLayout.SEARCHLIGHTS:
		var sl := Searchlight.new()
		add_child(sl)
		sl.setup(s[0], s[1], s[2], s[3], s[4], s[5])
		shadows_used += 1
		if shadows_used > 2:
			sl.spot.shadow_enabled = false

	# Lamp posts.
	for lp in WorldLayout.LAMPS:
		var lx: float = lp[0]
		var lz: float = lp[1]
		MeshKit.add_cylinder(self, Vector3(lx, 3.2, lz), 0.12, 4.4, "metal_dark")
		MeshKit.add_box(self, Vector3(lx, 5.45, lz), Vector3(0.5, 0.16, 0.5), "lamp", false, 0.0, false)
		if gq > 0:
			MeshKit.add_omni(self, Vector3(lx, 5.1, lz), Color(1.0, 0.8, 0.52), 1.5 if gq == 2 else 1.2, 15.0 if gq == 2 else 12.0)

	# Electrical control room (courtyard north-west).
	MeshKit.add_multi_wall_z(self, -30.5, -10.0, 0.0, 1.0, 3.4, 0.4, "concrete_dark", [[-5.8, -4.2]], 2.6)
	MeshKit.add_multi_wall_z(self, -42.5, -10.0, 0.0, 1.0, 3.4, 0.4, "concrete_dark", [])
	MeshKit.add_multi_wall_x(self, -10.0, -42.5, -30.5, 1.0, 3.4, 0.4, "concrete_dark", [])
	MeshKit.add_multi_wall_x(self, 0.0, -42.5, -30.5, 1.0, 3.4, 0.4, "concrete_dark", [])
	MeshKit.add_box(self, Vector3(-36.5, 4.55, -5.0), Vector3(12.9, 0.3, 10.9), "roof", false)
	MeshKit.add_omni(self, Vector3(-36.5, 4.0, -5.0), Color(0.85, 0.9, 1.0), 0.9, 9.0)
	# Generator boxes inside the control room.
	MeshKit.add_box(self, Vector3(-33.0, 1.7, -8.6), Vector3(1.6, 1.4, 1.0), "metal_dark")
	MeshKit.add_box(self, Vector3(-31.2, 1.35, 0.0 - 0.8), Vector3(0.9, 0.7, 0.6), "metal")

	var panel := ControlPanel.new()
	add_child(panel)
	panel.setup()

	for d in WorldLayout.DOORS:
		if str(d["id"]) == "control_room" or str(d["id"]) == "harbor_gate":
			var door := Door.new()
			add_child(door)
			door.setup(d)
	for dp in WorldLayout.DISCOVERY_POINTS:
		if str(dp["id"]) == "security_codes":
			var board := DiscoveryPoint.new()
			add_child(board)
			board.setup(dp)
