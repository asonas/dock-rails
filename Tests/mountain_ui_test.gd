extends SceneTree

const App = preload("res://mountain/mountain.gd")
const Game = preload("res://mountain/mountain_game.gd")
const Strip = preload("res://mountain/mountain_strip.gd")
const SkillTree = preload("res://mountain/skill_tree.gd")

class ClockGame extends "res://mountain/mountain_game.gd":
	var now := 0.0
	func advance(_to_time: float) -> int:
		return super.advance(now)
	func load_game(_now: float, _path: String = SAVE_FILE) -> int:
		return 0

var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr(message)

func click(button: Button, viewport: Viewport) -> void:
	var point = button.get_global_rect().get_center()
	var motion = InputEventMouseMotion.new()
	motion.position = point
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var g = App.geometry(Rect2(0, 0, 1920, 1080), Rect2(0, 24, 1920, 1008), {"left": 802, "right": 1118})
	check(g.base.size.x == 150, "150 point base")
	check(not g.base.intersects(g.left) and not g.base.intersects(g.right) and not g.left.intersects(g.right), "windows do not overlap")
	check(g.left.end.x == 799 and g.right.position.x == 1121 and g.right.end.x == 1920, "Dock clearance and right screen edge")
	for bounds in [{"orientation": "left"}, {"autohide": true}]:
		check(not App.geometry(Rect2(0, 0, 1920, 1080), Rect2(0, 24, 1920, 1056), bounds).right_visible, "fallback hides right strip")
	var game = Game.new()
	game.balance = 150
	var tree = SkillTree.new()
	tree.game = game
	root.add_child(tree)
	tree.popup(Rect2i(0, 0, 380, 650))
	await process_frame
	check(tree.visible, "tree opens")
	check(tree.tickets.size() == 4, "only four pre-breakthrough skills")
	for id in ["yard", "loop", "long_train", "contract", "spare_wagons", "tender"]:
		check(not tree.tickets.has(id), "hidden upper name: " + id)
	var strip = Strip.new()
	strip.game = game
	strip.size = Vector2(640, 42)
	root.add_child(strip)
	await process_frame
	var builds = strip.background_builds
	strip.queue_redraw()
	await process_frame
	check(strip.background != null and strip.background_builds == builds, "background persists and unchanged redraw reuses cache")
	# Native windows have no pointer in headless mode. Exercise real controls in a viewport.
	var surface = SubViewport.new()
	surface.size = Vector2i(380, 650)
	root.add_child(surface)
	var column = tree.get_child(0)
	column.reparent(surface)
	column.size = Vector2(380, 650)
	surface.notify_mouse_entered()
	await process_frame
	tree.scroll.ensure_control_visible(tree.tickets.twin_cart)
	await process_frame
	click(tree.tickets.twin_cart, surface)
	await process_frame
	check(tree.selected == "twin_cart" and game.balance == 150, "station selects without buying")
	click(tree.purchase, surface)
	await process_frame
	check(game.balance == 0 and game.has("twin_cart"), "Buy deducts money")
	check(strip.game.has("twin_cart"), "drawing reads purchased two-cart equipment")
	check(strip.background_builds > builds, "equipment invalidates background cache")
	game.balance = 1000000
	for id in ["porters", "miners", "tunnel"]: game.buy(id)
	game.advance(3600)
	tree.refresh()
	check(tree.tickets.size() >= 5, "breakthrough reveals five upper stations")
	for all_visible in [false,true]:
		var saved_skills = game.skills.duplicate()
		if all_visible: game.skills = game.IDS.duplicate()
		else: game.skills = ["twin_cart","porters","miners","tunnel"]
		for i in game.IDS.size():
			if not tree.visible_skill(game.IDS[i]): continue
			var rect = tree.stations.label_rect(i)
			check(rect.position.x >= 0 and rect.end.x <= 460,"label fits "+game.IDS[i])
			for j in game.IDS.size():
				if i==j or not tree.visible_skill(game.IDS[j]): continue
				check(not rect.intersects(tree.stations.label_rect(j)),"labels separated")
				var center = tree.stations.POINTS[j]
				var nearest = center.clamp(rect.position,rect.end)
				check(nearest.distance_to(center) >= 18,"label avoids station")
		game.skills = saved_skills
	game.skills.append("shunter")
	game.departing = true
	game.trip_loading = 6
	game.trip_seconds = 114
	game.trip_elapsed = 40
	check(strip.shunter_position(640)>=0,"shunter runs while main train away")
	game.trip_elapsed = 7
	check(strip.shunter_position(640)<0,"shunter yields to main train")
	# Draw both sides in every phase, including long trains and return movement.
	for id in ["yard", "loop", "long_train", "contract", "spare_wagons", "tender"]: game.buy(id)
	game.set_route("far")
	tree.select("contract")
	var choice_button = tree.choices.get_child(0)
	tree.refresh()
	check(tree.choices.get_child(0) == choice_button, "income refresh preserves choice buttons")
	check(not "買うと" in tree.description.text and "済" in tree.description.text, "owned skill hides purchase forecast")
	check(is_equal_approx(strip.ridge_height(130),48) and strip.ridge_height(0) >= 9, "ridge reaches Dock height")
	for second in range(3601, 3901, 3):
		game.advance(second)
		strip.right_side = second % 2 == 0
		strip.queue_redraw()
		await process_frame
	column.reparent(tree)
	surface.queue_free()
	tree.queue_free()
	strip.queue_free()
	await process_frame
	# Exercise the assembled scene as well, with saves kept in the specified test HOME.
	var app = App.new()
	app.game.balance = 1000
	root.add_child(app)
	app.set_process(false)
	await process_frame
	for height in [26,32,42]:
		root.size = Vector2i(150,height)
		app.game.balance = 9999000000000000
		app._refresh()
		await process_frame
		check(app.money.get_global_rect().end.x <= app.blueprint.get_global_rect().position.x and app.blueprint.get_global_rect().end.x <= app.menu_button.get_global_rect().position.x and app.menu_button.get_global_rect().end.x <= 150, "base money and buttons fit at height %d" % height)
	# The headless driver does not retain native mouse_passthrough flags.
	check(app.left_strip.mouse_filter == Control.MOUSE_FILTER_IGNORE and app.right_strip.mouse_filter == Control.MOUSE_FILTER_IGNORE and not root.mouse_passthrough, "only scenery ignores clicks")
	app.blueprint.pressed.emit()
	await process_frame
	check(app.tree.visible, "blueprint opens assembled tree")
	app.blueprint.pressed.emit()
	check(not app.tree.visible, "blueprint toggles tree closed")
	app.queue_free()
	await process_frame
	var payout = App.new()
	payout.game = ClockGame.new()
	root.add_child(payout)
	payout.set_process(false)
	await process_frame
	payout.game.now = 30
	payout._advance()
	check(payout.left_strip.reward == 10 and payout.left_strip.reward_left == 2, "cart arrival shows 10 yen for two seconds")
	payout.game.balance = 10000
	for id in ["twin_cart", "porters", "miners", "tunnel"]:
		check(payout.game.buy(id), "payout setup buys " + id)
	payout.game.now += 3600
	payout._advance()
	check(payout.game.opened, "payout setup completes tunnel")
	for i in 300:
		if payout.game.departing and payout.game.yard == payout.game.storage(payout.game.skills): break
		payout.game.now += 0.5
		payout._advance()
	check(payout.game.yard == payout.game.storage(payout.game.skills), "payout setup fills storage")
	check(payout.game.departing, "payout setup has train away")
	payout.left_strip.reward_left = 0
	var before = payout.game.balance
	for i in 10:
		payout.game.now += 0.5
		payout._advance()
		check(payout.left_strip.reward_left == 0, "overflow does not restart reward display")
	check(payout.game.balance > before, "overflow credits balance while display stays expired")
	check(payout.game.departing, "train remains away during overflow")
	var arrival_earned = 0
	for i in 300:
		before = payout.game.balance
		payout.game.now += 0.5
		payout._advance()
		if not payout.game.departing:
			arrival_earned = payout.game.balance - before
			break
	check(not payout.game.departing and arrival_earned > 0, "train arrives and credits balance")
	check(payout.left_strip.reward == arrival_earned and payout.left_strip.reward_left == 2, "train arrival shows that advance's income for two seconds")
	before = payout.game.balance
	for i in 3:
		payout.game.now += 0.5
		payout._advance()
		check(payout.left_strip.reward == arrival_earned, "overflow preserves train reward")
	check(payout.game.balance > before, "overflow credits balance after train arrival")
	before = payout.game.balance
	payout.game.now += 3600
	payout._advance()
	check(payout.game.balance > before, "one-hour advance credits balance")
	check(payout.left_strip.reward == payout.game.balance - before, "wake from sleep shows all income from one advance")
	payout.queue_free()
	await process_frame
	print("Mountain UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
