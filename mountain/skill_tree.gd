extends PopupPanel

signal purchased(id: String)
signal selection_changed(kind: String)
signal before_action
const Game = preload("res://mountain/mountain_game.gd")
const EFFECTS = ["2箱ずつ運ぶ。","20秒で運ぶ。","鉱石を積む。","60分で山を掘る。","60箱ためる。","届く荷が1.3倍。","12箱多く積む。","運ぶ約束を選ぶ。","積み込みを済ませる。","届く荷が1.3倍。","遠い町へ行く。","機関車の型を選ぶ。","郵便で400円。","帰りの運賃が1.5倍。","届く荷が1.3倍。","荷の値が1.8倍。","港へ行き荷の値が1.1倍。","16箱増え遅れがなくなる。","お客を乗せる。","記念の色を選ぶ。"]
var game = Game.new()
var scroll := ScrollContainer.new()
var stations := preload("res://mountain/tree_map.gd").new()
var detail := VBoxContainer.new()
var description := RichTextLabel.new()
var choice_id := ""
var purchase := Button.new()
var choices := HBoxContainer.new()
var tickets: Dictionary = {}
var selected := ""

class StationButton extends Button:
	func _has_point(point: Vector2) -> bool:
		return point.distance_to(size/2) <= 24

func _ready() -> void:
	var frame = StyleBoxFlat.new()
	frame.bg_color = Color("182729")
	frame.set_corner_radius_all(8)
	frame.set_content_margin_all(10)
	add_theme_stylebox_override("panel",frame)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.get_v_scroll_bar().custom_minimum_size.x = 5
	var scroll_style = StyleBoxFlat.new()
	scroll_style.bg_color = Color("283b3a")
	scroll_style.content_margin_left = 2
	scroll_style.content_margin_right = 2
	scroll.get_v_scroll_bar().add_theme_stylebox_override("scroll",scroll_style)
	var grabber = StyleBoxFlat.new()
	grabber.bg_color = Color("52605b")
	scroll.get_v_scroll_bar().add_theme_stylebox_override("grabber",grabber)
	var column = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(column)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	stations.custom_minimum_size = Vector2(460,1400)
	stations.owner_tree = self
	scroll.add_child(stations)
	column.add_child(detail)
	detail.custom_minimum_size.y = 150
	var panel = StyleBoxFlat.new()
	panel.bg_color = Color("182729")
	detail.add_theme_constant_override("separation", 2)
	description.add_theme_stylebox_override("normal", panel)
	description.add_theme_font_size_override("font_size", 11)
	description.bbcode_enabled = true
	description.fit_content = true
	description.scroll_active = false
	description.add_theme_font_size_override("normal_font_size",12)
	description.custom_minimum_size.x = 350
	detail.add_child(description)
	purchase.text = "買う"
	purchase.custom_minimum_size.x = 120
	purchase.size_flags_horizontal = Control.SIZE_SHRINK_END
	var copper = StyleBoxFlat.new()
	copper.bg_color = Color("ab6348")
	purchase.add_theme_stylebox_override("normal",copper)
	purchase.pressed.connect(_buy)
	detail.add_child(purchase)
	detail.add_child(choices)
	refresh()

func refresh() -> void:
	for i in range(Game.IDS.size()):
		var id: String = Game.IDS[i]
		if not visible_skill(id): continue
		if tickets.has(id): continue
		var button = StationButton.new()
		button.name = Game.NAMES[i]
		button.tooltip_text = Game.NAMES[i]
		button.position = stations.POINTS[i] - Vector2(24,24)
		button.size = Vector2(48,48)
		for state in ["normal","hover","pressed","focus"]: button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		button.pressed.connect(select.bind(id))
		stations.add_child(button)
		tickets[id] = button
	stations.queue_redraw()
	if selected == "":
		for id in Game.IDS:
			if tickets.has(id) and not game.has(id):
				selected = id
				break
	if selected != "": select(selected)

func focus_next() -> void:
	await get_tree().process_frame
	var target = ""
	for id in Game.IDS:
		if tickets.has(id) and not game.has(id) and game.prerequisites(id):
			scroll.scroll_vertical = maxi(0, int(tickets[id].position.y - scroll.size.y / 2))
			return
	for id in Game.IDS:
		if tickets.has(id) and game.has(id): target = id
	if game.has("tunnel") and not game.opened: target = "tunnel"
	if target != "":
		select(target)
		scroll.scroll_vertical = maxi(0,int(tickets[target].position.y-scroll.size.y/2))

func select(id: String) -> void:
	selected = id
	detail.show()
	var i = Game.IDS.find(id)
	var p = game.preview(id)
	description.text = "%s  %s円\n%s\n今 %s円/分 → %s %s円/分%s" % [Game.NAMES[i], commas(Game.COSTS[i]), EFFECTS[i], prediction(p.now), "貫通すると" if id == "tunnel" else "買うと", prediction(p.after), " (下がる)" if p.after < p.now else ""]
	if game.has(id): description.text = "%s  %s\n%s" % [Game.NAMES[i], "工事中" if id == "tunnel" and not game.opened else "済", EFFECTS[i]]
	description.text = "[font_size=14]" + description.text.get_slice("\n",0) + "[/font_size]\n" + "\n".join(description.text.split("\n").slice(1))
	if id == "tunnel" and game.has(id) and not game.opened: description.text += "\nあと%d分で貫通" % ceili((3600-game.construction)/60)
	if not game.has(id) and not game.can_buy(id):
		if not game.prerequisites(id): description.text += "\n先に「%s」が要る" % ", ".join(missing_names(id))
		else: description.text += "\nあと%s円" % commas(maxi(0,Game.COSTS[i]-game.balance))
	stations.queue_redraw()
	if not game.has(id):
		var lines = description.text.split("\n")
		if lines.size() > 2: lines[2] = "[color=#b79a61]" + lines[2] + "[/color]"
		description.text = "\n".join(lines)
	purchase.disabled = not game.can_buy(id)
	purchase.visible = not game.has(id)
	if choice_id != id:
		for child in choices.get_children():
			choices.remove_child(child)
			child.queue_free()
		choice_id = id
	if not game.has(id) or id not in ["contract","tender","port","boiler","livery"]: return
	var values = ["express","bulk"] if id == "contract" else (["fast","strong"] if id == "boiler" else (["red","blue","green","black"] if id == "livery" else (["near"]+(["far"] if game.has("tender") else [])+(["port"] if game.has("port") else []))))
	for index in values.size():
		var value = values[index]
		var button: Button
		if choices.get_child_count() <= index:
			button = Button.new()
			button.add_theme_font_size_override("font_size",10)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.pressed.connect(_choose.bind(id,value))
			choices.add_child(button)
		else: button = choices.get_child(index)
		var names = {"express":"速達","bulk":"大口","near":"近い","far":"遠い町","port":"港","fast":"急行型","strong":"力持ち型","red":"朱","blue":"藍","green":"緑","black":"黒"}
		var notes = {"port":"留守は216秒。運賃は約2.2倍","fast":"走る時間が約半分になる","strong":"積める箱が1.3倍になる","red":"朱","blue":"藍","green":"緑","black":"黒","express":"荷が少なくても、8箱ぶんの運賃が付く","bulk":"4分の3以上積めると1.25倍。足りないと0.9倍","near":"留守は36秒","far":"留守は96秒。運賃は1.5倍"}
		button.text = "%s %.0f円/分" % [names[value],game.income_per_minute(game.skills,value if id in ["tender","port"] else game.route,value if id == "contract" else game.contract,value if id == "boiler" else game.engine)]
		if id == "livery": button.text = names[value]
		button.tooltip_text = notes[value]
		if value == (game.contract if id == "contract" else (game.engine if id == "boiler" else (game.livery if id == "livery" else game.route))): description.text += "\n[font_size=10]" + notes[value] + "[/font_size]"
		var style = StyleBoxFlat.new()
		style.bg_color = Color("263531")
		style.border_color = Color("b79a61" if value == (game.contract if id == "contract" else (game.engine if id == "boiler" else (game.livery if id == "livery" else game.route))) else "465155")
		style.set_border_width_all(1)
		button.add_theme_stylebox_override("normal",style)

func _choose(id: String, value: String) -> void:
	before_action.emit()
	if id == "contract": game.set_contract(value)
	elif id == "boiler": game.set_engine(value)
	elif id == "livery": game.set_livery(value)
	else: game.set_route(value)
	selection_changed.emit(id)
	select(id)

func _buy() -> void:
	before_action.emit()
	if game.buy(selected):
		purchased.emit(selected)
		refresh()

static func commas(amount: int) -> String:
	var text = str(amount)
	var result = ""
	for i in text.length():
		if i > 0 and (text.length()-i)%3 == 0: result += ","
		result += text[i]
	return result

static func prediction(amount: float) -> String:
	return "%.0f" % amount if amount >= 10 else "%.1f" % amount

func visible_skill(id: String) -> bool:
	var i = Game.IDS.find(id)
	if i < 4: return true
	if not game.opened: return false
	if game.has(id): return true
	for need in Game.NEEDS[i]:
		if need == "open" or game.has(need): return true
	return false

func missing_names(id: String) -> Array[String]:
	var result: Array[String] = []
	for need in Game.NEEDS[Game.IDS.find(id)]:
		if need == "open":
			if not game.opened: result.append("貫通")
		elif not game.has(need): result.append(Game.NAMES[Game.IDS.find(need)])
	return result
