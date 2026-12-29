extends RefCounted
const Batch = preload("res://src/mesh_builder.gd")
const Island = preload("res://src/island.gd")
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
var world
var iso
var paving = {}
var marks = {}


func create(parent):
	world = parent
	iso = parent.island
	for index in iso.roads.size():
		_pave(iso.roads[index], index)
	var tarmac = world.make_material(2)
	for b in paving.values():
		if b.verts.size():
			b.build(world, tarmac, "Streets").visibility_range_end = 950
	for b in marks.values():
		if b.verts.size():
			b.build(world, world.mat, "RoadPaint").visibility_range_end = 625
	world._gateway(Vector2(-328, 83), 0.)
	world._gateway(Vector2(-36, -318), -PI / 2.)
	_suspension()


func _batch(batches: Dictionary, p: Vector2):
	var id = Vector2i((p / 202.).floor())
	if not batches.has(id):
		batches[id] = Batch.new()
	return batches[id]


func _pave(r, idx: int):
	var pts = r.points
	var last = pts.size() - 1
	var loop = pts[0].distance_to(pts[-1]) < 2.
	var right = PackedVector2Array()
	for j in pts.size():
		var a = pts[j - 1] if j > 0 else (pts[-2] if loop else pts[0])
		var b = pts[j + 1] if j < last else (pts[1] if loop else pts[-1])
		right.append((b - a).normalized().rotated(PI / 2.))
	var w = r.width
	var trail = r.style == "trail"
	var alley = r.style == "alley"
	var color = Color("a37d5c") if trail else (Color("78818b") if alley else Color("4d5566"))
	for i in last:
		var a = pts[i]
		var c = pts[i + 1]
		var m = (a + c) * .5
		var road = _batch(paving, m)
		var paint = _batch(marks, m)
		var dr = right[i]
		var ds = right[i + 1]
		# Height order makes the arterial road cover side-street joins.
		var h = .185 + (.002 * float(idx % 4) if alley or trail else (.055 if idx < 3 else .03))
		var crossing = iso.near_junction(m, 11 if w >= 6 else 12.3)
		var shore = Island.shore(m)
		var bank = Island.bank(m)
		var bridge = bank < 16
		var steep = Island.height(m) > 52
		var sporty = idx == 0 and shore < 66
		var steps = 4 if steep else 2
		for k in steps:
			world._strip(
				road, a, c, dr, ds, -w + 2 * w * k / steps, -w + 2 * w * (k + 1) / steps, h, color
			)
		if bridge:
			_bridge(m, a, c, dr, ds, w, h, i)
		if crossing:
			continue
		for side in [-1, 1]:
			if not alley and not trail:
				world._strip(
					paint,
					a,
					c,
					dr,
					ds,
					side * (w - .68),
					side * (w - .5),
					h + .038,
					Color("fcf9ec")
				)
			if trail:
				for track in [-1, 1]:
					world._strip(
						paint,
						a,
						c,
						dr,
						ds,
						side * w * .5 + track * .84 - .16,
						side * w * .5 + track * .84 + .16,
						h + .03,
						Color("926c52")
					)
			elif sporty:
				world._strip(
					paint,
					a,
					c,
					dr,
					ds,
					side * (w - .14),
					side * (w + .55),
					h + .024,
					Color("fffbe9") if i % 2 == 0 else Color("f75043")
				)
			elif alley:
				world._strip(
					paint,
					a,
					c,
					dr,
					ds,
					side * (w - .19),
					side * (w + .1),
					h + .029,
					Color("b4aea1")
				)
			else:
				world._strip(
					paint,
					a,
					c,
					dr,
					ds,
					side * (w - .11),
					side * (w + .48),
					h + .031,
					Color("99a0a0")
				)
			if bridge or iso.near_junction(m, 15.):
				continue
			var edge = m + dr * side * (w + 1.1)
			var hazard = Island.bank(edge) < 14.0 or Island.shore(edge) < 37.0
			if (
				hazard
				or (
					steep
					and Island.height(edge) < Island.height(m) - 1.68
					and int(i / 19.) % 3 != 1
				)
			):
				_rail(a + dr * side * (w + 1.1), c + ds * side * (w + 1.1), Color("b3c0c7"))
		if not trail and not alley and i % 2 == 0:
			world._strip(paint, a, c, dr, ds, -.104, .104, h + .039, Color("fff4bc"))
		if idx == 0 and i % 11 == 2 and not iso.near_junction(m, 17):
			world._flag(m + dr * 10.6, dr, int(i / 11.) % 2 == 0)
		if (idx == 0 or r.style == "avenue") and i % 12 == 3 and not iso.near_junction(m, 15):
			world._lamp(m - dr * (w + 2.52), dr)
		if steep and i % 6 == 1 and not iso.near_junction(m, 15):
			var d = Vector2(-dr.y, dr.x)
			var curvature = (right[mini(i + 4, last)] - dr).dot(d)
			if absf(curvature) > .19:
				_warning(m - dr * signf(curvature) * (w + 1.7), dr, signf(curvature))


func _rail(v: Vector2, w: Vector2, col: Color):
	var batch = world._batch(v)
	var t = (w - v).normalized().rotated(PI / 2.) * .17
	batch.quad(
		Island.ground(v, .65),
		Island.ground(w, .65),
		Island.ground(w, 1.03),
		Island.ground(v, 1.03),
		col
	)
	batch.quad(
		Island.ground(v, 1.03),
		Island.ground(w, 1.03),
		Island.ground(w + t, 1.08),
		Island.ground(v + t, 1.08),
		Color("f1faff")
	)
	batch.box(Island.ground(v, .48), Vector3(.19, 1.1, .21), Color("667c8e"))
	batch.box(Island.ground(v, 1.06), Vector3(.24, .15, .24), Color("ff951f"))
	iso.block(v, .45)
	iso.block((v + w) * .5, .45)


func _bridge(m, a, c, dr, ds, w, h, i):
	var b = world._batch(m)
	var col = Color("e9563b") if m.y > 400 else Color("537382")
	for side in [-1, 1]:
		var p = a + dr * side * w
		var q = c + ds * side * w
		b.quad(
			Island.ground(p, h),
			Island.ground(q, h),
			Island.ground(q, -.94),
			Island.ground(p, -.94),
			Color("8294a6")
		)
		if not iso.near_junction(m, 12):
			_rail(p, q, col)
		if i % 4 == 0:
			b.box(Island.ground(p, -.45), Vector3(.83, .95, .82), col)
			b.post(Island.ground(p, -.41), Vector3(p.x, -.54, p.y), .57, .74, Color("687d8c"), 6)


func _suspension():
	var b = world._batch(Vector2(1080, 473))
	var red = Color("f0593f")
	for x in [1046., 1136.]:
		var o = Island.ground(Vector2(x, 473))
		for k in [-1, 1]:
			var a = o + Z * k * 9.82
			b.box(a + UP * 12., Vector3(2.4, 42., 2.5), red)
			b.box(a + UP * 33, Vector3(2.88, 1.32, 2.98), Color("fff3cf"))
			b.box(a + UP * 1.8, Vector3(3.34, 6.49, 3.32), Color("b84038"))
			iso.block(Vector2(a.x, a.z), 1.6)
		for j in 3:
			b.box(o + UP * (12. + j * 8.3), Vector3(1.96, 1.9, 19.5), red)
		for j in 2:
			b.post(
				o + UP * (12. + j * 8.3) + Z * 9.,
				o + UP * (20.3 + j * 8.3) - Z * 9.,
				.47,
				.47,
				red,
				5
			)
	for side in [-1, 1]:
		var prev = Vector3.ZERO
		for j in 41:
			var x = 1001. + 4.5 * j
			var t = (x - 1091.) / 45.
			var y = 8. + 24. * pow(1. - absf(absf(t) - 1.), 2.)
			var base = Island.ground(Vector2(x, 473 + side * 9.55))
			var p = base + UP * y
			if j > 0:
				b.post(prev, p, .25, .25, red, 5)
			b.post(base, p, .092, .092, Color("92333a"), 4)
			prev = p


func _warning(p, dr, s):
	var b = world._batch(p)
	var o = Island.ground(p)
	var right = Vector3(dr.x, 0, dr.y)
	var f = Vector3(-dr.y, 0, dr.x)
	b.post(o, o + UP * 2.2, .075, .075, Color("505b69"), 4)
	var a = o + UP * 2.28
	b.box(a, Vector3(1.65, 1.69, .108), Color("ffcd26"), -dr.angle())
	for k in [-1, 1]:
		var q = a + f * .076 * k
		for sign_y in [-1, 1]:
			b.quad(
				q + right * s * .62,
				q + right * s * .04,
				q - right * s * .53 + UP * .69 * sign_y,
				q + right * s * .05 + UP * .69 * sign_y,
				Color("15263a")
			)
