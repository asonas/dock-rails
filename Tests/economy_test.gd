extends SceneTree

const Game = preload("res://rail_game.gd")
var failures := 0


func check(ok: bool, description: String) -> void:
	if not ok:
		printerr(description)
		failures += 1


func _initialize() -> void:
	var temporary := FileAccess.create_temp(FileAccess.WRITE, "railway-test-", "json", true)
	if temporary == null:
		printerr("Could not create an isolated save slot")
		quit(1)
		return
	var path := temporary.get_path_absolute()
	temporary.close()
	var game := Game.new(0.0)
	check(not game.buy_wagon() and not game.extend_line(), "Insufficient ore must block purchases")
	check(game.advance(6.0) == 0 and game.phase == 0.5, "The outward leg must not pay out")
	check(game.save_game(path), "Could not write a save over an existing slot")
	var resumed := Game.new(6.0)
	check(resumed.load_game(6.0, path) == 0 and resumed.phase == 0.5, "Trip phase did not round-trip")
	check(resumed.advance(12.0) == 4 and resumed.phase == 0.0, "Returning to base must credit the cargo")
	check(resumed.advance(0.0) == 0 and resumed.advance(12.0) == 0, "Clock rollback awarded duplicate cargo")
	check(resumed.mine() == 2 and resumed.mine() == 0, "A second dig on the same trip must not pay")
	resumed.advance(24.0)
	resumed.mine()
	check(resumed.balance == 12 and resumed.buy_wagon(), "First wagon price must be affordable")
	check(resumed.balance == 0 and resumed.delivery == 8, "Second wagon must double cargo")
	check(resumed.advance(96.0) == 48, "Skipped tick did not pay all completed trips")
	var next_stop := resumed.next_station_name
	check(resumed.extend_line() and resumed.station_name == next_stop, "Line extension did not unlock station")
	check(resumed.balance == 0 and resumed.delivery == 14 and resumed.mine_yield == 3, "Wrong line bonuses")
	check(resumed.save_game(path), "Could not update an existing save")
	var tomorrow := 24.0 * 3600.0
	var returned := Game.new(tomorrow)
	check(returned.load_game(tomorrow, path) == 2400 * 14, "Offline earnings should cap at eight hours")
	check(returned.advance(tomorrow) == 0, "The first tick duplicated the offline delivery")
	var invalid := FileAccess.open(path, FileAccess.WRITE)
	invalid.store_string('{"version":1,"balance":-999}')
	invalid.close()
	check(returned.load_game(tomorrow, path) == 0 and returned.balance == 2400 * 14, "Invalid save mutated the current game")
	check_routes_and_veins(path)
	check_specimens(path)
	check_migration(path)
	DirAccess.remove_absolute(path)
	if failures == 0:
		print("Economy checks passed")
	quit(1 if failures else 0)


func check_routes_and_veins(path: String) -> void:
	var g := Game.new(0.0)
	g.advance(4.79)
	check(not g.vein_open, "Vein opened before the outbound journey reached 40%")
	g.advance(4.8)
	check(g.vein_open and g.mine() == 4, "Copper vein should add two ore at the inclusive opening boundary")
	check(not g.can_mine and not g.vein_open and g.mine() == 0, "An exhausted vein paid twice")
	check(not g.set_route(-1) and not g.set_route(3) and not g.set_route(0), "Invalid or identical route changed the journey")
	check(is_equal_approx(g.phase, 0.4), "Selecting the same route reset progress")
	check(g.set_route(1) and g.phase == 0.0, "Switching to quartz should depart immediately")
	check(g.route_name == "水晶洞" and g.trip_duration == 18.0 and g.delivery == 5, "Quartz line settings differ from timetable")
	g.advance(13.8)
	check(not g.can_mine and g.mine() == 0, "Switching route restored a spent dig")
	check(g.save_game(path), "Could not save a spent dig")
	var resumed := Game.new(13.8)
	resumed.load_game(13.8, path)
	check(resumed.route == 1 and not resumed.can_mine and resumed.mine() == 0, "Reload restored a spent dig")
	resumed.advance(22.8)
	check(resumed.can_mine and not resumed.vein_open, "Returning did not restore the dig")
	resumed.advance(31.8)
	check(resumed.vein_open and resumed.mine() == 10, "Quartz vein bonus should be eight")
	resumed.advance(51.6)
	check(resumed.can_mine and not resumed.vein_open and resumed.mine() == 2, "Vein should close at exactly 60%")


func check_specimens(path: String) -> void:
	var g := Game.new(0.0)
	check(g.advance(12.0) == 4 and g.specimens_mask == 1, "First copper delivery must collect the specimen")
	g.set_route(1)
	check(g.advance(30.0) == 5 and g.specimens_mask == 3, "First quartz delivery must collect the specimen")
	g.set_route(2)
	check(g.route_name == "金砂峡" and g.delivery == 14 and g.trip_duration == 36, "Unexpected gold line cargo")
	g.advance(54.0)
	g.save_game(path)
	var resumed := Game.new(54.0)
	check(resumed.load_game(54.0, path) == 0 and is_equal_approx(resumed.phase, 2.0 / 3), "Long route lost its saved phase")
	check(resumed.advance(54.0 + 86400) == 800 * 14 + 48, "Offline third specimen should pay a single collection reward")
	check(resumed.specimens_mask == 7 and resumed.save_game(path), "Completed specimen album did not save")
	var again := Game.new()
	check(again.load_game(54.0 + 86400 + 36, path) == 14 and again.specimens_mask == 7, "Completed album paid twice")


func check_migration(path: String) -> void:
	var old := FileAccess.open(path, FileAccess.WRITE)
	old.store_string('{"version":1,"balance":123,"wagons":3,"stage":2,"seconds_into_trip":3,"last_update":100}')
	old.close()
	var migrated := Game.new()
	check(migrated.load_game(108.0, path) == 0 and migrated.route == 0 and is_equal_approx(migrated.phase, 11.0 / 12), "Version 1 journey lost")
	check(migrated.balance == 123 and migrated.wagons == 3 and migrated.stage == 2, "Version 1 progression lost")
	check(migrated.can_mine and migrated.specimens_mask == 0, "Version 1 migration invented quest state")
	check(migrated.advance(109.0) == 30 and migrated.specimens_mask == 1, "Migrated journey did not credit normal copper reward")
	check(migrated.save_game(path), "Could not save version 2 after migration")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(data.version == 2, "Migrated game still uses the old schema")
	data.route = 9
	var invalid := FileAccess.open(path, FileAccess.WRITE)
	invalid.store_string(JSON.stringify(data))
	invalid.close()
	check(migrated.load_game(121.0, path) == 0 and migrated.balance == 153, "Out-of-range route should be rejected before mutating the game")
