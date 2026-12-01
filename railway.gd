extends Node

const Economy = preload("res://rail_game.gd")
const Landscape = preload("res://rail_scene.gd")
const Console = preload("res://rail_controls.gd")
const DispatchBoard = preload("res://dispatch_board.gd")
const DockEdges = preload("res://dock_edges.gd")

var game := Economy.new()
var scene := Landscape.new()
var controls := Console.new()
var console_window := Window.new()
var board := DispatchBoard.new()
var menu := PopupMenu.new()
var status := StatusIndicator.new()
var station := Label.new()
var announcement := Label.new()
var announcement_time := 0.0
var badge := Panel.new()
var last_sync := 0.0
var since_layout := 0.0
var sparks := 0.0
var offline_credit := 0
var layout_signature := []
var dock_edges := DockEdges.new()
var compact := false

func _ready() -> void:
	offline_credit = game.load_game()
	game.save_game()
	var window := get_window()
	window.title = "余白鉄道"
	window.transparent_bg = true
	window.mouse_passthrough = true
	window.keep_title_visible = false
	get_tree().auto_accept_quit = false
	get_tree().root.gui_embed_subwindows = false
	window.close_requested.connect(_finish)
	add_child(scene)
	add_child(badge)
	_make_station_plate()
	var plaque := StyleBoxFlat.new()
	plaque.bg_color = Color("#142022ec")
	plaque.set_corner_radius_all(3)
	plaque.content_margin_left = 5
	plaque.content_margin_right = 5
	announcement.add_theme_stylebox_override("normal", plaque)
	announcement.add_theme_font_size_override("font_size", 11)
	announcement.modulate = Color("#ffedc5")
	announcement.hide()
	add_child(announcement)
	console_window.title = "余白鉄道・操作盤"
	console_window.visible = false
	console_window.force_native = true
	console_window.borderless = true
	console_window.unresizable = true
	console_window.always_on_top = true
	console_window.transparent = true
	console_window.transparent_bg = true
	console_window.keep_title_visible = false
	console_window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	add_child(console_window)
	console_window.add_child(controls)
	console_window.add_child(board)
	board.force_native = true
	board.selected.connect(_set_route)
	controls.route_requested.connect(_open_board)
	controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.mine_requested.connect(_mine)
	controls.wagon_requested.connect(_buy_wagon)
	controls.extend_requested.connect(_extend)
	controls.menu_requested.connect(_open_menu)
	console_window.close_requested.connect(_finish)
	_setup_menu()
	dock_edges.poll()
	_layout(true)
	console_window.show()
	_layout(true)
	_refresh()
	_draw_train()

func _make_station_plate() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#182729")
	style.set_corner_radius_all(4)
	badge.add_theme_stylebox_override("panel", style)
	var brand := Label.new()
	brand.text = "余 白 鉄 道"
	brand.add_theme_font_size_override("font_size", 8)
	brand.modulate = Color("#ddb988")
	badge.add_child(brand)
	brand.position = Vector2(7, 0)
	badge.add_child(station)
	station.position = Vector2(7, 11)
	station.add_theme_font_size_override("font_size", 12)
	station.modulate = Color("#fff0d8")

func _setup_menu() -> void:
	menu.name = "運行情報"
	status.add_child(menu)
	status.menu = NodePath("運行情報")
	status.tooltip = "余白鉄道"
	# A monochrome locomotive silhouette for the system status area.
	var pixels := ["..###....##....","..###....##....",".#####..####...",".#..#...####...",".#..#########..",".#############.","..###########..","...##..##..##.."]
	var image := Image.create_empty(18, 16, false, Image.FORMAT_RGBA8)
	for y in pixels.size():
		for x in pixels[y].length():
			if pixels[y][x] == "#":
				image.set_pixel(x + 1, y + 4, Color.WHITE)
	status.icon = ImageTexture.create_from_image(image)
	add_child(status)
	menu.prefer_native_menu = true
	menu.id_pressed.connect(_menu_action)
	menu.add_item("", 0)
	menu.add_item("", 1)
	menu.add_item("", 2)
	menu.add_item("", 3)
	for i in 4:
		menu.set_item_disabled(i, true)
	menu.add_separator()
	menu.add_item("Dock の位置を確認中", 12)
	menu.set_item_disabled(menu.get_item_index(12), true)
	menu.add_item("配置を更新", 10)
	menu.add_item("余白鉄道を終了", 11)

func _open_menu() -> void:
	var position_px := console_window.position
	position_px.x += console_window.size.x - roundi(250 * console_window.content_scale_factor)
	position_px.y -= roundi(180 * console_window.content_scale_factor)
	menu.popup(Rect2i(position_px, Vector2i.ZERO))

func _open_board() -> void:
	board.refresh(game)
	var scale := console_window.content_scale_factor
	var usable := DisplayServer.screen_get_usable_rect(console_window.current_screen)
	var dimensions := Vector2i(Vector2(400, 246) * scale)
	var corner := console_window.position + Vector2i(console_window.size.x - dimensions.x, -dimensions.y - roundi(5 * scale))
	if usable.size.x > 0:
		corner.x = clampi(corner.x, usable.position.x, maxi(usable.position.x, usable.end.x - dimensions.x))
		corner.y = maxi(usable.position.y, corner.y)
	board.content_scale_factor = scale
	board.popup(Rect2i(corner, dimensions))

func _set_route(index: int) -> void:
	_advance()
	if game.set_route(index):
		_changed("route")
		_announce("%s行き　出発" % game.route_name)

func _menu_action(id: int) -> void:
	if id == 11:
		_finish()
	elif id == 10:
		_layout(true)

func _layout(force: bool) -> void:
	var screen := DisplayServer.get_primary_screen()
	var scale := maxf(1, DisplayServer.screen_get_scale(screen))
	var origin := DisplayServer.screen_get_position(screen)
	var full := Rect2i(origin, DisplayServer.screen_get_size(screen))
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var signature := [full, usable, scale, dock_edges.reading.duplicate()]
	if not force and layout_signature == signature:
		return
	layout_signature = signature
	var screen_width := full.size.x / scale
	var shelf := (full.end.y - usable.end.y) / scale
	var corridor := maxf(screen_width * 0.30, (shelf - 8) * 21)
	var side := floorf((screen_width - corridor) * 0.5 - 12)
	var left_width := side
	var right_width := minf(side, 530)
	var geometry_note := "Dock の位置は画面サイズから推定"
	var bounds := dock_edges.reading
	if not bounds.is_empty() and absf(float(bounds.screen_width) - screen_width) < 2:
		var left := float(bounds.left)
		var right := float(bounds.right)
		if left >= 0 and right > left and right <= screen_width:
			left_width = floorf(left - 8 - 3)
			right_width = minf(530, floorf(screen_width - right - 8 - 3))
			var method := "推定" if bounds.source == "estimated" else "実測"
			geometry_note = "Dock 幅 %d pt（%s）" % [roundi(right - left), method]
	compact = shelf < 26 or minf(left_width, right_width) < 228
	menu.set_item_text(menu.get_item_index(12), geometry_note)
	var height := 36.0 if compact else clampf(shelf - 4, 26, 42)
	var left_pos := Vector2i(full.position.x + roundi(8 * scale), full.end.y - roundi((height + 2) * scale))
	var right_pos := Vector2i(full.end.x - roundi((right_width + 8) * scale), left_pos.y)
	if compact:
		left_width = minf(480, usable.size.x / scale - 16)
		right_width = left_width
		right_pos = Vector2i(usable.get_center().x - roundi(right_width * scale / 2), usable.end.y - roundi((height + 6) * scale))
		left_pos = right_pos - Vector2i(0, roundi((height + 3) * scale))
	var window := get_window()
	for pair in [[window, left_width, left_pos], [console_window, right_width, right_pos]]:
		var target: Window = pair[0]
		target.content_scale_factor = scale
		target.size = Vector2i(roundi(pair[1] * scale), roundi(height * scale))
		target.position = pair[2]
	var badge_width := 68 if left_width >= 340 else 0
	badge.visible = badge_width > 0
	badge.size = Vector2(badge_width, height)
	station.position.y = floorf(height / 2) - 5
	scene.position = Vector2(badge_width, 0)
	scene.size = Vector2(left_width - badge_width, height)

func _process(delta: float) -> void:
	_advance()
	if announcement_time > 0.0:
		announcement_time -= delta
		announcement.visible = announcement_time > 0.0
	last_sync += delta
	since_layout += delta
	if since_layout >= 0.8:
		since_layout = 0
		dock_edges.poll()
		_layout(false)
	if last_sync >= 30:
		last_sync = 0
		game.save_game()
	sparks = maxf(0, sparks - 2 * delta)
	_draw_train()

func _draw_train() -> void:
	scene.phase = game.phase
	scene.vein_open = game.vein_open
	controls.set_phase(game.phase)
	scene.travel_time = Time.get_ticks_msec() * 0.001
	scene.kick = sparks
	scene.queue_redraw()

func _advance() -> void:
	var could_mine := game.can_mine
	var was_open := game.vein_open
	var samples := game.specimens_mask
	var earned := game.advance(Time.get_unix_time_from_system())
	if earned > 0:
		scene.play_event("delivery", earned)
	if samples != game.specimens_mask:
		if game.specimens_mask == game.ALL_SPECIMENS:
			scene.play_event("collection", game.collection_reward)
			_announce("標本が全種揃った！　+%d" % game.collection_reward)
		else:
			_announce("%sの標本を収蔵" % game.route_name)
		game.save_game()
	if earned > 0 or samples != game.specimens_mask or could_mine != game.can_mine or was_open != game.vein_open:
		_refresh()

func _announce(message: String) -> void:
	announcement.text = message
	announcement.reset_size()
	announcement.position = Vector2(scene.position.x + 4, 1)
	announcement_time = 2.6
	announcement.show()

func _mine() -> void:
	_advance()
	if game.can_mine:
		var strike := game.vein_open
		var amount := game.mine()
		_changed("strike" if strike else "mine", amount)

func _buy_wagon() -> void:
	_advance()
	if game.buy_wagon():
		_changed("wagon")
		_announce("連結完了　貨車 %d 両" % game.wagons)

func _extend() -> void:
	_advance()
	if game.extend_line():
		_changed("extend")
		_announce("%s　開通" % game.station_name)

func _changed(kind: String, amount := 0) -> void:
	sparks = 1
	game.save_game()
	_refresh()
	scene.play_event(kind, amount)
	_draw_train()

func _refresh() -> void:
	scene.wagons = game.wagons
	scene.stage = game.stage
	scene.route = game.route
	scene.vein_open = game.vein_open
	scene.specimens_mask = game.specimens_mask
	station.text = game.station_name
	controls.refresh(game)
	if board.visible:
		board.refresh(game)
	menu.set_item_text(0, "%s　貨車 %d 両" % [game.station_name, game.wagons])
	menu.set_item_text(1, "%s行き　%d 秒ごとに +%d" % [game.route_name, game.trip_duration, game.delivery])
	menu.set_item_text(2, "次の延伸先　%s" % game.next_station_name)
	menu.set_item_text(3, "留守中の入荷　%d 個" % offline_credit if offline_credit > 0 else "運休中の収益は最大 8 時間分")

func _finish() -> void:
	game.advance(Time.get_unix_time_from_system())
	game.save_game()
	get_tree().quit()

func _exit_tree() -> void:
	dock_edges.stop()

