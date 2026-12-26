extends SceneTree

const Game = preload("res://mountain/mountain_game.gd")
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr(message)

func equipped() -> RefCounted:
	var g = Game.new(0)
	g.balance = 10000000
	for id in ["twin_cart", "porters", "miners", "tunnel"]: g.buy(id)
	return g

func _initialize() -> void:
	var progression = Game.new()
	progression.balance = 10000000
	var targets = [40,60,96,189,253,343,514,864,1015]
	for i in Game.IDS.size():
		var forecast = progression.preview(Game.IDS[i])
		check(roundi(forecast.after) == targets[i], "progression forecast " + Game.IDS[i])
		progression.buy(Game.IDS[i])
		if i == 3: progression.advance(3600)
	var g = Game.new(0)
	check(not g.buy("twin_cart"), "insufficient money")
	g.advance(1800)
	check(g.balance == 600, "30 minutes must earn 600 yen")
	check(not g.buy("miners"), "missing prerequisite")
	for id in ["yard", "spare_wagons", "contract", "long_train", "tender"]:
		g.balance = 10000000
		check(not g.buy(id), "upper skill before breakthrough: " + id)
	g = equipped()
	var before: int = g.balance
	g.advance(60)
	check(g.balance - before == 96, "upgraded cart must earn 96 per minute")
	check(is_equal_approx(g.income_per_minute(g.skills, "near", "none"), 96), "pre-tunnel forecast")
	g.advance(3599)
	check(not g.opened, "tunnel must not open early")
	g.advance(3600)
	check(g.opened and g.stage_name() == "貫通後", "60 minute breakthrough")
	var single = equipped()
	var split = equipped()
	single.advance(12000)
	for second in range(1, 12001): split.advance(second)
	check(single.balance == split.balance, "partition-independent balance")
	check(is_equal_approx(single.yard, split.yard), "partition-independent yard")
	check(single.train_state().place == split.train_state().place and is_equal_approx(single.train_state().progress, split.train_state().progress), "partition-independent train")
	check(is_equal_approx(single.remainder, split.remainder), "partition-independent remainder")
	var offline_train = equipped()
	var hourly_train = equipped()
	offline_train.advance(3600)
	hourly_train.advance(3600)
	for id in ["yard", "spare_wagons", "contract", "long_train", "tender"]:
		offline_train.buy(id)
		hourly_train.buy(id)
	offline_train.set_route("far")
	hourly_train.set_route("far")
	offline_train.advance(3600 + 3 * 86400)
	for hour in range(1, 73): hourly_train.advance(3600 + hour * 3600)
	check(offline_train.balance == hourly_train.balance and is_equal_approx(offline_train.yard, hourly_train.yard), "three offline days retain all post-tunnel income")
	check(offline_train.balance > single.balance, "offline train continues earning")
	var unavailable = Game.new()
	check(not unavailable.set_route("far") and not unavailable.set_contract("bulk"), "locked route and contracts")
	check(not unavailable.buy("unknown"), "unknown skill rejected")
	var moving_cart = Game.new()
	moving_cart.balance = 1000
	moving_cart.buy("twin_cart")
	moving_cart.advance(29)
	moving_cart.buy("porters")
	moving_cart.advance(31)
	check(moving_cart.balance == 470, "porters bought mid-trip preserve cart fraction without negative time")
	var long_absence = Game.new(0)
	long_absence.advance(3 * 86400)
	check(long_absence.balance == 86400, "three days of full earnings")
	var capped = Game.new(0)
	capped.advance(90 * 86400)
	check(capped.balance == 60 * 86400 / 3, "60 day work cap")
	before = capped.balance
	capped.advance(-1)
	check(capped.balance == before and capped.last_time == 90 * 86400, "clock rollback is ignored")
	var shipping = equipped()
	shipping.advance(3600)
	for id in ["yard", "spare_wagons", "contract", "long_train", "tender"]: check(shipping.buy(id), "purchase " + id)
	shipping.advance(3636)
	check(shipping.departing and shipping.trip_route == "near" and shipping.trip_contract == "express", "first departure latches choices")
	shipping.set_route("far")
	shipping.set_contract("bulk")
	check(shipping.trip_route == "near" and shipping.trip_contract == "express", "choice changes must not change underway cargo")
	var return_time = 3600 + shipping.trip_duration()
	shipping.advance(return_time)
	check(not shipping.departing, "return to loading")
	shipping.advance(return_time + 6)
	check(shipping.trip_route == "far" and shipping.trip_contract == "bulk", "next departure applies both choices")
	shipping.set_route("near")
	shipping.set_contract("express")
	check(shipping.trip_route == "far" and shipping.trip_contract == "bulk", "reverse changes also wait")
	check(is_equal_approx(shipping.sale(2, 8, "near", "bulk"), 108), "insufficient bulk cargo earns 0.9")
	check(is_equal_approx(shipping.sale(6, 8, "far", "bulk"), 990), "75 percent bulk threshold")
	check(is_equal_approx(shipping.sale(0, 8, "near", "express"), 220), "express payment")
	var empty = equipped()
	empty.advance(3600)
	empty.buy("yard")
	empty.buy("contract")
	empty.set_contract("bulk")
	empty.advance(3636)
	var boxes: int = empty.loaded
	before = empty.balance
	empty.advance(3600 + empty.trip_duration())
	check(empty.balance - before == floori(boxes * 60 * 0.9), "actual low-load bulk return")
	var path = "user://mountain-test.json"
	check(shipping.save_game(path), "save succeeds")
	var resumed = Game.new(0)
	resumed.load_game(shipping.last_time, path)
	for key in shipping.snapshot():
		var actual = resumed.snapshot()[key]
		var expected = shipping.snapshot()[key]
		check(is_equal_approx(actual, expected) if expected is float else actual == expected, "save round trip: " + key)
	var offline = equipped()
	offline.advance(1200)
	offline.save_game(path)
	var reopened = Game.new(0)
	reopened.load_game(4000, path)
	check(reopened.opened and reopened.construction == 3600, "offline construction crosses breakthrough")
	var baseline = reopened.snapshot()
	for key in ["balance", "yard", "trip_elapsed", "skills", "route", "construction", "loaded", "remainder", "version"]:
		var broken = baseline.duplicate(true)
		broken[key] = {"balance": -1, "yard": 999, "trip_elapsed": 9999, "skills": ["unknown"], "route": "moon", "construction": 4000, "loaded": 99, "remainder": 2, "version": 9}[key]
		var file = FileAccess.open(path, FileAccess.WRITE)
		file.store_string(JSON.stringify(broken))
		file.close()
		reopened.load_game(9000, path)
		check(reopened.snapshot() == baseline, "invalid save does not mutate: " + key)
	var bad = FileAccess.open(path, FileAccess.WRITE)
	bad.store_string("{broken")
	bad.close()
	reopened.load_game(9000, path)
	check(reopened.snapshot() == baseline, "malformed JSON rejected")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Mountain rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
