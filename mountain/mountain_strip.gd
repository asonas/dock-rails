extends "res://rail_scene.gd"

var game = preload("res://mountain/mountain_game.gd").new()
var right_side := false
var background: ImageTexture
var background_key: Array = []
var background_builds := 0
var reward := 0
var reward_left := 0.0
var celebration := 0.0
var notice: Array = [] # One message, longest wording first.
var notice_left := 0.0

func _process(delta: float) -> void:
	reward_left = maxf(0, reward_left - delta)
	notice_left = maxf(0, notice_left - delta)
	celebration = maxf(0, celebration - delta)
	queue_redraw()

func notice_text() -> String:
	for message in notice:
		if ThemeDB.fallback_font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16 <= size.x: return message
	return ""

func _draw() -> void:
	if size.y <= 0 or size.x <= 0: return
	var scale_px = size.y / 48
	var w = ceili(size.x / scale_px)
	var portal = 22 if right_side else w - 25
	var key = [w, game.skills.duplicate(), game.opened, int(game.construction_progress() * 16), floori(game.yard), right_side]
	if key != background_key:
		background_key = key
		background_builds += 1
		_build_background(w)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_px)
	draw_texture(background, Vector2.ZERO)
	if not right_side:
		var cart_x = roundi(lerpf(w - 72, w - 8, game.cart_position()))
		if cart_x < portal + 5:
			for i in (2 if game.has("twin_cart") else 1):
				_sprite(cart_x - i * 9, 6, 7, 4, 0x997c57)
				_sprite(cart_x - i * 9, 4, 2, 2, 0x293d38)
				if game.cart_returning_loaded(): _sprite(cart_x - i * 9 + 1, 10, 5, 3, 0x9baba0)
		if game.has("spare_wagons") and game.train_state().place != "base":
			service_origin = 0
			service_back = false
			service_width = w
			for i in (2 if w < 300 else 4):
				_service_wagon(100+i*13, game.yard >= i*2+1)
		if game.has("tunnel") and not game.opened:
			for i in 4:
				_sprite(portal - 8 + i * 5, 14 + int(fmod(game.construction + i * 3, 11)), 5, 3, 0x9a9982, 0.5)
	if not right_side:
		if game.has("loop"):
			_sprite(w-90,4,60,1,0xb0aa8c)
			_sprite(w-85+int((1-game.cart_position())*40),6,12,4,0x997c57)
		if game.has("crane"):
			for row in 18:
				_sprite(152-row/4,10+row,1,1,0x8d8270)
				_sprite(160+row/4,10+row,1,1,0x8d8270)
			var tip = 90+int(sin(game.last_time*0.3)*4) if game.train_state().place == "base" else 90
			for dx in range(tip,157): _sprite(dx,27+(156-dx)/12,2,1,0xb8a27b)
			_sprite(tip,22,1,10,0x9d9983)
			_sprite(tip-2,18,5,4,0xa58a5c)
		var sx = shunter_position(w)
		if sx >= 0:
			service_origin = sx
			service_back = fposmod(game.last_time,24) >= 12
			service_width = w
			_service_wagon(-13,true)
			_service_pixel(0,12,15,2,0x383c40)
			_service_pixel(1,14,5,8,0x3d5f60)
			_service_pixel(2,18,3,3,0xffda9c)
			_service_pixel(0,22,7,2,0x393a43)
			_service_pixel(6,14,8,5,0x4f7a78)
			_service_pixel(11,19,2,3,0x393a43)
			for wheel in [2,10]:
				_service_pixel(wheel,10,3,3,0x30373a)
				_service_pixel(wheel+1,11,1,1,0xad7765)
			_service_pixel(10,25+int(fmod(game.last_time,3)),3,2,0xf9e7d0,0.6)
	_draw_mountain_train(w, portal)
	if not right_side and reward_left > 0 and notice_left <= 0:
		draw_string(ThemeDB.fallback_font, Vector2(8, 18 - (2 - reward_left) * 3), "+%d円" % reward, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("d9e3b8"))
	if celebration > 0:
		for i in 5: _sprite(10 + i * 10, 24 + int(sin(celebration * PI) * 8), 3, 3, 0xd3c18b, minf(1, celebration / 2))
	var message = notice_text() if notice_left > 0 else ""
	if message != "":
		draw_set_transform(Vector2.ZERO)
		var font = ThemeDB.fallback_font
		var alpha = minf(1, notice_left / 0.5)
		draw_rect(Rect2(0, 0, font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16, 18), Color("182729", alpha))
		draw_string(font, Vector2(8, (18 - font.get_height(12)) / 2 + font.get_ascent(12)), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("f2cf86", alpha))

func _draw_mountain_train(w: int, portal: int) -> void:
	var state = game.train_state()
	var place: String = state.place
	if right_side and place not in ["right_out", "right_back"]: return
	if not right_side and place not in ["base", "left_out", "left_back"]: return
	var back = place.ends_with("back")
	var count = 8 if game.has("long_train") else 4
	var length = train_length()
	var base_head = mini(portal - 15, maxi(55, length + 48))
	var start = base_head if not right_side else portal - length
	var end = (portal + length if game.opened else w - 70) if not right_side else w + length
	var p: float = state.progress
	var head = base_head if place == "base" else roundi(lerpf(end, start, p) if back else lerpf(start, end, p))
	if back and not right_side: head = roundi(lerpf(portal + 12 if game.opened else w - 70, 8, p))
	var flag_contract: String = game.trip_contract if game.departing else game.contract
	train_back = back
	train_clip = Vector2i(portal if right_side else 0, w if right_side else (portal if game.opened else w - 68))
	var x = head
	if not game.opened:
		var train_length = count * 13 + 23
		x = clampi(head, train_length, maxi(train_length, w - 92))
		if back: x -= train_length - 23
	train_origin = x
	var ore = 1 if game.has("sorting") else 0
	_draw_equipment(x,count)
	if game.has("tender"):
		_train_pixel(x-12,12,11,6,0x594743)
		_train_pixel(x-11,18,9,3,0x30373a)
		_car_running_gear(x-13)
	if flag_contract != "none":
		var flag_x = x+20 if flag_contract == "express" else x-train_length()+23
		_train_pixel(flag_x,22,1,7,0xa29c99)
		_train_pixel(flag_x,27,5,3,0xf2e8ce if flag_contract == "express" else 0xb65f51)
	for i in count:
		var cart: int = x - (i + 1 + int(game.has("tender"))) * 13
		if train_back and game.has("return_load"):
			_train_pixel(cart+2,17,4,4,0x5f8a66)
			_train_pixel(cart+7,17,4,4,0x4f7f9b)
		_train_pixel(cart + 2, 10, 3, 2, 0x262e33)
		_train_pixel(cart + 8, 10, 3, 2, 0x262e33)
		_train_pixel(cart + 2, 12, 12, 1, 0x594743)
		_train_pixel(cart + 2, 13, 9, 3, 0xaf674a)
		_train_pixel(cart + 1, 15, 11, 2, 0xce9064)
		_train_pixel(cart + 1, 16, 11, 1, 0xe0ae7d)
		if game.loaded > 0 and not (train_back and game.has("return_load")):
			_train_pixel(cart + 2, 17, 9, 2, ORE_DARK[ore])
			_train_pixel(cart + 4, 19, 6, 2, ORE[ore])
			_train_pixel(cart + 5, 20, 3, 1 + ore % 2, ORE_LIGHT[ore])
	_train_pixel(x + 1, 12, 21, 2, 0x383c40)
	_train_pixel(x + 2, 14, 8, 8, 0xab6348)
	_train_pixel(x + 3, 18, 4, 4, 0xffda9c)
	_train_pixel(x + 7, 18, 1, 4, 0x665049)
	_train_pixel(x, 22, 10, 2, 0x393a43)
	_train_pixel(x + 1, 24, 8, 1, 0xa29c99)
	_train_pixel(x + 10, 15, 10, 5, 0xcb7d51)
	_train_pixel(x + 10, 19, 9, 1, 0xf8b87b)
	_train_pixel(x + 13, 15, 1, 5, 0xf3ba76)
	_train_pixel(x + 19, 15, 2, 5, 0x51505a)
	_train_pixel(x + 16, 20, 3, 3, 0x4b4041)
	_train_pixel(x + 15, 23, 5, 2, 0x56454a)
	_train_pixel(x + 21, 17, 2, 2, 0xffe6a3)
	for wheel: int in [4, 10, 17]:
		_train_pixel(x + wheel, 10, 4, 4, 0x30373a)
		_train_pixel(x + wheel + 1, 11, 2, 2, 0xad7765)
	_train_pixel(x + 5, 11 + x % 2, 8, 1, 0xd8b097)
	var drift := -1 if not train_back else 1
	for i in 4:
		var age := fposmod(game.last_time * 0.72 + i * 0.25, 1.0)
		var extent := 2 + int(age * 3)
		_train_pixel(x + 17 + drift * int(age * 15), 26 + int(age * 11), extent, extent - 1, 0xf9e7d0, 0.83 * (1 - age))

func _build_background(w: int) -> void:
	_canvas = Image.create_empty(w, 48, false, Image.FORMAT_RGBA8)
	for band in 6:
		_pixel(0, band * 8, w, 8, ([0xf4dfad,0xd9dfbc,0xb9d6c2,0x9ccdc5,0x84bcc0,0x73acb7] if right_side else [0xffd394,0xffcb90,0xf3b48a,0xe29880,0xca8280,0xbc7980])[band])
	for x in w:
		var distant = 15 + int(7 * sin(x * 0.033) + 3 * sin(x * 0.081))
		_pixel(x, 0, 1, distant, 0x87918a if right_side else 0x969b88)
	_pixel(0, 0, w, 9, 0x495e50)
	for x in range(0, w, 13): _pixel(x, 8, 2, 3, 0x71816a)
	_paint_ridge(w)
	if right_side:
		for tree_x in range(150,w-110 if game.has("port") else w,67):
			_pixel(tree_x,9,2,10,0x435c52)
			for row in 6: _pixel(tree_x-4+row/2,14+row,9-row,1,0x567769)
	if right_side and game.has("port"):
		for band in 3: _pixel(w-110,band*5,110,5,[0x4f8a9e,0x6fa9b8,0x9cc7cf][band])
		_pixel(w-110,15,110,1,0xc6ddda)
		for x in range(w-110,w,13): _pixel(x,0,2,9,0x726d59)
		_pixel(w-30,10,10,3,0x6d747e)
		for stripe in 4: _pixel(w-27,13+stripe*4,4,4,0xe9e2c7 if stripe%2 == 0 else 0xb75d51)
		_pixel(w-79,16,15,2,0x79604c)
		for row in 10: _pixel(w-72,18+row,10-row,1,0xf0e8d1)
	var portal = 22 if right_side else w - 25
	if not right_side or game.opened:
		for stone in [[-2,10,22,13,0x806f61],[0,23,18,3,0x9e8a71],[3,26,12,2,0xaa9982],[1,10,16,12,0x263437],[3,22,12,2,0x263437],[4,10,11,12,0x1c292c],[-2,18,2,1,0x554f49]]:
			var sx = portal + (18-stone[0]-stone[2] if right_side else stone[0])
			_pixel(sx,stone[1],stone[2],stone[3],stone[4])
	elif game.has("tunnel"):
		var opening = int(game.construction_progress() * 16)
		_pixel(portal, 9, opening, opening, 0x35483c)
	if not right_side or game.opened:
		var end = w if game.opened else w - 65
		_pixel(0 if not right_side else portal, 6, end if not right_side else w - portal, 1, 0x39443f)
		_pixel(0 if not right_side else portal, 9, end if not right_side else w - portal, 2, 0xb0aa8c)
		for x in range(0 if not right_side else portal, end, 8): _pixel(x, 7, 3, 2, 0x544b3e)
	if not right_side:
		_station(7)
		_pixel(w - 68, 9, 3, 7, 0x917052 if not game.opened else 0x495e50)
		_pixel(w - 67, 5, 45, 1, 0x969780)
		for i in (mini(30, floori(game.yard)) if game.opened else 4):
			_pixel((46 if game.opened else w - 80) + (i / 3 if game.opened else i / 2) * 5, 10 + (i % 3 if game.opened else i % 2) * 4, 4, 3, 0xa58a5c)
		if game.has("miners"): _pixel(portal - 5, 21, 2, 3, 0xe0c783)
		if game.has("porters"):
			for i in 2:
				_pixel(w - 79 + i * 8, 10, 2, 5, 0x607b85)
				_pixel(w - 79 + i * 8, 15, 2, 2, 0xc6ac84)
	background = ImageTexture.create_from_image(_canvas)
	_canvas = null

var train_back := false
var train_clip := Vector2i.ZERO
var train_origin := 0

func _train_pixel(x: int, y: int, width: int, height: int, tint: int, alpha: float = 1.0) -> void:
	if game.has("livery") and tint in [0xab6348,0xcb7d51,0x594743]: tint = {"red":tint,"blue":0x486583,"green":0x496d59,"black":0x343b42}[game.livery]
	for dx in width:
		var px = train_origin + 22 - (x + dx - train_origin) if train_back else x + dx
		if px >= train_clip.x and px < train_clip.y: _sprite(px, y, 1, height, tint, alpha)

func ridge_height(d: float, offset: float = 0) -> float:
	var t = clampf(d/40,0,1)*clampf((130-d)/20,0,1)
	return clampf(10+38*pow(d/130,1.3)+t*(3*sin((d+offset)*0.19)+2*sin((d+offset)*0.47+1)),9,48)

func _paint_ridge(w: int) -> void:
	for layer in 3:
		var factor = [1.0,0.74,0.45][layer]
		var offset = [0,11,23][layer]
		for d in 131:
			var h = roundi(ridge_height(d,offset)*factor)
			var next = ridge_height(mini(130,d+1),offset)*factor
			var color = Color.hex(([0x858c94,0x6d747e,0x4a4f58][layer]<<8)|255)
			color = color.lightened(0.035) if h < next else color.darkened(0.025)
			var x = 130-d if right_side else w-131+d
			_pixel(x,0,1,h,color.to_rgba32()>>8)
			if layer == 0 and h > 36: _pixel(x,h-3-d%3,1,3+d%3,0xdfe5e8)
	for i in 3:
		var x = 135+i*12 if right_side else w-145-i*12
		_pixel(x,10,1,8,0x4a4f48)
		for row in 7: _pixel(x-3+row/2,14+row,7-row,1,0x51675b)

func train_length() -> int:
	return 23+(8 if game.has("long_train") else 4)*13+13*(int(game.has("tender"))+int(game.has("mail"))+int(game.has("coach")))+26*int(game.has("helper"))

func _draw_equipment(x: int, count: int) -> void:
	var tail = x-(count+int(game.has("tender")))*13-13
	for id in ["mail","coach","helper"]:
		if not game.has(id): continue
		if id == "helper": tail -= 8
		_train_pixel(tail,12,12,8,0xb75d51 if id == "mail" else (0xd8c7a2 if id == "coach" else 0xab6348))
		for window in 3: _train_pixel(tail+2+window*3,16,2,3,0xffda9c)
		if id == "helper":
			_train_pixel(tail,13,7,9,0xab6348)
			_train_pixel(tail+1,18,4,3,0xffda9c)
			_train_pixel(tail+7,14,13,5,0xcb7d51)
			_train_pixel(tail+15,19,3,5,0x383c40)
			for wheel in [3,15]: _train_pixel(tail+wheel,10,4,4,0x30373a)
			_train_pixel(tail+15,27+int(fmod(game.last_time,3)),4,3,0xf9e7d0,0.6)
		if id != "helper": _car_running_gear(tail)
		tail -= 18 if id == "helper" else 13
	if game.has("boiler"):
		_train_pixel(x+10,17,8,2,0xeeeecc if game.trip_engine == "fast" else 0x51505a)
		if game.trip_engine == "strong": _train_pixel(x+11,20,3,5,0x383c40)

func _car_running_gear(x: int) -> void:
	_train_pixel(x,12,14,1,0x594743)
	_train_pixel(x,20,12,1,0x393a43)
	_train_pixel(x-1,13,2,1,0x594743)
	for wheel in [2,8]: _train_pixel(x+wheel,10,3,2,0x262e33)

func shunter_position(w: int) -> int:
	if right_side or not game.has("shunter") or game.train_state().place in ["base","left_out","left_back"]: return -1
	return 65+int((0.5-0.5*cos(game.last_time*TAU/24))*maxi(0,w-180))

var service_origin := 0
var service_back := false
var service_width := 0

func _service_pixel(x: int, y: int, width: int, height: int, tint: int, alpha: float = 1.0) -> void:
	for dx in width:
		var px = service_origin + (14-x-dx if service_back else x+dx)
		if px >= 0 and px < service_width: _sprite(px,y,1,height,tint,alpha)

func _service_wagon(x: int, loaded: bool) -> void:
	for wheel in [2,8]: _service_pixel(x+wheel,10,3,2,0x262e33)
	_service_pixel(x+2,12,12,1,0x594743)
	_service_pixel(x+2,13,9,3,0xaf674a)
	_service_pixel(x+1,15,11,2,0xce9064)
	_service_pixel(x+1,16,11,1,0xe0ae7d)
	if loaded:
		_service_pixel(x+2,17,9,2,ORE_DARK[0])
		_service_pixel(x+4,19,6,2,ORE[0])
		_service_pixel(x+5,20,3,1,ORE_LIGHT[0])
