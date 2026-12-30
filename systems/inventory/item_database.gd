class_name ItemDatabase
extends RefCounted
## Item catalog (loaded from reusable ItemData resources in res://resources/items)
## and world spawn points for the four boat requirements.

const HEAVY := "heavy"
const SMALL := "small"
const ITEM_IDS: Array = ["bolt_cutters", "fuel_canister", "oars_and_jackets", "boat_key", "access_card", "iron_rod", "stone"]
const RESOURCE_DIR := "res://resources/items/"

const INVENTORY_SLOTS := 3
const STONE_MAX_STACK := 3

static var _items: Dictionary = {}

## Named candidate spawn points. Each entry is [zone, position, label].
const SPAWN_POINTS := {
	"storage_shelf": ["storage", Vector3(-20.4, 1.0, 30.6), "رف في غرفة التخزين"],
	"storage_crate": ["storage", Vector3(-21.0, 1.0, 26.0), "صندوق في غرفة التخزين"],
	"guard_cabinet": ["guard_room", Vector3(0.8, 1.0, 30.8), "خزانة في غرفة الحراس"],
	"guard_desk": ["guard_room", Vector3(-3.4, 1.0, 28.2), "أرضية غرفة الحراس"],
	"workshop_bench": ["workshop", Vector3(-17.5, 1.0, -62.5), "طاولة في الورشة"],
	"workshop_locker": ["workshop", Vector3(-9.8, 1.0, -57.0), "خزانة في الورشة"],
	"warehouse_a": ["warehouse_a", Vector3(-35.0, 1.0, -70.0), "مستودع الميناء الغربي"],
	"warehouse_b": ["warehouse_b", Vector3(19.0, 1.0, -69.0), "مستودع الميناء الشرقي"],
	"office_desk": ["office", Vector3(6.4, 1.86, -55.6), "مكتب قائد الميناء"],
	"office_locker": ["office", Vector3(10.6, 1.0, -53.6), "خزانة مكتب قائد الميناء"],
	"courtyard_container": ["container", Vector3(14.0, 1.0, 8.0), "حاوية شحن في الساحة"],
	"fuel_tanks": ["fuel_tanks", Vector3(-38.0, 1.0, -55.0), "قرب خزانات الوقود"],
}

## Zones allowed for the boat key (it must be found in the harbor master office).
const KEY_ZONES := ["office"]
## Zones that host the heavy requirements.
const HEAVY_POOL := ["storage", "guard_room", "workshop", "warehouse_a", "warehouse_b", "container", "fuel_tanks"]

static func _ensure_loaded() -> void:
	if not _items.is_empty():
		return
	for id in ITEM_IDS:
		var path: String = RESOURCE_DIR + str(id) + ".tres"
		var res = load(path)
		if res == null or not (res is ItemData):
			push_error("تعذر تحميل تعريف الغرض: " + path)
			continue
		var data: ItemData = res
		_items[data.id] = {
			"name": data.name_ar, "type": data.display_type, "weight": data.weight,
			"icon_color": data.icon_color, "desc": data.description,
		}


static func info(item_id: String) -> Dictionary:
	_ensure_loaded()
	if _items.has(item_id):
		return _items[item_id]
	return {}


static func all_ids() -> Array:
	_ensure_loaded()
	return _items.keys()


static func display_name(item_id: String) -> String:
	return str(info(item_id).get("name", item_id))


static func is_heavy(item_id: String) -> bool:
	return str(info(item_id).get("type", SMALL)) == HEAVY


static func spawn_position(point_id: String) -> Vector3:
	if SPAWN_POINTS.has(point_id):
		return SPAWN_POINTS[point_id][1]
	return Vector3.ZERO


static func spawn_label(point_id: String) -> String:
	if SPAWN_POINTS.has(point_id):
		return str(SPAWN_POINTS[point_id][2])
	return point_id


## Deterministically builds the day-7 item layout from a campaign seed.
## Returns {"items": {item_id: point_id}, "key_zone": String, "seed": int}.
static func build_layout(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var layout_items := {}
	# 1) Boat key: always in the harbor master office (seeded choice of spot).
	var key_zone: String = KEY_ZONES[rng.randi_range(0, KEY_ZONES.size() - 1)]
	var key_points := _points_in_zone(key_zone)
	layout_items["boat_key"] = key_points[rng.randi_range(0, key_points.size() - 1)]
	# 2) Heavy requirements: three distinct zones out of the pool, one point each.
	var pool: Array = HEAVY_POOL.duplicate()
	_shuffle(pool, rng)
	var heavy_ids := ["bolt_cutters", "fuel_canister", "oars_and_jackets"]
	for i in heavy_ids.size():
		var zone: String = pool[i % pool.size()]
		var pts := _points_in_zone(zone)
		layout_items[heavy_ids[i]] = pts[rng.randi_range(0, pts.size() - 1)]
	return {"items": layout_items, "key_zone": key_zone, "seed": seed_value}


static func _points_in_zone(zone: String) -> Array:
	var out: Array = []
	for pid in SPAWN_POINTS.keys():
		if str(SPAWN_POINTS[pid][0]) == zone:
			out.append(pid)
	return out


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


## Validates that a layout can complete the four boat requirements with reachable, distinct points.
static func validate_layout(layout: Dictionary) -> bool:
	if not layout.has("items"):
		return false
	var items: Dictionary = layout["items"]
	for id in ["bolt_cutters", "fuel_canister", "oars_and_jackets", "boat_key"]:
		if not items.has(id) or not SPAWN_POINTS.has(str(items[id])):
			return false
	if not KEY_ZONES.has(str(SPAWN_POINTS[str(items["boat_key"])][0])):
		return false
	if str(items["bolt_cutters"]) == str(items["fuel_canister"]) or str(items["fuel_canister"]) == str(items["oars_and_jackets"]) or str(items["bolt_cutters"]) == str(items["oars_and_jackets"]):
		return false
	return true


## True when a player with `hand` (heavy slot or "") and `bag` (small items) can take `item_id`.
static func can_carry(hand: String, bag: Array, item_id: String) -> bool:
	if is_heavy(item_id):
		return hand == ""
	if bag.size() < INVENTORY_SLOTS:
		return true
	if item_id == "stone" and bag.has("stone"):
		var stones := 0
		for b in bag:
			if str(b) == "stone":
				stones += 1
		return stones < STONE_MAX_STACK
	return false


static func pickup_prompt(hand: String, bag: Array, item_id: String) -> String:
	var nm := display_name(item_id)
	if is_heavy(item_id):
		if hand != "":
			return "يداك مشغولتان (تحمل: %s)" % display_name(hand)
		return "اضغط E لالتقاط %s" % nm
	if can_carry(hand, bag, item_id):
		return "اضغط E لالتقاط %s" % nm
	return "المخزون ممتلئ (٣ خانات كحد أقصى)"
