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

class ForecastGame extends "res://mountain/mountain_game.gd":
	var forecast = {"now":1000.0,"after":3020.0,"choice":""}
	func preview(_id: String) -> Dictionary:
		return forecast

class AwayGame extends "res://mountain/mountain_game.gd":
	func load_game(now: float, _path: String = SAVE_FILE) -> int:
		return super.load_game(now, "user://mountain-away-test.json")
	func save_game(path: String = "user://mountain-away-test.json") -> bool:
		return super.save_game(path)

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

func detail_layout(tree: PopupPanel, context: String) -> void:
	check(tree.detail.size.y == 150, context+": detail stays 150")
	check(is_equal_approx(tree.skill_title.global_position.y-tree.scroll.get_global_rect().end.y,12),context+": map gap is 12")
	var rows = [tree.skill_title,tree.price,tree.effect,tree.income_now,tree.income_after,tree.note,tree.status,tree.purchase]+tree.choices.get_children()
	var visible_rows: Array[Control] = []
	for item in rows:
		if not item.is_visible_in_tree(): continue
		var rect = item.get_global_rect()
		check(tree.detail.get_global_rect().encloses(rect),context+": row contained "+item.text)
		for other in visible_rows:
			check(not rect.intersects(other.get_global_rect()),context+": rows separated")
		visible_rows.append(item)
		if item in [tree.effect,tree.income_now,tree.note,tree.status]:
			check(item.size.y >= item.get_theme_font_size("font_size")*1.5,context+": readable row height")
		if item is Label and item.autowrap_mode != TextServer.AUTOWRAP_OFF:
			check(item.get_line_count() == 1,context+": wrapped text fits")
		else:
			check(item.get_theme_font("font").get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,item.get_theme_font_size("font_size")).x <= item.size.x,context+": text fits "+item.text)
	var baselines = []
	for item in [tree.skill_title,tree.price]:
		baselines.append(item.global_position.y+item.get_character_bounds(0).position.y+item.get_theme_font("font").get_ascent(item.get_theme_font_size("font_size")))
	check(abs(baselines[0]-baselines[1]) < 0.5,context+": heading baselines match")
	if tree.purchase.visible:
		check(tree.purchase.size == Vector2(120,32),context+": fixed purchase size")
		check(is_equal_approx(tree.purchase.get_global_rect().end.y,tree.detail.get_global_rect().end.y),context+": purchase at bottom")

func detail_states(tree: PopupPanel) -> void:
	var saved_game = tree.game
	for id in Game.IDS:
		var poor_rect = Rect2()
		var positions = []
		for state in ["missing","poor","ready","owned","building"]:
			if state == "missing" and Game.NEEDS[Game.IDS.find(id)].is_empty(): continue
			if state == "building" and id != "tunnel": continue
			var game = Game.new()
			game.skills = Game.IDS.duplicate()
			game.skills.erase(id)
			game.opened = true
			game.balance = 0 if state == "poor" else 1000000000
			if state == "missing":
				game.skills = []
				game.opened = false
			if state in ["owned","building"]: game.skills.append(id)
			if state == "building": game.opened = false
			tree.game = game
			tree.select(id)
			await process_frame
			detail_layout(tree,id+" "+state)
			var current = [tree.skill_title.global_position.y,tree.effect.global_position.y,tree.income_now.get_parent().position.y if not game.has(id) else tree.note.position.y,tree.purchase.get_parent().global_position.y]
			if positions.is_empty(): positions = current
			else: check(current == positions,id+": row positions remain fixed")
			if state == "poor": poor_rect = tree.purchase.get_global_rect()
			if state == "ready": check(tree.purchase.get_global_rect() == poor_rect,id+": purchase unchanged by affordability")
			if state in ["owned","building"]:
				check(not tree.income_now.is_visible_in_tree() and not tree.status.visible and not tree.purchase.visible,id+": owned hides purchase rows")
				if state == "building": check(tree.price.text == "工事中" and tree.note.text == "あと60分で貫通",id+": construction time shown")
				if id == "livery": check(tree.note.text == "",id+": no duplicate color note")
			elif state == "missing": check(tree.status.text.begins_with("先に「"),id+": missing prerequisite shown")
			elif state == "poor": check(tree.status.text.begins_with("あと"),id+": missing money shown")
			else: check(tree.status.text == "" and not tree.purchase.disabled,id+": ready to buy")
	var original = tree.effect.text
	tree.effect.text = "長い説明文を折り返して表示する。".repeat(8)
	await process_frame
	check(tree.effect.get_line_count() > 1,"effect wraps")
	check(is_equal_approx(tree.effect.get_line_height()+tree.effect.get_theme_constant("line_spacing"),22),"wrapped effect advances 22")
	tree.effect.text = original
	tree.game = saved_game
	tree.select(tree.selected)
	await process_frame
	check(SkillTree.prediction(1234) == "1,234","income uses thousands separators")
	digit_tops(tree)
	await forecast_text(tree)

func forecast_text(tree: PopupPanel) -> void:
	var saved_game = tree.game
	var selected = tree.selected
	var game = ForecastGame.new()
	tree.game = game
	tree.select("yard")
	await process_frame
	check(tree.income_after.text == "→ 買うと 3,020円/分","forecast without choice")
	var positions = [tree.skill_title.position,tree.effect.position,tree.income_now.get_parent().position,tree.status.position,tree.purchase.get_global_rect()]
	game.forecast.choice = "far"
	tree.select("tender")
	await process_frame
	check(tree.income_after.text == "→ 買って「遠い町」にすると 3,020円/分","forecast names required choice")
	game.forecast.choice = ""
	tree.select("tunnel")
	check(tree.income_after.text == "→ 貫通すると 3,020円/分","tunnel forecast wording")
	game.forecast = {"now":99999.4,"after":99999.0,"choice":"strong"}
	tree.select("yard")
	await process_frame
	check(tree.income_now.text == "今 99,999円/分" and tree.income_after.text == "→ 買って「力持ち型」にすると 99,999円/分 (下がる)","longest forecast wording")
	var width = tree.income_now.get_minimum_size().x+8+tree.income_after.get_minimum_size().x
	check(width <= tree.detail.size.x and tree.detail.get_global_rect().encloses(tree.income_after.get_global_rect()),"longest forecast fits detail: %.1f of %.1f px" % [width,tree.detail.size.x])
	check([tree.skill_title.position,tree.effect.position,tree.income_now.get_parent().position,tree.status.position,tree.purchase.get_global_rect()] == positions,"longest forecast preserves rows and purchase position")
	check(tree.income_now.get_theme_font_size("font_size") == 14 and tree.income_after.get_theme_font_size("font_size") == 14 and tree.income_after.size.y == 22,"forecast preserves font and row height")
	tree.game = saved_game
	tree.select(selected)
	await process_frame

func digit_tops(tree: PopupPanel) -> void:
	var server = TextServerManager.get_primary_interface()
	for label in [tree.price, tree.effect]:
		var font = label.get_theme_font("font")
		var rid = font.get_rids()[0]
		for size in [12, 13, 14, 18, 24, 26, 28, 36]:
			var tops = []
			for digit in "03689":
				var glyph = server.font_get_glyph_index(rid, size, digit.unicode_at(0), 0)
				server.font_render_glyph(rid, Vector2i(size, 0), glyph)
				var texture_idx = server.font_get_glyph_texture_idx(rid, Vector2i(size, 0), glyph)
				var image = server.font_get_texture_image(rid, Vector2i(size, 0), texture_idx)
				var uv = Rect2i(server.font_get_glyph_uv_rect(rid, Vector2i(size, 0), glyph))
				var visible_top = -1
				for y in range(uv.size.y):
					var max_alpha = 0.0
					for x in range(uv.size.x):
						max_alpha = maxf(max_alpha, image.get_pixel(uv.position.x + x, uv.position.y + y).a)
					if max_alpha > 0.35:
						visible_top = y
						break
				check(visible_top >= 0, "%s: visible ink for digit %s at size %d" % [font.get_font_name(), digit, size])
				tops.append(server.font_get_glyph_offset(rid, Vector2i(size, 0), glyph).y + visible_top)
			check(tops.all(func(top): return top == tops[0]), "%s: round digit tops match at size %d: %s" % ["price" if label == tree.price else "effect", size, tops])

func blueprint_state(button: Button, lit: bool, context: String) -> void:
	check(button.has_theme_stylebox_override("normal") == lit, context+": normal override")
	for state in ["normal", "hover"]:
		check(button.has_theme_stylebox_override(state) == lit, context+": style override "+state)
		if lit:
			var style = button.get_theme_stylebox(state)
			check(style.bg_color == Color("4a3b22") and style.border_color == Color("b79a61"), context+": lamp colors "+state)
			check(style.border_width_left == 1 and style.border_width_top == 1 and style.border_width_right == 1 and style.border_width_bottom == 1, context+": one point border "+state)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		check(button.has_theme_color_override(state) == lit, context+": color override "+state)
		if lit: check(button.get_theme_color(state) == Color("f2cf86"), context+": text color "+state)

func blueprint_lamp() -> void:
	var app = App.new()
	app.game = ClockGame.new()
	app.game.balance = 149
	root.add_child(app)
	app.set_process(false)
	await process_frame
	blueprint_state(app.blueprint, false, "149 yen")
	var button_rect = app.blueprint.get_global_rect()
	var money_rect = app.money.get_global_rect()
	var margins = []
	for state in ["normal", "hover"]:
		var style = app.blueprint.get_theme_stylebox(state)
		margins.append([style.content_margin_left, style.content_margin_top, style.content_margin_right, style.content_margin_bottom])
	app.game.balance = 150
	app._advance()
	await process_frame
	blueprint_state(app.blueprint, true, "150 yen")
	check(app.blueprint.get_global_rect() == button_rect and app.money.get_global_rect() == money_rect, "lamp preserves button and money geometry")
	for i in 2:
		var style = app.blueprint.get_theme_stylebox(["normal", "hover"][i])
		check([style.content_margin_left, style.content_margin_top, style.content_margin_right, style.content_margin_bottom] == margins[i], "lamp preserves style margins")
	var changes = [0]
	app.blueprint.theme_changed.connect(func(): changes[0] += 1)
	for i in 20: app._refresh()
	await process_frame
	check(changes[0] == 0, "lit refreshes do not emit theme_changed")
	app.toggle_tree()
	blueprint_state(app.blueprint, false, "opening acknowledges station immediately")
	app.toggle_tree()
	blueprint_state(app.blueprint, false, "closing without purchase stays dark immediately")
	for i in 20: app._refresh()
	blueprint_state(app.blueprint, false, "acknowledged station stays dark")
	app.game.skills = ["twin_cart", "porters", "miners", "tunnel", "yard"]
	app.game.opened = true
	app.game.balance = 60000
	app._refresh()
	blueprint_state(app.blueprint, true, "exchange line affordable")
	app.toggle_tree()
	app.toggle_tree()
	blueprint_state(app.blueprint, false, "exchange line acknowledged")
	app.game.balance = 80000
	app._refresh()
	blueprint_state(app.blueprint, true, "newly affordable contract lights again")
	app.toggle_tree()
	app.toggle_tree()
	app.game.balance = 10000
	app._refresh()
	blueprint_state(app.blueprint, false, "nothing affordable leaves no overrides")
	app.game.balance = 60000
	app._refresh()
	blueprint_state(app.blueprint, true, "affordable again after spending")
	app.toggle_tree()
	app.game.balance = 80000
	app._refresh()
	blueprint_state(app.blueprint, false, "new affordability while open stays dark")
	app.toggle_tree()
	blueprint_state(app.blueprint, false, "all stations seen while open stay dark")
	app.queue_free()
	await process_frame
	app = App.new()
	app.game = ClockGame.new()
	app.game.balance = 150
	root.add_child(app)
	app.set_process(false)
	blueprint_state(app.blueprint, true, "new app starts with unseen affordable station")
	app.queue_free()
	await process_frame

func away_notice() -> void:
	var path = "user://mountain-away-test.json"
	var kept = DirAccess.get_files_at("user://")
	for state in ["opened", "breakthrough", "building", "missing", "future", "broken"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		var saved = Game.new(Time.get_unix_time_from_system())
		saved.balance = 10000
		saved.skills = ["twin_cart", "porters", "miners", "tunnel"]
		saved.construction = 3600 if state == "opened" else 600
		saved.opened = state == "opened"
		saved.last_time += 3600 if state == "future" else (-300 if state == "building" else -14*3600)
		if state == "broken":
			var file = FileAccess.open(path, FileAccess.WRITE)
			file.store_string("{broken")
			file.close()
		elif state != "missing": check(saved.save_game(path), state+": save fixture")
		var app = App.new()
		app.game = AwayGame.new(Time.get_unix_time_from_system())
		root.add_child(app)
		app.set_process(false)
		for strip in [app.left_strip, app.right_strip]: strip.set_process(false)
		await process_frame
		app.left_strip.size = Vector2(649, 42)
		if state in ["missing", "future", "broken"]:
			check(app.left_strip.notice_left == 0, state+": no notice")
		else:
			var earned = app.game.balance - saved.balance
			var short_text = ("貫通 +" if state == "breakthrough" else "+") + SkillTree.commas(earned) + "円"
			var long_text = ("閉じていた間に" if state == "breakthrough" else "閉じていた間に ") + short_text
			check(earned > 0 and app.left_strip.notice_text() == long_text, state+": exact offline income")
			check(app.left_strip.notice_left == 8, state+": eight-second notice")
			for strip in [app.left_strip, app.right_strip]:
				check(strip.celebration == (8 if state == "breakthrough" else 0), state+": celebration duration")
			app.left_strip.size.x = 150
			if state != "building": check(app.left_strip.notice_text() == short_text, state+": narrow notice")
			app.left_strip.size.x = 40
			check(app.left_strip.notice_text() == "", state+": never truncate amount")
			app.left_strip.size.x = 649
			var before = app.left_strip.notice.duplicate()
			# Place the cart just before arrival without advancing the notice clock.
			app.game.opened = false
			app.game.construction = 600
			app.game.cart_elapsed = app.game.cart_period() - 1
			app.game.last_time = Time.get_unix_time_from_system() - 2
			app._advance()
			check(app.game.arrived and app.left_strip.reward_left == 2, state+": cart arrival during notice")
			check(app.left_strip.notice == before and app.left_strip.notice_left == 8, state+": arrival preserves notice")
			app.left_strip._process(7.5)
			check(app.left_strip.notice_left == 0.5, state+": final fade interval")
			app.left_strip._process(0.5)
			check(app.left_strip.notice_left == 0, state+": notice expires")
			app.left_strip.notice_left = 8
			app.left_strip._process(8)
			check(app.left_strip.notice_left == 0, state+": eight-second step expires notice")
		app.queue_free()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with("mountain.broken-") and name not in kept: DirAccess.remove_absolute(ProjectSettings.globalize_path("user://"+name))
	var strip = Strip.new()
	strip.size = Vector2(480, 42)
	for prefix in ["閉じていた間に +", "閉じていた間に貫通 +"]:
		strip.notice = [prefix + SkillTree.commas(9000000000000000) + "円"]
		check(strip.notice_text() == strip.notice[0], "maximum amount fits 480 points")
	strip.free()

func run() -> void:
	await away_notice()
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
	check(not tree.income_now.is_visible_in_tree() and not tree.purchase.visible and tree.price.text == "済", "owned skill hides purchase forecast")
	await detail_states(tree)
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
	app.game = AwayGame.new(Time.get_unix_time_from_system())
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
	await blueprint_lamp()
	print("Mountain UI: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
