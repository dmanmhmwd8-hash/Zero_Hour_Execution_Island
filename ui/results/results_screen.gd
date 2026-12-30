extends CanvasLayer
## Win / fail result screen (Arabic, RTL). Host can restart the failed day,
## start a new campaign or return to the main menu. Clients see the synchronized result.

var _root: ColorRect
var _panel: PanelContainer
var _content: VBoxContainer
var _active: bool = false


func _ready() -> void:
	layer = 8
	_root = ColorRect.new()
	_root.color = Color(0.01, 0.015, 0.025, 0.92)
	UITheme.full_rect(_root)
	add_child(_root)
	_root.visible = false
	_panel = UITheme.make_panel(Color(0.05, 0.075, 0.115, 0.97))
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -500
	_panel.offset_right = 500
	_panel.offset_top = -320
	_panel.offset_bottom = 320
	_root.add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)
	Campaign.day_started.connect(_on_day_started)


func _on_day_started(_day: int, _reset_type: String) -> void:
	hide_result()


func hide_result() -> void:
	_active = false
	_root.visible = false
	GameState.ui_lock = false


func show_result(result: Dictionary) -> void:
	_active = true
	for c in _content.get_children():
		c.queue_free()
	var win: bool = bool(result.get("win", false))
	var is_host: bool = multiplayer.is_server()
	_root.visible = true
	var day_n: int = int(result.get("day", 1))
	var day_name: String = ["الأول", "الثاني", "الثالث", "الرابع", "الخامس", "السادس", "السابع"][clampi(day_n - 1, 0, 6)]

	_content.add_child(UITheme.make_label("نجونا!" if win else "فشلت عملية الهروب", 56, UITheme.COL_GOOD if win else UITheme.COL_BAD, true, HORIZONTAL_ALIGNMENT_CENTER))
	if win:
		_content.add_child(UITheme.make_label("نجح الفريق في الهروب من جزيرة الإعدام ووصل إلى البر قبل انتهاء الوقت.", 28, UITheme.COL_TEXT, false, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		_content.add_child(UITheme.make_label("اليوم %s — سبب الفشل: %s" % [day_name, str(result.get("reason", "غير معروف"))], 28, UITheme.COL_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER))
		_content.add_child(UITheme.make_label("فشلت المحاولة، لكن تقدم الأيام السابقة محفوظ. أعدوا اليوم وحاولوا مرة أخرى.", 24, UITheme.COL_DIM, false, HORIZONTAL_ALIGNMENT_CENTER))

	# Team performance summary.
	var stats := "المكتشفات: %s من ٤   |   إجمالي زمن اللعب: %s   |   عدد مرات الإعادة: %s" % [
		UITheme.arabic_digits(int(result.get("discoveries", 0))), UITheme.format_duration(float(result.get("elapsed", 0.0))), UITheme.arabic_digits(int(result.get("restarts", 0)))]
	if win:
		stats += "\nمدة الهروب في اليوم السابع: %s" % UITheme.format_duration(float(result.get("escape_elapsed", 0.0)))
	_content.add_child(UITheme.make_label(stats, 24, UITheme.COL_INFO, false, HORIZONTAL_ALIGNMENT_CENTER))

	var names: Array = result.get("players", [])
	_content.add_child(UITheme.make_label("الفريق: " + "، ".join(PackedStringArray(names)) + (" — الناجون جميعاً" if win else ""), 24, UITheme.COL_TEXT, false, HORIZONTAL_ALIGNMENT_CENTER))

	_content.add_child(_section_title("الأهداف المكتملة"))
	var completed: Array = result.get("completed", [])
	if completed.is_empty():
		_content.add_child(UITheme.make_label("لا شيء", 22, UITheme.COL_DIM))
	else:
		for c in completed:
			_content.add_child(UITheme.make_label("✓ " + str(c), 24, UITheme.COL_GOOD))
	var incomplete: Array = result.get("incomplete", [])
	if not incomplete.is_empty():
		_content.add_child(_section_title("الأهداف غير المكتملة"))
		for c in incomplete:
			_content.add_child(UITheme.make_label("✗ " + str(c), 24, Color(0.95, 0.7, 0.55)))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	_content.add_child(buttons)
	if not win:
		var restart_btn := UITheme.make_button("إعادة اليوم", 32, true)
		restart_btn.disabled = not is_host
		restart_btn.pressed.connect(_on_restart_day)
		buttons.add_child(restart_btn)
	var new_btn := UITheme.make_button("حملة جديدة", 28)
	new_btn.disabled = not is_host
	new_btn.pressed.connect(_on_new_campaign)
	buttons.add_child(new_btn)
	var menu_btn := UITheme.make_button("القائمة الرئيسية", 28)
	menu_btn.pressed.connect(_on_menu)
	buttons.add_child(menu_btn)
	if not is_host:
		_content.add_child(UITheme.make_label("بانتظار قرار المضيف...", 22, UITheme.COL_DIM, false, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		_content.add_child(UITheme.make_label("عند الضغط على «إعادة اليوم» يعود جميع اللاعبين إلى بداية اليوم نفسه.", 22, UITheme.COL_DIM, false, HORIZONTAL_ALIGNMENT_CENTER))


func _section_title(text: String) -> Label:
	var l := UITheme.make_label(text, 28, UITheme.COL_ACCENT, true)
	return l


func _on_restart_day() -> void:
	Audio.play_sfx("click", null, -6.0)
	Campaign.request_restart_day()


func _on_new_campaign() -> void:
	Audio.play_sfx("click", null, -6.0)
	Campaign.request_new_campaign()


func _on_menu() -> void:
	Audio.play_sfx("click", null, -6.0)
	Campaign.request_to_menu()
