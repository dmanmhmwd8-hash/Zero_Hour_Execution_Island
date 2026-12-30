extends Node3D
## Builds the military prison block: four cells, central corridor, guard room,
## storage room, metal doors and discovery boards. Runs identically on every peer.

const Y0 := 1.0
const WALL_H := 4.0
const DOOR_H := 2.6
const PRISON_DOORS := ["cell1", "cell2", "cell3", "cell4", "storage", "guard_room", "gate", "alt_hatch"]

var _built: bool = false


func _ready() -> void:
	if _built:
		return
	_built = true
	_build()


func _build() -> void:
	# Floor slab and roof.
	MeshKit.add_box(self, Vector3(-10.0, 0.75, 40.0), Vector3(28.0, 0.5, 32.0), "floor")
	MeshKit.add_box(self, Vector3(-10.0, 5.15, 40.0), Vector3(28.8, 0.3, 32.8), "roof", false)

	# Outer walls.
	MeshKit.add_multi_wall_z(self, -23.8, 24.0, 56.0, Y0, WALL_H, 0.4, "prison_outer", [])
	MeshKit.add_multi_wall_z(self, 3.8, 24.0, 56.0, Y0, WALL_H, 0.4, "prison_outer", [])
	MeshKit.add_multi_wall_x(self, 55.8, -24.0, 4.0, Y0, WALL_H, 0.4, "prison_outer", [])
	# North wall (faces the courtyard): alt hatch opening x[-21,-19] and gate x[-11,-9].
	MeshKit.add_multi_wall_x(self, 24.2, -24.0, 4.0, Y0, WALL_H, 0.4, "prison_outer", [[-21.0, -19.0], [-11.0, -9.0]], 2.4)
	MeshKit.add_box(self, Vector3(-10.0, 4.5, 24.2), Vector3(2.0, 1.0, 0.4), "prison_outer")

	# Corridor walls with cell / room doors.
	var west_openings := [[27.2, 28.8], [36.7, 38.3], [48.7, 50.3]]
	var east_openings := [[27.2, 28.8], [36.7, 38.3], [48.7, 50.3]]
	MeshKit.add_multi_wall_z(self, -12.2, 24.4, 55.6, Y0, WALL_H, 0.4, "cell_wall", west_openings, DOOR_H)
	MeshKit.add_multi_wall_z(self, -7.8, 24.4, 55.6, Y0, WALL_H, 0.4, "cell_wall", east_openings, DOOR_H)
	# Partitions between storage/cell2/cell1 and guard room/cell4/cell3.
	MeshKit.add_multi_wall_x(self, 31.8, -23.8, -12.2, Y0, WALL_H, 0.4, "cell_wall", [])
	MeshKit.add_multi_wall_x(self, 43.2, -23.8, -12.2, Y0, WALL_H, 0.4, "cell_wall", [])
	MeshKit.add_multi_wall_x(self, 31.8, -7.8, 3.8, Y0, WALL_H, 0.4, "cell_wall", [])
	MeshKit.add_multi_wall_x(self, 43.2, -7.8, 3.8, Y0, WALL_H, 0.4, "cell_wall", [])

	# ---- Cells (west: cell1 north, cell2 south; east: cell3 north, cell4 south).
	_build_cell(Vector3(-22.9, 1.25, 51.5), true, Vector3(-23.2, 1.3, 44.4), Vector3(-18.0, 4.5, 49.5))
	_build_cell(Vector3(-22.9, 1.25, 39.5), true, Vector3(-23.2, 1.3, 32.8), Vector3(-18.0, 4.5, 37.5))
	_build_cell(Vector3(2.9, 1.25, 51.5), false, Vector3(3.2, 1.3, 44.4), Vector3(-2.0, 4.5, 49.5))
	_build_cell(Vector3(2.9, 1.25, 39.5), false, Vector3(3.2, 1.3, 32.8), Vector3(-2.0, 4.5, 37.5))
	# Wall scratches / cell numbers as small plates above each cell door.
	for d in WorldLayout.DOORS:
		if str(d["id"]).begins_with("cell"):
			var hinge: Vector3 = d["hinge"]
			var plate_x: float = hinge.x + (0.22 if hinge.x < -10.0 else -0.22)
			MeshKit.add_box(self, Vector3(plate_x, 3.85, hinge.z + float(d["width"]) * 0.5), Vector3(0.06, 0.34, 0.6), "metal", false, 0.0, false)

	# ---- Guard room (east, z 24.4..31.6).
	MeshKit.add_box(self, Vector3(-5.0, 1.42, 28.2), Vector3(2.4, 0.85, 1.0), "wood")
	MeshKit.add_box(self, Vector3(-5.0, 1.3, 29.5), Vector3(0.5, 0.6, 0.5), "metal_dark")
	MeshKit.add_box(self, Vector3(3.0, 2.0, 25.3), Vector3(0.9, 2.0, 0.5), "metal")
	MeshKit.add_box(self, Vector3(-0.5, 1.6, 25.1), Vector3(0.7, 1.2, 0.36), "metal_dark", false)
	MeshKit.add_omni(self, Vector3(-2.0, 4.3, 28.0), Color(1.0, 0.9, 0.72), 0.95, 9.0)

	# ---- Storage room (west, z 24.4..31.6).
	MeshKit.add_box(self, Vector3(-22.9, 2.1, 30.4), Vector3(1.0, 2.2, 1.5), "metal")
	MeshKit.add_box(self, Vector3(-22.9, 2.1, 26.0), Vector3(1.0, 2.2, 1.4), "metal")
	MeshKit.add_box(self, Vector3(-16.4, 1.5, 30.6), Vector3(1.1, 1.0, 1.1), "crate")
	MeshKit.add_box(self, Vector3(-14.4, 1.4, 25.3), Vector3(0.9, 0.8, 0.9), "crate", true, 15.0)
	MeshKit.add_omni(self, Vector3(-18.0, 4.3, 28.0), Color(1.0, 0.88, 0.7), 0.8, 9.0)

	# ---- Corridor lights.
	for z in [29.0, 39.5, 49.0]:
		MeshKit.add_box(self, Vector3(-10.0, 4.86, z), Vector3(0.5, 0.08, 0.9), "lamp", false, 0.0, false)
		MeshKit.add_omni(self, Vector3(-10.0, 4.3, z), Color(1.0, 0.86, 0.66), 0.85, 9.5)

	# ---- Doors.
	for d in WorldLayout.DOORS:
		if PRISON_DOORS.has(str(d["id"])):
			var door := Door.new()
			add_child(door)
			door.setup(d)

	# ---- Discovery boards.
	for dp in WorldLayout.DISCOVERY_POINTS:
		if str(dp["id"]) == "patrol_knowledge" or str(dp["id"]) == "alternate_route":
			var board := DiscoveryPoint.new()
			add_child(board)
			board.setup(dp)


func _build_cell(bed_pos: Vector3, _west: bool, toilet_pos: Vector3, light_pos: Vector3) -> void:
	MeshKit.add_box(self, bed_pos, Vector3(0.95, 0.5, 2.0), "bed")
	MeshKit.add_box(self, bed_pos + Vector3(0, 0.36, 0.4), Vector3(0.7, 0.14, 0.5), "white", false)
	MeshKit.add_box(self, toilet_pos, Vector3(0.5, 0.65, 0.5), "white")
	MeshKit.add_box(self, Vector3(light_pos.x, 4.86, light_pos.z), Vector3(0.4, 0.08, 0.4), "lamp", false, 0.0, false)
	MeshKit.add_omni(self, light_pos, Color(1.0, 0.84, 0.62), 0.6, 8.0)
