extends RefCounted
const Batch = preload("res://src/mesh_builder.gd")
const Island = preload("res://src/island.gd")
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
var world
var iso
var rng


func create(parent):
	world = parent
	iso = parent.island
	rng = parent.rng
	_coast()
	_farms()
	_falls()
	_dock(Vector2(667, 4))
	_dock(Vector2(668, -86))
	_forest()
	_boulders()
	_verges()


func _coast():
	for i in 39:
		var p = Vector2(-354, rng.randf_range(-189, 302))
		if Island.shore(p) > 6 and world._empty(p, 4) and iso.nearest(p).dist > 12:
			world._palm(p, rng.randf_range(6.7, 11.5))
	for z in range(-202, 247, 17):
		var center = iso._loop_edge(z, true)
		for side in [-1, 1]:
			var p = center + Vector2(side * rng.randf_range(13.7, 17.2), rng.randf_range(-2, 2))
			if iso.nearest(p).dist < 11.2 or not world._empty(p, 2):
				continue
			world._palm(p, rng.randf_range(7.1, 11.6))
	for i in 85:
		var x = rng.randf_range(-289, 175)
		var p = Vector2(x, rng.randf_range(310, 356))
		if Island.shore(p) > 6 and world._empty(p, 4) and iso.nearest(p).dist > 13.0:
			if i % 4:
				world._palm(p, rng.randf_range(6, 10))
			else:
				_parasol(p)


func _parasol(p: Vector2):
	var o = Island.ground(p)
	world.props.put("parasol", o, Vector3.ONE)
	world.props.put("bench", o + Z * .84, Vector3.ONE)
	iso.block(p, .9)


func _dock(p: Vector2):
	var x = p.x
	for i in 30:
		if Island.bank(Vector2(x, p.y)) < 4:
			break
		x += 1
	var b = world._batch(p)
	for i in range(-3, 27):
		var o = Vector3(x + i, 2.7, p.y)
		b.box(o, Vector3(.96, .26, 4.2), Color("bc7545") if i % 2 else Color("dda268"))
		if i % 4 == 0:
			for side in [-1, 1]:
				b.post(
					o + Z * 1.94 * side - UP * 3.4,
					o + Z * 1.94 * side + UP * 1.37,
					.19,
					.19,
					Color("704026"),
					6
				)
	world._boat(Vector2(x + 32, p.y + 4.8))


func _verges():
	# Keep the asphalt clear. The verge geometry is visual and does not change steering.
	var rand = world.flora
	for r in iso.roads:
		if r.style == "alley":
			continue
		for j in range(1, r.points.size() - 1, 3):
			var center = r.points[j]
			if center.x < 130 and center.x > -281 and absf(center.y) < 278:
				continue
			var edge = (r.points[j + 1] - r.points[j - 1]).normalized().rotated(PI * .5)
			var side = 1. if rand.randf() > .52 else -1.
			var p = center + edge * side * (r.width + rand.randf_range(1.6, 5.8))
			var coastal = p.x < -287
			if Island.shore(p) < 5. or Island.bank(p) < 15. or Island.height(p) > 117.:
				continue
			if iso.near_junction(center, r.width + 9.):
				continue
			var should_flower = rand.randf() < (.73 if coastal else .13)
			var size = rand.randf_range(.56, 1.21)
			var run = rand.randi_range(2, 6)
			for k in run:
				var q = p + edge.rotated(PI * .5) * k * .887 + edge * rand.randf_range(-.62, .62)
				world.bush(q, size * rand.randf_range(.72, 1.27), should_flower)
	if iso.roads.size() > 0:
		_promontory()


func _promontory():
	for z in range(-185, 229, 19):
		var point = iso._loop_edge(z, true)
		var p = point + Vector2(22., .0)
		if iso.nearest(p).dist < 12 or not world._empty(p, 3.) or p.x > -260:
			continue
		var o = Island.ground(p)
		if z % 3 == 0:
			world.props.put("parasol", o, Vector3.ONE * .924)
			world.props.put("cafe", o + X * 1.4, Vector3.ONE, -PI * .5)
			iso.block(p, 1.515)
		elif z % 3 == 1:
			world.props.put("light", o, Vector3.ONE, -PI * .5)
			iso.block(p, .231)
		else:
			world.props.put("bench", o, Vector3.ONE, -PI * .5)
			iso.block(p, .699)
		for i in range(-3, 4):
			world.bush(p + Vector2(1.27, i * 1.24), world.flora.randf_range(1.12, 1.62), true)
		var tree = p + Vector2(2., 5.)
		if not _busy(tree, 2.7):
			world.tree_at(tree, world.flora.randf_range(5.5, 8.5), 3)
			iso.block(tree, .48)


func _farms():
	for p in [
		Vector2(272, 72),
		Vector2(263, 168),
		Vector2(387, 227),
		Vector2(405, 274),
		Vector2(496, 159),
		Vector2(455, 84),
		Vector2(340, 300),
		Vector2(529, 284),
		Vector2(566, 115)
	]:
		if iso.nearest(p).dist > 13:
			world._turbine(p)
	for center in [
		Vector2(463, 508),
		Vector2(555, 593),
		Vector2(620, 633),
		Vector2(512, 753),
		Vector2(717, 694),
		Vector2(686, 835)
	]:
		if iso.nearest(center).dist < 30:
			continue
		var b = world._batch(center)
		for x in range(-36, 34, 5):
			for z in range(-27, 26, 7):
				var a = center + Vector2(x, z)
				var c = a + Vector2(0, 7)
				if iso.nearest(a).dist > 12:
					world._strip(
						b,
						a,
						c,
						Vector2.RIGHT,
						Vector2.RIGHT,
						-2.15,
						2.15,
						.20,
						Color("edb64b") if x % 2 else Color("ddb143")
					)
		for x in range(-33, 34, 3):
			var a = center + Vector2(x, -30)
			if iso.nearest(a).dist < 13:
				continue
			b.box(Island.ground(a, .69), Vector3(.21, 1.5, .22), Color("885435"))
			for y in [.61, 1.14]:
				b.post(
					Island.ground(a, y),
					Island.ground(a + Vector2(3, 0), y),
					.099,
					.099,
					Color("ffe0a4"),
					4
				)
	for p in [
		Vector2(542, 508),
		Vector2(521, 701),
		Vector2(556, 699),
		Vector2(628, 788),
		Vector2(717, 592)
	]:
		if iso.nearest(p).dist < 14:
			continue
		world._villa(p, 1)
		var b = world._batch(p)
		var v = Vector2(11, 0)
		if iso.nearest(p + v).dist < 11:
			continue
		var o = Island.ground(p + v)
		b.post(o - UP, o + UP * 9, 3, 3, Color("c95032"), 10)
		b.post(o + UP * 9, o + UP * 11.3, 3.5, .0, Color("ebeadd"), 10)
		iso.block(p + v, 3.2)


func _falls():
	var p = Vector2(Island.river_x(-747), -747)
	var o = Vector3(p.x, 0, p.y)
	for i in range(-3, 4):
		var v = o + X * i * 14 - Z * 19
		var h = rng.randf_range(24, 49)
		world.crag(v - UP * 6., Vector3(18., h + 14., 17.), false)
		world.crag(v - Z * 12. - UP * 2., Vector3(19., h * 1.21, 21.), false)
		iso.block(Vector2(v.x, v.z), 14)
	var stream = Batch.new()
	var foam = Batch.new()
	var shape = [
		Vector3(0, 35., -19.),
		Vector3(0, 33.4, -5.),
		Vector3(0, 30.4, 1.4),
		Vector3(0, 26.3, 3.5),
		Vector3(0, 17., 5.2),
		Vector3(0, 7., 6.55),
		Vector3(0, 2.5, 7.13),
		Vector3(0, .19, 9.1),
		Vector3(0, -.16, 11.4)
	]
	var breaks = [.0, .043, .089, .159, .435, .71, .849, .933, 1.]
	for part in 3:
		var bias = [.0, -7.04, 6.2][part]
		var shift = [.0, .914, 1.14][part]
		var width = [16.1, 6.08, 5.74][part]
		for i in shape.size() - 1:
			var a = o + shape[i] + X * bias + Z * shift
			var q = o + shape[i + 1] + X * bias + Z * shift
			var uv = Rect2(0., breaks[i], 1., breaks[i + 1] - breaks[i])
			stream.tex(a - X * width, a + X * width, q + X * width, q - X * width, Color.WHITE, uv)
	foam.tex(
		o + Vector3(-23, .069, -.06),
		o + Vector3(23, .069, -.06),
		o + Vector3(23, .069, 23.),
		o + Vector3(-23, .069, 23.),
		Color.WHITE,
		Rect2(0., .0, 1., 1.)
	)
	for batch in [foam, stream]:
		var m = ShaderMaterial.new()
		m.shader = preload("res://src/cascade.gdshader")
		m.set_shader_parameter("cascade", preload("res://assets/art/cascade.png"))
		m.set_shader_parameter("grain", world.grain)
		m.set_shader_parameter("foam", batch == foam)
		world.materials.append(m)
		batch.build(world, m, "Cascade").visibility_range_end = 532.
	for i in 38:
		var side = 1 if i % 2 else -1
		var q = (
			o + X * side * world.flora.randf_range(14.1, 52.) + Z * world.flora.randf_range(-2., 9.)
		)
		var extent = world.flora.randf_range(.68, 4.175)
		world.crag(q - UP * .89, Vector3(extent, extent * 1.11, extent * .87), false)
	for i in range(0, 120, 3):
		var q = Island.LAKE + Vector2.from_angle(i * PI / 60.) * 300.
		for j in 5:
			q -= Island.lake(q) * (q - Island.LAKE).normalized()
		var d = (q - Island.LAKE).normalized()
		var point = q + d * 19.
		if Island.bank(point) < 15. or iso.nearest(point).dist < 12:
			continue
		world._pine(point, rng.randf_range(6, 14))


func _forest():
	for i in 3050:
		var p = Vector2(rng.randf_range(127, 2242), rng.randf_range(-1016, 949))
		if _busy(p, 3.1):
			continue
		if p.x < 800 and p.y > 360 and rng.randf() < .74:
			continue
		var grove = p.x > 1560 and p.y > 266 or (p.x < 900 and p.y < -425)
		for j in rng.randi_range(2, 4) if grove else 1:
			var q = p + Vector2.from_angle(rng.randf() * TAU) * (j * 7.8)
			if j > 0 and _busy(q, 2.8):
				continue
			world._pine(q, rng.randf_range(7.4, 21.5) if grove else rng.randf_range(5.5, 13.2))
	for r in iso.roads:
		if r.style != "trail" and r.label != "红杉大道":
			continue
		for i in range(1, r.points.size() - 1, 5):
			var side = (r.points[i + 1] - r.points[i - 1]).normalized().rotated(PI / 2.)
			for k in [-1, 1]:
				var p = r.points[i] + side * k * rng.randf_range(9, 16)
				if not _busy(p, 2.4):
					world._pine(p, rng.randf_range(7.1, 16.2))


func _busy(p: Vector2, r: float):
	if Island.shore(p) < 10 or Island.bank(p) < 16:
		return true
	if p.x > 1400 and p.x < 1637 and p.y > -73 and p.y < 181:
		return true
	if not world._empty(p, r):
		return true
	var road = iso.nearest(p)
	return road.dist < road.width + r + 1.1


func _boulders():
	for i in 1030:
		var p = Vector2(rng.randf_range(124., 2230.), rng.randf_range(-1020., 947.))
		var r = rng.randf_range(2., 8.)
		if p.y < 0 and p.x > 1500:
			r *= 2.24
		if _busy(p, r + 1.):
			continue
		var o = Island.ground(p, -.7 - r * .32)
		var h = r * rng.randf_range(.85, 1.58)
		world.crag(o, Vector3(r, h, r * .88), false)
		if i % 3 == 0 and r < 7.:
			world.bush(p + Vector2(-r * .77, .0), r * .42 + .67, false)
		iso.block(p, r * .86)
