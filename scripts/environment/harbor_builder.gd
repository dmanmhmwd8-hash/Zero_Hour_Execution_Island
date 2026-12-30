extends Node3D
## Builds the military harbor: warehouses, maintenance workshop, harbor master
## office, fuel tanks, fuel pier, sea rocks and harbor discovery stashes.

var _built: bool = false


func _ready() -> void:
	if _built:
		return
	_built = true
	_build()


func _build() -> void:
	# ---- Warehouse A (west): x[-42,-26], z[-80,-62], interior height 5.
	MeshKit.add_multi_wall_z(self, -26.0, -80.0, -62.0, 1.0, 5.0, 0.4, "concrete", [[-72.0, -69.0]], 3.4)
	MeshKit.add_multi_wall_z(self, -42.0, -80.0, -62.0, 1.0, 5.0, 0.4, "concrete", [])
	MeshKit.add_multi_wall_x(self, -80.0, -42.0, -26.0, 1.0, 5.0, 0.4, "concrete", [])
	MeshKit.add_multi_wall_x(self, -62.0, -42.0, -26.0, 1.0, 5.0, 0.4, "concrete", [])
	MeshKit.add_box(self, Vector3(-34.0, 6.15, -71.0), Vector3(16.8, 0.3, 18.8), "roof", false)
	MeshKit.add_box(self, Vector3(-40.4, 1.6, -71.0), Vector3(1.2, 1.2, 6.0), "crate")
	MeshKit.add_box(self, Vector3(-40.6, 2.9, -74.0), Vector3(1.1, 1.0, 2.4), "crate", false)
	MeshKit.add_box(self, Vector3(-31.0, 1.3, -78.0), Vector3(1.6, 1.6, 1.6), "crate")
	MeshKit.add_box(self, Vector3(-29.0, 1.25, -65.0), Vector3(1.2, 1.5, 1.2), "crate", true, 20.0)
	MeshKit.add_omni(self, Vector3(-34.0, 5.2, -71.0), Color(1.0, 0.85, 0.62), 1.0, 13.0)

	# ---- Warehouse B (east): x[4,24], z[-78,-60].
	MeshKit.add_multi_wall_z(self, 4.0, -78.0, -60.0, 1.0, 5.0, 0.4, "concrete", [[-71.0, -68.0]], 3.4)
	MeshKit.add_multi_wall_z(self, 24.0, -78.0, -60.0, 1.0, 5.0, 0.4, "concrete", [])
	MeshKit.add_multi_wall_x(self, -78.0, 4.0, 24.0, 1.0, 5.0, 0.4, "concrete", [])
	MeshKit.add_multi_wall_x(self, -60.0, 4.0, 24.0, 1.0, 5.0, 0.4, "concrete", [])
	MeshKit.add_box(self, Vector3(14.0, 6.15, -69.0), Vector3(20.8, 0.3, 18.8), "roof", false)
	MeshKit.add_box(self, Vector3(22.2, 1.6, -68.0), Vector3(1.2, 1.2, 5.0), "crate")
	MeshKit.add_box(self, Vector3(22.4, 2.9, -72.0), Vector3(1.1, 1.0, 2.0), "crate", false)
	MeshKit.add_box(self, Vector3(17.0, 1.3, -76.0), Vector3(1.6, 1.6, 1.6), "crate")
	MeshKit.add_box(self, Vector3(8.0, 1.25, -75.6), Vector3(1.2, 1.5, 1.2), "metal", true, 0.0)
	MeshKit.add_omni(self, Vector3(14.0, 5.2, -69.0), Color(1.0, 0.85, 0.62), 1.0, 13.0)

	# ---- Workshop: x[-20,-6], z[-68,-56], height 4.
	MeshKit.add_multi_wall_x(self, -56.0, -20.0, -6.0, 1.0, 4.0, 0.4, "concrete", [[-14.2, -12.6]], 2.6)
	MeshKit.add_multi_wall_x(self, -68.0, -20.0, -6.0, 1.0, 4.0, 0.4, "concrete", [])
	MeshKit.add_multi_wall_z(self, -20.0, -68.0, -56.0, 1.0, 4.0, 0.4, "concrete", [])
	MeshKit.add_multi_wall_z(self, -6.0, -68.0, -56.0, 1.0, 4.0, 0.4, "concrete", [])
	MeshKit.add_box(self, Vector3(-13.0, 5.15, -62.0), Vector3(14.8, 0.3, 12.8), "roof", false)
	MeshKit.add_box(self, Vector3(-19.0, 1.5, -62.5), Vector3(1.0, 1.0, 3.6), "wood")
	MeshKit.add_box(self, Vector3(-19.2, 1.4, -59.0), Vector3(0.8, 0.8, 1.6), "metal_dark")
	MeshKit.add_box(self, Vector3(-8.4, 1.7, -66.0), Vector3(0.9, 1.4, 2.6), "metal")
	MeshKit.add_omni(self, Vector3(-13.0, 4.3, -62.0), Color(0.9, 0.95, 1.0), 1.0, 11.0)

	# ---- Harbor master office: x[2,13], z[-58,-52], height 3.6.
	MeshKit.add_multi_wall_x(self, -52.0, 2.0, 13.0, 1.0, 3.6, 0.4, "concrete", [[6.2, 7.8]], 2.6)
	MeshKit.add_multi_wall_x(self, -58.0, 2.0, 13.0, 1.0, 3.6, 0.4, "concrete", [])
	MeshKit.add_multi_wall_z(self, 2.0, -58.0, -52.0, 1.0, 3.6, 0.4, "concrete", [])
	MeshKit.add_multi_wall_z(self, 13.0, -58.0, -52.0, 1.0, 3.6, 0.4, "concrete", [])
	MeshKit.add_box(self, Vector3(7.5, 4.75, -55.0), Vector3(11.8, 0.3, 6.8), "roof", false)
	MeshKit.add_box(self, Vector3(6.4, 1.42, -55.6), Vector3(1.9, 0.85, 0.95), "wood")
	MeshKit.add_box(self, Vector3(9.4, 1.9, -53.0), Vector3(0.9, 1.8, 0.5), "metal")
	MeshKit.add_box(self, Vector3(11.8, 1.6, -56.8), Vector3(1.0, 1.2, 1.6), "metal_dark")
	MeshKit.add_omni(self, Vector3(7.5, 4.1, -55.0), Color(1.0, 0.88, 0.68), 1.0, 9.5)

	# ---- Harbor doors.
	for d in WorldLayout.DOORS:
		if ["wh_a", "wh_b", "workshop", "office"].has(str(d["id"])):
			var door := Door.new()
			add_child(door)
			door.setup(d)

	# ---- Discovery stash under the far end of the pier.
	for dp in WorldLayout.DISCOVERY_POINTS:
		if str(dp["id"]) == "prep_oars":
			var board := DiscoveryPoint.new()
			add_child(board)
			board.setup(dp)
			MeshKit.add_box(self, Vector3(13.5, 1.45, -105.8), Vector3(1.5, 0.9, 1.5), "metal_dark")

	# ---- Fuel tanks.
	MeshKit.add_cylinder(self, Vector3(-40.0, 3.5, -53.0), 2.0, 5.0, "fuel_tank")
	MeshKit.add_cylinder(self, Vector3(-35.5, 3.5, -53.0), 2.0, 5.0, "fuel_tank")
	MeshKit.add_box(self, Vector3(-37.8, 1.25, -51.2), Vector3(5.0, 0.2, 0.2), "rust", false)
	MeshKit.add_box(self, Vector3(-37.8, 5.0, -51.4), Vector3(0.16, 3.2, 0.16), "metal_dark", false)
	MeshKit.add_omni(self, Vector3(-37.8, 5.4, -51.0), Color(1.0, 0.7, 0.45), 0.9, 10.0)

	# ---- Fuel pier: deck top at y = 1.0, x[-12,16], z[-108,-84].
	MeshKit.add_box(self, Vector3(2.0, 0.65, -96.0), Vector3(28.0, 0.7, 24.0), "wood")
	for px in [-11.4, -5.0, 2.0, 9.0, 15.4]:
		for pz in [-84.6, -90.0, -96.0, -102.0, -107.4]:
			MeshKit.add_cylinder(self, Vector3(px, -0.4, pz), 0.32, 2.8, "wood", false, Vector3.ZERO, false)
	# Pier bollard where the boat chain is tied.
	MeshKit.add_cylinder(self, Vector3(2.0, 1.25, -107.7), 0.2, 0.5, "metal_dark", false, Vector3.ZERO, false)
	MeshKit.add_omni(self, Vector3(2.0, 4.4, -105.5), Color(1.0, 0.82, 0.55), 1.1, 13.0)

	# ---- Sea rocks.
	for r in WorldLayout.ROCKS:
		var rx: float = r[0]
		var rz: float = r[1]
		var rad: float = r[2]
		var h: float = r[3]
		MeshKit.add_cylinder(self, Vector3(rx, h * 0.35, rz), rad, h, "rock", false, Vector3(0, 0, 0.08), Settings.graphics_quality() > 0)
		MeshKit.add_sphere(self, Vector3(rx, h * 0.85, rz), rad * 0.62, "rock", false, Settings.graphics_quality() > 0)
