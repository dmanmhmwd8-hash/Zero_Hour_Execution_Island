class_name AlarmSystem
extends Node
## Global alarm level shared by all peers: NORMAL -> SUSPICIOUS -> SEARCH -> ALARM -> CHASE.
## The host updates the level; clients only mirror it (and hear the siren).

enum Stage { NORMAL, SUSPICIOUS, SEARCH, ALARM, CHASE }

signal stage_changed(stage: int)

const STAGE_NAMES: Array[String] = ["طبيعي", "اشتباه", "بحث", "إنذار", "مطاردة"]
const STAGE_COLORS: Array[Color] = [Color(0.6, 0.85, 0.6), Color(0.95, 0.85, 0.4), Color(1.0, 0.65, 0.3), Color(1.0, 0.35, 0.3), Color(1.0, 0.2, 0.2)]
const DECAY_PER_SECOND := 1.6

var level: float = 0.0
var stage: int = Stage.NORMAL
var chase_active: bool = false
var chase_timer: float = 0.0
var sensitivity: float = 1.0
var _siren: AudioStreamPlayer3D


func _ready() -> void:
	_siren = AudioStreamPlayer3D.new()
	_siren.name = "Siren"
	_siren.bus = "SFX"
	_siren.stream = Audio.get_sfx("alarm")
	_siren.max_distance = 70.0
	_siren.unit_size = 14.0
	_siren.volume_db = -4.0
	_siren.position = Vector3(0, 9.0, -10.0)
	add_child(_siren)
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _process(delta: float) -> void:
	if multiplayer.is_server():
		_tick_server(delta)
	var want_siren := stage >= Stage.ALARM
	if _siren != null:
		if want_siren and not _siren.playing and not Settings.is_headless():
			_siren.play()
		elif not want_siren and _siren.playing:
			_siren.stop()
		if _siren.playing:
			_siren.volume_db = 0.0 if stage == Stage.CHASE else -5.0


func _tick_server(delta: float) -> void:
	var decay := DECAY_PER_SECOND * delta
	if chase_active:
		chase_timer -= delta
		if chase_timer <= 0.0:
			chase_active = false
	else:
		level = maxf(0.0, level - decay)
	_update_stage()


func _compute_stage() -> int:
	if chase_active or level >= 88.0:
		return Stage.CHASE
	if level >= 62.0:
		return Stage.ALARM
	if level >= 36.0:
		return Stage.SEARCH
	if level >= 12.0:
		return Stage.SUSPICIOUS
	return Stage.NORMAL


func _update_stage() -> void:
	var s := _compute_stage()
	if s != stage:
		stage = s
		stage_changed.emit(stage)
		rpc("_client_stage", stage, level)
		if s >= Stage.ALARM:
			Audio.play_sfx("whistle", Vector3.ZERO, -6.0)


func report_spotted(guard_pos: Vector3, _target_pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	var add: float = 30.0 * sensitivity * float([0.8, 1.0, 1.15][Settings.difficulty()])
	level = minf(100.0, level + add)
	chase_active = true
	chase_timer = 14.0
	_update_stage()


func report_activity(amount: float, _pos: Vector3) -> void:
	if not multiplayer.is_server():
		return
	level = minf(100.0, level + amount * sensitivity)
	_update_stage()


func add_heat(amount: float) -> void:
	if not multiplayer.is_server():
		return
	level = minf(100.0, level + amount * sensitivity)
	_update_stage()


func clear_chase() -> void:
	if not multiplayer.is_server():
		return
	chase_active = false
	chase_timer = 0.0
	_update_stage()


func reset() -> void:
	level = 0.0
	chase_active = false
	chase_timer = 0.0
	sensitivity = 1.0
	stage = Stage.NORMAL
	stage_changed.emit(stage)
	if multiplayer.is_server():
		rpc("_client_stage", stage, level)


func searchlight_factor() -> float:
	return [1.0, 1.35, 1.75, 2.5, 3.1][clampi(stage, 0, 4)]


func guard_speed_factor() -> float:
	return [1.0, 1.0, 1.05, 1.12, 1.2][clampi(stage, 0, 4)]


func stage_name() -> String:
	return STAGE_NAMES[clampi(stage, 0, 4)]


func stage_color() -> Color:
	return STAGE_COLORS[clampi(stage, 0, 4)]


@rpc("authority", "call_remote", "reliable")
func _client_stage(new_stage: int, new_level: float) -> void:
	stage = new_stage
	level = new_level
	stage_changed.emit(stage)


@rpc("authority", "call_remote", "unreliable")
func _client_level(new_level: float) -> void:
	level = new_level
