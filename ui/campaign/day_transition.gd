extends CanvasLayer
## Cinematic day transition overlay: day number, title, subtitle and story lines.

var _root: ColorRect
var _day_label: Label
var _title_label: Label
var _subtitle_label: Label
var _lines_label: Label
var _skip_label: Label
var _t: float = 0.0
var _duration: float = 0.0
var _active: bool = false


func _ready() -> void:
	layer = 5
	_root = ColorRect.new()
	_root.color = Color(0.01, 0.015, 0.025, 1.0)
	UITheme.full_rect(_root)
	add_child(_root)
	_root.visible = false

	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER)
	center.anchor_left = 0.5
	center.anchor_right = 0.5
	center.anchor_top = 0.5
	center.anchor_bottom = 0.5
	center.offset_left = -520
	center.offset_right = 520
	center.offset_top = -230
	center.offset_bottom = 230
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_theme_constant_override("separation", 14)
	center.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_root.add_child(center)

	_day_label = UITheme.make_label("", 34, UITheme.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(_day_label)
	_title_label = UITheme.make_label("", 58, UITheme.COL_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(_title_label)
	_subtitle_label = UITheme.make_label("", 28, UITheme.COL_DIM, false, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(_subtitle_label)
	var sep := ColorRect.new()
	sep.color = Color(1.0, 0.72, 0.3, 0.5)
	sep.custom_minimum_size = Vector2(0, 2)
	center.add_child(sep)
	_lines_label = UITheme.make_label("", 26, Color(0.86, 0.9, 0.95), false, HORIZONTAL_ALIGNMENT_CENTER)
	_lines_label.custom_minimum_size = Vector2(0, 150)
	center.add_child(_lines_label)
	_skip_label = UITheme.make_label("", 22, UITheme.COL_DIM, false, HORIZONTAL_ALIGNMENT_CENTER)
	center.add_child(_skip_label)


func show_transition(day: int, reset_type: String, title: String, subtitle: String, lines: Array, duration: float) -> void:
	_active = true
	_t = 0.0
	_duration = maxf(1.0, duration)
	_root.visible = true
	_root.modulate.a = 0.0
	_day_label.text = "اليوم %s من سبعة" % ["الأول", "الثاني", "الثالث", "الرابع", "الخامس", "السادس", "السابع"][clampi(day - 1, 0, 6)]
	_title_label.text = title
	_subtitle_label.text = subtitle
	var txt := ""
	for l in lines:
		txt += "• " + str(l) + "\n"
	_lines_label.text = txt
	_skip_label.text = "يبدأ اللعب تلقائياً بعد قليل..." if reset_type != "restart_day" else "استعدوا..."


func hide_transition() -> void:
	_active = false
	_root.visible = false


func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	var fade_in := clampf(_t / 0.6, 0.0, 1.0)
	var fade_out := clampf((_duration - _t) / 0.5, 0.0, 1.0)
	_root.modulate.a = minf(fade_in, fade_out)
	if _t >= _duration:
		hide_transition()
