extends Control

var wagons: int = 1
var stage: int = 0
var phase: float = 0.0
var travel_time: float = 0.0
var kick: float = 0.0

const H := 48
const ORE := [0xe78553, 0x71c7ff, 0xffcd57]
const ORE_LIGHT := [0xffc18a, 0xbbfaff, 0xffed91]
const ORE_DARK := [0x9c4a39, 0x5c64cf, 0xac641c]
var route: int = 0
var vein_open: bool = false
var specimens_mask: int = 0
var _landscape_route := -1
var _landscape_specimens := -1
var _events: Array[Dictionary] = []
var _landscape: ImageTexture
var _previous_landscape: ImageTexture
var _route_change_at := 0
var _landscape_stage := -1
var _canvas: Image


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	if minf(size.x, size.y) <= 0:
		return
	var magnification := size.y / H
	var w := ceili(size.x / magnification)
	var scenery := maxi(stage, 0)
	if not _landscape or _landscape.get_width() != w or scenery != _landscape_stage or route != _landscape_route or specimens_mask != _landscape_specimens:
		_paint_landscape(w, scenery)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * magnification)
	draw_texture(_landscape, Vector2.ZERO)
	if _previous_landscape:
		# The new destination opens from the station like a passing panorama.
		var transition := (Time.get_ticks_msec() - _route_change_at) / 640.0
		if transition >= 1.0 or _previous_landscape.get_width() != w:
			_previous_landscape = null
		else:
			var edge := roundi(w * smoothstep(0, 1, transition))
			var region := Rect2(edge, 0, w - edge, H)
			if region.size.x > 0:
				draw_texture_rect_region(_previous_landscape, region, region)
			if edge > 5 and edge < w - 5:
				_sprite(edge, 1, 2, H - 2, ORE_LIGHT[clampi(route, 0, 2)], 0.8)
	_animate_environment(w)
	_paint_train(w)
	_draw_events(w)


# All illustration coordinates use a bottom origin and integer pixels.
func _pixel(x: int, y: int, w: int, h: int, tint: int) -> void:
	if w > 0 and h > 0:
		_canvas.fill_rect(Rect2i(x, H - y - h, w, h), Color.hex((tint << 8) | 255))


# A stepped open pit, a crystal cave, and a narrow canyon share the same track.
# Each environment is composited just once per change in route or construction.
func _copper_pit(w: int) -> void:
	const SKY := [0xffd394, 0xffcb90, 0xf3b48a, 0xe29880, 0xca8280, 0xbc7980]
	for i in 6:
		_pixel(0, i * 8, w, 8, SKY[i])
	var sun := int(w * 0.31)
	_pixel(sun - 7, 27, 15, 16, 0xffdea1)
	_pixel(sun - 9, 30, 19, 10, 0xffdea1)
	for x in range(9, w, 93):
		_pixel(x, 39 + x % 3, 25, 1, 0xe5a38d)
		_pixel(x + 7, 40 + x % 3, 26, 1, 0xe5a38d)
	for x in w:
		var u := float(x) / w
		var ridge := 29 + int(4 * sin(u * 15) - 3 * cos(u * 29))
		_pixel(x, 0, 1, ridge, 0xc08171)
		# Long, horizontal benches and the haul road curve into the cut.
		var pit := absf(sin((u - 0.44) * 3.5))
		var rim := 15 + floori((pit * 19 + 3 * sin(u * 22)) / 3) * 3
		_pixel(x, 0, 1, rim, 0xaa5e4c)
		_pixel(x, rim - 1, 1, 1, 0xf0ac78)
		var bench := rim - 5 - floori(2 * pit)
		_pixel(x, 0, 1, bench, 0x884c44)
		_pixel(x, bench - 2, 1, 2, 0xdc865b)
		var bottom := mini(bench - 5, 11 + int(pit * 9))
		_pixel(x, 0, 1, bottom, 0x654444)
		_pixel(x, bottom - 1, 1, 1, 0xb87352)
	_pixel(0, 0, w, 7, 0x593f40)
	# Cable headframe and the winding house are visible on the first visit.
	var hoist_x := int(w * 0.77)
	_headframe(hoist_x, 10, 25)
	_pixel(hoist_x + 16, 10, 17, 9, 0x674845)
	_pixel(hoist_x + 14, 19, 21, 2, 0x413d43)
	for i in 3:
		_pixel(hoist_x + 18 + i * 5, 14, 3, 3, 0xf0b97a)
	for j in range(1, 13):
		_pixel(hoist_x + 7 + j, 33 - j, 2, 1, 0x645053)


func _headframe(x: int, y: int, h: int) -> void:
	for i in h:
		var spread := 2 + int(7.0 * (h - i) / h)
		_pixel(x - spread, y + i, 3, 1, 0x4e3f42)
		_pixel(x + spread, y + i, 3, 1, 0x664849)
		_pixel(x - 6 + absi((i % 18) - 9), y + i, 2, 1, 0x896259)
	for i in range(0, h, 8):
		var spread := 2 + int(7.0 * (h - i) / h)
		_pixel(x - spread, y + i, spread * 2 + 2, 2, 0x574247)
	_pixel(x - 4, y + h - 2, 10, 4, 0x3e3c42)
	_pixel(x - 2, y + h - 1, 4, 2, 0xeeac72)


func _crystal(x: int, y: int, h: int, girth: int, lean: int, shade: int, middle: int, light: int) -> void:
	for i in h:
		var fraction := float(i) / h
		var r := maxi(1, roundi(girth * minf(1, (1.0 - fraction) * 3.6)))
		var at := x + roundi(lean * fraction)
		_pixel(at - r, y + i, 2 * r, 1, shade)
		_pixel(at - r, y + i, r, 1, middle)
		_pixel(at - r, y + i, maxi(1, r / 3), 1, light)


func _crystal_cave(w: int) -> void:
	const DEPTH := [0x223c64, 0x274773, 0x24416b, 0x20385f, 0x1b2c50, 0x151e3a]
	for i in 6:
		_pixel(0, i * 8, w, 8, DEPTH[i])
	for x in w:
		var u := float(x) / w
		var distant := 10 + int(6 * sin(u * 13) + 4 * cos(u * 31))
		_pixel(x, 0, 1, distant, 0x2e5173)
		var ceiling := 3 + int(3 * (1.0 + cos(u * 17))) + (x % 32) / 12
		_pixel(x, H - ceiling, 1, ceiling, 0x131d38)
		_pixel(x, H - ceiling, 1, 1, 0x343e65)
	for x in range(24, w, 67):
		var needle := 8 + x % 11
		for i in needle:
			_pixel(x + i / 4, H - i - 1, 1 + (needle - i) / 2, 1, 0x202948)
	var sites := [0.20, 0.43, 0.71, 0.89]
	for i in sites.size():
		var x := int(w * float(sites[i]))
		var h := 28 if i % 2 == 0 else 19
		# Dark foot, turquoise facet, violet shadow and a finely lit edge.
		_crystal(x - 7, 9, h - 10, 5, -8, 0x424c94, 0x5c74aa, 0x95a7cf)
		_crystal(x + 4, 9, h - 5, 7, 8, 0x4057a1, 0x639ccc, 0x91c7db)
		_crystal(x - 2, 9, h + 3, 6, -2, 0x545ab4, 0x6faff1, 0xb9f2f7)
		_crystal(x + 11, 9, h - 11, 3, 10, 0x534e93, 0x937acd, 0xc4a6e6)
	for x in range(8, w, 26):
		var tip := 4 + x % 5
		_crystal(x, 7, tip, 3, 2, 0x374c78, 0x486489, 0x6785a2)
	_pixel(0, 0, w, 7, 0x182b44)
	for x in range(5, w, 29):
		_pixel(x, 3, 10, 1, 0x394f72)
		_pixel(x + 3, 1, 5, 1, 0x33556f)


func _gold_canyon(w: int) -> void:
	const HAZE := [0xffd48c, 0xffdc9d, 0xf6d69a, 0xe0d5a2, 0xb9c8b1, 0x99babb]
	for i in 6:
		_pixel(0, i * 8, w, 8, HAZE[i])
	for x in w:
		var u := float(x) / w
		var butte := 20 + int(14 * clampf(absf(sin(12 * u)) * 2.3 - 0.45, 0, 1))
		_pixel(x, 0, 1, butte, 0xd5aa76)
		_pixel(x, butte - 2, 1, 2, 0xe7bf7e)
		var edge := clampf(absf(sin((u - 0.51) * 3.9)) * 1.65 - 0.24, 0, 1)
		var mesa := 13 + floori(edge * 19 / 2) * 2 + int(2 * sin(u * 22))
		_pixel(x, 0, 1, mesa, 0xbb8052)
		_pixel(x, mesa - 2, 1, 2, 0xffcf74)
		_pixel(x, mesa - 6, 1, 2, 0xd99b56)
		_pixel(x, mesa - 12, 1, 2, 0xb07450)
		var foreground := 9 + int(9 * edge)
		_pixel(x, 0, 1, foreground, 0x875e46)
		_pixel(x, foreground - 1, 1, 1, 0xe5a756)
	var falls := int(w * 0.57)
	_pixel(falls - 15, 31, 27, 2, 0xe6ce8b)
	_pixel(falls - 14, 0, 26, 31, 0xab774e)
	_pixel(falls - 12, 28, 21, 3, 0xe6ba72)
	_pixel(falls - 5, 0, 11, 31, 0x88beb2)
	_pixel(falls - 5, 0, 3, 31, 0xd4e5c7)
	_pixel(falls, 0, 2, 31, 0xb7d8c7)
	_pixel(falls - 8, 31, 15, 2, 0xe1eed5)
	_pixel(0, 0, w, 7, 0x765845)
	_pixel(int(w * 0.25), 0, int(w * 0.51), 7, 0x568f90)
	for x in range(int(w * 0.25), int(w * 0.75), 13):
		_pixel(x, x % 4, 7, 1, 0x9cc3ab)
	_pixel(falls - 10, 2, 19, 2, 0xb7ddc5)
	_pixel(falls - 6, 4, 11, 2, 0xd6e9cc)


func _industry(w: int, level: int) -> void:
	# The facilities have distinct rooflines and occupy the full strip height.
	var x := int(w * 0.28)
	if level >= 1:
		for i in 14:
			var offset := int((14 - i) * 0.25)
			_pixel(x - 5 - offset, 10 + i, 2, 1, 0x493c3a)
			_pixel(x + 3 + offset, 10 + i, 2, 1, 0x493c3a)
		_pixel(x - 8, 22, 17, 13, 0x9e654f)
		for j in range(-7, 8, 4):
			_pixel(x + j, 22, 1, 13, 0xc68d66)
		_pixel(x - 9, 24, 19, 2, 0x635751)
		_pixel(x - 9, 32, 19, 2, 0x635751)
		for j in 5:
			_pixel(x - 10 + j * 2, 35 + j, 21 - j * 4, 1, 0x46535a)
	if level >= 2:
		var mill := int(w * 0.48)
		_pixel(mill, 10, 45, 14, 0x845f51)
		for i in 3:
			for j in 6:
				_pixel(mill + i * 15 + j * 2, 24, 2, j + 1, 0x475058)
			_pixel(mill + 3 + i * 15, 15, 8, 5, 0xf0bc79)
			_pixel(mill + 6 + i * 15, 15, 1, 5, 0x785752)
		_pixel(mill + 3, 26, 5, 12, 0x8b615a)
		_pixel(mill + 2, 38, 7, 2, 0x4c4a4e)
	if level >= 3:
		_headframe(int(w * 0.64), 10, 31)
	if level >= 4:
		for i in mini(level - 2, 5):
			var house_x := int(w * 0.10) + i * 13
			_pixel(house_x, 10, 12, 8, 0x946e56)
			for row in 4:
				_pixel(house_x - 1 + row, 18 + row, 14 - 2 * row, 1, 0x505557)
			_pixel(house_x + 3, 13, 3, 3, 0xffcd83)
	if level >= 6:
		var silo := int(w * 0.83)
		for i in 2:
			_pixel(silo + 12 * i, 10, 10, 24, 0x999184)
			_pixel(silo + 12 * i + 1, 33, 8, 3, 0xbeb79e)
			_pixel(silo + 12 * i + 1, 12, 2, 20, 0xbeb39d)
			_pixel(silo + 12 * i, 26, 10, 2, 0x746d69)


func _landmark(w: int, level: int) -> void:
	var x := roundi(w * 0.18)
	var district := level - 7
	var trim: int = [0xb4ded1, 0xf2c19b, 0xb7c8ee][(district / 3) % 3]
	match district % 3:
		0: # Observatory with a copper dome and an open telescope slit.
			_pixel(x - 12, 10, 25, 17, 0x776758)
			_pixel(x - 15, 26, 31, 3, trim)
			for row in 13:
				var half := roundi(sqrt(169.0 - row * row))
				_pixel(x - half, 29 + row, half * 2 + 1, 1, 0x457976)
				_pixel(x - half, 29 + row, maxi(2, half / 2), 1, trim)
				_pixel(x + row / 3, 29 + row, 2, 1, 0x354754)
			_pixel(x + 4, 40, 4, 3, 0x374952)
			_pixel(x - 8, 19, 4, 5, 0xffce83)
			_pixel(x + 5, 19, 4, 5, 0xffce83)
		1: # Broad linen sails above a tapered mill tower.
			for row in 23:
				var half := 9 - row / 5
				_pixel(x - half, 10 + row, half * 2, 1, 0x965a46)
				_pixel(x - half, 10 + row, 3, 1, 0xc78b63)
			for arm in 4:
				var angle := PI * (0.13 + 0.5 * arm)
				var along := Vector2(cos(angle), sin(angle))
				var across := Vector2(-along.y, along.x)
				for step in range(1, 15):
					var at := Vector2(x, 32) + along * step
					_pixel(roundi(at.x), roundi(at.y), 2, 2, 0x473c38)
					if step > 4:
						for rib in range(1, 4):
							var cloth := at + across * rib
							_pixel(roundi(cloth.x), roundi(cloth.y), 2, 2, trim)
			_pixel(x - 1, 31, 4, 4, 0xffdc89)
		2: # Open masonry arches leave the route's landscape visible through them.
			for arch in 3:
				var pier := x - 26 + arch * 16
				_pixel(pier, 10, 4, 24, 0x7c6259)
				for col in 12:
					var rise := roundi(sqrt(maxf(0, 36 - pow(col - 5.5, 2))))
					_pixel(pier + 4 + col, 23 + rise, 1, 11 - rise, 0xb18668)
					_pixel(pier + 4 + col, 23 + rise, 1, 2, trim)
			_pixel(x + 22, 10, 4, 24, 0x7c6259)
			_pixel(x - 28, 34, 56, 3, trim)
			_pixel(x - 28, 37, 56, 2, 0x547c83)


func _paint_landscape(w: int, scenery: int) -> void:
	_canvas = Image.create_empty(w, H, false, Image.FORMAT_RGBA8)
	match route:
		1: _crystal_cave(w)
		2: _gold_canyon(w)
		_: _copper_pit(w)
	if scenery >= 7:
		_landmark(w, scenery)
	var span_start := int(w * 0.33)
	var span_end := int(w * 0.67)
	for x in range(span_start, span_end, 12):
		_pixel(x, 0, 2, 9, 0x514443)
		for j in 7:
			_pixel(x + j + 2, j + 1, 2, 1, 0x8d6a54)
	_pixel(0, 7, w, 2, 0x513c3e)
	_pixel(0, 9, w, 1, 0xc5af91)
	for x in range(0, w, 5):
		_pixel(x, 7, 2, 1, 0xa98261)
	_industry(w, scenery)
	var station_x := clampi(floori(w / 19.0), 8, 24)
	_station(station_x)
	_tunnel(w)
	if specimens_mask:
		# The station's glass case grows to hold each recovered specimen.
		var n := 0
		for i in ORE.size():
			if specimens_mask & (1 << i):
				var case_x := station_x + 35 + n * 7
				_pixel(case_x, 12, 7, 8, 0x283c47)
				_pixel(case_x, 12, 7, 1, 0xaf946d)
				_crystal(case_x + 3, 13, 5, 2, 0, ORE_DARK[i], ORE[i], ORE_LIGHT[i])
				n += 1
	# Pixel corners keep adjacent desktop wallpaper visible.
	for row in 6:
		var inset := ceili(6.0 - sqrt(36.0 - pow(5.5 - row, 2)))
		for edge_y in [row, H - 1 - row]:
			_canvas.fill_rect(Rect2i(0, edge_y, inset, 1), Color.TRANSPARENT)
			_canvas.fill_rect(Rect2i(w - inset, edge_y, inset, 1), Color.TRANSPARENT)
	if _landscape and _landscape_route != route:
		_previous_landscape = _landscape
		_route_change_at = Time.get_ticks_msec()
	_landscape = ImageTexture.create_from_image(_canvas)
	_canvas = null
	_landscape_stage = scenery
	_landscape_route = route
	_landscape_specimens = specimens_mask


func _station(x: int) -> void:
	_pixel(x - 4, 10, 36, 2, 0xac9472)
	_pixel(x, 12, 22, 8, 0x846954)
	_pixel(x + 1, 12, 2, 7, 0x554a45)
	_pixel(x + 4, 15, 6, 4, 0xffc77d)
	_pixel(x + 7, 15, 1, 4, 0x81604e)
	_pixel(x + 13, 12, 4, 6, 0x483e42)
	_pixel(x + 18, 15, 3, 4, 0xefb773)
	for row in 5:
		_pixel(x - 3 + row, 20 + row, 29 - row * 2, 1, 0xb6aba1 if row == 4 else 0x474955)
	_pixel(x + 17, 24, 2, 3, 0x645358)
	_pixel(x + 29, 12, 1, 10, 0x313d41)
	_pixel(x + 27, 21, 4, 1, 0x423e43)
	_pixel(x + 27, 19, 2, 2, 0xffda90)


func _tunnel(w: int) -> void:
	const ROCK := [[0x80574b, 0x96664e, 0x704e43, 0xa37355], [0x3b426a, 0x485782, 0x313c63, 0x4d5385], [0xbb874d, 0xc69c60, 0x9a744c, 0xd7a75a]]
	var stones: Array = ROCK[clampi(route, 0, 2)]
	for c in 34:
		var h := mini(35, 9 + floori(c * 2.0 / 3) + (2 if c % 7 < 4 else 0))
		_pixel(w - 34 + c, 10, 1, h, stones[floori(c / 5.0) % 4])
	var x := w - 27
	_pixel(x - 2, 10, 22, 13, 0x806f61)
	_pixel(x, 23, 18, 3, 0x9e8a71)
	_pixel(x + 3, 26, 12, 2, 0xaa9982)
	_pixel(x + 1, 10, 16, 12, 0x263437)
	_pixel(x + 3, 22, 12, 2, 0x263437)
	_pixel(x + 4, 10, 11, 12, 0x1c292c)
	_pixel(x - 2, 18, 2, 1, 0x554f49)
	_pixel(x - 5, 21, 2, 3, 0xffd18b)


func _sprite(x: int, y: int, w: int, h: int, tint: int, alpha := 1.0) -> void:
	var color := Color.hex((tint << 8) | 255)
	color.a = alpha
	draw_rect(Rect2(x, H - y - h, w, h), color)


func _visible_wagons(w: int) -> int:
	# Keep at least half of the line open for shunting, including in ticket previews.
	return clampi(wagons, 1, maxi(1, floori((w - 70) / 28.0)))

func _paint_train(w: int) -> void:
	var ore := clampi(route, 0, 2)
	var count := _visible_wagons(w)
	var start := maxi(25, count * 13 + 8)
	var end := maxi(start + 1, w - 36)
	var leg := 2 * phase if phase < 0.5 else 2 * (1 - phase)
	var x := roundi(lerpf(start, end, smoothstep(0.035, 0.965, leg)))
	for i in count:
		var cart := x - (i + 1) * 13
		_sprite(cart + 2, 10, 3, 2, 0x262e33)
		_sprite(cart + 8, 10, 3, 2, 0x262e33)
		_sprite(cart + 2, 12, 12, 1, 0x594743)
		_sprite(cart + 2, 13, 9, 3, 0xaf674a)
		_sprite(cart + 1, 15, 11, 2, 0xce9064)
		_sprite(cart + 1, 16, 11, 1, 0xe0ae7d)
		if phase >= 0.5:
			_sprite(cart + 2, 17, 9, 2, ORE_DARK[ore])
			_sprite(cart + 4, 19, 6, 2, ORE[ore])
			_sprite(cart + 5, 20, 3, 1 + ore % 2, ORE_LIGHT[ore])
	_sprite(x + 1, 12, 21, 2, 0x383c40)
	_sprite(x + 2, 14, 8, 8, 0xab6348)
	_sprite(x + 3, 18, 4, 4, 0xffda9c)
	_sprite(x + 7, 18, 1, 4, 0x665049)
	_sprite(x, 22, 10, 2, 0x393a43)
	_sprite(x + 1, 24, 8, 1, 0xa29c99)
	_sprite(x + 10, 15, 10, 5, 0xcb7d51)
	_sprite(x + 10, 19, 9, 1, 0xf8b87b)
	_sprite(x + 13, 15, 1, 5, 0xf3ba76)
	_sprite(x + 19, 15, 2, 5, 0x51505a)
	_sprite(x + 16, 20, 3, 3, 0x4b4041)
	_sprite(x + 15, 23, 5, 2, 0x56454a)
	_sprite(x + 21, 17, 2, 2, 0xffe6a3)
	for wheel: int in [4, 10, 17]:
		_sprite(x + wheel, 10, 4, 4, 0x30373a)
		_sprite(x + wheel + 1, 11, 2, 2, 0xad7765)
	_sprite(x + 5, 11 + x % 2, 8, 1, 0xd8b097)
	var drift := -1 if phase < 0.5 else 1
	for i in 4:
		var age := fposmod(travel_time * 0.72 + i * 0.25, 1.0)
		var extent := 2 + int(age * 3)
		_sprite(x + 17 + drift * int(age * 15), 26 + int(age * 11), extent, extent - 1, 0xf9e7d0, 0.83 * (1 - age))


func _glint(x: int, y: int, radius: int, tint: int, alpha: float = 1.0) -> void:
	_sprite(x - radius, y, radius * 2 + 1, 2, tint, alpha)
	_sprite(x, y - radius, 2, radius * 2 + 1, tint, alpha)
	_sprite(x - 1, y - 1, 4, 4, tint, alpha)


func _animate_environment(w: int) -> void:
	var ore := clampi(route, 0, 2)
	if route == 1:
		for i in 3:
			var twinkle := sin(travel_time * 1.9 + i * 2.0)
			if twinkle > 0.3:
				var at := [0.20, 0.71, 0.89]
				_glint(int(w * float(at[i])) - 3, 37 if i < 2 else 28, 2, 0xc2ffff, twinkle * 0.85)
	elif route == 2:
		var falls := int(w * 0.57)
		for i in 4:
			var y := 6 + posmod(i * 7 - floori(travel_time * 15), 23)
			_sprite(falls - 4 + i * 2, y, 1, 3, 0xe3f0d5, 0.86)
	# The bonus seam remains bright throughout its window, even between glints.
	if vein_open:
		var x := w - 40
		var signal_size := 3 + roundi(2.0 * (0.5 + 0.5 * sin(travel_time * 5)))
		_sprite(x - 5, 26, 11, 7, ORE_DARK[ore])
		_sprite(x - 3, 30, 7, 6, ORE[ore])
		_sprite(x - 2, 28, 3, 6, ORE_LIGHT[ore])
		_glint(x + 4, 35, signal_size, 0xfff2c5)
	elif kick > 0 and _events.is_empty():
		_glint(w - 38, 28, 3, ORE_LIGHT[ore], kick)


# Timestamps use wall-clock ticks so pausing the train does not strand a popup.
# Refresh a repeated tap in its own slot; a delivery and a discovery can coexist.
func play_event(kind: String, amount: int = 0) -> void:
	var slot := "pit" if kind == "mine" or kind == "strike" else kind
	if kind == "route":
		_events.clear()
	for i in range(_events.size() - 1, -1, -1):
		if _events[i].slot == slot:
			_events.remove_at(i)
	if _events.size() >= 3:
		_events.pop_front()
	_events.append({"slot": slot, "kind": kind, "amount": amount, "start": Time.get_ticks_msec()})
	queue_redraw()


func _ore_burst(x: int, y: int, t: float, count: int, large: bool) -> void:
	var ore := clampi(route, 0, 2)
	for i in count:
		var angle := lerpf(-2.86, -0.30, float(i) / maxi(1, count - 1))
		var reach := (21.0 if large else 11.0) * (0.22 + t)
		var dx := roundi(cos(angle) * reach)
		var dy := roundi(-sin(angle) * reach - 16 * t * t)
		var size_px := 2 + i % 2
		_sprite(x + dx, y + dy, size_px, size_px, ORE_LIGHT[ore] if i % 2 else ORE[ore], minf(1, 2 * (1 - t)))


func _reward_tag(x: int, y: int, amount: int, color: Color, alpha: float) -> void:
	if amount <= 0 or alpha <= 0:
		return
	var text := "+%d" % amount
	if amount >= 1_000_000:
		text = "+%.1fM" % (amount / 1_000_000.0)
	elif amount >= 10_000:
		text = "+%.0fK" % (amount / 1000.0)
	var font := ThemeDB.fallback_font
	var font_size := 15
	var length := ceili(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	var pos := Vector2(x - length, H - y)
	draw_rect(Rect2(pos.x - 3, pos.y - 13, length + 7, 15), Color(0.07, 0.11, 0.15, 0.91 * alpha))
	draw_rect(Rect2(pos.x - 3, pos.y - 13, 2, 15), Color(color, alpha))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(color, alpha))


func _draw_events(w: int) -> void:
	var now := Time.get_ticks_msec()
	for i in range(_events.size() - 1, -1, -1):
		var event := _events[i]
		var kind: String = event.kind
		var duration := 1250.0 if kind in ["mine", "delivery"] else 1650.0
		var t := (now - int(event.start)) / duration
		if t >= 1.0:
			_events.remove_at(i)
			continue
		var fade := minf(1.0, (1.0 - t) * 3.0)
		var ore := clampi(route, 0, 2)
		match kind:
			"mine", "strike":
				var rich := kind == "strike"
				_ore_burst(w - 38, 24, t, 9 if rich else 5, rich)
				if rich:
					_glint(w - 37, 26, maxi(2, roundi(9 * (1 - t))), 0xffeeae, fade)
				_reward_tag(w - 57, 24 + int(7 * t), event.amount,
						Color.hex((ORE_LIGHT[ore] << 8) | 255), fade)
			"delivery":
				for chip in 3:
					var hop := fposmod(t + chip * 0.13, 1)
					_sprite(46 - roundi(hop * 16), 16 + roundi(sin(hop * PI) * 8), 4, 3, ORE[ore], fade)
				_reward_tag(67, 24 + int(6 * t), event.amount, Color("#c9f4b7"), fade)
			"collection":
				var x := clampi(floori(w / 19.0), 8, 24) + 44
				var y := 20 + roundi(sin(t * PI) * 9)
				for j in range(-4, 5):
					var half := 5 - absi(j)
					_sprite(x - half, y + j, half * 2, 1, ORE[ore], fade)
					_sprite(x - half, y + j, half, 1, ORE_LIGHT[ore], fade)
				_glint(x + 8, y + 6, 3, 0xfff4ca, fade)
			"wagon":
				# Steam from the coupler traces the train, so a new car reads even in motion.
				var count := _visible_wagons(w)
				var origin := maxi(25, count * 13 + 8)
				var leg := 2 * phase if phase < 0.5 else 2 * (1 - phase)
				var car := roundi(lerpf(origin, maxi(origin + 1, w - 36), smoothstep(0.035, 0.965, leg))) - 13 * count
				_glint(car + 6, 21 + roundi(5 * t), 4, 0xffdf9a, fade)
				_sprite(car, 8, 13, 2, 0xffdd91, fade)
			"extend", "route":
				# A signal runs down the rail from the station to the new workings.
				var head := int(lerpf(10.0, w - 10.0, smoothstep(0, 1, t)))
				var signal_color: int = ORE_LIGHT[ore] if kind == "route" else 0xc4f6b1
				_sprite(maxi(4, head - 23), 9, mini(22, head - 3), 2, signal_color, fade * 0.78)
				_glint(head, 10 if kind == "extend" else 15, 4, signal_color, fade)
