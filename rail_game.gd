extends RefCounted

const SAVE_FILE := "user://railway.json"
const ROUTE_NAMES := ["銅山", "水晶洞", "金砂峡"]
const ROUTE_SECONDS := [12.0, 18.0, 36.0]
const CARGO_MULTIPLIERS := [1.0, 1.25, 3.5]
const VEIN_MULTIPLIERS := [0.5, 2.0, 0.75]
const ALL_SPECIMENS := 0b111
const MAX_ABSENCE := 8.0 * 3600.0
const LEVEL_LIMIT := 100_000
# JSON numbers can represent every integer up to this balance exactly.
const MAX_BALANCE := 9_000_000_000_000_000
const STOPS := ["山麓駅", "白樺沢", "赤銅坑", "霧見峠", "雲上平", "銀嶺坑", "星見台", "月読鉱山"]

var balance := 0
var wagons := 1
var stage := 0
var route := 0
var specimens_mask := 0
var _mined_this_trip := false
var _seconds_into_trip := 0.0
var _last_update: float

var trip_duration: float:
	get: return route_duration(route)
var phase: float:
	get: return _seconds_into_trip / trip_duration
var route_name: String:
	get: return route_title(route)
var can_mine: bool:
	get: return not _mined_this_trip
var vein_open: bool:
	get:
		# Use microseconds so a timestamp exactly on a boundary compares consistently.
		var position := roundi(_seconds_into_trip * 1_000_000)
		return can_mine and position >= roundi(trip_duration * 400_000) and position < roundi(trip_duration * 600_000)
var vein_bonus: int:
	get: return route_bonus(route)
var collection_reward: int:
	get: return 48
var mine_yield: int:
	get: return 2 + stage
var delivery: int:
	get: return route_delivery(route)
var wagon_cost: int:
	get: return 4 * wagons * (wagons + 2)
var stage_cost: int:
	get: return 24 * (stage + 1) * (stage + 2)
var can_buy_wagon: bool:
	get: return wagons < LEVEL_LIMIT and balance >= wagon_cost
var can_extend_line: bool:
	get: return stage < LEVEL_LIMIT and balance >= stage_cost
var station_name: String:
	get: return _station_at(stage)
var next_station_name: String:
	get: return _station_at(stage + 1)


func _init(now: float = Time.get_unix_time_from_system()) -> void:
	_last_update = now


func _station_at(level: int) -> String:
	if level < STOPS.size():
		return STOPS[level]
	return "深層第%d坑" % (level - STOPS.size() + 1)


func route_title(index: int) -> String:
	return ROUTE_NAMES[index]


func route_duration(index: int) -> float:
	return ROUTE_SECONDS[index]


func route_delivery(index: int) -> int:
	return roundi(wagons * (4 + 3 * stage) * CARGO_MULTIPLIERS[index])


func route_bonus(index: int) -> int:
	return roundi(wagons * (4 + 3 * stage) * VEIN_MULTIPLIERS[index])


func set_route(index: int) -> bool:
	if index == route or index < 0 or index >= ROUTE_NAMES.size():
		return false
	route = index
	_seconds_into_trip = 0.0
	return true


func _credit(amount: int) -> int:
	var credited := mini(amount, MAX_BALANCE - balance)
	balance += credited
	return credited


func advance(to_time: float) -> int:
	if to_time <= _last_update or not is_finite(to_time):
		return 0
	var elapsed := minf(to_time - _last_update, MAX_ABSENCE)
	_last_update = to_time
	var travel := _seconds_into_trip + elapsed
	var trips := floori(travel / trip_duration)
	_seconds_into_trip = fmod(travel, trip_duration)
	if trips == 0:
		return 0
	_mined_this_trip = false
	var earned := trips * delivery
	if specimens_mask != ALL_SPECIMENS:
		specimens_mask |= 1 << route
		if specimens_mask == ALL_SPECIMENS:
			earned += collection_reward
	return _credit(earned)


func mine() -> int:
	if not can_mine:
		return 0
	var earned := mine_yield + (vein_bonus if vein_open else 0)
	_mined_this_trip = true
	return _credit(earned)


func buy_wagon() -> bool:
	if not can_buy_wagon:
		return false
	balance -= wagon_cost
	wagons += 1
	return true


func extend_line() -> bool:
	if not can_extend_line:
		return false
	balance -= stage_cost
	stage += 1
	return true


func save_game(path: String = SAVE_FILE) -> bool:
	var snapshot := {
		"version": 2,
		"balance": balance,
		"wagons": wagons,
		"stage": stage,
		"route": route,
		"specimens_mask": specimens_mask,
		"mined_this_trip": _mined_this_trip,
		"seconds_into_trip": _seconds_into_trip,
		"last_update": _last_update,
	}
	var destination := ProjectSettings.globalize_path(path)
	var temporary := destination + ".%d.tmp" % OS.get_process_id()
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	var wrote := file.store_string(JSON.stringify(snapshot, "", true, true))
	file.close()
	if not wrote or DirAccess.rename_absolute(temporary, destination) != OK:
		DirAccess.remove_absolute(temporary)
		return false
	return true


func load_game(now: float = Time.get_unix_time_from_system(), path: String = SAVE_FILE) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return 0
	var data: Dictionary = json.data
	if not _valid_integer(data.get("version"), 1, 2):
		return 0
	if not _valid_integer(data.get("balance"), 0, MAX_BALANCE):
		return 0
	if not _valid_integer(data.get("wagons"), 1, LEVEL_LIMIT):
		return 0
	if not _valid_integer(data.get("stage"), 0, LEVEL_LIMIT):
		return 0
	# Version 1 always ran on the copper line and had no timed veins or specimens.
	var saved_route := 0
	var saved_mask := 0
	var saved_mined := false
	if int(data.version) == 2:
		if not _valid_integer(data.get("route"), 0, ROUTE_NAMES.size() - 1):
			return 0
		if not _valid_integer(data.get("specimens_mask"), 0, ALL_SPECIMENS):
			return 0
		if not data.get("mined_this_trip") is bool:
			return 0
		saved_route = int(data.route)
		saved_mask = int(data.specimens_mask)
		saved_mined = data.mined_this_trip
	var seconds: Variant = data.get("seconds_into_trip")
	var timestamp: Variant = data.get("last_update")
	if not _number(seconds) or seconds < 0.0 or seconds >= route_duration(saved_route):
		return 0
	if not _number(timestamp):
		return 0
	balance = int(data.balance)
	wagons = int(data.wagons)
	stage = int(data.stage)
	route = saved_route
	specimens_mask = saved_mask
	_mined_this_trip = saved_mined
	_seconds_into_trip = float(seconds)
	_last_update = float(timestamp)
	return advance(now)


func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


func _valid_integer(value: Variant, minimum: int, maximum: int) -> bool:
	return _number(value) and value >= minimum and value <= maximum and floor(value) == value
