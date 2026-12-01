extends PopupPanel

signal selected(route: int)

const Landscape = preload("res://rail_scene.gd")
const INK := Color("#192729")
const PAPER := Color("#fff0d8")
const MUTED := Color("#b5c4bc")
const BRASS := Color("#ffd18a")
const LINE := Color("#50605c")
const STRATEGIES := ["小回りの利く短距離線", "鉱脈打ちのボーナスが最大", "長距離の大口輸送"]

var _list := VBoxContainer.new()
var _collection := Label.new()
var _tickets: Array[Button] = []
var _details: Array[Label] = []
var _names: Array[Label] = []
var _stamps: Array[Label] = []
var _previews: Array[Control] = []

func _box(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	return box

func _label(parent: Control, text: String, points: int, ink: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)
	return label

func _ready() -> void:
	var panel := _box(INK, LINE, 8)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		panel.set_content_margin(side, 10)
	add_theme_stylebox_override("panel", panel)
	add_child(_list)
	_list.add_theme_constant_override("separation", 5)
	var heading := HBoxContainer.new()
	_list.add_child(heading)
	var title_label := _label(heading, "行先を選ぶ", 15, PAPER)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(_collection)
	_collection.add_theme_font_size_override("font_size", 11)
	_collection.modulate = BRASS
	for index in 3:
		_add_ticket(index)
	_label(_list, "行先を変えると駅から再出発します。", 11, MUTED)

func _add_ticket(index: int) -> void:
	var ticket := Button.new()
	ticket.custom_minimum_size = Vector2(0, 53)
	ticket.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ticket.add_theme_stylebox_override("normal", _box(Color("#253537"), LINE, 4))
	ticket.add_theme_stylebox_override("hover", _box(Color("#354744"), BRASS, 4))
	ticket.add_theme_stylebox_override("pressed", _box(INK, BRASS, 4))
	_list.add_child(ticket)
	ticket.pressed.connect(func() -> void:
		hide()
		selected.emit(index))
	_tickets.append(ticket)
	var row := HBoxContainer.new()
	ticket.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_right = -8
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := Landscape.new()
	art.route = index
	art.phase = 0.72
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.custom_minimum_size = Vector2(86, 36)
	row.add_child(art)
	_previews.append(art)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 0)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)
	_names.append(_label(info, "", 13, PAPER))
	_details.append(_label(info, "", 10, MUTED))
	_stamps.append(_label(row, "", 10, BRASS))

func refresh(game) -> void:
	var found := 0
	for i in 3:
		var collected: bool = (game.specimens_mask & (1 << i)) != 0
		found += int(collected)
		var active: bool = game.route == i
		_names[i].text = game.route_title(i) + ("　運行中" if active else "")
		_details[i].text = "%d秒　輸送 +%s　鉱脈 +%s" % [game.route_duration(i), game.route_delivery(i), game.route_bonus(i)]
		_stamps[i].text = "収蔵済" if collected else "未収蔵"
		_stamps[i].modulate = Color.WHITE if collected else MUTED
		_previews[i].stage = game.stage
		_previews[i].wagons = game.wagons
		_previews[i].queue_redraw()
		var detail := "%s。%s。%s。初めての帰着で標本を収蔵。" % [_names[i].text, STRATEGIES[i], _details[i].text]
		_tickets[i].tooltip_text = detail
		_tickets[i].accessibility_name = detail
	_collection.text = "鉱物標本　%d / 3　%s" % [found, "収集完了" if found == 3 else "揃うと +%d" % game.collection_reward]

