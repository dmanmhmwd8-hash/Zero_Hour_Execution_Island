extends Control
## Touch controls for Android: left virtual joystick, right-side drag look and
## large on-screen buttons. Supports multiple simultaneous touches (move + look +
## press a button at the same time). Mouse events are converted to touches by the
## project setting `emulate_touch_from_mouse`, which also lets desktop builds test it.

signal menu_pressed

const JOY_RADIUS := 150.0
const DEAD_ZONE := 0.12

## Inner state read by the local player each frame.
var move_vec: Vector2 = Vector2.ZERO
var run_held: bool = false
var crouch_on: bool = false
var interact_held: bool = false
var use_held: bool = false
var drop_held: bool = false
var seated_mode: bool = false

var _jump_pressed: bool = false
var _interact_pressed: bool = false
var _use_pressed: bool = false
var _drop_pressed: bool = false
var _leave_pressed: bool = false
var _look_accum: Vector2 = Vector2.ZERO

var _joy_index: int = -1
var _look_index: int = -1
var _joy_knob: Vector2 = Vector2.ZERO
var _buttons: Array = []  # {key, cx, cy, r, touch_index}
var _scale: float = 1.0
var _safe := Vector4(0, 0, 0, 0)  # left, top, right, bottom insets
var _font: Font


func _ready() -> void:
	add_to_group("touch_controls")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process_input(true)
	_font = UITheme.bold()
	_relayout()
	resized.connect(_relayout)


func _relayout() -> void:
	var sz := size
	if sz.x < 10.0 or sz.y < 10.0:
		sz = Vector2(1280, 720)
	_scale = clampf(float(Settings.get_value("button_scale")), 0.7, 1.5)
	_update_safe_area()
	var r_bottom := sz.y - 26.0 - _safe.w
	var r_right := sz.x - 26.0 - _safe.z
	var defs: Array = [
		{"key": "interact", "label": "تفاعل", "dx": 136.0, "dy": 172.0, "r": 64.0, "top": false},
		{"key": "drop", "label": "إسقاط / إنقاذ", "dx": 288.0, "dy": 96.0, "r": 52.0, "top": false},
		{"key": "use", "label": "استخدام", "dx": 130.0, "dy": 56.0, "r": 46.0, "top": false},
		{"key": "run", "label": "جري", "dx": 362.0, "dy": 196.0, "r": 46.0, "top": false},
		{"key": "jump", "label": "قفز", "dx": 398.0, "dy": 86.0, "r": 44.0, "top": false},
		{"key": "crouch", "label": "انحناء", "dx": 178.0, "dy": 56.0, "r": 42.0, "top": true},
		{"key": "menu", "label": "قائمة", "dx": 64.0, "dy": 64.0, "r": 38.0, "top": true},
	]
	var list: Array = []
	for d in defs:
		var cx := r_right - float(d["dx"]) * _scale
		var cy: float
		if bool(d["top"]):
			cy = 14.0 + _safe.y + float(d["dy"]) * _scale
		else:
			cy = r_bottom - float(d["dy"]) * _scale
		list.append({"key": str(d["key"]), "label": str(d["label"]), "cx": cx, "cy": cy, "r": float(d["r"]) * _scale, "touch_index": -1})
	_buttons = list
	queue_redraw()


func _update_safe_area() -> void:
	_safe = Vector4(0, 0, 0, 0)
	if Settings.is_headless():
		return
	var screen := DisplayServer.window_get_size()
	if screen.x <= 0 or screen.y <= 0:
		return
	var safe := DisplayServer.get_display_safe_area()
	var sx := size.x / float(screen.x)
	var sy := size.y / float(screen.y)
	_safe = Vector4(maxf(0.0, safe.position.x) * sx, maxf(0.0, safe.position.y) * sy, maxf(0.0, screen.x - safe.end.x) * sx, maxf(0.0, screen.y - safe.end.y) * sy)


func set_seated_mode(on: bool) -> void:
	if seated_mode == on:
		return
	seated_mode = on
	for b in _buttons:
		if str(b["key"]) == "drop":
			b["label"] = "مغادرة المحطة" if on else "إسقاط / إنقاذ"
		elif str(b["key"]) == "interact":
			b["label"] = "تفاعل" if not on else "تفاعل"
	queue_redraw()


func set_controls_visible(on: bool) -> void:
	visible = on
	if not on:
		_reset_all()


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_down(event.index, event.position)
		else:
			_touch_up(event.index)
	elif event is InputEventScreenDrag:
		_touch_drag(event.index, event.position, event.relative)


func _touch_down(index: int, pos: Vector2) -> void:
	for b in _buttons:
		if pos.distance_to(Vector2(b["cx"], b["cy"])) <= float(b["r"]) + 16.0 * _scale:
			if int(b["touch_index"]) == -1:
				b["touch_index"] = index
				_press(str(b["key"]))
				queue_redraw()
			return
	var joystick_center := Vector2(JOY_RADIUS * _scale + 44.0 + _safe.x, size.y - JOY_RADIUS * _scale - 44.0 - _safe.w)
	if pos.x < size.x * 0.45 and pos.y > size.y * 0.3:
		if _joy_index == -1:
			_joy_index = index
			_update_joystick(pos - joystick_center)
		return
	if _look_index == -1:
		_look_index = index


func _touch_drag(index: int, pos: Vector2, relative: Vector2) -> void:
	if index == _joy_index:
		var joystick_center := Vector2(JOY_RADIUS * _scale + 44.0 + _safe.x, size.y - JOY_RADIUS * _scale - 44.0 - _safe.w)
		_update_joystick(pos - joystick_center)
	elif index == _look_index:
		_look_accum += relative


func _touch_up(index: int) -> void:
	if index == _joy_index:
		_joy_index = -1
		move_vec = Vector2.ZERO
		_joy_knob = Vector2.ZERO
		queue_redraw()
	elif index == _look_index:
		_look_index = -1
	for b in _buttons:
		if int(b["touch_index"]) == index:
			b["touch_index"] = -1
			_release(str(b["key"]))
			queue_redraw()


func _update_joystick(v: Vector2) -> void:
	var radius := JOY_RADIUS * _scale * 0.72
	var clamped := v.limit_length(radius)
	_joy_knob = clamped
	var norm := clamped / radius
	if norm.length() < DEAD_ZONE:
		move_vec = Vector2.ZERO
	else:
		# Screen up (negative y) is forward (+y in the player's move space).
		move_vec = Vector2(norm.x, -norm.y)
	queue_redraw()


func _press(key: String) -> void:
	Audio.play_sfx("click", null, -14.0)
	match key:
		"interact":
			interact_held = true
			_interact_pressed = true
		"use":
			use_held = true
			_use_pressed = true
		"drop":
			drop_held = true
			if seated_mode:
				_leave_pressed = true
			else:
				_drop_pressed = true
		"jump":
			_jump_pressed = true
		"run":
			run_held = true
		"crouch":
			crouch_on = not crouch_on
		"menu":
			menu_pressed.emit()


func _release(key: String) -> void:
	match key:
		"interact":
			interact_held = false
		"use":
			use_held = false
		"drop":
			drop_held = false
		"run":
			run_held = false


func _reset_all() -> void:
	_joy_index = -1
	_look_index = -1
	move_vec = Vector2.ZERO
	_joy_knob = Vector2.ZERO
	run_held = false
	interact_held = false
	use_held = false
	drop_held = false
	for b in _buttons:
		b["touch_index"] = -1
	queue_redraw()


# ---------------------------------------------------------------- consumed getters

func take_look() -> Vector2:
	var v := _look_accum
	_look_accum = Vector2.ZERO
	return v


func consume_jump() -> bool:
	var v := _jump_pressed
	_jump_pressed = false
	return v


func consume_interact() -> bool:
	var v := _interact_pressed
	_interact_pressed = false
	return v


func consume_use() -> bool:
	var v := _use_pressed
	_use_pressed = false
	return v


func consume_drop() -> bool:
	var v := _drop_pressed
	_drop_pressed = false
	return v


func consume_leave() -> bool:
	var v := _leave_pressed
	_leave_pressed = false
	return v


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if _buttons.is_empty():
		return
	# Virtual joystick.
	var radius := JOY_RADIUS * _scale
	var base := Vector2(radius + 44.0 + _safe.x, size.y - radius - 44.0 - _safe.w)
	draw_circle(base, radius, Color(0.8, 0.9, 1.0, 0.09))
	draw_arc(base, radius, 0.0, TAU, 48, Color(0.8, 0.9, 1.0, 0.35), 3.0 * _scale, true)
	draw_circle(base + _joy_knob, radius * 0.36, Color(1.0, 0.78, 0.5, 0.55))
	draw_arc(base + _joy_knob, radius * 0.36, 0.0, TAU, 32, Color(1.0, 0.85, 0.6, 0.9), 2.5 * _scale, true)
	# Direction hint arrows.
	for i in 4:
		var ang := i * PI * 0.5
		var p0 := base + Vector2(cos(ang), sin(ang)) * radius * 0.78
		draw_circle(p0, 5.0 * _scale, Color(0.9, 0.95, 1.0, 0.4))
	# Buttons.
	for b in _buttons:
		var c := Vector2(b["cx"], b["cy"])
		var r: float = b["r"]
		var key := str(b["key"])
		var active: bool = int(b["touch_index"]) >= 0
		var fill := Color(0.08, 0.14, 0.22, 0.62)
		var border := Color(0.55, 0.75, 0.95, 0.75)
		if key == "interact":
			fill = Color(0.85, 0.38, 0.14, 0.72)
			border = Color(1.0, 0.85, 0.6, 0.95)
		elif key == "crouch" and crouch_on:
			fill = Color(0.25, 0.55, 0.85, 0.75)
			border = Color(0.8, 0.93, 1.0, 0.95)
		elif key == "run" and run_held:
			fill = Color(0.25, 0.55, 0.85, 0.75)
			border = Color(0.8, 0.93, 1.0, 0.95)
		elif key == "drop" and seated_mode:
			fill = Color(0.5, 0.25, 0.15, 0.72)
		if active:
			fill = fill.lightened(0.18)
			border = Color(1, 1, 1, 1)
		draw_circle(c, r, fill)
		draw_arc(c, r, 0.0, TAU, 40, border, 3.0 * _scale, true)
		var label: String = str(b["label"])
		var fs := int(clampf(r * 0.42, 16.0, 30.0))
		if label.length() > 8:
			fs = int(clampf(r * 0.32, 14.0, 22.0))
		var text_size := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		var baseline := c.y + float(fs) * 0.34
		draw_string(_font, Vector2(c.x - text_size.x * 0.5, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.96))
