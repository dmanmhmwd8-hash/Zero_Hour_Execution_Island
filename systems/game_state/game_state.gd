extends Node
## GameState autoload: lobby players, local player info, session description.
## Server (host) owns players/session and replicates them to clients through Net.

signal players_changed
signal notice(text: String, color: Color)

const MAX_PLAYERS := 4

const CHARACTERS: Array = [
	{"id": 0, "name": "خالد", "role": "القائد السابق", "color": Color(0.95, 0.55, 0.12), "accent": Color(0.9, 0.2, 0.15),
		"bio": "عسكري سابق حُكم عليه بالإعدام بعد رفضه أمراً عسكرياً. هادئ، يحسب كل خطوة، ويكره المفاجآت."},
	{"id": 1, "name": "يوسف", "role": "المهندس", "color": Color(0.2, 0.55, 0.9), "accent": Color(0.15, 0.45, 0.85),
		"bio": "مهندس ميكانيكي يعرف كل محرك وكل أنبوب في الجزيرة. كثير الكلام تحت الضغط، لكن يديه لا ترتجفان."},
	{"id": 2, "name": "سلمان", "role": "البحّار", "color": Color(0.25, 0.72, 0.42), "accent": Color(0.15, 0.62, 0.32),
		"bio": "صياد سابق يقضي عقوبته في الجزيرة. يعرف البحر والنجوم والمنارة، ويخشى العاصفة أكثر من الحراس."},
	{"id": 3, "name": "طارق", "role": "اللص المحترف", "color": Color(0.9, 0.78, 0.2), "accent": Color(0.85, 0.65, 0.1),
		"bio": "لص محترف لا يفارق المزاح حتى في أضيق الأماكن. خفيف اليدين، سريع، وقليل الصبر."},
]

## peer_id -> {"name": String, "slot": int, "char": int, "ready": bool}
var players: Dictionary = {}
var local_peer_id: int = 1
var is_single_player: bool = false
## Session data set by the host at campaign start (seed, layout, difficulty name...).
var session: Dictionary = {}
## True while a menu/overlay captures the mouse (local only).
var ui_lock: bool = false
var in_lobby: bool = false
var game_active: bool = false


func reset_lobby() -> void:
	players.clear()


func add_player(peer_id: int, display_name: String, slot: int) -> void:
	players[peer_id] = {"name": display_name, "slot": slot, "char": slot % CHARACTERS.size(), "ready": true}
	players_changed.emit()


func set_player_name(peer_id: int, display_name: String) -> void:
	if players.has(peer_id):
		players[peer_id]["name"] = display_name.left(16)
		players_changed.emit()


func remove_player(peer_id: int) -> void:
	if players.has(peer_id):
		players.erase(peer_id)
		players_changed.emit()


func free_slot() -> int:
	var used := {}
	for id in players.keys():
		used[int(players[id]["slot"])] = true
	for s in MAX_PLAYERS:
		if not used.has(s):
			return s
	return -1


func get_slot(peer_id: int) -> int:
	if players.has(peer_id):
		return int(players[peer_id]["slot"])
	return 0


func get_player_name(peer_id: int) -> String:
	if players.has(peer_id):
		return str(players[peer_id]["name"])
	return "لاعب"


func get_player_char(peer_id: int) -> Dictionary:
	if players.has(peer_id):
		return CHARACTERS[int(players[peer_id]["char"]) % CHARACTERS.size()]
	return CHARACTERS[0]


func host_peer_id() -> int:
	if not players.is_empty():
		for id in players.keys():
			if int(players[id]["slot"]) == 0:
				return int(id)
	return 1


func local_name() -> String:
	return str(Settings.get_value("player_name"))


func notify(text: String, color: Color = Color(1, 0.92, 0.7)) -> void:
	notice.emit(text, color)
