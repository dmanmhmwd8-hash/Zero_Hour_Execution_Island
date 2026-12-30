class_name UITheme
extends RefCounted
## Shared Arabic RTL theme helpers. Font: Cairo (SIL OFL 1.1) from assets/fonts.

const FONT_PATH := "res://assets/fonts/Cairo.woff2"
const FONT_CACHE_PATH := "user://Cairo.woff2"
## Cairo subset (WOFF2) is stored in four base64 parts and joined on first use.
const FONT_PARTS := [
	"res://assets/fonts/Cairo.woff2.b64.1",
	"res://assets/fonts/Cairo.woff2.b64.2",
	"res://assets/fonts/Cairo.woff2.b64.3",
	"res://assets/fonts/Cairo.woff2.b64.4",
]
const COL_BG := Color(0.035, 0.055, 0.085, 0.92)
const COL_PANEL := Color(0.06, 0.09, 0.135, 0.92)
const COL_BORDER := Color(0.25, 0.42, 0.6, 0.65)
const COL_TEXT := Color(0.93, 0.94, 0.96)
const COL_DIM := Color(0.68, 0.74, 0.82)
const COL_ACCENT := Color(1.0, 0.72, 0.3)
const COL_PRIMARY := Color(0.85, 0.38, 0.14)
const COL_GOOD := Color(0.55, 0.9, 0.6)
const COL_BAD := Color(1.0, 0.42, 0.36)
const COL_INFO := Color(0.55, 0.85, 1.0)

const AR_DIGITS := ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]

static var _regular: FontFile
static var _bold: FontVariation
static var _font_file := ""


static func _resolve_font_path() -> String:
	if _font_file != "":
		return _font_file
	if FileAccess.file_exists(FONT_PATH):
		_font_file = FONT_PATH
		return _font_file
	var b64 := ""
	for part in FONT_PARTS:
		if not FileAccess.file_exists(part):
			push_warning("جزء الخط العربي مفقود: " + part)
			return ""
		b64 += FileAccess.get_file_as_string(part).strip_edges()
	if b64.is_empty():
		return ""
	var raw := Marshalls.base64_to_raw(b64)
	if raw.size() < 4096:
		push_warning("بيانات الخط العربي غير صالحة")
		return ""
	var f := FileAccess.open(FONT_CACHE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("تعذر كتابة الخط العربي في: " + FONT_CACHE_PATH)
		return ""
	f.store_buffer(raw)
	f.close()
	_font_file = FONT_CACHE_PATH
	return _font_file


static func regular() -> Font:
	if _regular == null:
		var path := _resolve_font_path()
		if path == "":
			push_warning("تعذر تحميل الخط العربي: " + FONT_PATH)
			return ThemeDB.fallback_font
		var ff := FontFile.new()
		if ff.load_dynamic_font(path) != OK:
			push_warning("تعذر فتح الخط العربي: " + path)
			return ThemeDB.fallback_font
		# Slightly larger default hinting for phone screens.
		ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		ff.hinting = TextServer.HINTING_LIGHT
		_regular = ff
	return _regular


static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = regular()
		_bold.variation_embolden = 0.65
	return _bold


static func arabic_digits(value) -> String:
	var s := str(value)
	var out := ""
	for i in s.length():
		var code := s.unicode_at(i)
		if code >= 48 and code <= 57:
			out += AR_DIGITS[code - 48]
		else:
			out += s.substr(i, 1)
	return out


static func format_time(seconds: float) -> String:
	var total := int(maxf(0.0, ceil(seconds)))
	return arabic_digits("%02d:%02d" % [total / 60, total % 60])


static func format_duration(seconds: float) -> String:
	var total := int(maxf(0.0, seconds))
	var m := total / 60
	var s := total % 60
	if m > 0:
		return "%s دقيقة و%s ثانية" % [arabic_digits(m), arabic_digits(s)]
	return "%s ثانية" % arabic_digits(s)


static func rtl(c: Control) -> Control:
	c.layout_direction = Control.LAYOUT_DIRECTION_RTL
	return c


static func make_label(text: String, size: int = 26, color: Color = COL_TEXT, use_bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", bold() if use_bold else regular())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.layout_direction = Control.LAYOUT_DIRECTION_RTL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _stylebox(bg: Color, border: Color, radius: int = 14, border_w: int = 2, pad_h: int = 26, pad_v: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


static func style_button(b: Button, size: int = 30, primary: bool = false) -> void:
	b.add_theme_font_override("font", bold())
	b.add_theme_font_size_override("font_size", size)
	b.layout_direction = Control.LAYOUT_DIRECTION_RTL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var base := COL_PRIMARY if primary else Color(0.1, 0.17, 0.26, 0.95)
	var hover := Color(0.95, 0.5, 0.22) if primary else Color(0.15, 0.25, 0.37, 0.98)
	var pressed := Color(0.6, 0.25, 0.08) if primary else Color(0.07, 0.12, 0.19, 0.98)
	b.add_theme_stylebox_override("normal", _stylebox(base, Color(1.0, 0.85, 0.6, 0.55) if primary else COL_BORDER))
	b.add_theme_stylebox_override("hover", _stylebox(hover, COL_ACCENT))
	b.add_theme_stylebox_override("pressed", _stylebox(pressed, COL_ACCENT))
	b.add_theme_stylebox_override("focus", _stylebox(Color(0, 0, 0, 0), COL_ACCENT, 14, 2))
	b.add_theme_stylebox_override("disabled", _stylebox(Color(0.09, 0.11, 0.14, 0.8), Color(0.3, 0.34, 0.4, 0.5)))
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 0.95, 0.9))
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.62))
	b.custom_minimum_size = Vector2(0, size + 34)


static func make_button(text: String, size: int = 30, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, size, primary)
	return b


static func make_panel(bg: Color = COL_PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _stylebox(bg, COL_BORDER, 18, 2, 22, 18))
	p.layout_direction = Control.LAYOUT_DIRECTION_RTL
	return p


static func style_line_edit(le: LineEdit, size: int = 28) -> void:
	le.add_theme_font_override("font", regular())
	le.add_theme_font_size_override("font_size", size)
	le.add_theme_stylebox_override("normal", _stylebox(Color(0.04, 0.07, 0.11, 0.95), COL_BORDER, 12, 2, 16, 10))
	le.add_theme_stylebox_override("focus", _stylebox(Color(0.05, 0.09, 0.15, 0.98), COL_ACCENT, 12, 2, 16, 10))
	le.add_theme_color_override("font_color", COL_TEXT)
	le.add_theme_color_override("font_placeholder_color", Color(0.55, 0.6, 0.68))
	le.add_theme_color_override("caret_color", COL_ACCENT)
	le.layout_direction = Control.LAYOUT_DIRECTION_RTL
	le.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	le.custom_minimum_size = Vector2(0, size + 30)


static func style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.14, 0.2, 0.28)
	track.set_corner_radius_all(5)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_ACCENT
	fill.set_corner_radius_all(5)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.custom_minimum_size = Vector2(220, 44)


static func style_check(c: CheckButton, size: int = 26) -> void:
	c.add_theme_font_override("font", regular())
	c.add_theme_font_size_override("font_size", size)
	c.add_theme_color_override("font_color", COL_TEXT)
	c.layout_direction = Control.LAYOUT_DIRECTION_RTL
	c.custom_minimum_size = Vector2(0, 52)


static func full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.layout_direction = Control.LAYOUT_DIRECTION_RTL
