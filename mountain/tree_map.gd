extends Control

var owner_tree
const POINTS = [Vector2(150,1230),Vector2(150,1120),Vector2(150,1010),Vector2(230,890),Vector2(230,750),Vector2(80,600),Vector2(230,585),Vector2(380,600),Vector2(45,455),Vector2(120,425),Vector2(195,455),Vector2(270,425),Vector2(345,455),Vector2(420,425),Vector2(45,300),Vector2(120,270),Vector2(195,300),Vector2(270,270),Vector2(345,300),Vector2(230,110)]
var cloud_position := 820.0
var cloud_target := 820.0
var cloud_start := 820.0
var cloud_elapsed := 1.0

func _draw() -> void:
	var game = owner_tree.game
	for y in 1400:
		var color = Color("1b2540").lerp(Color("6a4a52"), y/700.0) if y < 700 else Color("6a4a52").lerp(Color("4a3a34"),(y-700)/700.0)
		draw_rect(Rect2(0,y,460,2),color)
	for i in 35:
		draw_rect(Rect2((i * 73) % 460, (i * 37) % 350, 1,1),Color("c4c7ad"))
	draw_colored_polygon(PackedVector2Array([Vector2(190,840),Vector2(230,790),Vector2(270,840)]),Color("58616a"))
	draw_rect(Rect2(221,818,18,22),Color("1d2c30"))
	for i in owner_tree.Game.IDS.size():
		if not owner_tree.visible_skill(owner_tree.Game.IDS[i]): continue
		var point: Vector2 = POINTS[i]
		var needs = owner_tree.Game.NEEDS[i]
		if needs.is_empty(): _track(Vector2(150,1350),point,game.has(owner_tree.Game.IDS[i]))
		for need in needs:
			var parent = owner_tree.Game.IDS.find(need)
			var start = POINTS[parent] if parent >= 0 else POINTS[3]
			_track(start,point,game.has(need) if i == 19 else game.has(owner_tree.Game.IDS[i]))
	for i in owner_tree.Game.IDS.size():
		if not owner_tree.visible_skill(owner_tree.Game.IDS[i]): continue
		var point: Vector2 = POINTS[i]
		var bright = game.has(owner_tree.Game.IDS[i])
		var id = owner_tree.Game.IDS[i]
		var rim = Color("d8dbb4" if bright else ("b79a61" if game.can_buy(id) else "465155"))
		draw_circle(point,18,rim)
		draw_circle(point,14,Color("23332f"))
		if owner_tree.selected == id: draw_arc(point,23,0,TAU,40,Color("ead8aa"),1)
		_icon(point, id)
		var rect = label_rect(i)
		var plate = StyleBoxFlat.new()
		plate.bg_color = Color(0.07,0.12,0.13,0.72)
		plate.set_corner_radius_all(3)
		draw_style_box(plate,rect)
		var title_size = 11 if i > 4 else 12
		var font = ThemeDB.fallback_font
		var title = owner_tree.Game.NAMES[i]
		var price = ("工事中" if i == 3 and not game.opened else "済") if bright else owner_tree.commas(owner_tree.Game.COSTS[i])
		draw_string(font,rect.position+Vector2((rect.size.x-font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x)/2,title_size+2),title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size,Color("f1eee4"))
		draw_string(font,rect.position+Vector2((rect.size.x-font.get_string_size(price,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x)/2,26),price,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color("b79a61" if bright or game.balance >= owner_tree.Game.COSTS[i] else "969b98"))
	draw_string(ThemeDB.fallback_font,Vector2(137,1375),"基地",HORIZONTAL_ALIGNMENT_LEFT,-1,13)
	var highest = 890.0
	for i in owner_tree.Game.IDS.size():
		if owner_tree.visible_skill(owner_tree.Game.IDS[i]): highest = minf(highest,POINTS[i].y)
	var target = 820.0 if not game.opened else highest-85
	if owner_tree.visible_skill("livery"): target = -100
	var cloud_y = int(cloud_position)
	if cloud_y < 0: return
	for layer in 3:
		for y in range(0,cloud_y-24+layer*8,18):
			for x in range(-20,510,45):
				var color = Color(["aeb7bd","8d989f","6c7880"][layer]).lerp(Color("1b2540"),1-clampf(float(y)/cloud_y,0,1))
				draw_circle(Vector2(x+layer*13,y),29,color)
	draw_string(ThemeDB.fallback_font,Vector2(85,cloud_y-20),"この先は、まだ見えない",HORIZONTAL_ALIGNMENT_LEFT,-1,14)

func _icon(p: Vector2, id: String) -> void:
	if id == "long_train":
		for car in 3:
			draw_rect(Rect2(p+Vector2(-12+car*8,-3),Vector2(7,6)),Color("d7b587"))
			draw_rect(Rect2(p+Vector2(-11+car*8,3),Vector2(2,2)),Color("8d9694"))
		return
	if id == "spare_wagons":
		for row in 2:
			draw_line(p+Vector2(-11,6+row*3),p+Vector2(11,6+row*3),Color("8d9694"),1)
			draw_rect(Rect2(p+Vector2(-9,-7+row*6),Vector2(18,4)),Color("af674a"))
		return
	var kind = {"twin_cart":0,"porters":1,"miners":2,"tunnel":3,"yard":4,"loop":5,"long_train":7,"contract":6,"spare_wagons":8,"crane":9,"tender":10,"boiler":11,"mail":12,"return_load":13,"shunter":14,"sorting":15,"port":16,"helper":17,"coach":18,"livery":19}[id]
	var ink = Color("d7b587")
	if kind == 5:
		draw_line(p+Vector2(0,10),p,ink,2)
		draw_line(p,p+Vector2(-10,-10),ink,2)
		draw_line(p,p+Vector2(10,-10),ink,2)
		return
	if kind >= 9:
		match kind:
			9: # Crane arm.
				draw_line(p+Vector2(-7,9),p+Vector2(-7,-9),ink,3)
				draw_line(p+Vector2(-7,-9),p+Vector2(9,-9),ink,3)
			11:
				draw_circle(p,7,ink)
				draw_rect(Rect2(p+Vector2(3,-11),Vector2(3,6)),ink)
			12:
				draw_rect(Rect2(p-Vector2(10,6),Vector2(20,12)),ink)
				draw_line(p-Vector2(9,5),p,Color("78584d"),2)
				draw_line(p+Vector2(9,-5),p,Color("78584d"),2)
			13:
				draw_line(p+Vector2(9,0),p-Vector2(9,0),ink,3)
				draw_line(p-Vector2(9,0),p+Vector2(-3,-6),ink,3)
			15:
				draw_colored_polygon(PackedVector2Array([p+Vector2(0,-11),p+Vector2(7,0),p+Vector2(0,11),p+Vector2(-7,0)]),Color("76b9d4"))
			16:
				draw_line(p-Vector2(0,10),p+Vector2(0,10),ink,2)
				draw_arc(p,10,0,PI,15,ink,2)
			19:
				for ray in 5:
					draw_line(p,p+Vector2.from_angle(ray*TAU/5-PI/2)*12,ink,4)
			10:
				draw_rect(Rect2(p-Vector2(9,3),Vector2(18,9)),ink)
				for coal in 4: draw_circle(p+Vector2(-6+coal*4,-4-coal%2),3,Color("101c22"))
			14,17:
				for unit in (2 if kind == 17 else 1):
					var at = p+Vector2(-10+unit*11,0)
					draw_rect(Rect2(at,Vector2(10,5)),ink)
					draw_rect(Rect2(at+Vector2(6,-6),Vector2(2,6)),ink)
			18:
				draw_rect(Rect2(p-Vector2(11,6),Vector2(22,12)),Color("d8c7a2"))
				for window in 4: draw_rect(Rect2(p+Vector2(-8+window*5,-3),Vector2(3,4)),Color("f3df99"))
			_:
				draw_rect(Rect2(p-Vector2(10,5),Vector2(20,10)),ink)
				for window in 3: draw_rect(Rect2(p+Vector2(-7+window*6,-3),Vector2(3,3)),Color("e9db9f"))
		return
	match kind:
		0,5,7,8:
			var n = 2 if kind in [0,7] else 1
			for i in n:
				var at = p + Vector2(-11+i*11,-3)
				draw_rect(Rect2(at,Vector2(10,6)),ink)
				draw_rect(Rect2(at+Vector2(1,6),Vector2(2,2)),Color("8d9694"))
				if kind == 8: draw_rect(Rect2(at+Vector2(1,-3),Vector2(8,3)),Color("111f22"))
		1:
			for x in [-5,4]:
				draw_rect(Rect2(p+Vector2(x,-8),Vector2(4,4)),ink)
				draw_rect(Rect2(p+Vector2(x,-3),Vector2(4,10)),Color("809b9c"))
		2:
			draw_line(p+Vector2(-6,8),p+Vector2(4,-7),ink,3)
			draw_line(p+Vector2(-8,-6),p+Vector2(9,-2),Color("bdc8cc"),3)
		3:
			draw_rect(Rect2(p-Vector2(10,10),Vector2(20,20)),Color("92958a"))
			draw_rect(Rect2(p-Vector2(6,5),Vector2(12,15)),Color("101f25"))
		4:
			for i in 3: draw_rect(Rect2(p+Vector2(-9+i%2*10,-7+i/2*9),Vector2(8,8)),ink)
		6:
			draw_line(p+Vector2(-5,9),p+Vector2(-5,-10),ink,2)
			draw_rect(Rect2(p+Vector2(-4,-10),Vector2(14,8)),Color("e7e1cd"))

func _process(delta: float) -> void:
	var highest = 890.0
	for i in owner_tree.Game.IDS.size():
		if owner_tree.visible_skill(owner_tree.Game.IDS[i]): highest = minf(highest,POINTS[i].y)
	var target = 820.0 if not owner_tree.game.opened else highest-85
	if owner_tree.visible_skill("livery"): target = -100
	if target != cloud_target:
		cloud_start = cloud_position
		cloud_target = target
		cloud_elapsed = 0
	cloud_elapsed = minf(1,cloud_elapsed+delta)
	cloud_position = lerpf(cloud_start,cloud_target,smoothstep(0,1,cloud_elapsed))
	queue_redraw()

func label_rect(i: int) -> Rect2:
	var font = ThemeDB.fallback_font
	var title_size = 11 if i > 4 else 12
	var title = owner_tree.Game.NAMES[i]
	var price = owner_tree.commas(owner_tree.Game.COSTS[i])
	var width = maxf(font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x,font.get_string_size(price,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x)+6
	return Rect2(POINTS[i]+Vector2(-width/2,22) if i > 4 else POINTS[i]+Vector2(25,-15),Vector2(width,30))

func _track(start: Vector2, end: Vector2, bright: bool) -> void:
	var previous = start
	for step in range(1,41):
		var t = step/40.0
		var at = Vector2(lerpf(start.x,end.x,smoothstep(0,1,t)),lerpf(start.y,end.y,t))
		var color = Color("d7cf9f") if bright else Color(0.54,0.56,0.53,0.7)
		if bright or step%2 == 0:
			for dx in [-3,3]: draw_line(previous+Vector2(dx,0),at+Vector2(dx,0),color,1)
		if step%3 == 0: draw_line(at-Vector2(5,0),at+Vector2(5,0),Color("7d7360"))
		previous = at
