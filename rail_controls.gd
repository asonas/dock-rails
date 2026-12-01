extends Control

signal route_requested
signal mine_requested
signal wagon_requested
signal extend_requested
signal menu_requested

const CASING := Color("#1c2426")
const WELL := Color("#101718")
const KEY := Color("#323d3e")
const KEY_EDGE := Color("#53605c")
const IVORY := Color("#f8f1de")
const MUTED := Color("#bec6bb")
const COPPER := Color("#e7a565")
const BRASS := Color("#ffd794")


class RailKey extends Button:
	var caption: String
	var price := ""
	var primary := false
	var is_route := false
	var phase := 0.0

	func _draw() -> void:
		var font := get_theme_font("font")
		var offset := Vector2(0, 1) if button_pressed else Vector2.ZERO
		var ink := MUTED if disabled else (WELL if primary else IVORY)
		var price_ink := MUTED if disabled else (WELL if primary else BRASS)
		if caption.is_empty():
			var center := (size / 2).floor() + offset
			for i in [-4, 0, 4]:
				draw_circle(center + Vector2(i, 0), 1.2, IVORY, true, -1, true)
			return
		if primary:
			var track_start := 3.0
			var track_length := maxf(1, size.x - track_start * 2)
			var y := size.y - 4.0
			var base := KEY if disabled else Color("#7b5234")
			var target := KEY_EDGE if disabled else Color("#fff0bc")
			draw_rect(Rect2(track_start, y, track_length, 2), base)
			draw_rect(Rect2(track_start + floorf(track_length * 0.4), y,
					maxf(2, roundf(track_length * 0.2)), 2), target)
			var needle_x := track_start + roundf((track_length - 1) * phase)
			draw_rect(Rect2(needle_x, y - 1, 1, 4), MUTED if disabled else WELL)
		var name_size := 11 if size.x >= 63 else 10
		var cost_size := 10 if size.x >= 66 else 9
		var display_caption := "鉱脈" if caption == "鉱脈打ち" and size.x < 45 else caption
		var caption_width := font.get_string_size(display_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
		var price_width := font.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, cost_size).x
		var group_width := caption_width + 4 + price_width
		var center_y := floorf(size.y / 2) + offset.y - (1 if primary else 0)
		var name_baseline := (font.get_ascent(name_size) - font.get_descent(name_size)) / 2
		var price_baseline := (font.get_ascent(cost_size) - font.get_descent(cost_size)) / 2
		if is_route:
			var show_name := group_width + 14 <= size.x and not price.is_empty()
			var label_width := group_width if show_name else caption_width
			var start := floorf((size.x - label_width - 8) / 2)
			draw_string(font, Vector2(start, roundf(center_y + name_baseline)), display_caption,
					HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, ink)
			if show_name:
				draw_string(font, Vector2(start + caption_width + 4, roundf(center_y + price_baseline)), price,
						HORIZONTAL_ALIGNMENT_LEFT, -1, cost_size, price_ink)
			var arrow := Vector2(start + label_width + 5, center_y)
			draw_polyline(PackedVector2Array([arrow + Vector2(-2, -1), arrow + Vector2(0, 1),
					arrow + Vector2(2, -1)]), price_ink, 1.0, true)
		elif price.is_empty():
			draw_string(font, Vector2(0, roundf(center_y + name_baseline)), display_caption,
					HORIZONTAL_ALIGNMENT_CENTER, size.x, name_size, ink)
		elif group_width + 4 <= size.x:
			var start := floorf((size.x - group_width) / 2)
			draw_string(font, Vector2(start, roundf(center_y + name_baseline)), display_caption,
					HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, ink)
			draw_string(font, Vector2(start + caption_width + 4, roundf(center_y + price_baseline)), price,
					HORIZONTAL_ALIGNMENT_LEFT, -1, cost_size, price_ink)
		else:
			draw_string(font, Vector2(0, roundf(center_y + name_baseline - 5)), display_caption,
					HORIZONTAL_ALIGNMENT_CENTER, size.x, name_size, ink)
			draw_string(font, Vector2(0, roundf(center_y + price_baseline + (4 if primary else 5))), price,
					HORIZONTAL_ALIGNMENT_CENTER, size.x, cost_size, price_ink)


var _game
var _casing: StyleBoxFlat
var _well: StyleBoxFlat
var _ore := Control.new()
var _route := RailKey.new()
var _mine := RailKey.new()
var _wagon := RailKey.new()
var _extend := RailKey.new()
var _menu := RailKey.new()
var _value := "0"
var _fleet := ""
var _load := ""
var _vein_lit := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_casing = _box(CASING, KEY_EDGE, 7)
	_well = _box(WELL, WELL, 4)
	_ore.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_ore)
	_configure(_route, "行先")
	_route.is_route = true
	_configure(_mine, "採掘", true)
	_configure(_wagon, "増車")
	_configure(_extend, "延伸")
	_configure(_menu, "")
	_menu.tooltip_text = "鉄道メニュー"
	_menu.accessibility_name = _menu.tooltip_text
	_route.pressed.connect(route_requested.emit)
	_mine.pressed.connect(mine_requested.emit)
	_wagon.pressed.connect(wagon_requested.emit)
	_extend.pressed.connect(extend_requested.emit)
	_menu.pressed.connect(menu_requested.emit)
	resized.connect(_layout_keys)
	_layout_keys()
	if _game != null:
		_update_readouts()


func _box(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.set_border_width_all(1)
	box.border_color = edge
	box.content_margin_left = 0
	box.content_margin_right = 0
	box.content_margin_top = 0
	box.content_margin_bottom = 0
	return box


func _configure(key: RailKey, caption: String, primary := false) -> void:
	key.caption = caption
	key.primary = primary
	key.accessibility_name = caption
	key.clip_contents = true
	key.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(key)
	var fill := COPPER if primary else KEY
	var edge := BRASS if primary else KEY_EDGE
	_paint_key(key, fill, edge)
	key.add_theme_stylebox_override("disabled", _box(KEY.darkened(0.23), CASING.lightened(0.08), 4))
	var focus := _box(Color.TRANSPARENT, BRASS, 4)
	focus.draw_center = false
	key.add_theme_stylebox_override("focus", focus)


func _paint_key(key: RailKey, fill: Color, edge: Color) -> void:
	key.add_theme_stylebox_override("normal", _box(fill, edge, 4))
	key.add_theme_stylebox_override("hover", _box(fill.lightened(0.12), edge.lightened(0.12), 4))
	key.add_theme_stylebox_override("pressed", _box(fill.darkened(0.14), edge, 4))


func _layout_keys() -> void:
	var gap := 5 if size.x >= 360 else 3
	var menu_width := 25 if size.x >= 320 else 18
	var total := maxf(0, size.x - 6 - gap * 5 - menu_width)
	var well_width := floorf(total * (0.26 if size.x >= 390 else 0.20))
	var route_width := floorf(total * 0.20)
	var action_width := total - well_width - route_width
	var mine_width := floorf(action_width * 0.35)
	var wagon_width := floorf((action_width - mine_width) / 2)
	var widths := [well_width, route_width, mine_width, wagon_width, action_width - mine_width - wagon_width, menu_width]
	var views: Array[Control] = [_ore, _route, _mine, _wagon, _extend, _menu]
	var x := 3.0
	for i in views.size():
		views[i].position = Vector2(x, 3)
		views[i].size = Vector2(widths[i], maxf(0, size.y - 6))
		x += widths[i] + gap
	queue_redraw()


func _draw() -> void:
	if _casing == null:
		return
	draw_style_box(_casing, Rect2(Vector2.ZERO, size))
	var well := Rect2(_ore.position, _ore.size)
	draw_style_box(_well, well)
	var font := get_theme_default_font()
	var font_size := 13 if well.size.x >= 68 else 11
	var number_width := font.get_string_size(_value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var gem_width := 13 if number_width + 16 <= well.size.x else 0
	var width := number_width + gem_width
	var wide := well.size.x >= 102
	var x: float = well.position.x + (7.0 if wide else maxf(0, floorf((well.size.x - width) / 2)))
	var mid := floorf(well.get_center().y)
	if gem_width:
		var origin := Vector2(x, mid)
		draw_colored_polygon(PackedVector2Array([origin + Vector2(0,-1), origin + Vector2(2,-4),
				origin + Vector2(7,-4), origin + Vector2(9,-1), origin + Vector2(4,4)]), COPPER)
		draw_colored_polygon(PackedVector2Array([origin + Vector2(2,-1), origin + Vector2(4,-3),
				origin + Vector2(6,-1)]), IVORY)
	var baseline := roundf(mid + (font.get_ascent(font_size) - font.get_descent(font_size)) / 2)
	draw_string(font, Vector2(x + gem_width, baseline), _value, HORIZONTAL_ALIGNMENT_LEFT,
			well.end.x - x - gem_width, font_size, BRASS)
	if wide:
		var start: float = x + width + 9
		var available: float = well.end.x - start - 3
		if font.get_string_size(_fleet, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x <= available:
			var two_rows := well.size.y >= 28
			var station_base := mid + (font.get_ascent(10) - font.get_descent(10)) / 2
			draw_string(font, Vector2(start, roundf(station_base - (5 if two_rows else 0))), _fleet if two_rows else _load,
					HORIZONTAL_ALIGNMENT_LEFT, available, 10, MUTED)
			if two_rows:
				draw_string(font, Vector2(start, roundf(mid + 9)), _load,
						HORIZONTAL_ALIGNMENT_LEFT, available, 9, BRASS)


func refresh(game) -> void:
	_game = game
	if is_node_ready():
		_update_readouts()


func set_phase(value: float) -> void:
	var position_ratio := clampf(value, 0.0, 1.0)
	var track_width := maxf(1.0, _mine.size.x - 7)
	if roundi(_mine.phase * track_width) != roundi(position_ratio * track_width):
		_mine.queue_redraw()
	_mine.phase = position_ratio


func _update_readouts() -> void:
	var amount := _short_amount(_game.balance)
	var fleet := "貨車 %d 両" % _game.wagons
	var load_text := "+%s / 便" % _short_amount(_game.delivery)
	if _value != amount or _fleet != fleet or _load != load_text:
		_value = amount
		_fleet = fleet
		_load = load_text
		queue_redraw()
	_ore.tooltip_text = "鉱石 %d 個　%s行きは %d 秒で %d 個を輸送" % [
			_game.balance, _game.route_name, _game.trip_duration, _game.delivery]
	_ore.accessibility_name = _ore.tooltip_text
	_update_key(_route, _game.route_name, true, "行先を選ぶ（現在は%s行き）" % _game.route_name)
	var vein_lit: bool = _game.can_mine and _game.vein_open
	if _vein_lit != vein_lit:
		_vein_lit = vein_lit
		_paint_key(_mine, Color("#ffe49c") if vein_lit else COPPER, IVORY if vein_lit else BRASS)
	var yield_amount: int = _game.mine_yield + (_game.vein_bonus if vein_lit else 0)
	_mine.caption = ("鉱脈打ち" if vein_lit else "採掘") if _game.can_mine else "採掘済"
	_mine.accessibility_name = _mine.caption
	var mine_help := "今なら %d 個。1便に1回なので、鉱脈が光るまで待つと獲得量が増えます。" % yield_amount
	if vein_lit:
		mine_help = "鉱脈が露出中。今採掘すると鉱石 %d 個（ボーナス +%d）" % [yield_amount, _game.vein_bonus]
	if not _game.can_mine:
		mine_help = "この便は採掘済み。列車が帰着するとまた採掘できます。"
	_update_key(_mine, "+%s" % _short_amount(yield_amount) if _game.can_mine else "", _game.can_mine, mine_help)
	_update_key(_wagon, _short_amount(_game.wagon_cost), _game.can_buy_wagon,
			"鉱石 %d 個で貨車を増やす（現在 %d 両）" % [_game.wagon_cost, _game.wagons])
	_update_key(_extend, _short_amount(_game.stage_cost), _game.can_extend_line,
			"鉱石 %d 個で%sへ延伸して輸送量を増やす" % [_game.stage_cost, _game.next_station_name])


func _update_key(key: RailKey, price: String, enabled: bool, help: String) -> void:
	if key.price == price and key.disabled == (not enabled) and key.tooltip_text == help:
		return
	key.price = price
	key.disabled = not enabled
	key.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	key.tooltip_text = help
	key.accessibility_description = help
	key.queue_redraw()


@warning_ignore("integer_division")
func _short_amount(amount: int) -> String:
	for unit: int in [1000000000000, 100000000, 10000]:
		if amount >= unit:
			var suffix: String = {1000000000000: "兆", 100000000: "億", 10000: "万"}[unit]
			var whole := amount / unit
			var tenth := (amount % unit) / (unit / 10)
			if whole < 10 and tenth > 0:
				return "%d.%d%s" % [whole, tenth, suffix]
			return "%d%s" % [whole, suffix]
	return str(amount)
