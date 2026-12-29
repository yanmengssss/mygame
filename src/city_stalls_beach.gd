extends RefCounted
## 冲浪点以架上的三块板和分色遮阳伞为远处也能识别的轮廓。
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const IVORY = Color("fff7df")
const PINK = Color("ff4e62")
const HONEY = Color("ffb119")
const AQUA = Color("0cf0c8")
const NAVY = Color("154164")
const WOOD = Color("b86b3b")


# 在人物左手边摆放板架、遮阳伞、保温箱和沙滩球。
static func build(b):
	for x in [.96, 2.522]:
		b.box(Vector3(x, .523, .932), Vector3(.082, 1.038, .082), WOOD)
		b.box(Vector3(x, .061, .772), Vector3(.145, .122, .78), WOOD)
		b.box(Vector3(x, .881, .72), Vector3(.062, .069, .49), WOOD)
	for h in [.17, .867]:
		b.box(Vector3(1.733, h, .461), Vector3(1.61, .087, .082), WOOD)
	b.box(Vector3(1.732, .071, .663), Vector3(1.58, .113, .47), WOOD)
	b.box(Vector3(1.735, 1.028, .94), Vector3(1.67, .133, .085), NAVY)
	_board(b, 1.211, 1.71, HONEY, PINK, -.033)
	_board(b, 1.723, 1.91, AQUA, NAVY, .005)
	_board(b, 2.225, 1.659, PINK, HONEY, .054)
	_umbrella(b)
	_cooler(b)
	_ball(b, Vector3(1.953, .231, -.161), .231)


# 沿板身分段收尖，加入弧形板面、白色脊线与双条纹涂装。
static func _board(b, x: float, height: float, main: Color, trim: Color, lean: float):
	var last_l: Vector3
	var last_r: Vector3
	var old: Vector3
	var thickness = Z * .083
	for i in 23:
		var t = i / 22.
		var width = .219 * pow(maxf(0., sin(PI * (.09 + .904 * t))), .387)
		var p = Vector3(x + t * lean, .131 + t * height, .533 + t * .242 - .096 * pow(t, 6))
		var l = p - X * width
		var r = p + X * width
		var center = p - Z * .026
		if i > 0:
			var c = main
			if i in [6, 13, 16]:
				c = IVORY
			if i in [2, 14, 15]:
				c = trim
			var offset = X * .012
			b.quad(last_l, old - offset, center - offset, l, c.darkened(.085))
			b.quad(old - offset, old + offset, center + offset, center - offset, IVORY)
			b.quad(old + offset, last_r, r, center + offset, c)
			b.quad(last_l, l, l + thickness, last_l + thickness, c.darkened(.22))
			b.quad(last_r, r, r + thickness, last_r + thickness, c.darkened(.12))
			b.quad(last_l + thickness, l + thickness, r + thickness, last_r + thickness, c)
		if i in [0, 22]:
			b.quad(l, r, r + thickness, l + thickness, main)
		last_l = l
		last_r = r
		old = center


# 从伞帽向下展开十二片弧形帆布，沿伞骨布置撞色垂边。
static func _umbrella(b):
	var peak = Vector3(2.454, 2.554, .436)
	var pole = Vector3(peak.x, 0., peak.z)
	b.post(pole, peak, .032, .025, IVORY)
	b.post(pole, pole + UP * .078, .182, .137, NAVY, 12)
	b.post(peak, peak + UP * .086, .046, .023, HONEY, 10)
	for i in 12:
		var l = X.rotated(UP, TAU * i / 12.)
		var r = X.rotated(UP, TAU * (i + 1) / 12.)
		var fabric = IVORY if i % 2 == 0 else Color("08c3c5")
		var a = peak + l * .58 - UP * .121
		var c = peak + r * .58 - UP * .121
		var d = peak + l * .961 - UP * .38
		var e = peak + r * .961 - UP * .38
		b.tri(peak, a, c, fabric)
		b.quad(a, c, e, d, fabric.darkened(.079))
		b.quad(d, e, e - UP * .073, d - UP * .073, fabric.darkened(.16))
		b.quad(d - UP * .073, e - UP * .073, e - UP * .1, d - UP * .1, HONEY)
		b.post(peak - UP * .461, a, .012, .012, WOOD, 4)


# 在冰箱盖上摞两条卷好的沙滩巾，露出彩色卷边。
static func _cooler(b):
	var p = Vector3(2.922, 0., -.081)
	b.box(p + UP * .224, Vector3(.756, .448, .512), PINK)
	b.box(p + UP * .467, Vector3(.798, .105, .556), IVORY)
	b.box(p + UP * .386 - Z * .267, Vector3(.233, .093, .054), NAVY)
	for sign_x in [-1., 1.]:
		b.box(p + UP * .338 + X * sign_x * .402, Vector3(.071, .06, .266), IVORY)
	for i in 2:
		var start = p + Vector3(-.29, .614, -.112 + i * .219)
		var color = HONEY if i == 0 else AQUA
		b.post(start, start + X * .592, .1, .1, color, 12)
		for x in [.065, .472]:
			b.post(start + X * x, start + X * (x + .052), .103, .103, IVORY, 12)


# 以斜向多色球瓣围出一个带充气封口的沙滩球。
static func _ball(b, p: Vector3, radius: float):
	var axis = Vector3(.537, .643, -.542).normalized()
	var side = axis.cross(X).normalized()
	for i in 8:
		var a = side.rotated(axis, TAU * i / 8.)
		var c = side.rotated(axis, TAU * (i + 1) / 8.)
		var tint = [IVORY, HONEY, IVORY, AQUA, IVORY, PINK, IVORY, NAVY][i]
		var left = p + axis * radius
		var right = left
		for j in range(1, 11):
			var t = PI * j / 10.
			var at = p + axis * (cos(t) * radius)
			var u = at + a * (sin(t) * radius)
			var v = at + c * (sin(t) * radius)
			b.quad(left, right, v, u, tint.darkened(.21 - .18 * cos(t)))
			left = u
			right = v
	b.post(p + axis * (radius - .014), p + axis * radius, .066, .062, IVORY, 12)
