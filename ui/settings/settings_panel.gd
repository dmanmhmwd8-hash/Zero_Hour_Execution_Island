class_name SettingsPanel
extends PanelContainer
## Settings overlay used by the main menu and the in-game pause menu.
## Every change is applied immediately and saved to user://settings.cfg.

signal closed

var _rows: VBoxContainer
var _cycle_defs: Dictionary = {}
var _check_defs: Dictionary = {}


func _ready() -> void:
	UITheme.rtl(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)

	var title := UITheme.make_label("الإعدادات", 38, UITheme.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	outer.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(720, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows)

	# ---- Graphics
	_section("الرسومات والأداء")
	_add_cycle("جودة الرسومات", "graphics_quality", Settings.QUALITY_LABELS)
	_add_cycle("جودة الظلال", "shadow_quality", Settings.QUALITY_LABELS)
	_add_cycle("جودة المؤثرات", "effects_quality", Settings.QUALITY_LABELS)
	if not Settings.is_mobile():
		_add_cycle("دقة الشاشة", "resolution", Settings.RESOLUTION_LABELS)
		_add_check("ملء الشاشة", "fullscreen")
		_add_check("مزامنة الإطارات (VSync)", "vsync")
	else:
		var note := UITheme.make_label("تُضبط الدقة والملء ومزامنة الإطارات تلقائياً على أجهزة الجوال.", 20, UITheme.COL_DIM)
		_rows.add_child(note)

	# ---- Controls
	_section("التحكم")
	_add_slider("حساسية اللمس", "touch_sensitivity", 0.05, 1.0, 0.01, true)
	_add_slider("حجم أزرار اللمس", "button_scale", 0.7, 1.5, 0.05, false)
	_add_slider("مجال الرؤية", "fov", 60.0, 100.0, 1.0, false, "%d°")
	_add_check("اهتزاز الكاميرا عند المشي", "head_bob")
	_add_check("عكس محور النظر العمودي", "invert_y")
	_add_cycle("مستوى الصعوبة", "difficulty", Settings.DIFFICULTY_NAMES)

	# ---- Audio
	_section("الصوت")
	_add_slider("الصوت العام", "master_volume", 0.0, 1.0, 0.01, true)
	_add_slider("الموسيقى", "music_volume", 0.0, 1.0, 0.01, true)
	_add_slider("المؤثرات الصوتية", "sfx_volume", 0.0, 1.0, 0.01, true)
	_add_slider("الأصوات البيئية", "ambience_volume", 0.0, 1.0, 0.01, true)

	# ---- Profile
	_section("اللاعب")
	_add_text("اسم اللاعب", "player_name")

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 14)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_child(buttons)
	var reset_btn := UITheme.make_button("استعادة الافتراضي", 26)
	reset_btn.pressed.connect(_on_reset)
	buttons.add_child(reset_btn)
	var close_btn := UITheme.make_button("حفظ وإغلاق", 28, true)
	close_btn.pressed.connect(_on_close)
	buttons.add_child(close_btn)


func _section(text: String) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	_rows.add_child(spacer)
	var l := UITheme.make_label(text, 28, UITheme.COL_INFO, true)
	_rows.add_child(l)


func _row(label_text: String, control: Control) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	var l := UITheme.make_label(label_text, 24, UITheme.COL_TEXT)
	l.custom_minimum_size = Vector2(260, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(control)
	_rows.add_child(hb)


func _add_cycle(label_text: String, key: String, options: Array) -> void:
	var btn := Button.new()
	UITheme.style_button(btn, 24)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(_on_cycle.bind(key))
	_row(label_text, btn)
	_cycle_defs[key] = {"button": btn, "options": options}
	_refresh_cycle(key)


func _refresh_cycle(key: String) -> void:
	var d: Dictionary = _cycle_defs[key]
	var options: Array = d["options"]
	var idx: int = clampi(int(Settings.get_value(key)), 0, options.size() - 1)
	d["button"].text = str(options[idx])


func _on_cycle(key: String) -> void:
	Audio.play_sfx("click", null, -8.0)
	var d: Dictionary = _cycle_defs[key]
	var options: Array = d["options"]
	var idx: int = (clampi(int(Settings.get_value(key)), 0, options.size() - 1) + 1) % options.size()
	Settings.set_value(key, idx)
	Settings.save_settings()
	_refresh_cycle(key)


func _add_check(label_text: String, key: String) -> void:
	var cb := CheckButton.new()
	UITheme.style_check(cb, 24)
	cb.button_pressed = bool(Settings.get_value(key))
	cb.toggled.connect(_on_check.bind(key))
	_row(label_text, cb)
	_check_defs[key] = cb


func _on_check(pressed: bool, key: String) -> void:
	Settings.set_value(key, pressed)
	Settings.save_settings()


func _add_slider(label_text: String, key: String, min_v: float, max_v: float, step: float, percent: bool, suffix: String = "") -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = float(Settings.get_value(key))
	UITheme.style_slider(slider)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(slider)
	var val_label := UITheme.make_label("", 24, UITheme.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	val_label.custom_minimum_size = Vector2(84, 0)
	hb.add_child(val_label)
	val_label.text = _fmt(float(slider.value), percent, suffix)
	slider.value_changed.connect(func(v: float):
		val_label.text = _fmt(v, percent, suffix)
		_on_slider(v, key))
	_row(label_text, hb)


func _fmt(v: float, percent: bool, suffix: String) -> String:
	if percent:
		return UITheme.arabic_digits(int(round(v * 100.0))) + "٪"
	if suffix != "":
		return UITheme.arabic_digits(int(round(v))) + suffix
	return UITheme.arabic_digits("%.2f" % v)


func _on_slider(v: float, key: String) -> void:
	Settings.set_value(key, v)
	if key == "button_scale":
		get_tree().call_group("touch_controls", "queue_redraw")


func _add_text(label_text: String, key: String) -> void:
	var le := LineEdit.new()
	UITheme.style_line_edit(le, 24)
	le.max_length = 16
	le.text = str(Settings.get_value(key))
	le.text_changed.connect(func(t: String):
		Settings.set_value(key, t.strip_edges() if t.strip_edges() != "" else "سجين")
		Settings.save_settings())
	_row(label_text, le)


func _on_reset() -> void:
	Settings.reset_defaults()
	for key in _cycle_defs.keys():
		_refresh_cycle(key)
	for key in _check_defs.keys():
		_check_defs[key].set_pressed_no_signal(bool(Settings.get_value(key)))
	Settings.save_settings()


func _on_close() -> void:
	Settings.save_settings()
	Audio.play_sfx("click", null, -8.0)
	closed.emit()
