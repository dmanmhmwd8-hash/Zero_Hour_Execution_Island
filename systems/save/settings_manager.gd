extends Node
## Settings autoload: loads, applies and saves player settings and input actions.
## Tuned for Android (touch) with an optional keyboard fallback for desktop testing.

signal settings_changed

const CONFIG_PATH := "user://settings.cfg"
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)
]
const RESOLUTION_LABELS: Array[String] = ["١٢٨٠ × ٧٢٠", "١٦٠٠ × ٩٠٠", "١٩٢٠ × ١٠٨٠", "٢٥٦٠ × ١٤٤٠"]
const QUALITY_LABELS: Array[String] = ["منخفضة", "متوسطة", "عالية"]
const DIFFICULTY_NAMES: Array[String] = ["عادي", "صعب", "هاردكور"]

const DEFAULTS := {
	"master_volume": 0.9,
	"music_volume": 0.6,
	"sfx_volume": 0.85,
	"ambience_volume": 0.7,
	"touch_sensitivity": 0.32,
	"button_scale": 1.0,
	"fov": 80.0,
	"head_bob": true,
	"invert_y": false,
	"fullscreen": false,
	"vsync": true,
	"resolution": 2,
	"graphics_quality": 1,
	"shadow_quality": 1,
	"effects_quality": 1,
	"difficulty": 2,
	"player_name": "سجين",
}

var values: Dictionary = {}


func _ready() -> void:
	values = DEFAULTS.duplicate(true)
	_setup_input_map()
	load_settings()
	apply_all()


func _setup_input_map() -> void:
	# Keyboard fallback. The game is designed for touch (see ui/touch/touch_controls.gd).
	_add_action("move_forward", [KEY_W, KEY_UP])
	_add_action("move_back", [KEY_S, KEY_DOWN])
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("run", [KEY_SHIFT])
	_add_action("crouch", [KEY_CTRL, KEY_C])
	_add_action("jump", [KEY_SPACE])
	_add_action("interact", [KEY_E])
	_add_action("drop_item", [KEY_G])
	_add_action("use_item", [KEY_T])
	_add_action("binocular", [KEY_F])
	_add_action("leave_station", [KEY_Q])
	_add_action("pause", [KEY_ESCAPE])


func _add_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	for key in DEFAULTS.keys():
		if cfg.has_section_key("settings", key):
			var v = cfg.get_value("settings", key)
			if typeof(v) == typeof(DEFAULTS[key]):
				values[key] = v
	values["difficulty"] = clampi(int(values["difficulty"]), 0, 2)
	values["resolution"] = clampi(int(values["resolution"]), 0, RESOLUTIONS.size() - 1)
	values["graphics_quality"] = clampi(int(values["graphics_quality"]), 0, 2)
	values["shadow_quality"] = clampi(int(values["shadow_quality"]), 0, 2)
	values["effects_quality"] = clampi(int(values["effects_quality"]), 0, 2)
	values["fov"] = clampf(float(values["fov"]), 60.0, 100.0)
	values["touch_sensitivity"] = clampf(float(values["touch_sensitivity"]), 0.05, 1.0)
	values["button_scale"] = clampf(float(values["button_scale"]), 0.7, 1.5)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key in values.keys():
		cfg.set_value("settings", key, values[key])
	var err := cfg.save(CONFIG_PATH)
	if err != OK:
		push_warning("تعذر حفظ الإعدادات في %s (رمز %d)" % [CONFIG_PATH, err])


func get_value(key: String):
	if values.has(key):
		return values[key]
	return DEFAULTS.get(key)


func set_value(key: String, value) -> void:
	if not DEFAULTS.has(key):
		return
	if typeof(value) != typeof(DEFAULTS[key]):
		return
	values[key] = value
	apply_all()


func reset_defaults() -> void:
	values = DEFAULTS.duplicate(true)
	apply_all()
	save_settings()
	settings_changed.emit()


func apply_all() -> void:
	apply_audio()
	apply_display()
	apply_graphics()
	settings_changed.emit()


func apply_audio() -> void:
	_apply_bus("Master", float(values["master_volume"]))
	_apply_bus("Music", float(values["music_volume"]))
	_apply_bus("SFX", float(values["sfx_volume"]))
	_apply_bus("Ambience", float(values["ambience_volume"]))


func _apply_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.001)))


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if OS.get_name() == "Android":
		# Android is always fullscreen; VSync follows the device compositor.
		return
	var res: Vector2i = RESOLUTIONS[clampi(int(values["resolution"]), 0, RESOLUTIONS.size() - 1)]
	var want_full: bool = bool(values["fullscreen"])
	var mode := DisplayServer.window_get_mode()
	if want_full and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not want_full and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(res)
	elif not want_full:
		if DisplayServer.window_get_size() != res:
			DisplayServer.window_set_size(res)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if bool(values["vsync"]) else DisplayServer.VSYNC_DISABLED)
	if not want_full:
		var screen := DisplayServer.screen_get_size()
		if screen.x > res.x and screen.y > res.y:
			DisplayServer.window_set_position((screen - res) / 2)


func apply_graphics() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vp := get_viewport()
	if vp == null:
		return
	var gq := graphics_quality()
	vp.scaling_3d_scale = [0.72, 0.86, 1.0][gq]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][gq]


func graphics_quality() -> int:
	return clampi(int(values["graphics_quality"]), 0, 2)


func shadow_quality() -> int:
	return clampi(int(values["shadow_quality"]), 0, 2)


func effects_quality() -> int:
	return clampi(int(values["effects_quality"]), 0, 2)


func difficulty() -> int:
	return clampi(int(values["difficulty"]), 0, 2)


## Rendering distance in metres for props/lights (keeps mid-range phones fast).
func view_distance() -> float:
	return [60.0, 85.0, 110.0][graphics_quality()]


func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func is_mobile() -> bool:
	return OS.get_name() == "Android" or OS.get_name() == "iOS"
