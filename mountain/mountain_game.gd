extends RefCounted

const IDS = ["twin_cart", "porters", "miners", "tunnel", "yard", "loop", "long_train", "contract", "spare_wagons", "crane", "tender", "boiler", "mail", "return_load", "shunter", "sorting", "port", "helper", "coach", "livery"]
const NAMES = ["二両トロッコ", "荷役係", "坑夫", "貫通工事", "荷置き場", "交換線", "長編成", "契約", "控え貨車", "蒸気クレーン", "炭水車", "大型ボイラー", "郵便車", "帰り荷", "入換機関車", "選鉱台", "港の線路", "補助機関車", "客車", "記念塗装"]
const COSTS = [150, 400, 900, 6000, 15000, 50000, 100000, 75000, 220000, 260000, 380000, 450000, 180000, 600000, 1200000, 2800000, 2400000, 2000000, 1500000, 10000000]
const NEEDS = [[], ["twin_cart"], ["porters"], ["miners"], ["open"], ["yard"], ["yard"], ["yard"], ["loop"], ["loop"], ["long_train"], ["long_train"], ["contract"], ["contract"], ["spare_wagons"], ["crane"], ["tender"], ["boiler"], ["mail"], ["sorting", "helper", "coach"]]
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
var engine: String = "none"
var legacy_dependencies := false
var livery: String = "red"
var trip_engine: String = "none"
var trip_seconds: float = 114
var trip_capacity: int = 10
var trip_loading: float = 36
var departing: bool = false
var last_time: float = 0
var arrived := false # A cart or train brought money during the last advance.
var just_opened := false # The tunnel opened during the last advance.

func _init(now: float = 0) -> void:
	last_time = now

func has(id: String) -> bool:
	return id in skills

func can_buy(id: String) -> bool:
	var i = IDS.find(id)
	if i < 0 or has(id) or balance < COSTS[i]: return false
	return prerequisites(id)

func buy(id: String) -> bool:
	if not can_buy(id): return false
	var cart_fraction = cart_elapsed / cart_period()
	balance -= COSTS[IDS.find(id)]
	skills.append(id)
	cart_elapsed = cart_fraction * cart_period()
	if id == "contract": contract = "express"
	if id == "boiler": engine = "fast"
	return true

func set_route(value: String) -> bool:
	if value not in ["near", "far", "port"] or (value == "far" and not has("tender")) or (value == "port" and not has("port")): return false
	route = value
	return true

func set_contract(value: String) -> bool:
	if not has("contract") or value not in ["express", "bulk"]: return false
	contract = value
	return true

func cart_period() -> float:
	return 20.0 if has("porters") else 30.0

func rate(s: Array) -> float:
	return pow(1.3,int("loop" in s)+int("crane" in s)+int("shunter" in s)) * 2.0 * (2 if "twin_cart" in s else 1) * (1.5 if "porters" in s else 1) * (1.6 if "miners" in s else 1)

func prerequisites(id: String) -> bool:
	for need in NEEDS[IDS.find(id)]:
		if not (opened if need == "open" else has(need)): return false
	return true

func set_engine(value: String) -> bool:
	if not has("boiler") or value not in ["fast","strong"]: return false
	engine = value
	return true

func set_livery(value: String) -> bool:
	if not has("livery") or value not in ["red","blue","green","black"]: return false
	livery = value
	return true

func capacity(s: Array, e: String = "none") -> int:
	return floori((10+(12 if "long_train" in s else 0)+(16 if "helper" in s else 0))*(1.3 if e == "strong" else 1))

func storage(s: Array) -> int:
	return 60 if "yard" in s else 6

func duration(s: Array, r: String, e: String = "none") -> float:
	return (22 if e == "fast" else 42)+{"near":36,"far":96,"port":216}[r]+(6 if "spare_wagons" in s else 36)+(12 if "long_train" in s and "helper" not in s else 0)+(12 if "return_load" in s else 0)

func sale(boxes: float, cap: int, r: String, c: String, s: Array = skills) -> float:
	var fare = {"near":60,"far":90,"port":130}[r]*(1.8 if "sorting" in s else 1)*(1.1 if "port" in s else 1)
	var money = boxes*fare
	if c == "express": money += 8*fare
	if c == "bulk": money *= 1.25 if boxes >= cap*0.75 else 0.9
	money *= 1.5 if "return_load" in s else 1
	money += 400 if "mail" in s else 0
	money += {"near":900,"far":2400,"port":6000}[r] if "coach" in s else 0
	return money

func credit(amount: float) -> void:
	remainder += amount
	var whole = floori(remainder + 0.0000001)
	balance += whole
	remainder -= whole
	if absf(remainder) < 0.0000001: remainder = 0

func trip_duration() -> float:
	return trip_seconds

func advance(to_time: float) -> int:
	arrived = false
	just_opened = false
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
				arrived = true
				cart_elapsed = 0
			if construction >= 3600 - 0.0000001:
				construction = 3600
				opened = true
				just_opened = true
				trip_loading = 6 if has("spare_wagons") else 36
		else:
			var boundary = trip_duration() if departing else trip_loading
			var step = minf(remaining, boundary - trip_elapsed)
			var incoming = yard + rate(skills) * step / 60
			credit(maxf(0,incoming-storage(skills))*20)
			yard = minf(storage(skills),incoming)
			cart_elapsed = fmod(cart_elapsed + step, cart_period())
			trip_elapsed += step
			remaining -= step
			if trip_elapsed >= boundary - 0.0000001:
				if not departing:
					trip_route = route
					trip_contract = contract
					trip_engine = engine
					trip_seconds = duration(skills,route,engine)
					trip_capacity = capacity(skills,engine)
					loaded = mini(trip_capacity, floori(yard + 0.0000001))
					yard = maxf(0, yard - loaded)
					departing = true
				else:
					credit(sale(loaded, trip_capacity, trip_route, trip_contract))
					arrived = true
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
	var running = 22.0/42 if trip_engine == "fast" else 1.0
	var lengths = [10.8*running,2.4*running,7.8*running,0.0,7.8*running,2.4*running,10.8*running]
	lengths[3] = maxf(0,trip_seconds-trip_loading-42*running)
	var places = ["left_out", "mountain_out", "right_out", "away", "right_back", "mountain_back", "left_back"]
	for i in lengths.size():
		if t < lengths[i]: return {"place": places[i], "progress": t / lengths[i]}
		t -= lengths[i]
	return {"place": "base", "progress": 0.0}

func income_per_minute(s: Array, r: String, c: String, e: String = "none") -> float:
	if not opened and "open" not in s: return rate(s)*10
	var minutes = duration(s,r,e)/60
	var came = rate(s)*minutes
	var got = minf(minf(capacity(s,e),storage(s)),came)
	return (sale(got,capacity(s,e),r,c,s)+(came-got)*20)/minutes

func plans(s: Array) -> Array:
	var result = []
	for r in (["near"]+(["far"] if "tender" in s else [])+(["port"] if "port" in s else [])):
		for c in (["express","bulk"] if "contract" in s else ["none"]):
			for e in (["fast","strong"] if "boiler" in s else ["none"]): result.append({"income":income_per_minute(s,r,c,e),"route":r,"contract":c,"engine":e})
	result.sort_custom(func(a,b): return a.income > b.income)
	return result

func preview(id: String) -> Dictionary:
	var now = income_per_minute(skills,route,contract,engine)
	if has(id): return {"now":now,"after":now,"choice":""}
	var after = skills.duplicate()
	after.append(id)
	if id == "tunnel": after.append("open")
	var c = "express" if id == "contract" else contract
	var e = "fast" if id == "boiler" else engine
	var income = income_per_minute(after,route,c,e)
	var added = {"tender":"far","port":"port","contract":"bulk","boiler":"strong"}.get(id,"")
	for plan in plans(after):
		var changes = []
		if plan.route != route: changes.append(plan.route)
		if plan.contract != c: changes.append(plan.contract)
		if plan.engine != e: changes.append(plan.engine)
		if changes.size() != 1: continue
		if income >= now and changes[0] != added: continue
		if plan.income >= income+1: return {"now":now,"after":plan.income,"choice":changes[0]}
		break
	return {"now":now,"after":income,"choice":""}

func snapshot() -> Dictionary:
	var d = {"version": 1}
	d["legacy_dependencies"] = legacy_dependencies
	for key in ["engine", "livery", "trip_engine", "trip_seconds", "balance", "remainder", "skills", "route", "contract", "opened", "construction", "cart_elapsed", "yard", "trip_elapsed", "loaded", "trip_route", "trip_contract", "trip_capacity", "trip_loading", "departing", "last_time"]: d[key] = get(key)
	return d

func save_game(path: String = SAVE_FILE) -> bool:
	if save_blocked: return false
	var dest = ProjectSettings.globalize_path(path)
	var temp = dest + ".%d.tmp" % OS.get_process_id()
	var file = FileAccess.open(temp, FileAccess.WRITE)
	if file == null: return false
	var ok = file.store_string(JSON.stringify(snapshot(), "", true, true))
	file.close()
	if ok and DirAccess.rename_absolute(temp, dest) == OK: return true
	DirAccess.remove_absolute(temp)
	return false

func _load_game(now: float, path: String = SAVE_FILE) -> int:
	if not FileAccess.file_exists(path): return 0
	var json = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK: return 0
	var data = json.data
	if not data is Dictionary or data.get("version") != 1: return 0
	var migrated = false
	if not data.has("legacy_dependencies"): data["legacy_dependencies"] = not data.has("trip_seconds")
	if not (data.get("trip_loading") is float or data.get("trip_loading") is int): return 0
	for key in ["engine","livery","trip_engine","trip_seconds"]:
		if not data.has(key):
			migrated = true
			data[key] = {"engine":"none","livery":"red","trip_engine":"none","trip_seconds":42+(96 if data.get("trip_route") == "far" else 36)+data.get("trip_loading",36)+(12 if data.get("trip_capacity") == 16 else 0)}[key]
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
	if candidate.route not in ["near", "far", "port"] or candidate.trip_route not in ["near", "far", "port"]: return 0
	if candidate.contract not in ["none", "express", "bulk"] or candidate.trip_contract not in ["none", "express", "bulk"]: return 0
	if candidate.remainder >= 1 or candidate.construction > 3600 or candidate.cart_elapsed >= candidate.cart_period() or candidate.yard > candidate.storage(candidate.skills): return 0
	if (candidate.trip_capacity < 1 or candidate.trip_capacity > 60) or candidate.trip_loading not in [6.0, 36.0] or candidate.loaded > candidate.trip_capacity: return 0
	if candidate.trip_elapsed >= candidate.trip_duration() or (not candidate.departing and candidate.trip_elapsed >= candidate.trip_loading): return 0
	if candidate.opened != (candidate.construction == 3600): return 0
	if candidate.route == "far" and not candidate.has("tender"): return 0
	if candidate.trip_route == "far" and not candidate.has("tender"): return 0
	if candidate.contract != "none" and not candidate.has("contract"): return 0
	if candidate.trip_contract != "none" and not candidate.has("contract"): return 0
	if candidate.construction > 0 and not candidate.has("tunnel"): return 0
	if not candidate.opened and (candidate.yard > 0 or candidate.loaded > 0 or candidate.departing or candidate.trip_elapsed > 0): return 0
	if candidate.engine not in ["none","fast","strong"] or candidate.trip_engine not in ["none","fast","strong"] or candidate.livery not in ["red","blue","green","black"] or candidate.trip_seconds < 22 or candidate.trip_seconds > 1000: return 0
	if candidate.route == "port" and not candidate.has("port"): return 0
	if candidate.trip_route == "port" and not candidate.has("port"): return 0
	if candidate.engine != "none" and not candidate.has("boiler"): return 0
	if candidate.trip_engine != "none" and not candidate.has("boiler"): return 0
	if candidate.livery != "red" and not candidate.has("livery"): return 0
	for id in candidate.skills:
		for need in NEEDS[IDS.find(id)]:
			if candidate.legacy_dependencies and id == "spare_wagons" and not candidate.has("loop"): need = "yard"
			if candidate.legacy_dependencies and id == "tender" and not candidate.has("long_train"): need = "contract"
			if candidate.legacy_dependencies and id == "long_train" and not candidate.has("yard"): need = "spare_wagons"
			if not (candidate.opened if need == "open" else candidate.has(need)): return 0
	if migrated and not FileAccess.file_exists("user://mountain.before-v2.json"):
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path("user://mountain.before-v2.json")) != OK:
			save_blocked = true
			return 0
	load_valid = true
	for key in defaults:
		if key != "version": set(key, candidate.get(key))
	return advance(now)

var load_valid := false
var save_blocked := false
func load_game(now: float, path: String = SAVE_FILE) -> int:
	load_valid = false
	var earned = _load_game(now,path)
	if FileAccess.file_exists(path) and not load_valid:
		var dest = path.get_base_dir().path_join("mountain.broken-%d.json" % Time.get_ticks_usec())
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(dest)) != OK: save_blocked = true
	return earned
