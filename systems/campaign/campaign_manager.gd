extends Node
## Campaign autoload: seven-day campaign (6 x 10 min planning + 15 min escape day),
## day transitions, day restarts, persistent discoveries, objectives and win/lose.

signal state_changed
signal day_started(day: int, reset_type: String)
signal day_transition(day: int, reset_type: String, title: String, subtitle: String, lines: Array, duration: float)
signal phase_changed(phase: String)
signal objectives_changed
signal discoveries_changed
signal results_shown(result: Dictionary)
signal toast(text: String, color: Color)
signal day_failed_pending_restart()

const TOTAL_DAYS := 7
const DAY_LENGTH := 600.0
const DAY7_LENGTH := 900.0
const TRANSITION_TIME := 6.5
const RESTART_TRANSITION_TIME := 4.0
const SYNC_INTERVAL := 0.5
const GAME_SCENE := "res://scenes/game/game.tscn"
const SAVE_PATH := "user://campaign_save.json"

const DAY_INFO: Array = [
	{"title": "اليوم الأول: الاستكشاف", "subtitle": "تعرّف على السجن وممراته، وراقب الحارس من بعيد.",
		"lines": ["الجزيرة صخرية معزولة وسط البحر.", "في الزنازين أربعة محكوم عليهم بالإعدام.", "أمامكم سبعة أيام قبل تنفيذ الحكم.", "استكشفوا بهدوء... ولا تلفتوا الانتباه."]},
	{"title": "اليوم الثاني: جمع المعلومات", "subtitle": "راقب دوريات الحراس واكتشف جدول الحراسة.",
		"lines": ["الحراس يبدّلون مساراتهم كل ليلة.", "جدول الدوريات في غرفة الحراس.", "من يعرفه، يعرف متى يتحرك وكيف يختبئ."]},
	{"title": "اليوم الثالث: طرق الهروب", "subtitle": "ابحث عن مخرج بديل وعن رموز تفتح الطريق.",
		"lines": ["البوابة الرئيسية ليست الطريق الوحيد.", "في غرفة التخزين مخطط قديم...", "وفي غرفة التحكم رموز قد تختصر عليكم الكثير."]},
	{"title": "اليوم الرابع: الأدوات والموارد", "subtitle": "اجمع ما تستطيع من أدوات وموارد.",
		"lines": ["الموارد قليلة، والوقت أقل.", "كل غرض تحملونه قد يغيّر مسار الهروب.", "الأحجار تشتّت الحراس، والقضيب يكسر الأقفال."]},
	{"title": "اليوم الخامس: التحضير والتنسيق", "subtitle": "وزّعوا الأدوار ونسّقوا الخطة بينكم.",
		"lines": ["أربعة رجال... أربعة أدوار.", "من يحمل الثقيل؟ ومن يراقب الطريق؟", "الفريق الذي لا يتكلم، يخسر."]},
	{"title": "اليوم السادس: التحضير النهائي", "subtitle": "غداً موعد الإعدام. راجعوا كل شيء.",
		"lines": ["لم يبقَ سوى يوم واحد.", "غداً تُفتح أبواب الزنازين... أو تُنفَّذ الأحكام.", "تأكدوا أن كل شيء في مكانه."]},
	{"title": "اليوم السابع: يوم الهروب", "subtitle": "اهربوا من الزنازين، اعبروا الساحة، جهّزوا القارب، وأبحروا إلى المنارة.",
		"lines": ["فجر اليوم السابع. الحراس في آخر جولة قبل الإعدام.", "اضغطوا E على قضيب الحديد في الزنزانة لكسر القفل.", "خذوا بطاقة المرور من غرفة الحراس لفتح البوابة.", "اعبروا الساحة، افتحوا بوابة الميناء من غرفة التحكم.", "جهّزوا القارب بالأدوات الأربع ثم أبحروا نحو ضوء المنارة.", "أمامكم خمس عشرة دقيقة."]},
]

const DISCOVERIES := {
	"patrol_knowledge": {"title": "جدول الدوريات", "obj": "info_patrol",
		"text": "حفظت جدول الدوريات! ستظهر حالة الحراس ومواقعهم على الشاشة، وتتوقع خطواتهم."},
	"security_codes": {"title": "رموز البوابة", "obj": "info_codes",
		"text": "عرفت رموز بوابة الميناء! يمكنكم فتحها من لوحة المفاتيح قرب البوابة دون إثارة إنذار."},
	"alternate_route": {"title": "المخرج البديل", "obj": "info_route",
		"text": "اكتشفت فتحة الصرف في غرفة التخزين! فُتح طريق جانبي من التخزين إلى الساحة."},
	"prep_oars": {"title": "مخزن معدات النجاة", "obj": "info_prep",
		"text": "وجدت مجاديف وسترات نجاة مخبأة! ستكون جاهزة على القارب منذ بداية اليوم السابع."},
}

const LIGHTHOUSE_INFO := "ملاحظة على الجدار: «إذا أفلت القارب، أبحر شمالاً نحو ضوء المنارة. الصخور قاتلة ليلاً، والحواجز···» والباقي ممحى."

var campaign_seed: int = 0
var day: int = 1
var time_left: float = DAY_LENGTH
var phase: String = "idle"
var elapsed_total: float = 0.0
var escape_elapsed: float = 0.0
var restarts: int = 0
var discoveries: Dictionary = {}
var flags: Dictionary = {}
var layout: Dictionary = {}
var objectives: Array = []
var results: Dictionary = {}
var transition_duration: float = 0.0
var time_scale: float = 1.0

var _transition_left: float = 0.0
var _sync_timer: float = 0.0
var _sync_warned: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func is_server() -> bool:
	return multiplayer.is_server()


func day_length(d: int) -> float:
	return DAY7_LENGTH if d >= TOTAL_DAYS else DAY_LENGTH


func is_escape_day() -> bool:
	return day >= TOTAL_DAYS


func day_title(d: int) -> String:
	return str(DAY_INFO[clampi(d - 1, 0, TOTAL_DAYS - 1)]["title"])


func current_phase_text() -> String:
	if day >= TOTAL_DAYS:
		var stage := 0
		if flags.get("harbor_gate_open", false):
			stage = 1
		if flags.get("boat_ready", false):
			stage = 2
		if flags.get("boat_departed", false):
			stage = 3
		if flags.get("boat_arrived", false):
			stage = 4
		return ["١. الهروب من الزنازين", "٢. عبور الساحة والميناء", "٣. تجهيز القارب", "٤. الإبحار إلى المنارة", "اكتمل الهروب"][stage]
	return ["", "الاستكشاف", "جمع المعلومات", "طرق الهروب", "الأدوات والموارد", "التحضير والتنسيق", "التحضير النهائي"][clampi(day, 0, 6)]


# ---------------------------------------------------------------- campaign start

func begin_new_campaign(seed_override: int = -1) -> void:
	if not is_server():
		return
	var s := seed_override
	if s < 0:
		s = int(Time.get_unix_time_from_system()) ^ (randi() & 0xFFFFF)
	var lay := ItemDatabase.build_layout(s)
	var guard := 0
	while not ItemDatabase.validate_layout(lay) and guard < 20:
		s += 1
		lay = ItemDatabase.build_layout(s)
		guard += 1
	campaign_seed = s
	layout = lay
	day = 1
	discoveries = {}
	flags = {}
	restarts = 0
	elapsed_total = 0.0
	escape_elapsed = 0.0
	results = {}
	phase = "idle"
	_sync_warned = false
	_refresh_objectives()
	_delete_save()
	Net.go_to_scene(GAME_SCENE)


func begin_continue_campaign() -> void:
	if not is_server():
		return
	var data := read_save()
	if data.is_empty():
		begin_new_campaign()
		return
	campaign_seed = int(data.get("seed", 0))
	day = clampi(int(data.get("day", 1)), 1, TOTAL_DAYS)
	discoveries = data.get("discoveries", {})
	flags = {}
	restarts = 0
	elapsed_total = float(data.get("elapsed", 0.0))
	escape_elapsed = 0.0
	results = {}
	phase = "idle"
	_sync_warned = false
	layout = data.get("layout", ItemDatabase.build_layout(campaign_seed))
	if not ItemDatabase.validate_layout(layout):
		layout = ItemDatabase.build_layout(campaign_seed)
	_refresh_objectives()
	Net.go_to_scene(GAME_SCENE)


## Called by the game world (server) once the island is built and players spawned.
func notify_world_ready() -> void:
	if not is_server() or phase != "idle":
		return
	_enter_day("new_campaign" if day == 1 and elapsed_total <= 0.01 else "continue")


# ---------------------------------------------------------------- day flow

func snapshot() -> Dictionary:
	return {
		"day": day, "time_left": time_left, "phase": phase, "discoveries": discoveries.duplicate(),
		"flags": flags.duplicate(), "seed": campaign_seed, "layout": layout.duplicate(true),
		"restarts": restarts, "elapsed": elapsed_total, "escape_elapsed": escape_elapsed,
		"objectives": objectives.duplicate(true),
	}


func _apply_snapshot(s: Dictionary) -> void:
	day = int(s.get("day", 1))
	time_left = float(s.get("time_left", day_length(day)))
	discoveries = s.get("discoveries", {})
	flags = s.get("flags", {})
	campaign_seed = int(s.get("seed", 0))
	layout = s.get("layout", {})
	restarts = int(s.get("restarts", 0))
	elapsed_total = float(s.get("elapsed", 0.0))
	escape_elapsed = float(s.get("escape_elapsed", 0.0))
	phase = str(s.get("phase", "playing"))
	objectives = s.get("objectives", [])
	_refresh_objectives_local_only()


func _enter_day(reset_type: String) -> void:
	time_left = day_length(day)
	if day >= TOTAL_DAYS:
		escape_elapsed = 0.0
	phase = "transition"
	var dur := TRANSITION_TIME if reset_type != "restart_day" and reset_type != "continue" else RESTART_TRANSITION_TIME
	if reset_type == "continue":
		dur = 3.5
	transition_duration = dur
	_transition_left = dur
	var info: Dictionary = DAY_INFO[clampi(day - 1, 0, TOTAL_DAYS - 1)]
	var title: String = str(info["title"])
	var subtitle: String = str(info["subtitle"])
	var lines: Array = info["lines"].duplicate()
	if reset_type == "restart_day":
		title = "إعادة " + title
		subtitle = "عودة إلى بداية اليوم. التقدم المحفوظ من الأيام السابقة باقٍ."
		lines = ["الفشل ليس النهاية.", "أعيدوا ترتيب الخطة، وتحركوا بحذر أكبر."]
	# Send the snapshot to clients first so that all world RPCs sent from the
	# day_started handler arrive after their world has been reset.
	rpc("_client_begin_day", snapshot(), reset_type, title, subtitle, lines, dur)
	day_started.emit(day, reset_type)
	_refresh_objectives()
	_emit_state()
	phase_changed.emit(phase)
	day_transition.emit(day, reset_type, title, subtitle, lines, dur)


func _advance_day() -> void:
	day += 1
	flags = {}
	_enter_day("new_day")
	save_progress()


func _set_phase(new_phase: String) -> void:
	phase = new_phase
	phase_changed.emit(phase)
	_emit_state()
	rpc("_client_phase", phase, time_left)


func _emit_state() -> void:
	state_changed.emit()


func _process(delta: float) -> void:
	if not is_server():
		return
	if phase == "transition":
		_transition_left -= delta * time_scale
		if _transition_left <= 0.0:
			_set_phase("playing")
	elif phase == "playing":
		time_left -= delta * time_scale
		elapsed_total += delta * time_scale
		if day >= TOTAL_DAYS:
			escape_elapsed += delta * time_scale
		_sync_timer -= delta
		if _sync_timer <= 0.0:
			_sync_timer = SYNC_INTERVAL
			rpc("_client_time", time_left, elapsed_total, escape_elapsed)
		if time_left <= 0.0:
			time_left = 0.0
			if day < TOTAL_DAYS:
				_advance_day()
			else:
				fail_day("انتهى الوقت قبل أن يصل الفريق إلى البر.")


# ---------------------------------------------------------------- objectives & discoveries

func _refresh_objectives() -> void:
	_refresh_objectives_local_only()
	rpc("_client_objectives", objectives)


func _refresh_objectives_local_only() -> void:
	var list: Array = []
	if day >= TOTAL_DAYS:
		list.append({"id": "d7_cells", "text": "اهربوا من الزنازين واخرجوا من عنبر السجن", "done": bool(flags.get("cells_escaped", false))})
		list.append({"id": "d7_court", "text": "اعبروا الساحة العسكرية وافتحوا بوابة الميناء", "done": bool(flags.get("harbor_gate_open", false))})
		list.append({"id": "d7_boat", "text": "جهّزوا القارب: السلسلة، الوقود، معدات النجاة، المفتاح", "done": bool(flags.get("boat_ready", false))})
		list.append({"id": "d7_sea", "text": "أبحروا عبر البحر إلى ضوء المنارة", "done": bool(flags.get("boat_arrived", false))})
	else:
		var pending := 0
		for id in ["patrol_knowledge", "security_codes", "alternate_route", "prep_oars"]:
			var done := bool(discoveries.get(id, false))
			if not done:
				pending += 1
			list.append({"id": str(DISCOVERIES[id]["obj"]), "text": "اعثر على " + str(DISCOVERIES[id]["title"]), "done": done})
		list.append({"id": "d_prep", "text": "أكمل الاكتشافات الأربعة قبل يوم الهروب", "done": pending == 0})
	objectives = list
	objectives_changed.emit()


func set_flag(flag_name: String, value: bool) -> void:
	if not is_server():
		return
	if bool(flags.get(flag_name, false)) == value:
		return
	flags[flag_name] = value
	_refresh_objectives()
	rpc("_client_flags", flags.duplicate())
	_emit_state()


func discover(id: String) -> bool:
	if not is_server() or not DISCOVERIES.has(id):
		return false
	if bool(discoveries.get(id, false)):
		return false
	discoveries[id] = true
	_refresh_objectives()
	rpc("_client_discover", id, discoveries.duplicate())
	var info: Dictionary = DISCOVERIES.get(id, {})
	var msg := "اكتشاف: " + str(info.get("title", id)) + " — " + str(info.get("text", ""))
	discoveries_changed.emit()
	toast.emit(msg, Color(0.55, 0.9, 1.0))
	rpc("_client_toast", msg, Color(0.55, 0.9, 1.0))
	save_progress()
	return true


func _discovery_local(id: String) -> void:
	var info: Dictionary = DISCOVERIES.get(id, {})
	discoveries_changed.emit()
	toast.emit("اكتشاف: " + str(info.get("title", id)) + " — " + str(info.get("text", "")), Color(0.55, 0.9, 1.0))


func has_discovery(id: String) -> bool:
	return bool(discoveries.get(id, false))


# ---------------------------------------------------------------- win / lose

func _build_result(win: bool, reason: String) -> Dictionary:
	var completed: Array = []
	var incomplete: Array = []
	for o in objectives:
		if bool(o["done"]):
			completed.append(str(o["text"]))
		else:
			incomplete.append(str(o["text"]))
	var names: Array = []
	for pid in GameState.players.keys():
		names.append(str(GameState.players[pid]["name"]))
	return {
		"win": win, "day": day, "reason": reason, "completed": completed, "incomplete": incomplete,
		"discoveries": discoveries.size(), "elapsed": elapsed_total, "escape_elapsed": escape_elapsed,
		"restarts": restarts, "players": names, "seed": campaign_seed,
	}


func fail_day(reason: String) -> void:
	if not is_server() or phase == "ended" or phase == "idle":
		return
	phase = "ended"
	results = _build_result(false, reason)
	_set_phase_local_ended()
	rpc("_client_result", results)
	_on_result_local(results)


func win_campaign() -> void:
	if not is_server() or phase == "ended":
		return
	flags["boat_arrived"] = true
	_refresh_objectives()
	phase = "ended"
	results = _build_result(true, "")
	_set_phase_local_ended()
	rpc("_client_result", results)
	_on_result_local(results)


func _set_phase_local_ended() -> void:
	phase_changed.emit(phase)
	_emit_state()


func _on_result_local(result: Dictionary) -> void:
	results = result
	results_shown.emit(result)


# ---------------------------------------------------------------- restart requests

func request_restart_day() -> void:
	if multiplayer.is_server():
		_do_restart_day()
	else:
		rpc_id(1, "_rpc_restart_day")


func request_new_campaign() -> void:
	if multiplayer.is_server():
		_do_new_campaign()
	else:
		rpc_id(1, "_rpc_new_campaign")


func request_to_menu() -> void:
	if multiplayer.is_server():
		_do_to_menu()
	else:
		rpc_id(1, "_rpc_to_menu")


@rpc("any_peer", "call_remote", "reliable")
func _rpc_restart_day() -> void:
	if not is_server():
		return
	if multiplayer.get_remote_sender_id() != GameState.host_peer_id() or multiplayer.get_remote_sender_id() == 1:
		return
	_do_restart_day()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_new_campaign() -> void:
	if not is_server():
		return
	if multiplayer.get_remote_sender_id() != GameState.host_peer_id() or multiplayer.get_remote_sender_id() == 1:
		return
	_do_new_campaign()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_to_menu() -> void:
	if not is_server():
		return
	if multiplayer.get_remote_sender_id() != GameState.host_peer_id() or multiplayer.get_remote_sender_id() == 1:
		return
	_do_to_menu()


func _do_restart_day() -> void:
	if not is_server():
		return
	restarts += 1
	results = {}
	flags = {}
	_enter_day("restart_day")


func _do_new_campaign() -> void:
	if not is_server():
		return
	var s := int(Time.get_unix_time_from_system()) ^ (randi() & 0xFFFFF)
	var lay := ItemDatabase.build_layout(s)
	while not ItemDatabase.validate_layout(lay):
		s += 1
		lay = ItemDatabase.build_layout(s)
	campaign_seed = s
	layout = lay
	day = 1
	discoveries = {}
	flags = {}
	restarts = 0
	escape_elapsed = 0.0
	results = {}
	_refresh_objectives()
	_delete_save()
	_enter_day("new_campaign")


func _do_to_menu() -> void:
	if not is_server():
		return
	phase = "idle"
	rpc("_client_to_menu")
	get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn")


# ---------------------------------------------------------------- save / load

func save_progress() -> void:
	if not is_server() or phase == "idle" or phase == "ended":
		return
	var data := {"day": day, "seed": campaign_seed, "discoveries": discoveries, "elapsed": elapsed_total, "layout": layout}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("تعذر حفظ تقدم الحملة.")
		return
	f.store_string(JSON.stringify(data))


func read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func has_save() -> bool:
	var d := read_save()
	return not d.is_empty() and int(d.get("day", 0)) >= 1


func _delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


# ---------------------------------------------------------------- RPC (server -> clients)

@rpc("authority", "call_remote", "reliable")
func _client_begin_day(snap: Dictionary, reset_type: String, title: String, subtitle: String, lines: Array, duration: float) -> void:
	_apply_snapshot(snap)
	transition_duration = duration
	day_started.emit(day, reset_type)
	_refresh_objectives_local_only()
	objectives_changed.emit()
	_emit_state()
	phase_changed.emit(phase)
	day_transition.emit(day, reset_type, title, subtitle, lines, duration)


@rpc("authority", "call_remote", "reliable")
func _client_phase(new_phase: String, time_value: float) -> void:
	phase = new_phase
	time_left = time_value
	phase_changed.emit(phase)
	_emit_state()


@rpc("authority", "call_remote", "unreliable")
func _client_time(time_value: float, elapsed: float, escape: float) -> void:
	time_left = time_value
	elapsed_total = elapsed
	escape_elapsed = escape
	_emit_state()


@rpc("authority", "call_remote", "reliable")
func _client_objectives(list: Array) -> void:
	objectives = list
	objectives_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _client_flags(new_flags: Dictionary) -> void:
	flags = new_flags
	_refresh_objectives_local_only()
	objectives_changed.emit()
	_emit_state()


@rpc("authority", "call_remote", "reliable")
func _client_discover(id: String, all_discoveries: Dictionary) -> void:
	discoveries = all_discoveries
	_refresh_objectives_local_only()
	objectives_changed.emit()
	_discovery_local(id)
	_emit_state()


@rpc("authority", "call_remote", "reliable")
func _client_toast(text: String, color: Color) -> void:
	toast.emit(text, color)


@rpc("authority", "call_remote", "reliable")
func _client_result(result: Dictionary) -> void:
	phase = "ended"
	_set_phase_local_ended()
	_on_result_local(result)


@rpc("authority", "call_remote", "reliable")
func _client_to_menu() -> void:
	phase = "idle"


## Called by GameWorld on clients when the scene becomes ready after the server started the day.
func client_apply_current() -> void:
	if phase == "idle":
		return
	_refresh_objectives_local_only()
	objectives_changed.emit()
	day_started.emit(day, "resync")
	_emit_state()
	phase_changed.emit(phase)
