extends Control

var owner_tree
const POINTS = [Vector2(90,1010),Vector2(90,900),Vector2(90,790),Vector2(190,670),Vector2(190,530),Vector2(90,410),Vector2(280,410),Vector2(90,280),Vector2(280,280)]

func _draw() -> void:
	var game = owner_tree.game
	for y in 1180:
		var color = Color("1b2540").lerp(Color("6a4a52"), y/590.0) if y < 590 else Color("6a4a52").lerp(Color("4a3a34"),(y-590)/590.0)
		draw_rect(Rect2(0,y,380,2),color)
	for i in 35:
		draw_rect(Rect2((i * 73) % 380, (i * 37) % 350, 1,1),Color("c4c7ad"))
	for i in (9 if game.opened else 4):
		var point: Vector2 = POINTS[i]
		var need = owner_tree.Game.NEEDS[i]
		var parent_index = owner_tree.Game.IDS.find(need)
		var start = POINTS[parent_index] if parent_index >= 0 else Vector2(90,1130)
		if i == 4: start = POINTS[3]
		var bright = game.has(owner_tree.Game.IDS[i])
		var color = (Color("d7cf9f") if bright else Color(0.54,0.56,0.53,0.7))
		var previous = start
		for step in range(1,41):
			var t = step / 40.0
			var at = start.lerp(point, t)
			at.x = lerpf(start.x,point.x,smoothstep(0,1,t))
			if bright or step % 2 == 0:
				draw_line(previous - Vector2(3,0),at - Vector2(3,0),color,1)
				draw_line(previous + Vector2(3,0),at + Vector2(3,0),color,1)
			if step % 3 == 0: draw_line(at-Vector2(5,0),at+Vector2(5,0),Color("7d7360"))
			previous = at
	for i in (9 if game.opened else 4):
		var point: Vector2 = POINTS[i]
		var bright = game.has(owner_tree.Game.IDS[i])
		var id = owner_tree.Game.IDS[i]
		var rim = Color("d8dbb4" if bright else ("b79a61" if game.can_buy(id) else "465155"))
		draw_circle(point,18,rim)
		draw_circle(point,14,Color("23332f"))
		if owner_tree.selected == id: draw_arc(point,23,0,TAU,40,Color("ead8aa"),1)
		_icon(point, i)
		var label_x = point.x + 25 if point.x < 200 else point.x - 105
		draw_string(ThemeDB.fallback_font,Vector2(label_x,point.y-2),owner_tree.Game.NAMES[i],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("f1eee4"))
		draw_string(ThemeDB.fallback_font,Vector2(label_x,point.y+14),("工事中" if i == 3 and not game.opened else "済") if bright else owner_tree.commas(owner_tree.Game.COSTS[i]),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("b79a61" if game.balance >= owner_tree.Game.COSTS[i] else "969b98"))
	draw_string(ThemeDB.fallback_font,Vector2(72,1135),"基地",HORIZONTAL_ALIGNMENT_LEFT,-1,13)
	draw_colored_polygon(PackedVector2Array([Vector2(150,640),Vector2(177,578),Vector2(211,594),Vector2(233,640)]),Color("58616a"))
	draw_rect(Rect2(181,616,18,24),Color("1d2c30"))
	var cloud_y = 170 if game.opened else 600
	for layer in 3:
		for y in range(0,cloud_y-24+layer*8,18):
			for x in range(-20,420,45):
				var color = Color(["aeb7bd","8d989f","6c7880"][layer]).lerp(Color("1b2540"),1-clampf(float(y)/cloud_y,0,1))
				draw_circle(Vector2(x+layer*13,y),29,color)
	draw_string(ThemeDB.fallback_font,Vector2(85,cloud_y-20),"この先は、まだ見えない",HORIZONTAL_ALIGNMENT_LEFT,-1,14)

func _icon(p: Vector2, kind: int) -> void:
	var ink = Color("d7b587")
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
