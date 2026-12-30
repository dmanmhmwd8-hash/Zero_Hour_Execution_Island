extends Node3D
## Mainland shore and the distant lighthouse that marks the escape route.

var _beam: Node3D
var _t: float = 0.0


func _ready() -> void:
	var p := WorldLayout.LIGHTHOUSE_POS
	position = p
	# Mainland land mass (top at y = 1.0).
	MeshKit.add_box(self, Vector3(-70.0, 0.5, -665.0), Vector3(220.0, 1.0, 110.0), "sand")
	MeshKit.add_box(self, Vector3(-70.0, 1.6, -680.0), Vector3(200.0, 2.2, 60.0), "ground")
	# A few dark dunes / rocks for a readable silhouette.
	for i in 6:
		MeshKit.add_sphere(self, Vector3(-150.0 + i * 34.0, 2.6, -612.0 - (i % 3) * 7.0), 4.0 + (i % 3), "rock", false, false)
	# Lighthouse tower.
	MeshKit.add_cylinder(self, Vector3(0, 8.0, 0), 3.6, 14.0, "white", false, Vector3.ZERO, false)
	MeshKit.add_cylinder(self, Vector3(0, 17.5, 0), 3.2, 5.0, "lighthouse_red", false, Vector3.ZERO, false)
	MeshKit.add_cylinder(self, Vector3(0, 20.15, 0), 4.0, 0.4, "metal_dark", false, Vector3.ZERO, false)
	MeshKit.add_cylinder(self, Vector3(0, 21.5, 0), 1.9, 2.4, "beacon", false, Vector3.ZERO, false)
	MeshKit.add_cylinder(self, Vector3(0, 23.2, 0), 2.5, 1.6, "lighthouse_red", false, Vector3.ZERO, false)
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.15
	cone.bottom_radius = 2.5
	cone.height = 1.8
	cone.radial_segments = 10
	roof.mesh = cone
	roof.material_override = MeshKit.mat("metal_dark")
	roof.position = Vector3(0, 24.6, 0)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(roof)
	# Small keeper house.
	MeshKit.add_box(self, Vector3(6.0, 2.6, 2.0), Vector3(6.0, 3.2, 5.0), "white", false)
	MeshKit.add_box(self, Vector3(6.0, 4.35, 2.0), Vector3(6.6, 0.3, 5.6), "roof", false, 0.0, false)
	# Rotating light beam (emissive bars, cheap on mobile).
	_beam = Node3D.new()
	_beam.position = Vector3(0, 21.5, 0)
	add_child(_beam)
	MeshKit.add_box(_beam, Vector3(18.0, 0, 0), Vector3(36.0, 0.5, 1.3), "beacon", false, 0.0, false)
	MeshKit.add_box(_beam, Vector3(-18.0, 0, 0), Vector3(36.0, 0.5, 1.3), "beacon", false, 0.0, false)
	MeshKit.add_omni(self, Vector3(0, 22.0, 0), Color(1.0, 0.88, 0.6), 2.2, 46.0)
	# Small arrival dock light to mark the safe shore.
	MeshKit.add_box(self, Vector3(-4.0, 2.0, 36.0), Vector3(0.3, 2.0, 0.3), "metal_dark", false, 0.0, false)
	MeshKit.add_sphere(self, Vector3(-4.0, 3.2, 36.0), 0.4, "beacon", false, false)
	MeshKit.add_omni(self, Vector3(-4.0, 3.2, 36.0), Color(1.0, 0.85, 0.55), 1.6, 26.0)


func _process(delta: float) -> void:
	_t += delta
	if _beam != null:
		_beam.rotation.y = _t * 0.55
