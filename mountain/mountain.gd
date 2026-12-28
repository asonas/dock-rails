extends Node

const Game = preload("res://mountain/mountain_game.gd")
const Strip = preload("res://mountain/mountain_strip.gd")
const SkillTree = preload("res://mountain/skill_tree.gd")
const DockEdges = preload("res://dock_edges.gd")
const NOTICE_SECONDS = 8.0
var game = Game.new(Time.get_unix_time_from_system())
var left_window := Window.new()
var right_window := Window.new()
var left_strip = Strip.new()
var right_strip = Strip.new()
var tree = SkillTree.new()
var money := Label.new()
var blueprint := Button.new()
var menu_button := Button.new()
var menu := PopupMenu.new()
var dock_edges = DockEdges.new()
var since_layout := 0.0
var since_save := 0.0
var seen_blueprints: Array[String] = []
var blueprint_lit := false

# Coordinates in points; shared by layout and headless geometry tests.
static func geometry(full: Rect2, usable: Rect2, bounds: Dictionary) -> Dictionary:
	var shelf = full.end.y - usable.end.y
	var compact = shelf < 26 or bounds.get("orientation", "bottom") != "bottom" or bounds.get("autohide", false)
	var left = float(bounds.get("left", full.size.x * 0.35))
	var right = float(bounds.get("right", full.size.x * 0.65))
	if left < 153 or right <= left or right > full.size.x: compact = true
	var height = 36.0 if compact else clampf(shelf - 4, 26, 42)
	var y = usable.end.y - height - 6 if compact else full.end.y - height - 2
	var base = Rect2(full.position.x, y, 150, height)
	return {"base": base, "left": Rect2(base.end.x, y, maxf(1, (minf(full.size.x - 150, 480) if compact else left - 153)), height), "right": Rect2(full.position.x + right + 3, y, maxf(1, full.size.x - right - 3), height), "right_visible": not compact}

func _ready() -> void:
	get_tree().root.gui_embed_subwindows = false
	var earned: int = game.load_game(Time.get_unix_time_from_system())
	var just_opened: bool = game.just_opened
	log_visit("起動")
	var base = get_window()
	base.title = "DockRail"
	base.close_requested.connect(_finish)
	for window in [base, left_window, right_window]:
		window.borderless = true
		window.unresizable = true
		window.always_on_top = true
		window.transparent = true
		window.transparent_bg = true
		window.keep_title_visible = false
		if window != base:
			window.mouse_passthrough = true
			add_child(window)
	left_strip.game = game
	right_strip.game = game
	right_strip.right_side = true
	left_window.add_child(left_strip)
	right_window.add_child(right_strip)
	for strip in [left_strip, right_strip]: strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var plate = Panel.new()
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style = StyleBoxFlat.new()
	style.bg_color = Color("182729")
	style.set_corner_radius_all(4)
	plate.add_theme_stylebox_override("panel", style)
	add_child(plate)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(row)
	money.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money.add_theme_font_size_override("font_size", 12)
	row.add_child(money)
	blueprint.text = "設計図"
	blueprint.add_theme_font_size_override("font_size", 12)
	row.add_child(blueprint)
	blueprint.pressed.connect(toggle_tree)
	menu_button.text = "..."
	menu_button.tooltip_text = "配置と終了"
	row.add_child(menu_button)
	add_child(menu)
	menu.add_item("配置を更新", 0)
	menu.add_item("終了", 1)
	menu.id_pressed.connect(func(id):
		if id == 0: _layout()
		else: _finish())
	menu_button.pressed.connect(func(): menu.popup(Rect2i(base.position - Vector2i(0, 80), Vector2i(150, 80))))
	tree.game = game
	add_child(tree)
	tree.purchased.connect(_purchased)
	tree.before_action.connect(_advance)
	tree.selection_changed.connect(func(kind): _changed("変更 " + kind))
	dock_edges.poll()
	_layout()
	left_window.show()
	_refresh()
	if earned > 0:
		var message = ("貫通 +" if just_opened else "+") + SkillTree.commas(earned) + "円"
		left_strip.notice = [("閉じていた間に" if just_opened else "閉じていた間に ") + message, message]
		left_strip.notice_left = NOTICE_SECONDS
		if just_opened:
			left_strip.celebration = NOTICE_SECONDS
			right_strip.celebration = NOTICE_SECONDS

func _layout() -> void:
	var screen = DisplayServer.get_primary_screen()
	var scale_factor = maxf(1, DisplayServer.screen_get_scale(screen))
	var full = Rect2(Vector2(DisplayServer.screen_get_position(screen)) / scale_factor, Vector2(DisplayServer.screen_get_size(screen)) / scale_factor)
	var usable = Rect2(DisplayServer.screen_get_usable_rect(screen))
	usable.position /= scale_factor
	usable.size /= scale_factor
	var bounds = dock_edges.reading
	if absf(float(bounds.get("screen_width", full.size.x)) - full.size.x) >= 2: bounds = {}
	var g = geometry(full, usable, bounds)
	var windows = [get_window(), left_window, right_window]
	var keys = ["base", "left", "right"]
	for i in 3:
		windows[i].content_scale_factor = scale_factor
		windows[i].position = Vector2i(g[keys[i]].position * scale_factor)
		windows[i].size = Vector2i(g[keys[i]].size * scale_factor)
	right_window.visible = g.right_visible

func toggle_tree() -> void:
	if tree.visible:
		tree.hide()
		_refresh()
		return
	_advance()
	tree.refresh()
	var scale_factor = get_window().content_scale_factor
	var usable = DisplayServer.screen_get_usable_rect(get_window().current_screen)
	var dimensions = Vector2i(480 * scale_factor, minf(usable.size.y * 0.75, 680 * scale_factor))
	var corner = get_window().position - Vector2i(0, dimensions.y)
	corner.y = maxi(usable.position.y, corner.y)
	tree.content_scale_factor = scale_factor
	tree.popup(Rect2i(corner, dimensions))
	tree.focus_next()
	log_visit("設計図を開く")
	_refresh()

func _purchased(id: String) -> void:
	left_strip.celebration = 2
	_changed("購入 " + id)

func _changed(event: String) -> void:
	game.save_game()
	log_visit(event)
	_refresh()

func log_visit(event: String) -> void:
	var path = "user://visits.log"
	var file = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file:
		file.seek_end()
		file.store_line(Time.get_datetime_string_from_system() + " " + event + " " + game.route + " " + game.contract)

func _advance() -> void:
	var earned: int = game.advance(Time.get_unix_time_from_system())
	if earned > 0:
		if game.arrived:
			left_strip.reward = earned
			left_strip.reward_left = 2
		if tree.visible: tree.refresh()
	if game.just_opened:
		left_strip.celebration = 2
		right_strip.celebration = 2
		if tree.visible: tree.refresh()
	_refresh()

func _refresh() -> void:
	money.text = "●" + short_amount(game.balance)
	var light := false
	for id in Game.IDS:
		if not game.can_buy(id):
			seen_blueprints.erase(id)
		elif tree.visible:
			if id not in seen_blueprints: seen_blueprints.append(id)
		elif id not in seen_blueprints:
			light = true
	if light == blueprint_lit: return
	blueprint_lit = light
	for state in ["normal", "hover"]:
		if light:
			var style = blueprint.get_theme_stylebox(state).duplicate()
			style.bg_color = Color("4a3b22")
			style.border_color = Color("b79a61")
			style.set_border_width_all(1)
			blueprint.add_theme_stylebox_override(state, style)
		else:
			blueprint.remove_theme_stylebox_override(state)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		if light: blueprint.add_theme_color_override(state, Color("f2cf86"))
		else: blueprint.remove_theme_color_override(state)

func _process(delta: float) -> void:
	_advance()
	since_layout += delta
	since_save += delta
	if since_layout >= 0.8:
		since_layout = 0
		dock_edges.poll()
		_layout()
	if since_save >= 30:
		since_save = 0
		game.save_game()

func _finish() -> void:
	_advance()
	game.save_game()
	get_tree().quit()

func _exit_tree() -> void:
	dock_edges.stop()

static func short_amount(amount: int) -> String:
	for unit in [1000000000000,100000000,10000]:
		if amount >= unit:
			var suffix = {1000000000000:"兆",100000000:"億",10000:"万"}[unit]
			var whole = amount / unit
			var tenth = (amount % unit) / (unit / 10)
			return "%d.%d%s" % [whole,tenth,suffix] if whole < 10 and tenth > 0 else "%d%s" % [whole,suffix]
	return str(amount)
