extends SceneTree

const Railway := preload("res://railway.tscn")
const Economy := preload("res://rail_game.gd")

# Exercise the app's real save/load calls against a private slot.
class TestEconomy extends "res://rail_game.gd":
	var slot: String
	var now := 100.0

	func advance(_to_time: float) -> int:
		return super.advance(now)

	func save_game(path: String = SAVE_FILE) -> bool:
		return super.save_game(slot if path == SAVE_FILE else path)

	func load_game(now: float = Time.get_unix_time_from_system(), path: String = SAVE_FILE) -> int:
		return super.load_game(now, slot if path == SAVE_FILE else path)

var failures := 0
var menu_requests := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if not ok:
		printerr(description)
		failures += 1


func click(button: Button, viewport: Viewport) -> void:
	var point := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		viewport.push_input(event, true)


func step(app, game: TestEconomy, seconds: float) -> void:
	game.now += seconds
	app._process(0.0)


func run() -> void:
	var slot := FileAccess.create_temp(FileAccess.WRITE, "dock-rail-ui-", "json", true)
	if slot == null:
		printerr("Cannot create the test save slot")
		quit(1)
		return
	var path := slot.get_path_absolute()
	slot.close()
	var app = Railway.instantiate()
	var game := TestEconomy.new(100.0)
	game.slot = path
	app.game = game
	root.add_child(app)
	await process_frame
	var console: Viewport = app.console_window
	var controls: Control = app.controls
	var buttons: Array[Button] = []
	for child in controls.get_children():
		if child is Button:
			buttons.append(child)
	check(buttons.size() == 5, "Expected five usable controls")
	if buttons.size() == 5:
		for dimensions: Vector2i in [Vector2i(225, 28), Vector2i(530, 42)]:
			console.size = dimensions
			await process_frame
			var right := 0.0
			for button in buttons:
				var rect := button.get_global_rect()
				check(rect.position.x > right and rect.size.x >= 16 and rect.size.y >= 20 and
						rect.end.x <= dimensions.x and rect.end.y <= dimensions.y, "Controls overlap or overflow at %s" % dimensions)
				right = rect.end.x
			check(is_equal_approx(right, float(dimensions.x) - 3.0), "Control strip did not resize to the window")
		# Headless drivers have no native pointer. Route local events through a SubViewport.
		var input_surface := SubViewport.new()
		input_surface.size = Vector2i(530, 42)
		root.add_child(input_surface)
		controls.reparent(input_surface)
		input_surface.notify_mouse_entered()
		console = input_surface
		await process_frame
		var route := buttons[0]
		var mine := buttons[1]
		var wagon := buttons[2]
		var extend_line := buttons[3]
		var menu := buttons[4]
		check(wagon.disabled and extend_line.disabled, "Unaffordable upgrades must start disabled")
		click(wagon, console)
		check(game.wagons == 1, "Disabled button purchased a wagon")

		click(mine, console)
		click(mine, console)
		check(game.balance == 2 and mine.disabled, "Ordinary mining must lock the action after one payout")
		step(app, game, 12.0)
		check(game.balance == 6 and not mine.disabled and game.specimens_mask == 1, "Copper delivery must reset mining and collect the copper specimen")
		step(app, game, 6.0)
		check(mine.caption == "鉱脈打ち" and mine.price == "+4" and is_equal_approx(mine.phase, 0.5), "Copper vein bonus or phase indicator did not update")
		click(mine, console)
		check(game.balance == 10 and mine.disabled, "Copper vein payout must consume the trip's opportunity")

		click(route, console)
		check(app.board.visible and app.board._tickets.size() == 3, "Route button did not open the three destination tickets")
		app.board._tickets[1].pressed.emit()
		check(game.route_name == "水晶洞" and app.scene.route == 1 and route.price == "水晶洞", "Destination did not update the scenery and route button")
		check(is_zero_approx(game.phase) and mine.disabled, "Rerouting should reset progress and retain consumed mining")
		step(app, game, 18.0)
		check(game.balance == 15 and game.specimens_mask == 3 and not wagon.disabled, "Crystal delivery did not enable the wagon or collect its specimen")
		click(wagon, console)
		check(game.balance == 3 and game.wagons == 2 and app.scene.wagons == 2, "Wagon purchase did not update the scene")
		step(app, game, 9.0)
		check(mine.price == "+18" and not mine.disabled, "Crystal vein should advertise the increased cargo bonus")
		click(mine, console)
		check(game.balance == 21 and mine.disabled, "Displayed crystal vein payout disagrees with the balance")
		step(app, game, 9.0)
		click(route, console)
		app.board._tickets[2].pressed.emit()
		step(app, game, 36.0)
		check(game.balance == 107 and game.specimens_mask == 7, "Gold delivery must complete the collection and pay its reward")
		click(route, console)
		check("収集完了" in app.board._collection.text, "Dispatch board did not show the completed collection")
		app.board._tickets[2].pressed.emit()
		click(extend_line, console)
		check(game.stage == 1 and app.scene.stage == 1 and game.balance == 59, "Extension did not update the scene")
		var saved := Economy.new()
		saved.load_game(game.now, path)
		check(saved.wagons == 2 and saved.stage == 1 and saved.balance == 59 and saved.route == 2 and saved.specimens_mask == 7, "Upgrades, destination, or specimens did not persist")
		check(menu.tooltip_text != "", "Menu button lacks a description")
		app.controls.menu_requested.connect(func() -> void: menu_requests += 1)
		click(menu, console)
		check(menu_requests == 1, "Menu button did not request the operations menu")
		input_surface.queue_free()
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	if failures == 0:
		print("UI checks passed")
	quit(1 if failures else 0)
