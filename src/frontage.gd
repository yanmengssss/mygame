extends RefCounted
## Textured facades are split at floor boundaries to keep doors, scale and parapets consistent.
const Island = preload("res://src/island.gd")
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const SHOPS = ["咖啡", "食堂", "花店", "书店", "海鲜", "面馆", "旅店", "车行"]
const EDGE = Color("ece1cc")
const METAL = Color("333535")
const TINTS = [Color("fff3dc"), Color("f9eaea"), Color("f1f7ff"), Color("f9ffff"), Color("fff7f2")]
var world
var count = 0


func setup(parent):
	world = parent


func create(rect: Rect2, floors: int, high: bool, old: bool, variant: int, cottage: bool = false):
	var p = rect.get_center()
	var b = world._batch(p)
	var o = Island.ground(p, .25 if not cottage else .09)
	var w = rect.size.x
	var d = rect.size.y
	var h = floors * (3.42 if cottage else 3.55) + (.33 if cottage else .65)
	var shade = TINTS[variant % TINTS.size()]
	var cap = Color("a8b5b6") if high else shade.darkened(.134)
	var masonry = world.layer("masonry", p)
	masonry.box(
		o - UP * (1.37 if cottage else .68),
		Vector3(w, 2.86 if cottage else 1.42, d),
		Color("e5dbd0")
	)
	b.box(o + UP * (h - .12), Vector3(w + .55, .266, d + .55), cap)
	b.box(o + UP * (h - .35), Vector3(w + .29, .22, d + .29), cap.darkened(.23))
	for face in 4:
		var n = [X, Z, -X, -Z][face]
		var t = Vector3(n.z, 0, -n.x)
		var span = w if face % 2 else d
		var wall = o + n * ((d if face % 2 else w) * .5 + .012)
		var light = [.698, .976, 1., .808][face]
		var tint = shade.darkened(1. - light)
		var reps = maxi(1, roundi(span / (14. if high else 13.3)))
		var cw = span / reps
		for i in reps:
			var center = wall + t * ((i + .5) * cw - span * .5)
			var alt = (variant + i * 3 + face * 2) % 4
			if cottage:
				_cottage(world.layer("port", p), center, t, cw, h, floors, alt, tint)
			elif high:
				_tower(world.layer("port", p), center, t, cw, h, floors, variant % 2, tint)
			else:
				var key = alt
				_shop(world.layer("homes", p), center, t, cw, h, floors, key, tint)
				_awning(b, center, n, t, cw, key, tint)
				if floors >= 2 and (i + face + variant) % 3 != 0:
					_balcony(b, center + UP * 4.06, n, t, cw, tint, key)
				if old and face == 1 and i == 0 and count < 21:
					_sign(b, center + n * .31 + UP * 3.95, SHOPS[count % SHOPS.size()])
					count += 1
			if i > 0 or high:
				b.box(
					center - t * cw * .5 + UP * h * .5 + n * .054,
					Vector3(.233, h, .242),
					cap.darkened(.113)
				)
		if not cottage and (face == 1 or face == 2 or (variant + face) % 3 == 0):
			_decorate(wall, n, t, span, variant + face, high)
		if high:
			var start = wall + UP * 4.36
			var depth = (
				Vector3(1.63, .24, span + .1) if face % 2 == 0 else Vector3(span + .1, .24, 1.63)
			)
			b.box(start + n * .61, depth, Color("bbc5c9"))
			b.box(start + n * .62 - UP * .21, depth * Vector3(.97, .56, .97), Color("213545"))
		elif not cottage:
			var depth = (
				Vector3(.38, .15, span + .18) if face % 2 == 0 else Vector3(span + .18, .15, .38)
			)
			b.box(wall + UP * 4.04, depth, EDGE)
	if cottage or (old and variant % 3 != 0):
		_roof(o + UP * h, w, d, variant, shade, b)
	elif floors > 4:
		var service = Vector3(w * .52, 2.4, d * .51)
		b.box(o + UP * (h + 1.17), service, Color("97a29f"))
		for i in 4:
			b.box(
				o + UP * (h + .4 + i * .531), service * Vector3(1.04, .094, 1.04), Color("3d4a58")
			)
		if floors > 9:
			var mast = o + UP * (h + 2.)
			b.post(mast, mast + UP * 8., .111, .069, METAL, 6)
			b.box(mast + UP * 8., Vector3(.26, .5, .26), Color("f54732"))
	return h


func _decorate(wall: Vector3, n: Vector3, t: Vector3, span: float, index: int, high: bool):
	var count_bays = 2 if span > 11 else 1
	var yaw = atan2(n.x, n.z)
	for k in count_bays:
		var mode = (index + 3 * k) % 7
		var off = span * ((k + .5) / count_bays - .5)
		var o = wall + n * 1.233 + t * off + UP * .062
		var p = Vector2(o.x, o.z)
		if not world._empty(p, .7):
			continue
		if mode == 0 or high and k == 1:
			world.props.put("light", o, Vector3.ONE, yaw)
			world.island.block(p, .21)
		elif mode == 1 or mode == 4:
			world.props.put("planter", o, Vector3.ONE, yaw)
			for side in [-1., 1.]:
				var q = p + Vector2(t.x, t.z) * .484 * side
				world.bush(q, .634, true, o.y + .628 - Island.height(q))
			world.island.block(p, .69)
		elif mode == 3 or high:
			world.props.put("bench", o, Vector3.ONE, yaw)
			world.island.block(p, .67)
		elif mode == 2 or mode == 6:
			world.props.put("cafe", o, Vector3.ONE * .956, yaw)
			world.island.block(p, .76)


func _tile(b, center: Vector3, t: Vector3, width: float, h: float, uv: Rect2, tint: Color):
	var r = t * width * .5
	b.tex(center - r + UP * h, center + r + UP * h, center + r, center - r, tint, uv)


func _shop(
	b, center: Vector3, t: Vector3, width: float, h: float, floors: int, key: int, tint: Color
):
	var x = (key % 2) * .5 + .004
	var y = .504 if key > 1 else .004
	var section = [.0, .206, .431, .668, 1.]
	if key == 1:
		section = [.0, .218, .446, .69, 1.]
	if key > 1:
		section = [.0, .211, .437, .686, 1.]
	var first = 4.02
	_tile(
		b,
		center,
		t,
		width,
		first,
		Rect2(x, y + .492 * section[3], .492, .492 * (1. - section[3])),
		tint
	)
	var level = (h - first) / maxi(1, floors - 1)
	for i in floors - 1:
		var k = 2 - i % 3
		_tile(
			b,
			center + UP * (first + i * level),
			t,
			width,
			level,
			Rect2(x, y + .492 * section[k], .492, .492 * (section[k + 1] - section[k])),
			tint
		)


func _tower(
	b, center: Vector3, t: Vector3, width: float, h: float, floors: int, key: int, tint: Color
):
	var x = key * .5 + .002
	var low = 0.
	while floors > 0:
		var span = mini(floors, 4)
		var tall = (h - low) * span / floors
		var r = Rect2(x, .496 - span * .123, .496, span * .123)
		_tile(b, center + UP * low, t, width, tall, r, tint)
		floors -= span
		low += tall


func _cottage(
	b, center: Vector3, t: Vector3, width: float, h: float, floors: int, key: int, tint: Color
):
	var x = (key % 2) * .5 + .006
	var y = [.804, .659, .504][mini(floors, 3) - 1]
	_tile(b, center, t, width, h, Rect2(x, y, .488, .995 - y), tint)


func _awning(b, o: Vector3, n: Vector3, t: Vector3, w: float, kind: int, tint: Color):
	var ink = [Color("9f4539"), Color("dcc29e"), Color("42728e"), Color("e6d0a8")][kind]
	var stripe = kind == 2
	var aw = o + UP * 3.49
	var d = n * 1.02 - UP * .39
	for side in [-1, 1]:
		var c = aw + t * w * .312 * side
		var r = t * w * (.159 if kind != 1 else .176)
		var segs = 9 if stripe else 1
		for i in segs:
			var a = c - r + r * 2. * i / segs
			var q = c - r + r * 2. * (i + 1) / segs
			var col = tint * (ink if i % 2 == 0 else Color("e9ddc4"))
			b.quad(a, q, q + d, a + d, col)
			b.quad(a + d, q + d, q + d - UP * .199, a + d - UP * .199, col.darkened(.15))
		b.tri(c + r, c + r + d, c + r - UP * .43, ink.darkened(.3))
		b.tri(c - r, c - r + d, c - r - UP * .43, ink.darkened(.3))


func _balcony(b, p, n, t, w, tint, style):
	var span = minf(4., w * .312)
	var size = Vector3(1.05, .199, span) if absf(n.x) > .5 else Vector3(span, .199, 1.05)
	b.box(p + n * .44, size, tint.darkened(.086))
	var front = p + n * .89
	var r = t * span * .48
	for side in [-1, 1]:
		var a = front + r * side
		b.box(a + UP * .56, Vector3(.076, 1.1, .076), METAL)
		b.quad(a + UP * .96, a + UP * 1.038, a + UP * 1.038 - n * .9, a + UP * .96 - n * .9, METAL)
	b.box(
		front + UP * 1.007,
		size * Vector3(.066 if absf(n.x) > .5 else 1., .36, .066 if absf(n.z) > .5 else 1.),
		METAL
	)
	for i in 9:
		var a = front + r * (i - 4) * .211
		b.quad(a - t * .016, a + t * .016, a + t * .016 + UP, a - t * .016 + UP, METAL)
	if style != 1:
		var q = Vector2(front.x, front.z)
		world.bush(q, .832, true, front.y - Island.height(q) + .162)


func _sign(b, p, word):
	b.box(p, Vector3(3.0, .965, .18), METAL)
	b.box(p + UP * .48, Vector3(3.07, .071, .23), Color("bda06b"))
	var label = Label3D.new()
	label.font = preload("res://assets/Hud.ttf")
	label.text = word
	label.position = p + Z * .109
	label.pixel_size = .0114
	label.outline_size = 0
	label.font_size = 58
	label.modulate = Color("ffde9f")
	label.visibility_range_end = 64
	world.add_child(label)


func _roof(o: Vector3, w: float, d: float, key: int, tint: Color, b):
	var batch = world.layer("roof", Vector2(o.x, o.z))
	var span = w * .5 + .44
	var deep = d * .5 + .38
	var ridge = UP * minf(3.25, deep * .49)
	for s in [-1, 1]:
		var a = o + Z * deep * s
		var peak = o + ridge
		batch.tex(
			peak - X * span,
			peak + X * span,
			a + X * span,
			a - X * span,
			tint.darkened(.26 if s < 0 else .02),
			Rect2(0, 0, span * .433, deep * .293)
		)
		var x = X * (span - .06) * s
		b.tri(o + x + Z * deep, o + x - Z * deep, peak + x, tint.darkened(.16))
		b.box(a, Vector3(2 * span, .22, .137), Color("824b30"))
	b.box(o + ridge, Vector3(span * 2, .234, .35), Color("97573e"))
	if key % 3:
		var at = o + X * (span * .51) + Z * .82 + ridge
		b.box(at, Vector3(.92, 2., .96), Color("d6b58b"))
		b.box(at + UP * .96, Vector3(1.1, .237, 1.1), Color("884734"))
