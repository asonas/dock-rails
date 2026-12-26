extends RefCounted

const IDS = ["twin_cart", "porters", "miners", "tunnel", "yard", "spare_wagons", "contract", "long_train", "tender"]
const NAMES = ["二両トロッコ", "荷役係", "坑夫", "貫通工事", "荷置き場", "控え貨車", "契約", "長編成", "炭水車"]
const COSTS = [150, 400, 900, 6000, 12000, 36000, 48000, 160000, 400000]
const NEEDS = ["", "twin_cart", "porters", "miners", "open", "yard", "yard", "spare_wagons", "contract"]
const SAVE_FILE = "user://mountain.json"
var balance: int = 0
var remainder: float = 0
var skills: Array = []
var route: String = "near"
var contract: String = "none"
var opened: bool = false
var construction: float = 0
var cart_elapsed: float = 0
var yard: float = 0
var trip_elapsed: float = 0
var loaded: int = 0
var trip_route: String = "near"
var trip_contract: String = "none"
var trip_capacity: int = 8
var trip_loading: float = 36
var departing: bool = false
var last_time: float = 0

func _init(now: float = 0) -> void:
	last_time = now

func has(id: String) -> bool:
	return id in skills

func can_buy(id: String) -> bool:
	var i = IDS.find(id)
	if i < 0 or has(id) or balance < COSTS[i]: return false
	return NEEDS[i] == "" or (opened if NEEDS[i] == "open" else has(NEEDS[i]))

func buy(id: String) -> bool:
	if not can_buy(id): return false
	var cart_fraction = cart_elapsed / cart_period()
	balance -= COSTS[IDS.find(id)]
	skills.append(id)
	cart_elapsed = cart_fraction * cart_period()
	if id == "contract": contract = "express"
	return true

func set_route(value: String) -> bool:
	if value not in ["near", "far"] or (value == "far" and not has("tender")): return false
	route = value
	return true

func set_contract(value: String) -> bool:
	if not has("contract") or value not in ["express", "bulk"]: return false
	contract = value
	return true

func cart_period() -> float:
	return 20.0 if has("porters") else 30.0

func rate(s: Array) -> float:
	return 2.0 * (2 if "twin_cart" in s else 1) * (1.5 if "porters" in s else 1) * (1.6 if "miners" in s else 1)

func capacity(s: Array) -> int:
	return 16 if "long_train" in s else 8

func storage(s: Array) -> int:
	return 30 if "yard" in s else 6

func duration(s: Array, r: String) -> float:
	return 42 + (96 if r == "far" else 36) + (6 if "spare_wagons" in s else 36) + (12 if "long_train" in s else 0)

func sale(boxes: float, cap: int, r: String, c: String) -> float:
	var amount = boxes * 10 * (11.0 if r == "far" else 6.0)
	if c == "express": amount += 220
	if c == "bulk": amount *= 1.5 if boxes >= cap * 0.75 else 0.9
	return amount

func credit(amount: float) -> void:
	remainder += amount
	var whole = floori(remainder + 0.0000001)
	balance += whole
	remainder -= whole
	if absf(remainder) < 0.0000001: remainder = 0

func trip_duration() -> float:
	return 42 + (96 if trip_route == "far" else 36) + trip_loading + (12 if trip_capacity == 16 else 0)

func advance(to_time: float) -> int:
	if not is_finite(to_time) or to_time <= last_time: return 0
	var remaining = minf(to_time - last_time, 60 * 86400)
	last_time = to_time
	var before = balance
	while remaining > 0.0000001:
		if not opened:
			var step = minf(remaining, cart_period() - cart_elapsed)
			if has("tunnel"): step = minf(step, 3600 - construction)
			cart_elapsed += step
			if has("tunnel"): construction += step
			remaining -= step
			if cart_elapsed >= cart_period() - 0.0000001:
				credit((2 if has("twin_cart") else 1) * 10 * (1.6 if has("miners") else 1))
				cart_elapsed = 0
			if construction >= 3600 - 0.0000001:
				construction = 3600
				opened = true
				trip_loading = 6 if has("spare_wagons") else 36
		else:
			var boundary = trip_duration() if departing else trip_loading
			var step = minf(remaining, boundary - trip_elapsed)
			yard = minf(storage(skills), yard + rate(skills) * step / 60)
			cart_elapsed = fmod(cart_elapsed + step, cart_period())
			trip_elapsed += step
			remaining -= step
			if trip_elapsed >= boundary - 0.0000001:
				if not departing:
					trip_route = route
					trip_contract = contract
					trip_capacity = capacity(skills)
					loaded = mini(trip_capacity, floori(yard + 0.0000001))
					yard = maxf(0, yard - loaded)
					departing = true
				else:
					credit(sale(loaded, trip_capacity, trip_route, trip_contract))
					loaded = 0
					trip_elapsed = 0
					departing = false
					trip_loading = 6 if has("spare_wagons") else 36
	return balance - before

func stage_name() -> String:
	return "貫通後" if opened else ("工事中" if has("tunnel") else "麓まで")

func construction_progress() -> float:
	return construction / 3600

func cart_position() -> float:
	var p = cart_elapsed / cart_period()
	return 2 * p if p < 0.5 else 2 * (1 - p)

func cart_returning_loaded() -> bool:
	return has("miners") and cart_elapsed / cart_period() >= 0.5

func train_state() -> Dictionary:
	if not opened:
		var p = fmod(last_time, 90)
		return {"place": "left_out" if p < 15 else ("base" if p > 75 else "left_back"), "progress": p / 15 if p < 15 else (0.0 if p > 75 else clampf((p - 60) / 15, 0, 1))}
	if not departing: return {"place": "base", "progress": trip_elapsed / trip_loading}
	var t = trip_elapsed - trip_loading
	var lengths = [10.8, 2.4, 7.8, 96.0 if trip_route == "far" else 36.0, 7.8, 2.4, 10.8]
	if trip_capacity == 16: lengths[3] += 12
	var places = ["left_out", "mountain_out", "right_out", "away", "right_back", "mountain_back", "left_back"]
	for i in lengths.size():
		if t < lengths[i]: return {"place": places[i], "progress": t / lengths[i]}
		t -= lengths[i]
	return {"place": "base", "progress": 0.0}

func income_per_minute(s: Array, r: String, c: String) -> float:
	if not opened and "open" not in s: return rate(s) * 10
	var minutes = duration(s, r) / 60
	return sale(minf(minf(capacity(s), storage(s)), rate(s) * minutes), capacity(s), r, c) / minutes

func preview(id: String) -> Dictionary:
	var after = skills.duplicate()
	if id not in after: after.append(id)
	if id == "tunnel": after.append("open")
	var best = 0.0
	for r in (["near", "far"] if "tender" in after else ["near"]):
		for c in (["express", "bulk"] if "contract" in after else ["none"]):
			best = maxf(best, income_per_minute(after, r, c))
	return {"now": income_per_minute(skills, route, contract), "after": best}

func snapshot() -> Dictionary:
	var d = {"version": 1}
	for key in ["balance", "remainder", "skills", "route", "contract", "opened", "construction", "cart_elapsed", "yard", "trip_elapsed", "loaded", "trip_route", "trip_contract", "trip_capacity", "trip_loading", "departing", "last_time"]: d[key] = get(key)
	return d

func save_game(path: String = SAVE_FILE) -> bool:
	var dest = ProjectSettings.globalize_path(path)
	var temp = dest + ".%d.tmp" % OS.get_process_id()
	var file = FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	var ok = file.store_string(JSON.stringify(snapshot(), "", true, true))
	file.close()
	if ok and DirAccess.rename_absolute(temp, dest) == OK: return true
	DirAccess.remove_absolute(temp)
	return false

func load_game(now: float, path: String = SAVE_FILE) -> int:
	if not FileAccess.file_exists(path): return 0
	var json = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK: return 0
	var data = json.data
	if not data is Dictionary or data.get("version") != 1: return 0
	var candidate = get_script().new()
	var defaults = snapshot()
	for key in defaults:
		if not data.has(key): return 0
		if key == "version": continue
		var v = data[key]
		if defaults[key] is bool:
			if not v is bool: return 0
		elif defaults[key] is String:
			if not v is String: return 0
		elif defaults[key] is Array:
			if not v is Array: return 0
			for id in v:
				if id not in IDS or v.count(id) != 1: return 0
		else:
			if not (v is float or v is int) or not is_finite(v) or v < 0 or v > 9000000000000000: return 0
			if defaults[key] is int and floor(v) != v: return 0
		candidate.set(key, v)
	if candidate.route not in ["near", "far"] or candidate.trip_route not in ["near", "far"]: return 0
	if candidate.contract not in ["none", "express", "bulk"] or candidate.trip_contract not in ["none", "express", "bulk"]: return 0
	if candidate.remainder >= 1 or candidate.construction > 3600 or candidate.cart_elapsed >= candidate.cart_period() or candidate.yard > candidate.storage(candidate.skills): return 0
	if candidate.trip_capacity not in [8, 16] or candidate.trip_loading not in [6.0, 36.0] or candidate.loaded > candidate.trip_capacity: return 0
	if candidate.trip_elapsed >= candidate.trip_duration() or (not candidate.departing and candidate.trip_elapsed >= candidate.trip_loading): return 0
	if candidate.opened != (candidate.construction == 3600): return 0
	for id in candidate.skills:
		var need = NEEDS[IDS.find(id)]
		if need != "" and not (candidate.opened if need == "open" else candidate.has(need)): return 0
	if candidate.route == "far" and not candidate.has("tender"): return 0
	if candidate.trip_route == "far" and not candidate.has("tender"): return 0
	if candidate.contract != "none" and not candidate.has("contract"): return 0
	if candidate.trip_contract != "none" and not candidate.has("contract"): return 0
	if candidate.construction > 0 and not candidate.has("tunnel"): return 0
	if not candidate.opened and (candidate.yard > 0 or candidate.loaded > 0 or candidate.departing or candidate.trip_elapsed > 0): return 0
	for key in defaults:
		if key != "version": set(key, candidate.get(key))
	return advance(now)
