class_name Searchlight
extends Node3D
## Rotating watchtower searchlight. Illuminating a player makes him easier to spot.
## Also reacts to the alarm level (faster sweeps) and power outages (off).

var base_yaw: float = 0.0
var amp: float = 35.0
var speed: float = 0.4
var phase: float = 0.0
var pitch_deg: float = -32.0
var spot: SpotLight3D
var power_on: bool = true
var _t: float = 0.0


func setup(mount_pos: Vector3, p_base_yaw: float, p_amp: float, p_speed: float, p_phase: float, p_pitch: float) -> void:
	position = mount_pos
	base_yaw = p_base_yaw
	amp = p_amp
	speed = p_speed
	phase = p_phase
	pitch_deg = p_pitch
	add_to_group("searchlights")
	var gq := Settings.graphics_quality()
	# Housing
	MeshKit.add_box(self, Vector3(0, 0.3, 0), Vector3(0.55, 0.42, 0.62), "metal_dark", false, 0.0, false)
	MeshKit.add_cylinder(self, Vector3(0, 0.05, 0), 0.12, 0.5, "metal", false, Vector3.ZERO, false)
	spot = SpotLight3D.new()
	spot.name = "Beam"
	spot.position = Vector3(0, 0.3, 0)
	spot.rotation.x = deg_to_rad(pitch_deg)
	spot.spot_range = [20.0, 28.0, 36.0][gq]
	spot.spot_angle = 15.0
	spot.spot_attenuation = 0.9
	spot.light_energy = 5.5
	spot.light_color = Color(1.0, 0.93, 0.74)
	spot.light_specular = 0.25
	spot.shadow_enabled = Settings.shadow_quality() >= 2
	add_child(spot)
	MeshKit.add_sphere(spot, Vector3(0, 0, -0.36), 0.15, "lamp", false, false)


func _process(delta: float) -> void:
	_t += delta
	var mult := 1.0
	var game = get_tree().get_first_node_in_group("game_world")
	if game != null and game.alarm != null:
		mult = game.alarm.searchlight_factor()
	rotation.y = deg_to_rad(base_yaw + sin(_t * speed * mult + phase) * amp)


func set_power(on: bool) -> void:
	power_on = on
	if spot != null:
		spot.visible = on


## True if the world position `pos` is currently inside this searchlight's cone.
func is_illuminating(pos: Vector3) -> bool:
	if not power_on or spot == null:
		return false
	var origin := spot.global_position
	var fwd := (-spot.global_transform.basis.z).normalized()
	var to := (pos + Vector3(0, 1.1, 0)) - origin
	var dist := to.length()
	if dist > spot.spot_range or dist < 0.5:
		return false
	var ang := rad_to_deg(acos(clampf(fwd.dot(to / dist), -1.0, 1.0)))
	return ang <= spot.spot_angle + 1.5
