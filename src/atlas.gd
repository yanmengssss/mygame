extends RefCounted
const Island = preload("res://src/island.gd")
const MapTexture = preload("res://assets/atlas.png")
const OFFSET = Vector2(512., 1152.)
const TEAL = Color("29ffda")
const SUN = Color("ffca38")
const DARK = Color("081b2d")
const WHITE = Color.WHITE
var ui
var g
var pin = Island.START
var title = "珊瑚湾"
var center = Vector2(934, -24)
var zoom = 1.
var scale_map = .3
var area = Rect2()
var preview = PackedVector2Array()
var distance = 0.
var places = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]


func setup(view, game):
	ui = view
	g = game


func open():
	center = Vector2(934, -24)
	zoom = 1.
	if not g.nav.path.is_empty():
		select(g.nav.destination, g.nav.caption)
	else:
		var nearest = INF
		var chosen = 0
		for i in Island.LANDMARKS.size():
			var d = g.drive.pos.distance_to(Island.LANDMARKS[i][1])
			if d < nearest:
				nearest = d
				chosen = i
		select(Island.LANDMARKS[chosen][1], Island.LANDMARKS[chosen][0])


func select(point: Vector2, label: String):
	pin = g.island.nearest(point, true).p
	title = label
	preview = g.island.navigate(g.drive.pos, pin)
	distance = 0.
	for i in range(1, preview.size()):
		distance += preview[i].distance_to(preview[i - 1])
	ui.queue_redraw()


func command(key: String, pos: Vector2):
	if key == "map":
		var target = center + (pos - area.get_center()) / scale_map
		var name = "自选地点"
		var d = 25.
		for entry in Island.LANDMARKS:
			var dist = to_screen(entry[1]).distance_to(pos)
			if dist < d:
				d = dist
				target = entry[1]
				name = entry[0]
		select(target, name)
	elif key == "plus" or key == "minus":
		zoom = clampf(zoom * (1.68 if key == "plus" else 1. / 1.68), 1., 5.6)
		if zoom == 1.:
			center = Vector2(934, -24)
		elif zoom <= 1.7:
			center = pin
	elif key == "locate":
		center = g.drive.pos
		zoom = maxf(zoom, 2.2)
	elif key.begins_with("poi"):
		var item = Island.LANDMARKS[int(key.substr(3))]
		select(item[1], item[0])
		if zoom > 1.:
			center = pin
	ui.queue_redraw()


func pan(delta: Vector2):
	center -= delta / scale_map
	center = center.clamp(Island.BOUNDS.position, Island.BOUNDS.end)
	ui.queue_redraw()


func to_screen(p: Vector2) -> Vector2:
	return area.get_center() + (p - center) * scale_map


func _arrow(mid: Vector2, angle: float, r: float):
	var v = Vector2(sin(angle), -cos(angle))
	var a = Vector2(-v.y, v.x)
	var corners = PackedVector2Array(
		[mid + v * r * 1.36, mid + a * r - v * r, mid - v * r * .52, mid - a * r - v * r]
	)
	ui.draw_colored_polygon(corners, Color("01ffe8"))
	corners.append(corners[0])
	ui.draw_polyline(corners, DARK, 3.3, true)


func mini(mid: Vector2, r: float):
	ui.hit("atlas", Rect2(mid - Vector2.ONE * (r + 4), Vector2.ONE * (r + 4) * 2))
	var a = g.drive.yaw
	var ratio = r / 109.
	var pos = g.drive.pos
	var poly = PackedVector2Array()
	var tex = PackedVector2Array()
	for i in 64:
		var v = Vector2.from_angle(TAU * i / 64) * r
		poly.append(mid + v)
		tex.append((pos + OFFSET + v.rotated(a) / ratio) / MapTexture.get_size())
	ui.draw_circle(mid + Vector2(0, 3), r + 6, Color("07182cb4"), true, -1, true)
	ui.draw_polygon(poly, PackedColorArray([Color("d3ebf1")]), tex, MapTexture)
	ui.draw_arc(mid, r + 1., 0, TAU, 72, Color("e1f1ffce"), 2.9, true)
	ui.draw_arc(mid, r - 2., 0, TAU, 72, Color("071a31b0"), 3., true)
	var path = g.nav.path
	var idx = g.nav.index
	if g.events.active():
		var route = g.events.route
		path = route.points
		idx = clampi(
			route.lengths.bsearch(route.gates[g.events.checkpoint]) - 34, 0, path.size() - 1
		)
	if not path.is_empty():
		var line = PackedVector2Array()
		for i in range(maxi(0, idx - 3), mini(idx + 98, path.size())):
			var v = (path[i] - pos).rotated(-a) * ratio
			if v.length() < r - 4:
				line.append(v + mid)
			elif line.size() > 1:
				break
		if line.size() > 1:
			ui.draw_polyline(line, Color("015366"), 8., true)
			ui.draw_polyline(line, TEAL, 4.4, true)
	if not g.events.active():
		for stand in g.life.Places.POS:
			var delta = (stand - pos).rotated(-a) * ratio
			if delta.length() < r - 7.:
				ui.draw_circle(mid + delta, 6., DARK)
				ui.draw_circle(mid + delta, 4., Color("ff957a"))
		for i in g.island.beacons.size():
			if g.events.found & (1 << i):
				continue
			var pt = (g.island.beacons[i] - pos).rotated(-a) * ratio
			if pt.length() < r - 7:
				ui.draw_circle(mid + pt, 7., DARK)
				ui.draw_circle(mid + pt, 4.6, SUN)
	else:
		if g.events.competitive:
			for car in g.events.arena.pack.cars:
				var delta = (car.pos - pos).rotated(-a) * ratio
				if not car.finished and delta.length() < r - 6.:
					ui.draw_circle(mid + delta, 4.7, DARK)
					ui.draw_circle(mid + delta, 3.2, Color("ff755b"))
		var pt = (g.events.target - pos).rotated(-a) * ratio
		ui.draw_circle(mid + pt.limit_length(r - 7), 6., SUN)
	var north = mid + Vector2.UP.rotated(-a) * (r - 13.)
	ui.draw_circle(north, 11., DARK)
	ui.text_at("N", north, 14, WHITE)
	_arrow(mid, .0, 12.)


func render():
	var w = ui.size.x
	var h = ui.size.y
	var edge = ui.margin
	ui.draw_rect(Rect2(0, 0, w, h), Color("08192bee"))
	ui.text_at("探索地图", Vector2(edge + 68, 46), 31, WHITE)
	ui.text_at("COAST   /   01", Vector2(edge + 237, 49), 17, TEAL)
	if not g.events.active():
		ui.button("city", Rect2(w - edge - 302, 19, 187, 53), "城市漫游", true, 21)
	ui.button("back", Rect2(w - edge - 96, 19, 96, 53), "返回", false, 21)
	area = Rect2(edge, 89, w - 385 - edge * 2, h - 117)
	scale_map = minf(area.size.x / 2710., area.size.y / 2140.) * zoom
	var source = Rect2(center + OFFSET - area.size * .5 / scale_map, area.size / scale_map)
	ui.hit("map", area)
	ui.draw_rect(area, Color("246885"))
	ui.draw_texture_rect_region(MapTexture, area, source)
	for i in range(1, 7):
		var q = area.position + Vector2(i * area.size.x / 7., 0)
		ui.draw_line(q, q + Vector2.DOWN * area.size.y, Color("ffffff12"), 1.)
	for i in range(1, 5):
		var q = area.position + Vector2(0, i * area.size.y / 5.)
		ui.draw_line(q, q + Vector2.RIGHT * area.size.x, Color("ffffff12"), 1.)
	var inner = area.grow(-6.)
	var path = preview if not g.events.active() else g.events.route.points
	var segment = PackedVector2Array()
	for i in range(0, path.size(), 2):
		var p = to_screen(path[i])
		if inner.has_point(p):
			segment.append(p)
		elif not segment.is_empty():
			_route_line(segment)
			segment = PackedVector2Array()
	_route_line(segment)
	for i in Island.LANDMARKS.size():
		var entry = Island.LANDMARKS[i]
		var v = to_screen(entry[1])
		if not inner.grow(-4.).has_point(v):
			continue
		var got = (g.events.found & (1 << Island.BEACON_ORDER.find(i))) != 0
		ui.draw_circle(v, 7.7, DARK)
		ui.draw_circle(v, 5., TEAL if got else SUN)
		if i in [2, 5, 6, 8, 10, 12, 13, 9] or zoom > 2.:
			var label = v + Vector2(0, -18)
			if i == 2:
				label += Vector2(19, 0)
			if area.grow(-29.).has_point(label):
				ui.text_at(entry[0], label, 17, WHITE, 3)
	var here = to_screen(g.drive.pos)
	if inner.grow(-8.).has_point(here):
		_arrow(here, g.drive.yaw, 10.)
	var marker = to_screen(pin)
	if inner.grow(-10.).has_point(marker):
		ui.draw_circle(marker, 14., SUN, false, 3., true)
		ui.draw_circle(marker, 4., WHITE)
	var bx = area.end.x - 67
	for i in 3:
		var k = ["plus", "minus", "locate"][i]
		ui.button(k, Rect2(bx, area.end.y - 196 + i * 60, 54, 53), ["+", "−", "我"][i], false, 25)
	ui.text_at("点选道路或地标  ·  拖动查看", Vector2(edge + 148, area.end.y - 23), 17, WHITE, 3)
	var right = area.end.x + 26
	var cx = right + 178.
	ui.text_at(title, Vector2(cx, 113), 29, SUN)
	ui.text_at(
		(
			"路线  %.2f km  ·  徽章 %d / %d"
			% [distance / 1000., g.events.found_count(), g.events.medals.size()]
		),
		Vector2(cx, 155),
		18,
		WHITE
	)
	for k in places.size():
		var i = places[k]
		var entry = Island.LANDMARKS[i]
		var box = Rect2(right + 182 * (k % 2), 185 + 49 * (k / 2), 172, 43)
		ui.button("poi" + str(i), box, entry[0], title == entry[0], 19)
	if not g.events.active():
		if not g.nav.path.is_empty():
			ui.button("cancel_nav", Rect2(right, h - 167, 354, 48), "结束当前导航", false, 19)
		ui.button("travel", Rect2(right, h - 102, 154, 67), "快速抵达", false, 21)
		ui.button("go_nav", Rect2(right + 164, h - 102, 190, 67), "开始导航", true, 22)
	else:
		ui.button("drive", Rect2(right, h - 102, 354, 67), "继续比赛", true, 22)


func _route_line(points: PackedVector2Array):
	if points.size() >= 2:
		ui.draw_polyline(points, Color("123548"), 7., true)
		ui.draw_polyline(points, TEAL, 3.7, true)
