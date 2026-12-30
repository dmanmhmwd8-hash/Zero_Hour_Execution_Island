class_name Ocean
extends Node3D
## Animated low-poly sea. The same wave function is used by the shader, the boat
## buoyancy and the camera shake, so everything stays consistent and cheap.

const WAVE_SHADER := """
shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
uniform float t = 0.0;
uniform vec3 deep_color : source_color = vec3(0.015, 0.05, 0.095);
uniform vec3 crest_color : source_color = vec3(0.07, 0.16, 0.24);
varying float v_h;

float wave(vec2 p, float tt) {
	return 0.34 * sin(p.x * 0.11 + tt * 1.05) + 0.22 * sin(p.y * 0.17 - tt * 1.35) + 0.14 * sin((p.x + p.y) * 0.27 + tt * 1.9);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = wave(w.xz, t);
	float dhdx = 0.34 * 0.11 * cos(w.x * 0.11 + t * 1.05) + 0.14 * 0.27 * cos((w.x + w.z) * 0.27 + t * 1.9);
	float dhdz = 0.22 * 0.17 * cos(w.z * 0.17 - t * 1.35) + 0.14 * 0.27 * cos((w.x + w.z) * 0.27 + t * 1.9);
	VERTEX.y += h;
	NORMAL = normalize(vec3(-dhdx * 2.2, 1.0, -dhdz * 2.2));
	v_h = h;
}

void fragment() {
	float crest = clamp(v_h * 1.1 + 0.45, 0.0, 1.0);
	ALBEDO = mix(deep_color, crest_color, crest);
	ROUGHNESS = 0.28;
	METALLIC = 0.15;
	SPECULAR = 0.55;
}
"""

static var _time_override: float = -1.0
var _t: float = 0.0
var _mat: ShaderMaterial


static func wave_height(x: float, z: float, t: float) -> float:
	return 0.34 * sin(x * 0.11 + t * 1.05) + 0.22 * sin(z * 0.17 - t * 1.35) + 0.14 * sin((x + z) * 0.27 + t * 1.9)


static func wave_slope(x: float, z: float, t: float) -> Vector2:
	var dhdx := 0.34 * 0.11 * cos(x * 0.11 + t * 1.05) + 0.14 * 0.27 * cos((x + z) * 0.27 + t * 1.9)
	var dhdz := 0.22 * 0.17 * cos(z * 0.17 - t * 1.35) + 0.14 * 0.27 * cos((x + z) * 0.27 + t * 1.9)
	return Vector2(dhdx, dhdz)


static func time_now() -> float:
	if _time_override >= 0.0:
		return _time_override
	return float(Time.get_ticks_msec()) / 1000.0


func _ready() -> void:
	var gq := Settings.graphics_quality()
	var plane := PlaneMesh.new()
	plane.size = Vector2(900.0, 900.0)
	var subdiv: int = [56, 76, 96][gq]
	plane.subdivide_width = subdiv
	plane.subdivide_depth = subdiv
	var sh := Shader.new()
	sh.code = WAVE_SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.name = "Sea"
	mi.mesh = plane
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0, -290)
	mi.extra_cull_margin = 4.0
	add_child(mi)
	_update_time()


func _process(delta: float) -> void:
	_t += delta
	_update_time()


func _update_time() -> void:
	if _mat != null:
		_mat.set_shader_parameter("t", time_now())
