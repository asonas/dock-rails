extends SceneTree
const Game = preload("res://mountain/mountain_game.gd")
var checks := 0
var failures := 0
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr(message)
func _initialize() -> void:
	var basic = Game.new()
	check(not basic.buy("twin_cart") and not basic.set_route("far"),"locked actions")
	basic.advance(1800)
	check(basic.balance == 600,"30 minute cart income")
	basic.advance(0)
	check(basic.balance == 600 and basic.last_time == 1800,"clock rollback")
	var three_days = Game.new()
	three_days.advance(3*86400)
	check(three_days.balance == 86400,"three offline days")
	var g = Game.new()
	g.balance = 100000000
	for id in ["twin_cart","porters","miners","tunnel"]: check(g.buy(id),id)
	g.advance(3600)
	check(g.just_opened,"breakthrough marked immediately")
	check(not g.snapshot().has("just_opened"),"breakthrough marker is not saved")
	g.advance(3600)
	check(not g.just_opened,"same-time advance clears breakthrough marker")
	check(roundi(g.plans(g.skills)[0].income)==318,"open forecast")
	var order = ["yard","loop","contract","long_train","mail","spare_wagons","crane","tender","boiler","return_load","shunter","coach","helper","port","sorting"]
	var targets = [402.5,460.1,712.8,897.2,1087.7,1298.8,1424.5,1424.5,1668.2,2138.1,2235.5,3020.5,4302.1,4620.1,7418.8]
	for i in order.size():
		check(g.buy(order[i]),"buy "+order[i])
		check(absf(g.plans(g.skills)[0].income-targets[i]) < 0.06,"forecast "+order[i])
		if i in [0,8,14]:
			var p = g.plans(g.skills)[0]
			g.route=p.route
			g.contract=p.contract
			g.engine=p.engine
			var before = g.balance
			g.advance(g.last_time+86400)
			check(absf((g.balance-before)/1440.0-p.income)/p.income < 0.05,"actual average")
	var path = "user://v2-test.json"
	for opened in [false,true]:
		var legacy = '{"version":1,"balance":12345,"remainder":0.2,"skills":["twin_cart","porters","miners","tunnel"],"route":"near","contract":"none","opened":false,"construction":1200,"cart_elapsed":5,"yard":0,"trip_elapsed":0,"loaded":0,"trip_route":"near","trip_contract":"none","trip_capacity":8,"trip_loading":36,"departing":false,"last_time":100}'
		if opened: legacy = legacy.replace('"opened":false','"opened":true').replace('"construction":1200','"construction":3600').replace('"trip_elapsed":0','"trip_elapsed":50').replace('"departing":false','"departing":true')
		var f = FileAccess.open(path,FileAccess.WRITE)
		f.store_string(legacy)
		f.close()
		var loaded = Game.new()
		loaded.load_game(100,path)
		check(loaded.balance==12345 and loaded.skills.size()==4 and loaded.construction==(3600 if opened else 1200) and loaded.trip_elapsed==(50 if opened else 0),"legacy migration")
		check(loaded.trip_seconds==114 and FileAccess.file_exists("user://mountain.before-v2.json"),"legacy trip and backup")
	var split = Game.new()
	var bulk = Game.new()
	for obj in [split,bulk]:
		obj.balance=100000
		for id in ["twin_cart","porters","miners","tunnel"]: obj.buy(id)
	bulk.advance(5000)
	check(bulk.just_opened,"bulk advance retains breakthrough marker")
	for second in range(1,5001): split.advance(second)
	check(split.balance==bulk.balance and is_equal_approx(split.yard,bulk.yard),"time partition")
	bulk.advance(5001)
	check(not bulk.just_opened,"next advance clears breakthrough marker")
	var overnight = Game.new()
	overnight.skills = ["twin_cart","porters","miners","tunnel"]
	overnight.advance(14*3600)
	check(overnight.just_opened,"fourteen-hour advance retains breakthrough marker")
	check(g.save_game(path),"save")
	var resumed = Game.new()
	resumed.load_game(g.last_time,path)
	check(resumed.balance==g.balance and resumed.skills==g.skills and resumed.engine==g.engine,"v2 roundtrip")
	var before = resumed.balance
	var bad = FileAccess.open(path,FileAccess.WRITE)
	bad.store_string('{"version":1,"balance":-1}')
	bad.close()
	resumed.load_game(g.last_time,path)
	check(resumed.balance == before,"invalid save leaves state intact")
	regressions()
	forecasts()
	print("Mountain rules: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func forecasts() -> void:
	var g = Game.new()
	g.balance = 100000000
	for id in ["twin_cart","porters","miners"]: g.buy(id)
	var tunnel = g.preview("tunnel")
	check(g.buy("tunnel"),"forecast buys tunnel")
	g.advance(3600)
	check(is_equal_approx(tunnel.after,g.income_per_minute(g.skills,g.route,g.contract,g.engine)),"tunnel forecasts completed income")
	for id in ["yard","loop","contract","long_train","mail","spare_wagons","crane","tender","boiler","return_load","shunter","coach","helper","port","sorting","livery"]:
		var before = g.snapshot()
		var p = g.preview(id)
		check(g.snapshot() == before,"preview leaves state unchanged "+id)
		check(g.buy(id),"forecast buys "+id)
		var choices = [g.route,g.contract,g.engine]
		if p.choice in ["near","far","port"]: check(g.set_route(p.choice),"forecast route unlocked")
		elif p.choice in ["express","bulk"]: check(g.set_contract(p.choice),"forecast contract unlocked")
		elif p.choice in ["fast","strong"]: check(g.set_engine(p.choice),"forecast engine unlocked")
		check(is_equal_approx(p.after,g.income_per_minute(g.skills,g.route,g.contract,g.engine)),"forecast matches purchase and one choice "+id)
		g.route = choices[0]
		g.contract = choices[1]
		g.engine = choices[2]
		var owned = g.preview(id)
		check(owned.choice == "" and owned.after == owned.now,"owned forecast "+id)
	g.skills.erase("livery")
	for plan in g.plans(g.skills):
		g.route = plan.route
		g.contract = plan.contract
		g.engine = plan.engine
		var p = g.preview("livery")
		check(p.after == p.now and p.choice == "","livery preserves every selection")
	var tender = Game.new()
	tender.opened = true
	tender.skills = ["twin_cart","porters","miners","tunnel","yard","long_train"]
	check(tender.income_per_minute(tender.skills+["tender"],"far","none") > tender.income_per_minute(tender.skills+["tender"],"near","none"),"tender fixture earns more far away")
	check(tender.preview("tender").choice == "far","tender suggests far")
	var helper = Game.new()
	helper.balance = 100000000
	helper.opened = true
	helper.skills = ["twin_cart","porters","miners","tunnel","yard","long_train","contract","boiler"]
	helper.contract = "bulk"
	helper.engine = "fast"
	var p = helper.preview("helper")
	check(helper.buy("helper"),"helper fixture buys helper")
	var immediate = helper.income_per_minute(helper.skills,helper.route,helper.contract,helper.engine)
	check(immediate < p.now,"helper fixture decreases bulk income")
	check(p.choice == "express" and p.after > immediate,"helper suggests one recovery choice")
	helper.set_contract(p.choice)
	check(is_equal_approx(p.after,helper.income_per_minute(helper.skills,helper.route,helper.contract,helper.engine)),"helper recovery is realizable")

func regressions() -> void:
	var g = Game.new()
	g.balance = 100000000
	for id in Game.IDS.slice(4): check(not g.buy(id),"pre-open locks "+id)
	check(not g.set_route("port") and not g.set_engine("strong") and not g.set_livery("blue"),"locked choices")
	g.buy("twin_cart")
	g.advance(29)
	var fraction = g.cart_elapsed/g.cart_period()
	g.buy("porters")
	check(is_equal_approx(fraction,g.cart_elapsed/g.cart_period()),"cart fraction")
	g.buy("miners")
	g.buy("tunnel")
	g.advance(3629)
	for id in Game.IDS.slice(4): g.buy(id)
	g.advance(g.last_time+36)
	var old = [g.trip_route,g.trip_contract,g.trip_engine,g.trip_capacity,g.trip_seconds]
	g.set_route("port")
	g.set_contract("bulk")
	g.set_engine("strong")
	check([g.trip_route,g.trip_contract,g.trip_engine,g.trip_capacity,g.trip_seconds]==old,"departure snapshot remains")
	g.advance(g.last_time+g.trip_seconds-g.trip_elapsed+6)
	check(g.trip_route=="port" and g.trip_contract=="bulk" and g.trip_engine=="strong","next departure choices")
	check(is_equal_approx(g.sale(6,8,"near","bulk",[]),450),"bulk threshold")
	check(is_equal_approx(g.sale(5,8,"near","bulk",[]),270),"bulk underfilled")
	check(is_equal_approx(g.sale(0,8,"far","express",[]),720),"express eight fares")
	var path = "user://regression.json"
	g.save_game(path)
	var hourly = Game.new()
	hourly.load_game(g.last_time,path)
	var end = g.last_time+3*86400
	g.advance(end)
	for hour in 72: hourly.advance(end-3*86400+(hour+1)*3600)
	check(g.balance==hourly.balance and is_equal_approx(g.yard,hourly.yard),"three day partition")
	var cap = Game.new()
	cap.advance(90*86400)
	check(cap.balance==60*86400/3,"60 day cap")
	g.save_game(path)
	var resumed = Game.new()
	resumed.load_game(g.last_time,path)
	for key in g.snapshot():
		var a = g.snapshot()[key]
		var b = resumed.snapshot()[key]
		check(is_equal_approx(a,b) if a is float else a==b,"roundtrip "+key)
	var baseline = resumed.snapshot()
	for field in ["balance","yard","skills","route","trip_elapsed","json"]:
		var data = baseline.duplicate(true)
		data[field] = {"balance":-1,"yard":999,"skills":["unknown"],"route":"moon","trip_elapsed":99999,"json":0}[field]
		var file = FileAccess.open(path,FileAccess.WRITE)
		file.store_string("{broken" if field=="json" else JSON.stringify(data))
		file.close()
		var before = DirAccess.get_files_at("user://").size()
		resumed.load_game(g.last_time,path)
		check(resumed.snapshot()==baseline,"reject "+field)
		check(DirAccess.get_files_at("user://").size()>before,"broken backup "+field)
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with("mountain.broken-") or name in ["regression.json","v2-test.json","mountain.before-v2.json"]: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://"+name))
