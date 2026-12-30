extends CanvasLayer
## In-game Arabic HUD: day, timer, phase, objectives, noise, alert, carried item,
## interaction prompt, team status, notifications, boat station panel and pause menu.

const DAY_NAMES := ["الأول", "الثاني", "الثالث", "الرابع", "الخامس", "السادس", "السابع"]

var _game
var _root: Control
var _top_right: PanelContainer
var _top_left: PanelContainer
var _day_label: Label
var _phase_label: Label
var _timer_label: Label
var _objectives_box: VBoxContainer
var _hand_label: Label
var _bag_label: Label
var _alert_label: Label
var _alert_bar: ProgressBar
var _noise_label: Label
var _noise_bar: ProgressBar
var _team_box: VBoxContainer
var _feed_box: VBoxContainer
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _revive_panel: PanelContainer
var _revive_label: Label
var _revive_bar: ProgressBar
var _downed_overlay: ColorRect
var _downed_label: Label
var _boat_panel: PanelContainer
var _boat_title: Label
var _boat_line1: Label
var _boat_line2: Label
var _bar_a_label: Label
var _bar_a: ProgressBar
var _bar_b_label: Label
var _bar_b: ProgressBar
var _bar_c_label: Label
var _bar_c: ProgressBar
var _pause_root: ColorRect
var _pause_panel: PanelContainer
var _settings_holder: Control
var _settings_panel: SettingsPanel
var _toasts: Array = []
var _update_t: float = 0.0
var _paused: bool = false
var _settings_open: bool = false
var _results_visible: bool = false
var _touch
var _objective_sig: String = ""
var _team_sig: String = ""
var _last_music_day: int = -1


func _ready() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	_game = get_tree().get_first_node_in_group("game_world")
	_build()
	GameState.notice.connect(_on_notice)
	Campaign.phase_changed.connect(_on_phase_changed)
	Campaign.results_shown.connect(func(_r: Dictionary):
		_results_visible = true
		_sync_controls())
	Campaign.day_started.connect(func(_d: int, _t: String):
		_results_visible = false
		_sync_controls())
	Campaign.objectives_changed.connect(_refresh_objectives)
	call_deferred("_connect_touch")
	_refresh_objectives()


func _connect_touch() -> void:
	_touch = get_tree().get_first_node_in_group("touch_controls")
	if _touch != null and not _touch.menu_pressed.is_connected(_toggle_pause):
		_touch.menu_pressed.connect(_toggle_pause)
	_sync_controls()


# ---------------------------------------------------------------- build

func _bars_style(bar: ProgressBar, color: Color) -> void:
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(150, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.16, 0.22, 0.9)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)


func _make_bar(color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0.0
	b.max_value = 100.0
	_bars_style(b, color)
	return b


func _anchor_rect(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, or_: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = or_
	c.offset_bottom = ob


func _build() -> void:
	_root = Control.new()
	UITheme.full_rect(_root)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# ---------- Top-right: day, timer, phase, objectives, inventory.
	_top_right = UITheme.make_panel(Color(0.04, 0.065, 0.1, 0.82))
	_anchor_rect(_top_right, 1.0, 0.0, 1.0, 0.0, -414.0, 12.0, -12.0, 12.0)
	_root.add_child(_top_right)
	var tr_box := VBoxContainer.new()
	tr_box.add_theme_constant_override("separation", 2)
	_top_right.add_child(tr_box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	tr_box.add_child(head)
	_day_label = UITheme.make_label("اليوم الأول من سبعة", 22, UITheme.COL_ACCENT, true)
	_day_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_day_label)
	_timer_label = UITheme.make_label("١٠:٠٠", 34, UITheme.COL_TEXT, true, HORIZONTAL_ALIGNMENT_LEFT)
	head.add_child(_timer_label)
	_phase_label = UITheme.make_label("", 20, UITheme.COL_DIM)
	tr_box.add_child(_phase_label)
	var sep := ColorRect.new()
	sep.color = Color(0.4, 0.55, 0.7, 0.35)
	sep.custom_minimum_size = Vector2(0, 1)
	tr_box.add_child(sep)
	_objectives_box = VBoxContainer.new()
	_objectives_box.add_theme_constant_override("separation", 1)
	tr_box.add_child(_objectives_box)
	var sep2 := ColorRect.new()
	sep2.color = Color(0.4, 0.55, 0.7, 0.35)
	sep2.custom_minimum_size = Vector2(0, 1)
	tr_box.add_child(sep2)
	_hand_label = UITheme.make_label("في اليد: —", 21, UITheme.COL_TEXT, true)
	tr_box.add_child(_hand_label)
	_bag_label = UITheme.make_label("الحقيبة: فارغة", 20, UITheme.COL_DIM)
	tr_box.add_child(_bag_label)

	# ---------- Top-left: alert, noise, team.
	_top_left = UITheme.make_panel(Color(0.04, 0.065, 0.1, 0.82))
	_anchor_rect(_top_left, 0.0, 0.0, 0.0, 0.0, 12.0, 12.0, 332.0, 12.0)
	_root.add_child(_top_left)
	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 4)
	_top_left.add_child(tl_box)
	_alert_label = UITheme.make_label("مستوى الانتباه: طبيعي", 22, UITheme.COL_GOOD, true)
	tl_box.add_child(_alert_label)
	_alert_bar = _make_bar(UITheme.COL_ACCENT)
	tl_box.add_child(_alert_bar)
	_noise_label = UITheme.make_label("الضوضاء: هادئ", 20, UITheme.COL_DIM)
	tl_box.add_child(_noise_label)
	_noise_bar = _make_bar(Color(0.45, 0.75, 0.95))
	tl_box.add_child(_noise_bar)
	var sep3 := ColorRect.new()
	sep3.color = Color(0.4, 0.55, 0.7, 0.35)
	sep3.custom_minimum_size = Vector2(0, 1)
	tl_box.add_child(sep3)
	_team_box = VBoxContainer.new()
	_team_box.add_theme_constant_override("separation", 1)
	tl_box.add_child(_team_box)

	# ---------- Top-center: notification feed.
	_feed_box = VBoxContainer.new()
	_feed_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_feed_box.add_theme_constant_override("separation", 4)
	_feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor_rect(_feed_box, 0.5, 0.0, 0.5, 0.0, -215.0, 216.0, 215.0, 216.0)
	_root.add_child(_feed_box)

	# ---------- Interaction prompt.
	_prompt_panel = UITheme.make_panel(Color(0.03, 0.05, 0.08, 0.86))
	_anchor_rect(_prompt_panel, 0.5, 1.0, 0.5, 1.0, -330.0, -196.0, 330.0, -140.0)
	_root.add_child(_prompt_panel)
	_prompt_label = UITheme.make_label("", 25, Color(1.0, 0.95, 0.82), true, HORIZONTAL_ALIGNMENT_CENTER)
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt_label)
	_prompt_panel.visible = false

	# ---------- Revive progress.
	_revive_panel = UITheme.make_panel(Color(0.05, 0.09, 0.07, 0.9))
	_anchor_rect(_revive_panel, 0.5, 0.5, 0.5, 0.5, -220.0, 96.0, 220.0, 156.0)
	_root.add_child(_revive_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	_revive_panel.add_child(rv)
	_revive_label = UITheme.make_label("جارٍ إنقاذ الزميل...", 24, UITheme.COL_GOOD, true, HORIZONTAL_ALIGNMENT_CENTER)
	rv.add_child(_revive_label)
	_revive_bar = _make_bar(UITheme.COL_GOOD)
	rv.add_child(_revive_bar)
	_revive_panel.visible = false

	# ---------- Boat station panel.
	_boat_panel = UITheme.make_panel(Color(0.03, 0.055, 0.09, 0.9))
	_anchor_rect(_boat_panel, 0.5, 1.0, 0.5, 1.0, -318.0, -336.0, 318.0, -206.0)
	_root.add_child(_boat_panel)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 3)
	_boat_panel.add_child(bv)
	_boat_title = UITheme.make_label("محطة القارب", 26, UITheme.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(_boat_title)
	_boat_line1 = UITheme.make_label("", 23, UITheme.COL_TEXT, true, HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(_boat_line1)
	_boat_line2 = UITheme.make_label("", 20, UITheme.COL_DIM, false, HORIZONTAL_ALIGNMENT_CENTER)
	bv.add_child(_boat_line2)
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 10)
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bv.add_child(bars)
	_bar_a_label = UITheme.make_label("", 20, UITheme.COL_TEXT)
	bars.add_child(_bar_a_label)
	_bar_a = _make_bar(UITheme.COL_ACCENT)
	bars.add_child(_bar_a)
	_bar_b_label = UITheme.make_label("", 20, UITheme.COL_TEXT)
	bars.add_child(_bar_b_label)
	_bar_b = _make_bar(UITheme.COL_GOOD)
	bars.add_child(_bar_b)
	_bar_c_label = UITheme.make_label("", 20, UITheme.COL_TEXT)
	bars.add_child(_bar_c_label)
	_bar_c = _make_bar(UITheme.COL_INFO)
	bars.add_child(_bar_c)
	_boat_panel.visible = false

	# ---------- Downed overlay.
	_downed_overlay = ColorRect.new()
	_downed_overlay.color = Color(0.25, 0.02, 0.02, 0.42)
	UITheme.full_rect(_downed_overlay)
	_downed_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_downed_overlay)
	_downed_label = UITheme.make_label("", 34, Color(1.0, 0.85, 0.8), true, HORIZONTAL_ALIGNMENT_CENTER)
	_anchor_rect(_downed_label, 0.15, 0.32, 0.85, 0.5, 0.0, 0.0, 0.0, 0.0)
	_root.add_child(_downed_label)
	_downed_overlay.visible = false
	_downed_label.visible = false

	# ---------- Pause overlay.
	_pause_root = ColorRect.new()
	_pause_root.color = Color(0.01, 0.015, 0.025, 0.8)
	UITheme.full_rect(_pause_root)
	_pause_root.visible = false
	_root.add_child(_pause_root)
	_pause_panel = UITheme.make_panel()
	_anchor_rect(_pause_panel, 0.5, 0.5, 0.5, 0.5, -260.0, -250.0, 260.0, 250.0)
	_pause_root.add_child(_pause_panel)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause_panel.add_child(pv)
	pv.add_child(UITheme.make_label("توقف مؤقت", 40, UITheme.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER))
	pv.add_child(UITheme.make_label("اللعبة تستمر للاعبين الآخرين أثناء فتح القائمة.", 21, UITheme.COL_DIM, false, HORIZONTAL_ALIGNMENT_CENTER))
	var resume_btn := UITheme.make_button("متابعة اللعب", 28, true)
	resume_btn.pressed.connect(_toggle_pause)
	pv.add_child(resume_btn)
	var settings_btn := UITheme.make_button("الإعدادات", 26)
	settings_btn.pressed.connect(_open_settings)
	pv.add_child(settings_btn)
	if multiplayer.is_server():
		var restart_btn := UITheme.make_button("إعادة اليوم الحالي", 26)
		restart_btn.pressed.connect(_on_pause_restart)
		pv.add_child(restart_btn)
	var menu_btn := UITheme.make_button("العودة إلى القائمة الرئيسية", 26)
	menu_btn.pressed.connect(_on_pause_menu)
	pv.add_child(menu_btn)

	_settings_holder = Control.new()
	UITheme.full_rect(_settings_holder)
	_settings_holder.visible = false
	_pause_root.add_child(_settings_holder)


# ---------------------------------------------------------------- update

func _process(delta: float) -> void:
	if _game == null or not is_instance_valid(_game):
		return
	var lp = _game.local_player()
	if lp == null or _game.boat == null:
		return
	# Prompt every frame (cheap, responsive).
	var show_prompt: bool = lp.prompt_text != "" and not _paused and not _results_visible and lp.state != Player.State.SEATED
	_prompt_panel.visible = show_prompt
	if show_prompt:
		_prompt_label.text = lp.prompt_text
	# Downed overlay (uses host bleedout timer; clients show their own remaining time estimate).
	_update_downed(lp, delta)
	# Toasts fade.
	_update_toasts(delta)
	_update_t -= delta
	if _update_t > 0.0:
		return
	_update_t = 0.1
	_update_texts(lp)


func _update_downed(lp, delta: float) -> void:
	var downed: bool = lp.state == Player.State.DOWNED
	_downed_overlay.visible = downed
	_downed_label.visible = downed
	if downed:
		var left := 0.0
		if _game.bleedout.has(lp.peer_id):
			left = float(_game.bleedout[lp.peer_id])
		else:
			left = maxf(0.0, _local_bleed - delta)
		_local_bleed = left
		_downed_label.text = "أنت مصاب! باقي %s ثانية\nازحف نحو زميل واضغط باستمرار على زر «تفاعل» لإنقاذك" % UITheme.arabic_digits(int(ceil(maxf(0.0, left))))
	else:
		_local_bleed = 30.0


var _local_bleed: float = 30.0


func _update_texts(lp) -> void:
	var day: int = Campaign.day
	_day_label.text = "اليوم السابع: يوم الهروب" if day >= 7 else ("اليوم %s من سبعة" % DAY_NAMES[clampi(day - 1, 0, 6)])
	_timer_label.text = UITheme.format_time(Campaign.time_left)
	var urgent: bool = Campaign.time_left < 60.0 and Campaign.phase == "playing"
	_timer_label.add_theme_color_override("font_color", UITheme.COL_BAD if urgent else UITheme.COL_TEXT)
	_phase_label.text = "المرحلة: " + Campaign.current_phase_text()

	var alarm: AlarmSystem = _game.alarm
	if alarm != null:
		_alert_label.text = "مستوى الانتباه: " + alarm.stage_name()
		_alert_label.add_theme_color_override("font_color", alarm.stage_color())
		_alert_bar.value = alarm.level
	_noise_bar.value = lp.noise * 100.0
	if lp.noise < 0.05:
		_noise_label.text = "الضوضاء: هادئ تماماً"
	elif lp.noise < 0.2:
		_noise_label.text = "الضوضاء: منخفضة (انحناء)"
	elif lp.noise < 0.5:
		_noise_label.text = "الضوضاء: خطوات مشي"
	else:
		_noise_label.text = "الضوضاء: عالية (ركض!)"

	# Carried item / bag.
	if lp.inv_hand != "":
		var info: Dictionary = ItemDatabase.info(lp.inv_hand)
		_hand_label.text = "في اليد: " + ItemDatabase.display_name(lp.inv_hand)
		_hand_label.add_theme_color_override("font_color", info.get("icon_color", UITheme.COL_TEXT))
	else:
		_hand_label.text = "في اليد: —"
		_hand_label.add_theme_color_override("font_color", UITheme.COL_DIM)
	if lp.inv_bag.is_empty():
		_bag_label.text = "الحقيبة: فارغة"
	else:
		var parts: Array = []
		for b in lp.inv_bag:
			parts.append(str(ItemDatabase.display_name(str(b))))
		_bag_label.text = "الحقيبة: " + "، ".join(PackedStringArray(parts))

	_update_team()
	_update_revive()
	_update_boat_panel(lp)
	_sync_controls()


func _refresh_objectives() -> void:
	if _objectives_box == null:
		return
	for c in _objectives_box.get_children():
		c.queue_free()
	var first_open := true
	for o in Campaign.objectives:
		var done: bool = bool(o["done"])
		var text: String = str(o["text"])
		var line := UITheme.make_label(("✓ " if done else "• ") + text, 21, UITheme.COL_GOOD if done else (UITheme.COL_ACCENT if first_open else UITheme.COL_TEXT), not done and first_open)
		_objectives_box.add_child(line)
		if not done:
			first_open = false


func _update_team() -> void:
	var sig := ""
	for pid in GameState.players.keys():
		var p = _game.get_player_node(int(pid))
		var st := -1 if p == null else int(p.state)
		sig += "%d:%d:%s;" % [int(pid), st, str(p.station) if p != null else ""]
	if sig == _team_sig:
		return
	_team_sig = sig
	for c in _team_box.get_children():
		c.queue_free()
	_team_box.add_child(UITheme.make_label("الفريق", 22, UITheme.COL_INFO, true))
	for pid in GameState.players.keys():
		var info: Dictionary = GameState.players[pid]
		var p = _game.get_player_node(int(pid))
		var txt := str(info["name"]) + " — "
		var col: Color = UITheme.COL_TEXT
		if p == null:
			txt += "غير متصل"
			col = UITheme.COL_DIM
		elif p.state == Player.State.ACTIVE:
			txt += "نشط"
			col = UITheme.COL_GOOD
		elif p.state == Player.State.DOWNED:
			txt += "مصاب!"
			col = UITheme.COL_BAD
		elif p.state == Player.State.CAPTURED:
			txt += "مقبوض"
			col = Color(0.75, 0.6, 0.6)
		elif p.state == Player.State.SEATED:
			txt += "على القارب (" + str(WorldLayout.STATION_NAMES.get(p.station, "")) + ")"
			col = UITheme.COL_INFO
		_team_box.add_child(UITheme.make_label(txt, 21, col, p == _game.local_player()))


func _update_revive() -> void:
	if _game.revive.is_empty() or _game.local_player() == null or _game.local_player().state != Player.State.ACTIVE:
		_revive_panel.visible = false
		return
	var target_peer: int = int(_game.revive.keys()[0])
	var ratio := clampf(float(_game.revive[target_peer]["progress"]) / _game.REVIVE_TIME, 0.0, 1.0)
	_revive_panel.visible = true
	_revive_label.text = "جارٍ إنقاذ " + GameState.get_player_name(target_peer) + "..."
	_revive_bar.value = ratio * 100.0


func _update_boat_panel(lp) -> void:
	var boat: Boat = _game.boat
	var seated: bool = lp.state == Player.State.SEATED
	if not seated:
		_boat_panel.visible = false
		return
	_boat_panel.visible = true
	_boat_title.text = "محطة " + str(WorldLayout.STATION_NAMES.get(lp.station, ""))
	var speed_kmh := absf(boat.speed) * 3.6
	var t_now := Ocean.time_now()
	var wx: float = boat.global_position.x
	var wz: float = boat.global_position.z
	var heading := rad_to_deg(atan2(-sin(boat.yaw), cos(boat.yaw)))
	heading = fposmod(heading, 360.0)
	match lp.station:
		"driver":
			_boat_line1.text = "السرعة: %s كم/س   |   الوقود: %s٪   |   المحرك: %s" % [UITheme.arabic_digits(int(round(speed_kmh))), UITheme.arabic_digits(int(round(boat.fuel))), "يعمل" if boat.engine_on else "متوقف"]
			_boat_line2.text = "حرّك العصا للأعلى للتسريع، ويميناً/يساراً للتوجيه. اضغط «مغادرة المحطة» للنزول عند الرصيف."
			_bar_a_label.text = "الماء"
			_bar_a.value = boat.water
			_bar_a_label.visible = true
			_bar_a.visible = true
			_bar_b_label.visible = false
			_bar_b.visible = false
			_bar_c_label.visible = false
			_bar_c.visible = false
		"navigator":
			var lh := WorldLayout.LIGHTHOUSE_POS
			var dx := lh.x - wx
			var dz := lh.z - wz
			var dist := Vector2(dx, dz).length()
			var bearing := fposmod(rad_to_deg(atan2(dx, -dz)), 360.0)
			var rel := fposmod(bearing - heading + 180.0, 360.0) - 180.0
			var side := "أمامك مباشرة"
			if rel > 4.0:
				side = "إلى يمينك %s°" % UITheme.arabic_digits(int(round(absf(rel))))
			elif rel < -4.0:
				side = "إلى يسارك %s°" % UITheme.arabic_digits(int(round(absf(rel))))
			_boat_line1.text = "البوصلة: %s°   |   المنارة: %s م — %s" % [UITheme.arabic_digits(int(round(heading))), UITheme.arabic_digits(int(round(dist))), side]
			_boat_line2.text = _rock_warning(boat, wx, wz) + " اضغط باستمرار على «استخدام» لرفع المنظار."
			_bar_a_label.visible = false
			_bar_a.visible = false
			_bar_b_label.visible = false
			_bar_b.visible = false
			_bar_c_label.visible = false
			_bar_c.visible = false
		"mechanic":
			_boat_line1.text = "حرارة المحرك: %s°   |   الوقود: %s٪   |   حالة المحرك: %s٪" % [UITheme.arabic_digits(int(round(boat.engine_temp))), UITheme.arabic_digits(int(round(boat.fuel))), UITheme.arabic_digits(int(round(boat.engine_health)))]
			_boat_line2.text = "اضغط باستمرار على «استخدام» للصيانة: تبريد المحرك وإصلاح الأعطال. إن تجاوزت الحرارة ١٠٤° يتوقف المحرك."
			_bar_a_label.text = "حرارة"
			_bar_a_label.visible = true
			_bar_a.visible = true
			_bar_a.value = clampf(boat.engine_temp / boat.OVERHEAT_TEMP * 100.0, 0.0, 100.0)
			_bar_b_label.text = "وقود"
			_bar_b_label.visible = true
			_bar_b.visible = true
			_bar_b.value = boat.fuel
			_bar_c_label.text = "حالة"
			_bar_c_label.visible = true
			_bar_c.visible = true
			_bar_c.value = boat.engine_health
		"bailer":
			_boat_line1.text = "الماء داخل القارب: %s٪   |   استقرار القارب: %s٪" % [UITheme.arabic_digits(int(round(boat.water))), UITheme.arabic_digits(int(round(clampf(100.0 - boat.water, 0.0, 100.0))))]
			_boat_line2.text = "اضغط باستمرار على «استخدام» للتجفيف وتثبيت القارب. إذا وصل الماء إلى ١٠٠٪ يغرق القارب."
			_bar_a_label.text = "ماء"
			_bar_a_label.visible = true
			_bar_a.visible = true
			_bar_a.value = boat.water
			_bar_b_label.visible = false
			_bar_b.visible = false
			_bar_c_label.visible = false
			_bar_c.visible = false
	if boat.sunk:
		_boat_line1.text = "القارب يغرق!"
	elif boat.arrived:
		_boat_line1.text = "وصلتم إلى البر!"


func _rock_warning(boat: Boat, wx: float, wz: float) -> String:
	var fwd := Vector3(-sin(boat.yaw), 0.0, -cos(boat.yaw))
	var best_dist := 999.0
	var best_side := 0.0
	for r in WorldLayout.ROCKS:
		var d := Vector3(float(r[0]) - wx, 0.0, float(r[1]) - wz)
		var dist := d.length() - float(r[2])
		if dist < 62.0:
			var along := d.normalized().dot(fwd)
			if along > 0.35 and dist < best_dist:
				best_dist = dist
				best_side = d.normalized().dot(Vector3(cos(boat.yaw), 0.0, -sin(boat.yaw)))
	if best_dist > 900.0:
		return "لا صخور قريبة أمامك."
	var where := "أمامك" if absf(best_side) < 0.12 else ("إلى يمينك" if best_side > 0.0 else "إلى يسارك")
	return "⚠ صخرة %s على بعد %s م!" % [where, UITheme.arabic_digits(int(round(maxf(0.0, best_dist))))]


func _on_notice(text: String, color: Color) -> void:
	var l := UITheme.make_label(text, 23, color, true, HORIZONTAL_ALIGNMENT_CENTER)
	l.custom_minimum_size = Vector2(430, 0)
	_feed_box.add_child(l)
	_toasts.append({"label": l, "t": 6.0})
	while _toasts.size() > 5:
		var old: Dictionary = _toasts.pop_front()
		if is_instance_valid(old["label"]):
			old["label"].queue_free()


func _update_toasts(delta: float) -> void:
	var i := _toasts.size() - 1
	while i >= 0:
		var entry: Dictionary = _toasts[i]
		entry["t"] = float(entry["t"]) - delta
		var label: Label = entry["label"]
		if not is_instance_valid(label):
			_toasts.remove_at(i)
		else:
			label.modulate.a = clampf(float(entry["t"]) / 1.2, 0.0, 1.0)
			if float(entry["t"]) <= 0.0:
				label.queue_free()
				_toasts.remove_at(i)
		i -= 1


# ---------------------------------------------------------------- pause / settings

func _sync_controls() -> void:
	if _touch == null or not is_instance_valid(_touch):
		return
	var lp = _game.local_player() if (_game != null and is_instance_valid(_game)) else null
	_touch.set_seated_mode(lp != null and lp.state == Player.State.SEATED)
	_touch.set_controls_visible(not _paused and not _results_visible and not _settings_open and Campaign.phase != "ended")


func _on_phase_changed(phase: String) -> void:
	if phase == "playing":
		_results_visible = false
		_paused = false
		_pause_root.visible = false
		_settings_open = false
		_settings_holder.visible = false
		GameState.ui_lock = false
		if not Settings.is_mobile():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_sync_controls()


func _toggle_pause() -> void:
	if Campaign.phase == "ended" or _results_visible:
		return
	_paused = not _paused
	_pause_root.visible = _paused
	_pause_panel.visible = _paused
	_settings_holder.visible = false
	_settings_open = false
	GameState.ui_lock = _paused
	Audio.play_sfx("click", null, -8.0)
	if not Settings.is_mobile():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _paused else Input.MOUSE_MODE_CAPTURED
	_sync_controls()


func _open_settings() -> void:
	_settings_open = true
	_pause_panel.visible = false
	_settings_holder.visible = true
	for c in _settings_holder.get_children():
		c.queue_free()
	_settings_panel = SettingsPanel.new()
	_anchor_rect(_settings_panel, 0.5, 0.5, 0.5, 0.5, -400.0, -320.0, 400.0, 320.0)
	_settings_holder.add_child(_settings_panel)
	_settings_panel.closed.connect(_close_settings)


func _close_settings() -> void:
	_settings_open = false
	_settings_holder.visible = false
	_pause_panel.visible = true
	_sync_controls()


func _on_pause_restart() -> void:
	_paused = false
	_pause_root.visible = false
	GameState.ui_lock = false
	Campaign.request_restart_day()


func _on_pause_menu() -> void:
	_paused = false
	_pause_root.visible = false
	Campaign.request_to_menu()
