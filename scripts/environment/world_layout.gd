class_name WorldLayout
extends RefCounted
## Single source of truth for map coordinates shared by builders, guards, layout
## validation and the boat. Coordinates: +x east, +z south, y up. Land top is y = 1.0.

const GROUND_Y := 1.0
const HARBOR_GATE_Z := -44.7
const PRISON_FOOTPRINT := Rect2(-24.0, 24.0, 28.0, 32.0)  # x, z, w, h

# Player slots -> cell spawn positions.
const CELL_SPAWNS: Array = [
	Vector3(-18.0, 1.06, 49.5),  # slot 0 : cell 1 (west-north)
	Vector3(-2.0, 1.06, 49.5),   # slot 1 : cell 3 (east-north)
	Vector3(-18.0, 1.06, 37.5),  # slot 2 : cell 2 (west-south)
	Vector3(-2.0, 1.06, 37.5),   # slot 3 : cell 4 (east-south)
]

## Doors. axis "z": panel extends +z from hinge (wall runs along z).
## axis "x": panel extends +x from hinge (wall runs along x).
const DOORS: Array = [
	{"id": "cell1", "title": "باب الزنزانة ١", "hinge": Vector3(-12.2, 1.0, 48.7), "axis": "z", "width": 1.6, "height": 2.6, "lock": "iron_rod", "day7_locked": true, "day7_only": false, "swing": 95.0},
	{"id": "cell2", "title": "باب الزنزانة ٢", "hinge": Vector3(-12.2, 1.0, 36.7), "axis": "z", "width": 1.6, "height": 2.6, "lock": "iron_rod", "day7_locked": true, "day7_only": false, "swing": 95.0},
	{"id": "cell3", "title": "باب الزنزانة ٣", "hinge": Vector3(-7.8, 1.0, 48.7), "axis": "z", "width": 1.6, "height": 2.6, "lock": "iron_rod", "day7_locked": true, "day7_only": false, "swing": -95.0},
	{"id": "cell4", "title": "باب الزنزانة ٤", "hinge": Vector3(-7.8, 1.0, 36.7), "axis": "z", "width": 1.6, "height": 2.6, "lock": "iron_rod", "day7_locked": true, "day7_only": false, "swing": -95.0},
	{"id": "storage", "title": "باب غرفة التخزين", "hinge": Vector3(-12.2, 1.0, 27.2), "axis": "z", "width": 1.6, "height": 2.6, "lock": "none", "day7_locked": false, "day7_only": false, "swing": -95.0},
	{"id": "guard_room", "title": "باب غرفة الحراس", "hinge": Vector3(-7.8, 1.0, 27.2), "axis": "z", "width": 1.6, "height": 2.6, "lock": "none", "day7_locked": false, "day7_only": false, "swing": 95.0},
	{"id": "gate", "title": "بوابة العنبر", "hinge": Vector3(-11.0, 1.0, 24.2), "axis": "x", "width": 2.0, "height": 3.0, "lock": "access_card", "day7_locked": true, "day7_only": false, "swing": 95.0},
	{"id": "alt_hatch", "title": "فتحة الصرف", "hinge": Vector3(-21.0, 1.0, 24.2), "axis": "x", "width": 2.0, "height": 2.4, "lock": "alt_route", "day7_locked": true, "day7_only": false, "swing": 95.0},
	{"id": "harbor_gate", "title": "بوابة الميناء", "hinge": Vector3(-3.0, 1.0, -44.2), "axis": "x", "width": 6.0, "height": 4.5, "lock": "harbor_gate", "day7_locked": true, "day7_only": false, "swing": 75.0},
	{"id": "control_room", "title": "باب غرفة التحكم", "hinge": Vector3(-30.7, 1.0, -5.8), "axis": "z", "width": 1.6, "height": 2.6, "lock": "none", "day7_locked": false, "day7_only": false, "swing": 95.0},
	{"id": "wh_a", "title": "باب مستودع الميناء الغربي", "hinge": Vector3(-26.2, 1.0, -72.0), "axis": "z", "width": 3.0, "height": 3.4, "lock": "none", "day7_locked": false, "day7_only": false, "swing": 95.0},
	{"id": "wh_b", "title": "باب مستودع الميناء الشرقي", "hinge": Vector3(3.8, 1.0, -71.0), "axis": "z", "width": 3.0, "height": 3.4, "lock": "none", "day7_locked": false, "day7_only": false, "swing": -95.0},
	{"id": "workshop", "title": "باب ورشة الصيانة", "hinge": Vector3(-14.2, 1.0, -56.2), "axis": "x", "width": 1.6, "height": 2.6, "lock": "none", "day7_locked": false, "day7_only": false, "swing": 95.0},
	{"id": "office", "title": "باب مكتب قائد الميناء", "hinge": Vector3(6.2, 1.0, -52.2), "axis": "x", "width": 1.6, "height": 2.6, "lock": "none", "day7_locked": false, "day7_only": false, "swing": 95.0},
]

## Discovery points (wall boards, posters, hidden stashes).
const DISCOVERY_POINTS: Array = [
	{"id": "patrol_knowledge", "pos": Vector3(-7.35, 1.75, 25.7), "normal": Vector3(1, 0, 0), "size": Vector3(0.1, 1.1, 1.5), "label": "جدول الدوريات"},
	{"id": "security_codes", "pos": Vector3(-42.2, 1.75, -7.6), "normal": Vector3(1, 0, 0), "size": Vector3(0.1, 1.1, 1.3), "label": "رموز البوابة"},
	{"id": "alternate_route", "pos": Vector3(-23.45, 1.75, 27.2), "normal": Vector3(1, 0, 0), "size": Vector3(0.1, 1.1, 1.4), "label": "مخطط الصرف"},
	{"id": "prep_oars", "pos": Vector3(13.5, 1.3, -105.8), "normal": Vector3(0, 1, 0), "size": Vector3(1.4, 0.8, 1.4), "label": "صندوق معدات النجاة"},
]

const CONTROL_PANEL_POS := Vector3(-42.15, 1.45, -2.6)
## Iron rods hidden in each cell (one per slot spawn).
const ROD_SPOTS: Array = [
	Vector3(-20.0, 1.0, 51.0), Vector3(-4.5, 1.0, 51.0), Vector3(-20.0, 1.0, 34.5), Vector3(-4.5, 1.0, 34.5),
]
const ACC_CARD_SPOT := Vector3(-5.0, 1.86, 28.2)
const STONE_SPOTS: Array = [
	Vector3(-17.0, 1.0, 7.5), Vector3(7.2, 1.0, 8.6), Vector3(-27.5, 1.0, -13.2), Vector3(11.0, 1.0, -60.5),
]
const PIER_RECT := Rect2(-12.0, -108.0, 28.0, 24.0)  # x, z, w, h
const BOAT_DOCK_POS := Vector3(2.0, 0.0, -111.2)
const LIGHTHOUSE_POS := Vector3(-60.0, 1.0, -630.0)
const ARRIVAL_RADIUS := 48.0

## Sea rocks: [x, z, radius, height]
const ROCKS: Array = [
	[-8.0, -140.0, 4.0, 5.0], [9.0, -150.0, 3.5, 4.0], [22.0, -175.0, 5.0, 6.0], [-20.0, -186.0, 4.5, 5.0],
	[3.0, -205.0, 4.0, 6.0], [14.0, -228.0, 5.0, 5.5], [-14.0, -242.0, 3.5, 4.5], [-32.0, -262.0, 6.0, 7.0],
	[26.0, -270.0, 4.5, 5.0], [6.0, -292.0, 4.0, 6.0], [-10.0, -318.0, 5.0, 6.5], [20.0, -332.0, 4.0, 5.0],
	[-26.0, -352.0, 5.5, 6.0], [2.0, -368.0, 4.5, 5.5], [34.0, -385.0, 5.0, 6.0], [-14.0, -402.0, 4.0, 5.0],
	[12.0, -420.0, 5.0, 6.5], [-38.0, -438.0, 6.0, 7.0], [24.0, -455.0, 4.5, 5.5], [-4.0, -472.0, 4.0, 6.0],
	[18.0, -495.0, 5.0, 6.0], [-22.0, -515.0, 4.5, 5.5], [-42.0, -540.0, 5.0, 6.5], [36.0, -548.0, 5.0, 6.0],
	[-8.0, -565.0, 4.5, 6.0], [-66.0, -572.0, 5.0, 6.0],
]

## Guard patrol routes (y is ignored, guards walk on y = 1.0).
const PATROLS: Array = [
	{"id": "corridor", "route": [Vector3(-10.0, 1.0, 53.0), Vector3(-10.0, 1.0, 28.0)], "pingpong": true, "speed": 2.1},
	{"id": "south", "route": [Vector3(-22.0, 1.0, 16.0), Vector3(2.0, 1.0, 19.0), Vector3(16.0, 1.0, 14.0), Vector3(17.0, 1.0, -2.0), Vector3(6.0, 1.0, -12.0), Vector3(-12.0, 1.0, -15.0), Vector3(-27.0, 1.0, -14.0), Vector3(-27.0, 1.0, 8.0)], "pingpong": false, "speed": 2.6},
	{"id": "north", "route": [Vector3(-20.0, 1.0, -22.0), Vector3(6.0, 1.0, -22.0), Vector3(16.0, 1.0, -20.0), Vector3(18.0, 1.0, -34.0), Vector3(4.0, 1.0, -38.0), Vector3(-16.0, 1.0, -36.0), Vector3(-24.0, 1.0, -28.0)], "pingpong": false, "speed": 2.7},
	{"id": "harbor", "route": [Vector3(-4.0, 1.0, -48.0), Vector3(-26.0, 1.0, -49.0), Vector3(-26.0, 1.0, -59.0), Vector3(-4.0, 1.0, -60.0), Vector3(0.0, 1.0, -48.0)], "pingpong": false, "speed": 2.5},
]

## Courtyard obstacles: [x, z, size_x, size_y, size_z, material, rot_y_deg]
const COURTYARD_BOXES: Array = [
	[11.0, 4.0, 2.6, 2.6, 6.0, "container_blue", 0.0],
	[-6.0, 15.0, 6.0, 2.6, 2.6, "container_red", 0.0],
	[-34.0, 4.0, 2.6, 2.6, 6.0, "container_green", 0.0],
	[8.0, -30.0, 2.6, 2.6, 6.0, "container_yellow", 0.0],
	[-14.0, 8.0, 2.5, 2.4, 5.8, "truck", 0.0],
	[-10.0, -34.0, 5.8, 2.4, 2.5, "truck", 0.0],
	[-36.0, -32.0, 12.0, 4.5, 9.0, "concrete_dark", 0.0],
	[-18.0, 8.0, 1.2, 1.2, 1.2, "crate", 0.0],
	[-17.0, 6.2, 1.2, 1.2, 1.2, "crate", 12.0],
	[-18.1, 8.0, 1.0, 1.0, 1.0, "crate", 0.0],
	[4.0, 8.0, 1.2, 1.2, 1.2, "crate", 0.0],
	[5.2, 9.0, 1.0, 1.0, 1.0, "crate", 0.0],
	[8.5, 9.5, 1.2, 1.2, 1.2, "crate", 0.0],
	[8.2, -8.0, 1.2, 1.2, 1.2, "crate", 0.0],
	[12.0, -18.0, 1.2, 1.2, 1.2, "crate", 0.0],
	[-2.0, -28.0, 1.3, 1.3, 1.3, "crate", 0.0],
	[-30.0, 12.0, 1.2, 1.2, 1.2, "crate", 0.0],
	[-8.0, 0.0, 1.2, 1.2, 1.2, "crate", 0.0],
	[-7.0, 0.9, 1.0, 1.0, 1.0, "crate", 0.0],
	[18.0, 8.0, 1.4, 1.4, 1.4, "crate", 0.0],
]

## Watchtowers: [x, z]. Searchlights sit on top of each tower.
const TOWERS: Array = [[-40.0, 20.0], [20.0, 20.0], [-40.0, -40.0], [20.0, -40.0]]
## Searchlights: mount pos, base yaw (deg), sweep amp (deg), speed, phase, pitch (deg)
const SEARCHLIGHTS: Array = [
	[Vector3(-40.0, 11.0, 20.0), -130.0, 38.0, 0.42, 0.0, -32.0],
	[Vector3(20.0, 11.0, 20.0), 130.0, 38.0, 0.36, 1.4, -32.0],
	[Vector3(-40.0, 11.0, -40.0), -42.0, 34.0, 0.33, 2.6, -30.0],
	[Vector3(20.0, 11.0, -40.0), -138.0, 34.0, 0.39, 3.7, -30.0],
]

## Courtyard lamp posts: [x, z]
const LAMPS: Array = [
	[-24.0, 21.0], [0.0, 22.0], [14.0, 21.0], [19.0, 2.0], [4.0, -16.0], [-22.0, -12.0], [-14.0, -42.0], [8.0, -42.0],
	[-4.0, -48.0], [-22.0, -62.0], [14.0, -62.0], [-12.0, -86.0], [14.0, -86.0],
]

# Harbor interior rectangles: [x0, z0, x1, z1] used for roof lights.
const HARBOR_WAREHOUSE_A := [-42.0, -80.0, -26.0, -62.0]
const HARBOR_WAREHOUSE_B := [4.0, -78.0, 24.0, -60.0]
const HARBOR_WORKSHOP := [-20.0, -68.0, -6.0, -56.0]
const HARBOR_OFFICE := [2.0, -58.0, 13.0, -52.0]
const CONTROL_ROOM := [-42.5, -10.0, -30.5, 0.0]

## Boat station seat positions in boat-local space (forward = -z).
const SEATS := {
	"driver": Vector3(0.0, 0.75, 1.0),
	"navigator": Vector3(0.55, 0.6, 1.95),
	"mechanic": Vector3(0.0, 0.7, 3.05),
	"bailer": Vector3(0.0, 0.6, -0.35),
}
const STATION_NAMES := {
	"driver": "السائق", "navigator": "الملاح", "mechanic": "الميكانيكي", "bailer": "المنقذ ومفرّغ المياه",
}
const STATION_KEYS: Array = ["driver", "navigator", "mechanic", "bailer"]
## Where a player leaving the boat reappears (on the pier).
const PIER_DISEMBARK := Vector3(2.0, 1.06, -106.0)
const PIER_EDGE_Z := -107.6

## Socket points on the boat where newly installed equipment appears (boat-local).
const BOAT_GEAR_POINTS := {
	"oars": [Vector3(-0.95, 0.55, 0.2), Vector3(0.95, 0.55, 0.2)],
	"jackets": [Vector3(-0.8, 0.75, 1.35), Vector3(0.8, 0.75, 1.35), Vector3(-0.8, 0.75, 2.3), Vector3(0.8, 0.75, 2.3)],
	"fuel_cans": [Vector3(-0.85, 0.62, 2.9), Vector3(0.85, 0.62, 2.9)],
}


static func is_inside_prison(pos: Vector3) -> bool:
	return pos.x > -24.0 and pos.x < 4.0 and pos.z > 24.2 and pos.z < 56.0


static func in_pier_rect(pos: Vector3) -> bool:
	return pos.x > PIER_RECT.position.x - 0.5 and pos.x < PIER_RECT.position.x + PIER_RECT.size.x + 0.5 \
		and pos.z > PIER_RECT.position.y - 0.5 and pos.z < PIER_RECT.position.y + PIER_RECT.size.y + 0.5


static func nearest_rock(x: float, z: float, margin: float = 0.0) -> float:
	var best := 9999.0
	for r in ROCKS:
		var d := Vector2(x - float(r[0]), z - float(r[1])).length() - float(r[2]) - margin
		best = minf(best, d)
	return best
