class_name EventDirector
extends Node
## Dynamic Event Director. The host picks events from a validated catalog using the
## campaign seed, applies their effects and synchronizes them to all peers.
## No event can permanently block mandatory progression.

signal event_started(event_id: String, display_name: String, description: String, duration: float)
signal event_ended(event_id: String, display_name: String)

const FIRST_DELAY := 75.0
const MIN_GAP := 70.0
const MAX_GAP := 115.0
const MAX_ACTIVE := 2

## Validated event catalog. Effects are applied through GameWorld.apply_event().
const EVENTS: Array = [
	{"id": "power_outage", "name": "انقطاع الكهرباء", "desc": "انطفأت الكشافات وأضواء الساحة مؤقتاً. الحراس يرون أقل... وأنتم أيضاً.", "duration": 22.0, "min_day": 1, "max_day": 7, "weight": 3.0, "cooldown": 90.0},
	{"id": "surprise_inspection", "name": "تفتيش مفاجئ", "desc": "تفتيش مفاجئ في العنبر! أحد الحراس يتجه إلى الممرات الآن.", "duration": 26.0, "min_day": 2, "max_day": 7, "weight": 3.0, "cooldown": 95.0},
	{"id": "reinforcement", "name": "تعزيز الحراسة", "desc": "تعزيزات أمنية: الحراس أسرع وأكثر يقظة خلال الحدث.", "duration": 28.0, "min_day": 2, "max_day": 7, "weight": 2.5, "cooldown": 100.0},
	{"id": "rain", "name": "مطر غزير", "desc": "مطر غزير يخفي خطواتكم... ويحدّ من مدى الرؤية.", "duration": 34.0, "min_day": 1, "max_day": 7, "weight": 3.0, "cooldown": 85.0},
	{"id": "fog", "name": "ضباب بحري", "desc": "ضباب كثيف يلفّ الجزيرة. الرؤية تنخفض للجميع.", "duration": 30.0, "min_day": 1, "max_day": 7, "weight": 2.5, "cooldown": 85.0},
	{"id": "generator_test", "name": "اختبار المولد", "desc": "اختبار للمولد: أنظمة الإنذار أصبحت أكثر حساسية.", "duration": 22.0, "min_day": 3, "max_day": 7, "weight": 2.0, "cooldown": 95.0},
	{"id": "harbor_patrol", "name": "دورية في الميناء", "desc": "حارس الميناء يغادر مساره المعتاد ويتجه نحو الرصيف.", "duration": 30.0, "min_day": 3, "max_day": 7, "weight": 2.0, "cooldown": 100.0},
	{"id": "storm_warning", "name": "تحذير عاصفة بحرية", "desc": "رياح قوية: البحر يرمي مياهاً أكثر داخل القارب.", "duration": 40.0, "min_day": 7, "max_day": 7, "weight": 3.0, "cooldown": 80.0, "needs_sea": true},
]

var active: Dictionary = {}      # event_id -> time_left
var cooldowns: Dictionary = {}   # event_id -> time_left
var _next_in: float = FIRST_DELAY
var _rng := RandomNumberGenerator.new()
var _running: bool = false
var _seeded: bool = false


func start_director() -> void:
	if not multiplayer.is_server():
		return
	_rng.seed = hash(str(Campaign.campaign_seed) + ":events:" + str(Campaign.day))
	_next_in = FIRST_DELAY + _rng.randf_range(-10.0, 15.0)
	_running = true


func stop_and_clear() -> void:
	if not multiplayer.is_server():
		return
	for id in active.keys():
		_end_event(id, true)
	active.clear()
	cooldowns.clear()
	_next_in = FIRST_DELAY
	_rng.seed = hash(str(Campaign.campaign_seed) + ":events:" + str(Campaign.day))
	_running = false


func _process(delta: float) -> void:
	if not multiplayer.is_server() or not _running:
		return
	if Campaign.phase != "playing":
		return
	for id in active.keys():
		active[id] = float(active[id]) - delta
		if float(active[id]) <= 0.0:
			_end_event(id)
	for id in cooldowns.keys():
		cooldowns[id] = float(cooldowns[id]) - delta
		if float(cooldowns[id]) <= 0.0:
			cooldowns.erase(id)
	_next_in -= delta
	if _next_in <= 0.0:
		_next_in = _rng.randf_range(MIN_GAP, MAX_GAP)
		_try_pick_event()


func _eligible(e: Dictionary) -> bool:
	var id := str(e["id"])
	if active.has(id) or cooldowns.has(id):
		return false
	if active.size() >= MAX_ACTIVE:
		return false
	if Campaign.day < int(e["min_day"]) or Campaign.day > int(e["max_day"]):
		return false
	if bool(e.get("needs_sea", false)) and not Campaign.flags.get("boat_departed", false):
		return false
	if id == "harbor_patrol" and Campaign.flags.get("harbor_gate_open", false) and Campaign.flags.get("boat_departed", false):
		return false
	if id == "power_outage" and active.has("generator_test"):
		return false
	return true


func _try_pick_event() -> void:
	var pool: Array = []
	var total := 0.0
	for e in EVENTS:
		if _eligible(e):
			pool.append(e)
			total += float(e["weight"])
	if pool.is_empty():
		return
	var roll := _rng.randf() * total
	var chosen: Dictionary = pool[0]
	for e in pool:
		roll -= float(e["weight"])
		if roll <= 0.0:
			chosen = e
			break
	_start_event(str(chosen["id"]))


func _start_event(id: String) -> void:
	var def := event_def(id)
	if def.is_empty():
		return
	var dur := float(def["duration"])
	active[id] = dur
	cooldowns[id] = dur + float(def["cooldown"])
	var g = get_tree().get_first_node_in_group("game_world")
	if g != null:
		g.apply_event(id, true)
	event_started.emit(id, str(def["name"]), str(def["desc"]), dur)
	rpc("_client_event_started", id, dur)


func _end_event(id: String, silent: bool = false) -> void:
	active.erase(id)
	var def := event_def(id)
	var g = get_tree().get_first_node_in_group("game_world")
	if g != null:
		g.apply_event(id, false)
	if not silent:
		rpc("_client_event_ended", id)
		event_ended.emit(id, str(def.get("name", id)))


func event_def(id: String) -> Dictionary:
	for e in EVENTS:
		if str(e["id"]) == id:
			return e
	return {}


func is_active(id: String) -> bool:
	return active.has(id)


func active_names() -> Array:
	var out: Array = []
	for id in active.keys():
		out.append(str(event_def(id).get("name", id)))
	return out


@rpc("authority", "call_remote", "reliable")
func _client_event_started(id: String, duration: float) -> void:
	var def := event_def(id)
	active[id] = duration
	event_started.emit(id, str(def.get("name", id)), str(def.get("desc", "")), duration)


@rpc("authority", "call_remote", "reliable")
func _client_event_ended(id: String) -> void:
	active.erase(id)
	var def := event_def(id)
	event_ended.emit(id, str(def.get("name", id)))
