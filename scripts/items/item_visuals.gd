class_name ItemVisuals
extends RefCounted
## Builds small low-poly meshes for items (world pickups and the item carried in hand).

static func build(parent: Node3D, item_id: String, scale_mult: float = 1.0) -> void:
	match item_id:
		"bolt_cutters":
			MeshKit.add_box(parent, Vector3(-0.12, 0.12, 0), Vector3(0.07, 0.42, 0.09), "red", false, 18.0)
			MeshKit.add_box(parent, Vector3(0.12, 0.12, 0), Vector3(0.07, 0.42, 0.09), "red", false, -18.0)
			MeshKit.add_box(parent, Vector3(0.0, 0.3, 0), Vector3(0.16, 0.12, 0.1), "metal", false)
		"fuel_canister":
			MeshKit.add_box(parent, Vector3(0, 0.2, 0), Vector3(0.3, 0.42, 0.2), "red", false)
			MeshKit.add_box(parent, Vector3(0.05, 0.44, 0), Vector3(0.09, 0.08, 0.09), "metal_dark", false)
			MeshKit.add_box(parent, Vector3(-0.06, 0.44, 0), Vector3(0.14, 0.05, 0.06), "metal_dark", false)
		"oars_and_jackets":
			MeshKit.add_box(parent, Vector3(-0.16, 0.08, 0), Vector3(0.22, 0.2, 0.42), "orange", false)
			MeshKit.add_box(parent, Vector3(0.16, 0.08, 0), Vector3(0.22, 0.2, 0.42), "orange", false)
			MeshKit.add_box(parent, Vector3(0, 0.06, -0.38), Vector3(0.05, 0.05, 0.9), "wood", false, 8.0)
		"boat_key":
			MeshKit.add_box(parent, Vector3(0, 0.04, 0), Vector3(0.16, 0.04, 0.05), "yellow", false)
			MeshKit.add_box(parent, Vector3(0.1, 0.05, 0.03), Vector3(0.06, 0.06, 0.06), "metal", false)
		"access_card":
			MeshKit.add_box(parent, Vector3(0, 0.02, 0), Vector3(0.24, 0.02, 0.16), "container_blue", false)
			MeshKit.add_box(parent, Vector3(0, 0.035, 0), Vector3(0.08, 0.01, 0.1), "white", false)
		"iron_rod":
			MeshKit.add_box(parent, Vector3(0, 0.02, 0), Vector3(0.5, 0.04, 0.04), "metal", false, 25.0)
		"stone":
			MeshKit.add_sphere(parent, Vector3(0, 0.1, 0), 0.12, "rock", false)
		_:
			MeshKit.add_box(parent, Vector3(0, 0.15, 0), Vector3(0.3, 0.3, 0.3), "wood", false)
	if absf(scale_mult - 1.0) > 0.001:
		parent.scale = Vector3.ONE * scale_mult
