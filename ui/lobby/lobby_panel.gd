class_name LobbyPanel
extends PanelContainer
## LAN lobby panel (4 players max, host included): host / join, IP entry, connection
## status, player list, host start button and leave button.

signal closed

var join_mode: bool = false
var _status_label: Label
var _count_label: Label
var _players_box: VBoxContainer
var _ip_edit: LineEdit
var _ip_row: HBoxContainer
var _connect_btn: Button
var _start_btn: Button
var _leave_btn: Button
var _port_label: Label


func _ready() -> void:
	UITheme.rtl(self)
	custom_minimum_size = Vector2(640, 520)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var title := UITheme.make_label("غرفة اللعب الجماعي (LAN)", 34, UITheme.COL_ACCENT, true, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(title)

	_ip_row = HBoxContainer.new()
	_ip_row.add_theme_constant_override("separation", 10)
	v.add_child(_ip_row)
	var ip_lbl := UITheme.make_label("عنوان IP للمضيف:", 24)
	_ip_row.add_child(ip_lbl)
	_ip_edit = LineEdit.new()
	UITheme.style_line_edit(_ip_edit, 24)
	_ip_edit.placeholder_text = "مثال: 192.168.1.20"
	_ip_edit.text = "127.0.0.1"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_row.add_child(_ip_edit)
	_connect_btn = UITheme.make_button("اتصال", 24, true)
	_connect_btn.pressed.connect(_on_connect)
	_ip_row.add_child(_connect_btn)

	_port_label = UITheme.make_label("المنفذ المستخدم: ٢٤٦٨٠ — يجب أن تكون جميع الأجهزة على شبكة Wi-Fi نفسها.", 21, UITheme.COL_DIM)
	v.add_child(_port_label)

	_status_label = UITheme.make_label("", 24, UITheme.COL_INFO, true)
	v.add_child(_status_label)
	_count_label = UITheme.make_label("اللاعبون: ٠/٤", 24, UITheme.COL_TEXT, true)
	v.add_child(_count_label)

	var list_panel := UITheme.make_panel(Color(0.03, 0.05, 0.08, 0.9))
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(list_panel)
	_players_box = VBoxContainer.new()
	_players_box.add_theme_constant_override("separation", 4)
	list_panel.add_child(_players_box)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	v.add_child(buttons)
	_start_btn = UITheme.make_button("بدء الحملة", 30, true)
	_start_btn.pressed.connect(_on_start)
	buttons.add_child(_start_btn)
	_leave_btn = UITheme.make_button("مغادرة الغرفة", 26)
	_leave_btn.pressed.connect(_on_leave)
	buttons.add_child(_leave_btn)
	var close_btn := UITheme.make_button("رجوع", 26)
	close_btn.pressed.connect(_on_close)
	buttons.add_child(close_btn)

	Net.lobby_updated.connect(_refresh)
	Net.status_changed.connect(_refresh)
	GameState.players_changed.connect(_refresh)


func open(p_join_mode: bool) -> void:
	join_mode = p_join_mode
	visible = true
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	_status_label.text = Net.status_text
	var online := Net.is_online()
	_ip_row.visible = join_mode and not online
	_port_label.visible = not online
	_connect_btn.visible = join_mode and not online
	_start_btn.visible = Net.is_host()
	_start_btn.disabled = not Net.is_host() or GameState.players.is_empty()
	_leave_btn.visible = online
	_leave_btn.disabled = not online
	_count_label.text = "اللاعبون: %s/٤" % UITheme.arabic_digits(GameState.players.size())
	for c in _players_box.get_children():
		c.queue_free()
	if not online:
		_players_box.add_child(UITheme.make_label("لست في غرفة بعد." if join_mode else "اضغط «إنشاء غرفة» ثم اطلب من أصدقائك إدخال عنوان IP الخاص بك.", 22, UITheme.COL_DIM))
		return
	var host_id := GameState.host_peer_id()
	var ids: Array = GameState.players.keys()
	ids.sort()
	_players_box.add_child(UITheme.make_label("المضيف: " + GameState.get_player_name(host_id), 22, UITheme.COL_ACCENT, true))
	for pid in ids:
		var info: Dictionary = GameState.players[pid]
		var ch: Dictionary = GameState.CHARACTERS[int(info["char"]) % 4]
		var role := " [المضيف]" if int(info["slot"]) == 0 else ""
		var me := " (أنت)" if int(pid) == multiplayer.get_unique_id() else ""
		var line := "%s%s%s — %s: %s" % [str(info["name"]), role, me, str(ch["role"]), str(ch["name"])]
		var col: Color = ch["color"]
		_players_box.add_child(UITheme.make_label(line, 24, col, int(info["slot"]) == 0))
	if GameState.players.size() < GameState.MAX_PLAYERS:
		_players_box.add_child(UITheme.make_label("بانتظار انضمام لاعبين آخرين... (%d مقاعد شاغرة)" % (GameState.MAX_PLAYERS - GameState.players.size()), 21, UITheme.COL_DIM))


func _on_connect() -> void:
	Audio.play_sfx("click", null, -8.0)
	Settings.set_value("player_name", GameState.local_name())
	Settings.save_settings()
	Net.join_game(_ip_edit.text.strip_edges(), Net.DEFAULT_PORT)
	_refresh()


func _on_start() -> void:
	Audio.play_sfx("click", null, -8.0)
	Net.request_start_game()


func _on_leave() -> void:
	Audio.play_sfx("click", null, -8.0)
	Net.leave()
	_refresh()


func _on_close() -> void:
	if Net.is_online():
		Net.leave()
	visible = false
	closed.emit()
