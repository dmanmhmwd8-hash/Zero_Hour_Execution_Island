extends CanvasLayer
## Arabic RTL main menu for phones: single player, host / join LAN room, continue,
## settings, guide and exit. Uses anchors so it adapts to different phone screens.

var _root: Control
var _overlay: Control
var _lobby: LobbyPanel
var _settings: SettingsPanel
var _guide: PanelContainer
var _message: Label
var _name_edit: LineEdit
var _menu_box: VBoxContainer
var _lobby_join_mode: bool = false


func _ready() -> void:
	layer = 2
	if Net.is_online():
		Net.leave()
	GameState.game_active = false
	GameState.ui_lock = true
	GameState.in_lobby = false
	if not Settings.is_mobile():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.stop_all_ambience()
	Audio.play_music("planning")
	_build()


func _build() -> void:
	_root = Control.new()
	UITheme.full_rect(_root)
	add_child(_root)

	var bg := ColorRect.new()
	bg.color = Color(0.018, 0.028, 0.05, 1.0)
	UITheme.full_rect(bg)
	_root.add_child(bg)
	# Decorative night-sea bands + moon glow.
	var sea := ColorRect.new()
	sea.color = Color(0.03, 0.07, 0.12, 1.0)
	sea.anchor_left = 0.0
	sea.anchor_right = 1.0
	sea.anchor_top = 0.72
	sea.anchor_bottom = 1.0
	sea.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_root.add_child(sea)
	var glow := ColorRect.new()
	glow.color = Color(1.0, 0.85, 0.55, 0.07)
	glow.anchor_left = 0.08
	glow.anchor_right = 0.34
	glow.anchor_top = 0.1
	glow.anchor_bottom = 0.95
	_root.add_child(glow)
	var band := ColorRect.new()
	band.color = Color(1.0, 0.72, 0.3, 0.5)
	band.anchor_left = 0.0
	band.anchor_right = 1.0
	band.anchor_top = 0.72
	band.anchor_bottom = 0.72
	band.offset_bottom = 2.0
	_root.add_child(band)

	# ---- Title block (top right, RTL).
	var title_box := VBoxContainer.new()
	title_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	title_box.anchor_left = 0.42
	title_box.anchor_right = 0.97
	title_box.anchor_top = 0.06
	title_box.anchor_bottom = 0.42
	title_box.offset_left = 0.0
	title_box.offset_right = 0.0
	title_box.add_theme_constant_override("separation", 0)
	_root.add_child(title_box)
	var t1 := UITheme.make_label("ساعة الصفر", 86, UITheme.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_RIGHT)
	title_box.add_child(t1)
	var t2 := UITheme.make_label("جزيرة الإعدام", 54, UITheme.COL_TEXT, true, HORIZONTAL_ALIGNMENT_RIGHT)
	title_box.add_child(t2)
	var t3 := UITheme.make_label("سجن عسكري معزول... سبعة أيام... وطريق واحد للنجاة نحو ضوء المنارة.", 25, UITheme.COL_DIM, false, HORIZONTAL_ALIGNMENT_RIGHT)
	title_box.add_child(t3)

	# ---- Name field (left column).
	var left_box := VBoxContainer.new()
	left_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	left_box.anchor_left = 0.04
	left_box.anchor_right = 0.38
	left_box.anchor_top = 0.08
	left_box.anchor_bottom = 0.66
	left_box.add_theme_constant_override("separation", 10)
	_root.add_child(left_box)
	left_box.add_child(UITheme.make_label("اسم اللاعب (يظهر لزملائك)", 24, UITheme.COL_INFO, true))
	_name_edit = LineEdit.new()
	UITheme.style_line_edit(_name_edit, 28)
	_name_edit.max_length = 16
	_name_edit.text = GameState.local_name()
	_name_edit.text_changed.connect(_on_name_changed)
	left_box.add_child(_name_edit)
	var story := UITheme.make_label("أربعة سجناء محكوم عليهم بالإعدام في جزيرة صخرية. خلال الأيام الستة الأولى تخططون وتستكشفون وتجمعون الأدوات... وفي اليوم السابع تهربون من الزنازين، تعبرون الساحة، تجهّزون القارب، وتبحرون عبر البحر الهائج إلى المنارة.\n\nاللعب الفردي يعمل دون شبكة، ويمكن لأربعة لاعبين اللعب معاً عبر Wi-Fi.", 22, UITheme.COL_DIM)
	story.custom_minimum_size = Vector2(0, 180)
	left_box.add_child(story)
	_message = UITheme.make_label("", 23, UITheme.COL_BAD, true)
	left_box.add_child(_message)

	# ---- Buttons (right column).
	_menu_box = VBoxContainer.new()
	_menu_box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_menu_box.anchor_left = 0.56
	_menu_box.anchor_right = 0.96
	_menu_box.anchor_top = 0.46
	_menu_box.anchor_bottom = 0.97
	_menu_box.add_theme_constant_override("separation", 8)
	_root.add_child(_menu_box)

	var start_btn := UITheme.make_button("ابدأ اللعبة (لاعب فردي)", 30, true)
	start_btn.pressed.connect(_on_single_player)
	_menu_box.add_child(start_btn)
	if Campaign.has_save():
		var cont_btn := UITheme.make_button("متابعة الحملة المحفوظة (اليوم %s)" % UITheme.arabic_digits(clampi(int(Campaign.read_save().get("day", 1)), 1, 7)), 27)
		cont_btn.pressed.connect(_on_continue)
		_menu_box.add_child(cont_btn)
	var host_btn := UITheme.make_button("إنشاء غرفة", 28)
	host_btn.pressed.connect(_on_host)
	_menu_box.add_child(host_btn)
	var join_btn := UITheme.make_button("الانضمام إلى غرفة", 28)
	join_btn.pressed.connect(_on_join)
	_menu_box.add_child(join_btn)
	var settings_btn := UITheme.make_button("الإعدادات", 28)
	settings_btn.pressed.connect(_on_settings)
	_menu_box.add_child(settings_btn)
	var guide_btn := UITheme.make_button("دليل اللعبة", 28)
	guide_btn.pressed.connect(_on_guide)
	_menu_box.add_child(guide_btn)
	var quit_btn := UITheme.make_button("خروج", 26)
	quit_btn.pressed.connect(_on_quit)
	_menu_box.add_child(quit_btn)

	# ---- Overlay holder (lobby, settings, guide).
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.62)
	UITheme.full_rect(dim)
	_root.add_child(dim)
	_overlay = Control.new()
	UITheme.full_rect(_overlay)
	_root.add_child(_overlay)
	_overlay.visible = false

	_lobby = LobbyPanel.new()
	_lobby.visible = false
	_center_in_overlay(_lobby, 680.0, 560.0)
	_lobby.closed.connect(_hide_overlay)
	_overlay.add_child(_lobby)

	_build_guide()


func _center_in_overlay(c: Control, w: float, h: float) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = -w * 0.5
	c.offset_right = w * 0.5
	c.offset_top = -h * 0.5
	c.offset_bottom = h * 0.5


func _show_overlay() -> void:
	_overlay.visible = true


func _hide_overlay() -> void:
	_overlay.visible = false
	_lobby.visible = false
	if _settings != null and is_instance_valid(_settings):
		_settings.queue_free()
		_settings = null
	if _guide != null:
		_guide.visible = false


func _on_name_changed(text: String) -> void:
	var n := text.strip_edges()
	if n == "":
		return
	Settings.set_value("player_name", n.left(16))
	Settings.save_settings()


func _on_single_player() -> void:
	Audio.play_sfx("click", null, -6.0)
	_message.text = ""
	if not Net.host_game(Net.DEFAULT_PORT, true):
		_message.text = Net.last_error
		return
	Net.request_start_game()


func _on_continue() -> void:
	Audio.play_sfx("click", null, -6.0)
	_message.text = ""
	if not Net.host_game(Net.DEFAULT_PORT, true):
		_message.text = Net.last_error
		return
	Net.request_continue_game()


func _on_host() -> void:
	Audio.play_sfx("click", null, -6.0)
	_message.text = ""
	if not Net.host_game(Net.DEFAULT_PORT, false):
		_message.text = Net.last_error
		return
	_lobby_join_mode = false
	_show_overlay()
	_lobby.open(false)


func _on_join() -> void:
	Audio.play_sfx("click", null, -6.0)
	_message.text = ""
	_lobby_join_mode = true
	_show_overlay()
	_lobby.open(true)


func _on_settings() -> void:
	Audio.play_sfx("click", null, -6.0)
	_show_overlay()
	if _settings != null and is_instance_valid(_settings):
		_settings.queue_free()
	_settings = SettingsPanel.new()
	_center_in_overlay(_settings, 820.0, 640.0)
	_overlay.add_child(_settings)
	_settings.closed.connect(_hide_overlay)


func _on_guide() -> void:
	Audio.play_sfx("click", null, -6.0)
	_show_overlay()
	_guide.visible = true


func _on_quit() -> void:
	get_tree().quit()


func _build_guide() -> void:
	_guide = UITheme.make_panel(Color(0.045, 0.07, 0.105, 0.97))
	_center_in_overlay(_guide, 900.0, 620.0)
	_guide.visible = false
	_overlay.add_child(_guide)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_guide.add_child(v)
	v.add_child(UITheme.make_label("دليل اللعبة", 36, UITheme.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var text := UITheme.make_label(
		"التحكم باللمس:\n" +
		"• العصا اليسرى: الحركة. وفي القارب: للأعلى تسريع، ويميناً ويساراً توجيه.\n" +
		"• اسحب على يمين الشاشة: النظر حولك.\n" +
		"• زر «تفاعل»: فتح الأبواب، التقاط الأدوات، القراءة، تسليم الأدوات، ركوب محطات القارب. اضغط باستمرار عليه لإنقاذ زميل ساقط.\n" +
		"• زر «استخدام»: رمي الحجر للتشتيت، وفي القارب: صيانة المحرك أو تجفيف الماء (باستمرار)، والمنظار للملاح (باستمرار).\n" +
		"• زر «إسقاط / إنقاذ»: إسقاط الغرض المحمول، أو «مغادرة المحطة» على القارب. اضغطه باستمرار لإنقاذ زميل أيضاً.\n" +
		"• أزرار «جري»، «انحناء» (تبديل)، «قفز»، و«قائمة».\n\n" +
		"الأيام السبعة:\n" +
		"• الأيام ١–٦: عشر دقائق لكل يوم للتخطيط: استكشفوا السجن، اقرأوا اللوحات الأربع (جدول الدوريات، رموز البوابة، مخطط الصرف، مخزن معدات النجاة) في غرفة الحراس والتخزين وغرفة التحكم وتحت الرصيف.\n" +
		"• اليوم السابع (١٥ دقيقة): اكسروا قفل زنزانتكم بالقضيب الحديدي، خذوا بطاقة المرور من غرفة الحراس، اعبروا الساحة، افتحوا بوابة الميناء من غرفة التحكم (أو برموز البوابة)، جهّزوا القارب بالأدوات الأربع، ثم أبحروا إلى المنارة.\n\n" +
		"الأدوات الأربع للقارب: مقص حديد (قص السلسلة)، جالون وقود، مجاديف وسترات نجاة، ومفتاح التشغيل (في مكتب قائد الميناء).\n\n" +
		"الحراس:\n" +
		"• لا يرون في الظلام جيداً. الانحناء يخفض الضوضاء والظهور. الكشافات تكشفكم. راقبوا مؤشري الانتباه والضوضاء.\n" +
		"• عند رؤيتكم يطاردونكم. من يُمسك يصبح «مصاباً» وتبدأ مهلة الإنقاذ؛ أنقذه زميلك بالضغط المستمر على «تفاعل». إذا انتهت المهلة يُقبض عليك.\n" +
		"• إذا قُبض على الجميع أو انتهى الوقت يوم السابع أو غرق القارب، تفشلون وتعيدون اليوم نفسه مع الاحتفاظ بما اكتشفتموه في الأيام السابقة.\n\n" +
		"محطات القارب:\n" +
		"• السائق: التوجيه والتسريع. الملاح: البوصلة والمنظار والتحذير من الصخور. الميكانيكي: حرارة المحرك والوقود والصيانة. المنقذ: تفريغ الماء واستقرار القارب.\n\n" +
		"اللعب الجماعي (Wi-Fi):\n" +
		"• صاحب الغرفة يضغط «إنشاء غرفة» ثم «بدء الحملة». الباقون يضغطون «الانضمام إلى غرفة» ويكتبون عنوان IP للمضيف (يظهر في إعدادات Wi-Fi بالجوال). حتى ٤ لاعبين.", 22, UITheme.COL_TEXT)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(text)
	var close_btn := UITheme.make_button("رجوع", 26)
	close_btn.pressed.connect(_hide_overlay)
	v.add_child(close_btn)
