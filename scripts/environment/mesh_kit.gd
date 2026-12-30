class_name MeshKit
extends RefCounted
## Low-poly geometry and material helpers. Everything in the world is built from
## Godot primitive meshes so the project ships no binary 3D model files.

static var _materials: Dictionary = {}

const MATERIAL_DEFS := {
	"concrete": [Color(0.42, 0.43, 0.45), 0.95, 0.0],
	"concrete_dark": [Color(0.24, 0.25, 0.28), 0.95, 0.0],
	"cell_wall": [Color(0.5, 0.47, 0.41), 0.95, 0.0],
	"prison_outer": [Color(0.3, 0.31, 0.34), 0.95, 0.0],
	"floor": [Color(0.32, 0.33, 0.35), 0.9, 0.0],
	"metal": [Color(0.36, 0.4, 0.45), 0.5, 0.6],
	"metal_dark": [Color(0.17, 0.19, 0.23), 0.55, 0.5],
	"door": [Color(0.33, 0.42, 0.5), 0.45, 0.55],
	"door_rust": [Color(0.42, 0.28, 0.2), 0.7, 0.4],
	"rust": [Color(0.42, 0.26, 0.16), 0.85, 0.2],
	"container_red": [Color(0.48, 0.16, 0.12), 0.8, 0.2],
	"container_blue": [Color(0.13, 0.3, 0.45), 0.8, 0.2],
	"container_green": [Color(0.16, 0.36, 0.24), 0.8, 0.2],
	"container_yellow": [Color(0.55, 0.45, 0.12), 0.8, 0.2],
	"truck": [Color(0.22, 0.28, 0.2), 0.7, 0.2],
	"wood": [Color(0.42, 0.3, 0.18), 0.9, 0.0],
	"crate": [Color(0.48, 0.36, 0.2), 0.9, 0.0],
	"ground": [Color(0.15, 0.16, 0.14), 0.98, 0.0],
	"sand": [Color(0.33, 0.3, 0.22), 0.98, 0.0],
	"rock": [Color(0.2, 0.21, 0.23), 0.95, 0.0],
	"roof": [Color(0.18, 0.2, 0.24), 0.8, 0.3],
	"tower": [Color(0.3, 0.32, 0.33), 0.9, 0.1],
	"fuel_tank": [Color(0.72, 0.72, 0.68), 0.6, 0.3],
	"orange": [Color(0.85, 0.42, 0.1), 0.75, 0.0],
	"white": [Color(0.85, 0.86, 0.88), 0.8, 0.0],
	"red": [Color(0.7, 0.14, 0.12), 0.7, 0.0],
	"yellow": [Color(0.88, 0.72, 0.15), 0.6, 0.2],
	"lighthouse_red": [Color(0.72, 0.14, 0.12), 0.7, 0.0],
	"rubber": [Color(0.14, 0.15, 0.16), 0.9, 0.0],
	"rhib": [Color(0.62, 0.31, 0.15), 0.7, 0.0],
	"rhib_hull": [Color(0.3, 0.32, 0.35), 0.6, 0.3],
	"glass_dark": [Color(0.08, 0.12, 0.16), 0.2, 0.6],
	"chain": [Color(0.55, 0.57, 0.6), 0.4, 0.8],
	"lamp": [Color(1.0, 0.86, 0.58), 0.4, 0.0],
	"red_lamp": [Color(1.0, 0.2, 0.15), 0.4, 0.0],
	"beacon": [Color(1.0, 0.9, 0.6), 0.3, 0.0],
	"bed": [Color(0.5, 0.52, 0.56), 0.9, 0.0],
	"poster": [Color(0.86, 0.82, 0.68), 0.9, 0.0],
}

const EMISSIVE := {
	"lamp": [Color(1.0, 0.82, 0.5), 2.2],
	"red_lamp": [Color(1.0, 0.18, 0.12), 2.0],
	"beacon": [Color(1.0, 0.88, 0.55), 5.0],
}


static func mat(mat_name: String) -> StandardMaterial3D:
	if _materials.has(mat_name):
		return _materials[mat_name]
	var def: Array = MATERIAL_DEFS.get(mat_name, MATERIAL_DEFS["concrete"])
	var m := StandardMaterial3D.new()
	var c: Color = def[0]
	m.albedo_color = c
	m.roughness = float(def[1])
	m.metallic = float(def[2])
	m.metallic_specular = 0.35
	if EMISSIVE.has(mat_name):
		var e: Array = EMISSIVE[mat_name]
		m.emission_enabled = true
		m.emission = e[0]
		m.emission_energy_multiplier = float(e[1])
	_materials[mat_name] = m
	return m


## Adds a box. Returns the collision body when `collide` is true, else the mesh instance.
static func add_box(parent: Node, center: Vector3, size: Vector3, mat_name: String, collide: bool = true, rot_y: float = 0.0, shadow: bool = true) -> Node3D:
	if size.x <= 0.0 or size.y <= 0.0 or size.z <= 0.0:
		push_warning("MeshKit.add_box: حجم غير صالح")
		return null
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(mat_name)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not collide:
		mi.position = center
		mi.rotation.y = deg_to_rad(rot_y)
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	body.add_child(mi)
	body.position = center
	body.rotation.y = deg_to_rad(rot_y)
	parent.add_child(body)
	return body


## Adds a vertical cylinder. If collide, uses a matching CylinderShape3D.
static func add_cylinder(parent: Node, center: Vector3, radius: float, height: float, mat_name: String, collide: bool = true, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> Node3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 2
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(mat_name)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not collide:
		mi.position = center
		mi.rotation = rot
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	shape.shape = cs
	body.add_child(shape)
	body.add_child(mi)
	body.position = center
	body.rotation = rot
	parent.add_child(body)
	return body


static func add_sphere(parent: Node, center: Vector3, radius: float, mat_name: String, collide: bool = false, shadow: bool = true) -> Node3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(mat_name)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not collide:
		mi.position = center
		parent.add_child(mi)
		return mi
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var ss := SphereShape3D.new()
	ss.radius = radius
	shape.shape = ss
	body.add_child(shape)
	body.add_child(mi)
	body.position = center
	parent.add_child(body)
	return body


static func add_omni(parent: Node, pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	parent.add_child(l)
	return l


## Wall along z with any number of openings. openings = [[z0, z1], ...] sorted ascending.
static func add_multi_wall_z(parent: Node, x: float, z0: float, z1: float, y0: float, height: float, thick: float, mat_name: String, openings: Array, door_height: float = 2.6) -> void:
	var cur := z0
	for op in openings:
		var a: float = op[0]
		var b: float = op[1]
		if a > cur:
			add_box(parent, Vector3(x, y0 + height * 0.5, (cur + a) * 0.5), Vector3(thick, height, a - cur), mat_name)
		if door_height < height:
			add_box(parent, Vector3(x, y0 + door_height + (height - door_height) * 0.5, (a + b) * 0.5), Vector3(thick, height - door_height, b - a), mat_name)
		cur = b
	if cur < z1:
		add_box(parent, Vector3(x, y0 + height * 0.5, (cur + z1) * 0.5), Vector3(thick, height, z1 - cur), mat_name)


## Wall along x with any number of openings. openings = [[x0, x1], ...] sorted ascending.
static func add_multi_wall_x(parent: Node, z: float, x0: float, x1: float, y0: float, height: float, thick: float, mat_name: String, openings: Array, door_height: float = 2.6) -> void:
	var cur := x0
	for op in openings:
		var a: float = op[0]
		var b: float = op[1]
		if a > cur:
			add_box(parent, Vector3((cur + a) * 0.5, y0 + height * 0.5, z), Vector3(a - cur, height, thick), mat_name)
		if door_height < height:
			add_box(parent, Vector3((a + b) * 0.5, y0 + door_height + (height - door_height) * 0.5, z), Vector3(b - a, height - door_height, thick), mat_name)
		cur = b
	if cur < x1:
		add_box(parent, Vector3((cur + x1) * 0.5, y0 + height * 0.5, z), Vector3(x1 - cur, height, thick), mat_name)


## Wall with a door opening on the z axis: wall runs along z from z0 to z1 at x, opening
## between dz0 and dz1 (y from y0 to y0 + height). Automatically adds the lintel.
static func add_wall_z(parent: Node, x: float, z0: float, z1: float, y0: float, height: float, thick: float, mat_name: String, opening_z0: float = 1e9, opening_z1: float = -1e9, door_height: float = 2.6) -> void:
	if opening_z0 >= opening_z1:
		add_box(parent, Vector3(x, y0 + height * 0.5, (z0 + z1) * 0.5), Vector3(thick, height, z1 - z0), mat_name)
		return
	if opening_z0 > z0:
		add_box(parent, Vector3(x, y0 + height * 0.5, (z0 + opening_z0) * 0.5), Vector3(thick, height, opening_z0 - z0), mat_name)
	if opening_z1 < z1:
		add_box(parent, Vector3(x, y0 + height * 0.5, (opening_z1 + z1) * 0.5), Vector3(thick, height, z1 - opening_z1), mat_name)
	if door_height < height:
		add_box(parent, Vector3(x, y0 + door_height + (height - door_height) * 0.5, (opening_z0 + opening_z1) * 0.5), Vector3(thick, height - door_height, opening_z1 - opening_z0), mat_name)


## Wall with a door opening on the x axis.
static func add_wall_x(parent: Node, z: float, x0: float, x1: float, y0: float, height: float, thick: float, mat_name: String, opening_x0: float = 1e9, opening_x1: float = -1e9, door_height: float = 2.6) -> void:
	if opening_x0 >= opening_x1:
		add_box(parent, Vector3((x0 + x1) * 0.5, y0 + height * 0.5, z), Vector3(x1 - x0, height, thick), mat_name)
		return
	if opening_x0 > x0:
		add_box(parent, Vector3((x0 + opening_x0) * 0.5, y0 + height * 0.5, z), Vector3(opening_x0 - x0, height, thick), mat_name)
	if opening_x1 < x1:
		add_box(parent, Vector3((opening_x1 + x1) * 0.5, y0 + height * 0.5, z), Vector3(x1 - opening_x1, height, thick), mat_name)
	if door_height < height:
		add_box(parent, Vector3((opening_x0 + opening_x1) * 0.5, y0 + door_height + (height - door_height) * 0.5, z), Vector3(opening_x1 - opening_x0, height - door_height, thick), mat_name)
