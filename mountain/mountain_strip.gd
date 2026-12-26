extends "res://rail_scene.gd"

var game = preload("res://mountain/mountain_game.gd").new()
var right_side := false
var background: ImageTexture
var background_key: Array = []
var background_builds := 0
var reward := 0
var reward_left := 0.0
var celebration := 0.0

func _process(delta: float) -> void:
	reward_left = maxf(0, reward_left - delta)
	celebration = maxf(0, celebration - delta)
	queue_redraw()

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
			for i in 4:
				_sprite(50 + i * 12, 12, 10, 5, 0x826c4f)
				if game.yard >= i * 2 + 1: _sprite(51 + i * 12, 17, 7, 3, 0xb69d6a)
		if game.has("tunnel") and not game.opened:
			for i in 4:
				_sprite(portal - 8 + i * 5, 14 + int(fmod(game.construction + i * 3, 11)), 5, 3, 0x9a9982, 0.5)
	_draw_mountain_train(w, portal)
	if not right_side and reward_left > 0:
		draw_string(ThemeDB.fallback_font, Vector2(8, 18 - (2 - reward_left) * 3), "+%d円" % reward, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("d9e3b8"))
	if celebration > 0:
		for i in 5: _sprite(10 + i * 10, 24 + int(sin(celebration * PI) * 8), 3, 3, 0xd3c18b, celebration / 2)

func _draw_mountain_train(w: int, portal: int) -> void:
	var state = game.train_state()
	var place: String = state.place
	if right_side and place not in ["right_out", "right_back"]: return
	if not right_side and place not in ["base", "left_out", "left_back"]: return
	var back = place.ends_with("back")
	var count = 8 if game.has("long_train") else 4
	var length = (count + 1 + (1 if game.has("tender") else 0)) * 12
	var base_head = mini(portal - 15, maxi(55, length + 8))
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
	var ore = 0
	if game.has("tender"):
		_train_pixel(x-12,12,11,6,0x594743)
		_train_pixel(x-11,18,9,3,0x30373a)
	if flag_contract != "none":
		var flag_x = x+20 if flag_contract == "express" else x-count*13
		_train_pixel(flag_x,22,1,7,0xa29c99)
		_train_pixel(flag_x,27,5,3,0xf2e8ce if flag_contract == "express" else 0xb65f51)
	for i in count:
		var cart: int = x - (i + 1) * 13
		_train_pixel(cart + 2, 10, 3, 2, 0x262e33)
		_train_pixel(cart + 8, 10, 3, 2, 0x262e33)
		_train_pixel(cart + 2, 12, 12, 1, 0x594743)
		_train_pixel(cart + 2, 13, 9, 3, 0xaf674a)
		_train_pixel(cart + 1, 15, 11, 2, 0xce9064)
		_train_pixel(cart + 1, 16, 11, 1, 0xe0ae7d)
		if game.loaded > 0:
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
		for tree_x in range(150,w,67):
			_pixel(tree_x,9,2,10,0x435c52)
			for row in 6: _pixel(tree_x-4+row/2,14+row,9-row,1,0x567769)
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
