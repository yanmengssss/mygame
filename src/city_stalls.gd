extends RefCounted
## 居民面朝局部负 Z 轴，道具位于正 X 一侧，碰撞范围不含高处的伞沿和檐口。
const MeshBatch = preload("res://src/mesh_builder.gd")
const PLANTER = Vector3(-.78, 0., -.21)
const FOOTPRINTS = [
	Rect2(.66, -.39, 2.28, 1.27),
	Rect2(.90, -.44, 2.35, 1.45),
	Rect2(.88, -.49, 2.54, 1.83),
]
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const MILK = Color("fff1cd")
const INK = Color("1b2836")
const WOOD = Color("b3693d")
const BRASS = Color("fcc471")
const RED = Color("f1533b")
const SEA = Color("116668")


# 在居民的固定根节点下一次生成整套道具和贴地阴影。
static func create(parent: Node3D, stage, id: int):
	var b = MeshBatch.new()
	var shade = MeshBatch.new()
	match id:
		0:
			_cafe(b, parent)
			_shadow(shade, Vector2(1.8, .24), Vector2(1.21, .65))
		1:
			_photo(b, parent)
			_shadow(shade, Vector2(1.36, .02), Vector2(.49, .42))
			_shadow(shade, Vector2(2.57, .68), Vector2(.72, .36))
		2:
			preload("res://src/city_stalls_beach.gd").build(b)
			_shadow(shade, Vector2(1.75, .79), Vector2(.89, .45))
			_shadow(shade, Vector2(2.81, .18), Vector2(.68, .63))
		_:
			return
	_planter(b, shade)
	var mesh = b.build(parent, stage.mat, "StreetStall")
	mesh.visibility_range_end = 96.
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	shade.build(parent, stage.shade_material, "GroundShade").visibility_range_end = 54.


# 在摊位边缘放一盆花，给停靠的汽车和迎客的人留出间隔。
static func _planter(b, shade):
	var rim = PLANTER + UP * .49
	b.post(PLANTER, rim, .21, .32, Color("bd5c3b"), 12)
	b.post(rim - UP * .09, rim, .345, .345, Color("ec9463"), 12)
	b.post(rim, rim + UP * .017, .30, .30, Color("503532"), 12)
	for i in 10:
		var axis = Vector3(cos(i * 2.4), 0., sin(i * 2.4))
		var bud = rim + axis * .228 + UP * (.19 + (i % 3) * .055)
		b.post(rim, bud, .112, .065, Color("33855d"), 5)
		b.post(bud - UP * .035, bud + UP * .057, .04, .081, MILK if i % 3 else RED, 6)
	_shadow(shade, Vector2(PLANTER.x, PLANTER.z), Vector2(.36, .34))


# 沿地面椭圆裁切接触阴影，低画质关闭动态阴影时仍能看出落地点。
static func _shadow(b, p: Vector2, radii: Vector2):
	var mid = Vector3(p.x, .014, p.y)
	var last = mid + X * radii.x
	for i in range(1, 17):
		var v = Vector2.from_angle(TAU * i / 16.) * radii
		var tip = mid + X * v.x + Z * v.y
		b.tri(mid, last, tip, INK)
		last = tip


# 将招牌刻字贴到面对街道的一侧，限制远处文字的绘制距离。
static func _sign(parent, word: String, position: Vector3, scale: float):
	var label = Label3D.new()
	label.text = word
	label.pixel_size = scale
	label.font = preload("res://assets/Hud.ttf")
	label.font_size = 64
	label.outline_size = 0
	label.modulate = MILK
	label.position = position
	label.rotation.y = PI
	label.visibility_range_end = 36.
	parent.add_child(label)


# 用双色木条、黄铜收边和搪瓷招牌装配手推咖啡车。
static func _cafe(b, parent):
	b.box(Vector3(1.8, .57, .26), Vector3(2.06, .71, .94), WOOD)
	for i in 18:
		var tint = Color("cc8353") if i % 3 else Color("de9562")
		b.box(Vector3(.823 + i * .115, .576, -.213), Vector3(.108, .652, .026), tint)
	for x in [.79, 2.81]:
		b.box(Vector3(x, .56, -.245), Vector3(.052, .69, .04), BRASS)
		b.box(Vector3(x, 1.59, .58), Vector3(.065, 1.33, .065), SEA)
	for y in [.22, .89]:
		b.box(Vector3(1.8, y, .26), Vector3(2.13, .082, 1.04), SEA)
	b.box(Vector3(1.8, .962, .23), Vector3(2.27, .078, 1.13), BRASS)
	b.box(Vector3(1.8, .568, -.26), Vector3(1.23, .42, .049), BRASS)
	b.box(Vector3(1.8, .568, -.292), Vector3(1.182, .367, .032), SEA)
	_sign(parent, "C O F F E E", Vector3(1.8, .572, -.31), .00318)
	for x in [1.06, 2.54]:
		_wheel(b, Vector3(x, .218, -.31))
		b.post(Vector3(x, .218, .829), Vector3(x, .218, .755), .218, .218, INK, 16)
	_canopy(b)
	_counter(b)


# 给车轮增加包边、辐条与铜制轴帽。
static func _wheel(b, hub: Vector3):
	b.post(hub + Z * .08, hub - Z * .025, .218, .218, INK, 20)
	b.post(hub - Z * .025, hub - Z * .037, .17, .17, BRASS, 20)
	b.post(hub - Z * .037, hub - Z * .045, .146, .146, SEA, 20)
	var center = hub - Z * .049
	for i in 8:
		var d = X.rotated(Z, TAU * i / 8.)
		b.post(center, center + d * .15, .009, .009, BRASS, 4)
	b.post(center, center - Z * .021, .041, .033, MILK, 10)


# 沿弯曲顶棚铺设红白相间的帆布和半圆垂边。
static func _canopy(b):
	var step = X * .22
	var base = Vector3(.59, 2.056, -.47)
	for i in 11:
		var col = RED if i % 2 == 0 else MILK
		var start = base + i * step
		var ridge = start + Vector3(0, .34, .77)
		var back = start + Vector3(0, 0, 1.42)
		for p in [start, back]:
			var bend = p.lerp(ridge, .35) + UP * .075
			b.quad(p, p + step, bend + step, bend, col)
			b.quad(bend, bend + step, ridge + step, ridge, col.lightened(.065))
			b.quad(p, p + step, p + step - UP * .075, p - UP * .075, col.darkened(.1))
			var c = p + step * .5 - UP * .075
			for j in 6:
				var u = X.rotated(Z, -PI * j / 6.)
				b.tri(c, c + u * .11, c + u.rotated(Z, -PI / 6.) * .11, col.darkened(.1))
	for x in [.79, 2.81]:
		b.post(Vector3(x, 2.02, .57), Vector3(x, 2.02, -.442), .027, .027, SEA)
		b.post(Vector3(x, 1.68, .57), Vector3(x, 2.02, -.073), .025, .025, BRASS)


# 在木台上摆放咖啡机、出水杆、手冲壶与带杯套的纸杯。
static func _counter(b):
	b.box(Vector3(2.37, 1.208, .4), Vector3(.594, .403, .453), RED)
	b.box(Vector3(2.37, 1.426, .372), Vector3(.63, .068, .51), MILK)
	b.box(Vector3(2.37, 1.169, .16), Vector3(.5, .28, .064), INK)
	b.box(Vector3(2.37, 1.313, .124), Vector3(.549, .106, .17), BRASS)
	b.box(Vector3(2.37, 1.038, .059), Vector3(.547, .056, .204), Color("a0b3bf"))
	for x in [2.245, 2.495]:
		var p = Vector3(x, 1.28, .054)
		b.post(p, p - UP * .092, .043, .023, Color("a0bac9"))
		b.post(p + UP * .036, p + UP * .036 - Z * .03, .026, .026, SEA)
	for i in 3:
		var p = Vector3(.985 + i * .163, 1., -.12)
		b.post(p, p + UP * .147, .045, .062, MILK, 12)
		b.post(p + UP * .043, p + UP * .106, .053, .061, SEA, 12)
		b.post(p + UP * .147, p + UP * .164, .069, .062, INK, 12)
	var pot = Vector3(1.769, 1.005, -.058)
	b.post(pot, pot + UP * .196, .117, .078, SEA, 12)
	b.post(pot + UP * .196, pot + UP * .217, .09, .057, BRASS, 12)
	b.post(pot + UP * .217, pot + UP * .246, .023, .021, INK)
	var spout = pot + UP * .11 - X * .191
	b.post(pot + UP * .042, spout, .038, .023, BRASS)
	b.post(spout, spout + UP * .113 - X * .054, .023, .012, BRASS)
	b.post(pot + UP * .17 + X * .08, pot + UP * .092 + X * .153, .025, .023, INK)
	b.post(pot + UP * .092 + X * .153, pot + UP * .046 + X * .081, .023, .021, INK)
	_oranges(b)


# 橙香冷萃旁摆出一篮还带着叶子的鲜橙。
static func _oranges(b):
	var base = Vector3(1.299, 1.004, .29)
	b.post(base, base + UP * .123, .122, .189, WOOD, 12)
	b.post(base + UP * .112, base + UP * .139, .193, .193, BRASS, 12)
	for i in 6:
		var d = X.rotated(UP, TAU * i / 5.)
		var mid = base + (d * .107 + UP * .167 if i < 5 else UP * .242)
		b.post(mid - UP * .059, mid, .034, .074, Color("f58218"), 8)
		b.post(mid, mid + UP * .063, .074, .032, Color("ffad25"), 8)
		var at = mid + UP * .061
		var tip = at + d * .075 + UP * .04
		var edge = d.cross(UP) * .026
		b.tri(at, at.lerp(tip, .45) + edge, tip, Color("377e36"))
		b.tri(at, at.lerp(tip, .45) - edge, tip, Color("81bb39"))


# 以三脚架双镜头相机配合六张明信片的木质展示架布置摄影摊。
static func _photo(b, parent):
	var head = Vector3(1.38, 1.258, .013)
	for i in 3:
		var foot = Vector3(head.x, 0, head.z) + Z.rotated(UP, TAU * i / 3.) * .472
		var joint = head.lerp(foot, .54)
		b.post(head, joint, .031, .029, WOOD)
		b.post(joint, foot, .022, .014, Color("c7c6b4"))
		b.post(joint, joint.lerp(foot, .091), .031, .031, INK)
		b.post(foot, foot + UP * .075, .027, .018, INK)
	b.post(head - UP * .073, head + UP * .064, .067, .066, INK, 12)
	var body = head + UP * .213
	b.box(body, Vector3(.306, .334, .236), INK)
	b.box(body - Z * .119, Vector3(.264, .322, .03), Color("b6cbcd"))
	b.box(body + UP * .185, Vector3(.268, .056, .198), INK)
	for dir in [-1., 1.]:
		var winder = body + X * dir * .144 + UP * .09
		b.post(winder, winder + X * dir * .047, .05, .05, BRASS, 12)
		b.post(winder + X * dir * .047, winder + X * dir * .062, .039, .035, INK, 12)
	var shutter = body - X * .099 - UP * .116 - Z * .139
	b.post(shutter, shutter - Z * .019, .022, .022, RED, 9)
	for y in [-.069, .079]:
		var p = body - Z * .137 + UP * y
		b.post(p, p - Z * .064, .072, .077, INK, 16)
		b.post(p - Z * .064, p - Z * .078, .067, .064, BRASS, 16)
		b.post(p - Z * .078, p - Z * .087, .053, .051, Color("172944"), 16)
		var glint = p - Z * .089 + X * .016 + UP * .02
		b.post(glint, glint - Z * .003, .013, .013, Color("84e2f3"))
	for x in [2.02, 3.13]:
		b.box(Vector3(x, .84, .68), Vector3(.084, 1.68, .082), WOOD)
		b.box(Vector3(x, .067, .68), Vector3(.19, .124, .655), WOOD)
	b.box(Vector3(2.575, 1.02, .69), Vector3(1.135, 1.33, .045), SEA)
	b.box(Vector3(2.575, 1.634, .644), Vector3(1.205, .253, .075), WOOD)
	_sign(parent, "POSTCARDS", Vector3(2.575, 1.642, .601), .00244)
	for row in 3:
		var p = Vector3(2.575, .57 + row * .37, .621)
		b.box(p - UP * .158, Vector3(1.19, .045, .21), BRASS)
		for j in 2:
			_card(b, p + X * (.5 - j) * .481, row * 2 + j)


# 用不同的天空配色、日轮和远山为每张卡片绘制一幅海景。
static func _card(b, p: Vector3, id: int):
	var colors = ["ff6d52", "67cfdf", "ffa963", "9483dd", "82c7ed", "44d0ae"]
	var center = p - Z * .018
	b.box(p, Vector3(.433, .307, .022), MILK)
	b.box(center, Vector3(.388, .249, .015), Color(colors[id]))
	var sun = center - Z * .009 + UP * .055 + X * (-.105 if id % 2 else .101)
	b.post(sun, sun - Z * .003, .042, .042, Color("ffeb86"), 12)
	var ground = center - UP * .056 - Z * .015
	b.box(ground - UP * .031, Vector3(.388, .069, .006), Color("1a95c0"))
	var sign_x = 1. if id % 2 else -1.
	var peak = ground + X * .083 * sign_x
	match id % 3:
		0:
			b.tri(ground - X * .194, peak + UP * .152, ground + X * .194, SEA)
			b.tri(ground - X * .194, peak + UP * .082 - Z * .004, ground + X * .036, INK)
		1:
			b.box(peak + UP * .06, Vector3(.065, .123, .006), MILK)
			b.box(peak + UP * .071, Vector3(.066, .037, .011), RED)
			b.tri(peak - X * .058 + UP * .12, peak + UP * .165, peak + X * .058 + UP * .12, INK)
			b.tri(ground - X * .194, peak + UP * .04 - Z * .025, ground + X * .194, INK)
		2:
			var mast = peak + UP * .029
			b.tri(mast, mast + UP * .135, mast - X * .092, MILK)
			b.tri(mast + X * .01, mast + X * .01 + UP * .087, mast + X * .075, MILK)
			b.box(peak + UP * .013, Vector3(.187, .022, .006), INK)
