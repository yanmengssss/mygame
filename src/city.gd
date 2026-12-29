extends RefCounted
const Island = preload("res://src/island.gd")
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const STONE = Color("c0c5c3")
var world
var iso
var rng


func create(parent):
	world = parent
	iso = parent.island
	rng = parent.rng
	_grid(Island.CITY_X, Island.CITY_Z, false)
	_grid([1459, 1514, 1568, 1622], [-54, 0, 54, 108, 162], true)
	# Homes along the coastal road.
	for z in range(-202, 258, 23):
		var p = Vector2(-283, z)
		if iso.nearest(p).dist > 12:
			world._villa(p, rng.randi_range(1, 3))
	for z in range(-211, 229, 49):
		for x in [144, 186]:
			var p = Vector2(x, z)
			if iso.nearest(p).dist > 13 and world._empty(p, 10):
				world._villa(p, 2)
	for p in [
		Vector2(1408, 85),
		Vector2(1429, 133),
		Vector2(1441, -29),
		Vector2(1406, -93),
		Vector2(1335, -167)
	]:
		if iso.nearest(p).dist > 11:
			world._villa(p, 2)
	for p in [
		Vector2(-124, -138),
		Vector2(-124, 56),
		Vector2(4, -40),
		Vector2(-246, 166),
		Vector2(-246, -40),
		Vector2(4, 166)
	]:
		_crossing(p)


func _grid(xs: Array, zs: Array, village: bool):
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var min_x = xs[i] + _margin(xs[i], i, village)
			var max_x = xs[i + 1] - _margin(xs[i + 1], i + 1, village)
			var min_z = zs[j] + _margin(zs[j], j, village)
			var max_z = zs[j + 1] - _margin(zs[j + 1], j + 1, village)
			if village:
				min_z = zs[j] + (8.8 if zs[j] == 54 else 5.)
				max_z = zs[j + 1] - (8.8 if zs[j + 1] == 54 else 5.)
			var rect = Rect2(min_x, min_z, max_x - min_x, max_z - min_z)
			var center = rect.get_center()
			var b = world._batch(center)
			var park = (i * 3 + j * 7) % 19 == 3
			var plaza = not village and i == 2 and j == 6
			var origin = Island.ground(center)
			_walkway(rect, origin, village)
			if plaza or park:
				_park(b, rect, plaza)
				continue
			var high = not village and i >= 2 and i < 5 and j >= 2 and j < 7
			var old = not village and i <= 1 and j < 5
			if high and (i + j) % 3 == 0:
				_block(rect.grow(-3.2), rng.randi_range(10, 18), true, false)
			else:
				var n = 2 if rect.size.y > 30 else 1
				for a in 2:
					for c in n:
						if village and rng.randf() < .32:
							continue
						var extent = rect.size / Vector2(2., n)
						var r = Rect2(rect.position + extent * Vector2(a, c), extent).grow(-2.18)
						var levels = rng.randi_range(2, 5) if not high else rng.randi_range(4, 9)
						if old:
							levels = rng.randi_range(2, 3)
						if village:
							world._villa(r.get_center(), rng.randi_range(1, 3))
						else:
							_block(r, levels, high, old)
			if (i + j) % 2 == 0:
				_street_tree(b, Vector2(min_x + 1.04, center.y))
				_street_tree(b, Vector2(center.x, max_z - 1.0))


func _walkway(rect: Rect2, origin: Vector3, village: bool):
	var center = rect.get_center()
	var stone = world.layer("paving", center)
	var extra = .65 if not village else .21
	var width = rect.size.x + extra
	var depth = rect.size.y + extra
	var top = origin - UP * .632
	stone.box(top, Vector3(width, 1.85, depth), STONE)
	var curb = world._batch(center)
	for sign_dir in [-1., 1.]:
		curb.box(
			origin + UP * .179 + X * (width * .5) * sign_dir,
			Vector3(.197, .286, depth + .15),
			Color("b7afa2")
		)
		curb.box(
			origin + UP * .179 + Z * (depth * .5) * sign_dir,
			Vector3(width + .2, .286, .197),
			Color("b7afa2")
		)


func _margin(v: int, i: int, small: bool):
	if small:
		return 6.4 if v == 1514 else 4.0
	if v == 4 or v == -40:
		return 8.57
	return 3.91 if i % 2 == 1 else 6.81


func _park(b, rect: Rect2, plaza: bool):
	var p = rect.get_center()
	var o = Island.ground(p, .32)
	var sx = rect.size.x
	var sz = rect.size.y
	if plaza:
		world.layer("masonry", p).box(o, Vector3(sx - 3, .15, sz - 3), Color("e8ddd0"))
	else:
		world.layer("paving", p).box(o, Vector3(sx - 3, .15, sz - 3), Color("87ab64"))
	for k in [-1, 1]:
		for j in [-1, 1]:
			_street_tree(b, p + Vector2(sx * k * .35, sz * j * .35))
		var a = o + X * k * 9 + UP * .077
		world.props.put("bench", a, Vector3.ONE * 1.31, k * PI * .5)
		for s in [-1, 1]:
			world.bush(p + Vector2(k * 10, s * 2.35), 1.288, true, .372)
	if plaza:
		b.post(o, o + UP, 5.69, 5.69, Color("dedbcc"), 16)
		b.post(o + UP, o + UP * 1.1, 5.15, 5.15, Color("02c9e8"), 16)
		b.post(o + UP, o + UP * 4, .79, .4, Color("fffced"), 10)
		b.post(o + UP * 4, o + UP * 4.44, 2.16, 2.8, Color("fff9db"), 14)
		b.post(o + UP * 4.42, o + UP * 8.72, .49, .07, Color("7af8ff"), 7)
		for j in 11:
			var d = Vector3(cos(j * TAU / 11), 0, sin(j * TAU / 11))
			b.post(o + UP * 4.46 + d * 2.7, o + UP + d * 3.7, .1, .19, Color("9aefff"), 4)
		iso.block(p, 5.6)


func _street_tree(b, p: Vector2):
	var o = Island.ground(p)
	b.box(o + UP * .3, Vector3(1.38, .72, 1.38), Color("968170"))
	world.tree_at(p, 7., 2 if abs(int(p.x)) % 3 else 3, .42, .716)
	world.shade(p, 1.76)
	iso.block(p, .62)
	world.cast_block(Rect2(p - Vector2.ONE * 1.28, Vector2.ONE * 2.56), 6.)


func _block(rect: Rect2, floors: int, high: bool, old: bool):
	var variant = rng.randi() % 6
	if high:
		variant += int(rng.randf() * 4.)
	variant += rng.randi() % 5
	if high:
		variant += int(rng.randf() * 2.)
	var h = world.homes.create(rect, floors, high, old, variant)
	iso.block_rect(rect)
	world.cast_block(rect, h)


func _crossing(p: Vector2):
	var b = world._batch(p)
	for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var r = dir.rotated(PI / 2.)
		var a = p + dir * 9.14
		for i in range(-5, 6):
			world._strip(b, a, a + dir * 2.74, r, r, i - .25, i + .25, .318, Color("f5f6ed"))
		var q = a + r * 9.56
		var o = Island.ground(q)
		b.post(o, o + UP * 5.6, .095, .073, Color("3e5469"), 5)
		b.box(o + UP * 5.14, Vector3(.52, 1.5, .53), Color("1a3240"))
		b.box(o + UP * 4.67, Vector3(.54, .32, .57), Color("2df998"))
