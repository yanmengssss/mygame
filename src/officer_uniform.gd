extends "res://src/person_costume.gd"
## 交警沿用市民的身体、手脚与面部造型，制服和指挥棒随关节一起运动。
const NAVY = Color("192e4c")
const SILVER = Color("effbff")
const LIME = Color("d5f33a")
const SKY = Color("79bfea")


class OfficerHead:
	extends "res://src/person_face.gd"

	# 替换原有运动帽，增加白色大檐帽、深色帽带和金色盾徽。
	func _hat(accent: Color):
		b.loft(Vector3.ZERO, [[1.605, .145, .158, .005], [1.665, .152, .164, .002]], accent, 16)
		b.loft(
			Vector3.ZERO,
			[
				[1.657, .153, .165, 0],
				[1.739, .188, .193, -.014],
				[1.766, .162, .174, -.008],
				[1.778, .066, .09, .003]
			],
			Color("f7fbff"),
			16
		)
		b.oval(Vector3(0, 1.609, -.131), Vector3(.146, .012, .104), Color("14223c"), 14)
		b.loft(Vector3.ZERO, [[1.618, .148, .16, .001], [1.629, .151, .164, .001]], b.GOLD, 16)
		var center = Vector3(0, 1.689, -.187)
		var edge = Vector3.RIGHT * .034
		var tip = Vector3.UP * .025
		b.quad(
			center - edge + tip,
			center + edge + tip,
			center + edge - tip,
			center - edge - tip,
			b.GOLD
		)
		b.tri(center - edge - tip, center + edge - tip, center - tip * 1.87, b.GOLD)
		b.oval(center + Vector3.FORWARD * .004, Vector3(.021, .022, .008), accent, 8)
		b.oval(center + Vector3.FORWARD * .012, Vector3(.01, .011, .004), b.GOLD, 6)


# 复用原有长袖和长裤的裁片，用独立的配色和装备生成一份共享蒙皮。
func build_uniform() -> ArrayMesh:
	b = preload("res://src/person_mesh.gd").new()
	style = 6
	top = SKY
	accent = NAVY
	jeans = NAVY
	skin = Color("eca673")
	_body()
	OfficerHead.new().draw(b, 4, skin, NAVY)
	_vest()
	skin = SILVER
	for side in 2:
		_leg(side)
		_arm(side)
		_trim(side)
	_baton()
	return b.bake()


# 反光背心绕过前胸与背部，腰带和肩挂电台单独配色。
func _vest():
	b.joint(b.HIP)
	b.loft(Vector3.ZERO, [[.836, .17, .131, 0], [.953, .174, .138, 0]], NAVY, 14)
	b.joint(b.BODY)
	b.loft(
		Vector3.ZERO,
		[
			[.958, .178, .141, .0],
			[1.096, .165, .132, .0],
			[1.269, .202, .151, -.014],
			[1.358, .205, .126, -.002],
			[1.39, .122, .092, -.002]
		],
		LIME,
		14
	)
	b.loft(Vector3.ZERO, [[.909, .181, .145, 0], [.977, .183, .146, 0]], NAVY, 14)
	b.box(Vector3(0, .944, -.147), Vector3(.078, .046, .015), b.GOLD)
	for y in [1.015, 1.092]:
		b.loft(Vector3.ZERO, [[y, .181, .144, 0], [y + .038, .18, .146, 0]], SILVER, 14)
	for side in [-1., 1.]:
		var shift = Vector3.RIGHT * side * .111
		var edge = Vector3.RIGHT * .022
		var path = [
			Vector3(0, 1.114, -.129),
			Vector3(0, 1.27, -.157),
			Vector3(0, 1.359, -.124),
			Vector3(0, 1.398, 0),
			Vector3(0, 1.359, .118),
			Vector3(0, 1.27, .134),
			Vector3(0, 1.114, .126)
		]
		for i in range(1, path.size()):
			var a = path[i - 1] + shift
			var z = path[i] + shift
			b.quad(a - edge, a + edge, z + edge, z - edge, SILVER)
		b.tri(
			Vector3(0, 1.391, -.102),
			Vector3(.074 * side, 1.364, -.126),
			Vector3(0, 1.25, -.177),
			NAVY
		)
	b.tape(Vector3(0, 1.26, -.174), Vector3(0, 1.1, -.151), .014, NAVY)
	b.tape(Vector3(0, 1.1, -.151), Vector3(0, .976, -.147), .014, NAVY)
	var radio = Vector3(.093, 1.253, -.163)
	b.box(radio, Vector3(.063, .087, .037), NAVY)
	b.box(radio + Vector3(.018, .071, 0), Vector3(.008, .079, .012), NAVY)
	b.box(radio + Vector3(.0, .014, -.021), Vector3(.042, .02, .01), SKY)
	b.box(Vector3(-.085, 1.255, -.166), Vector3(.083, .034, .012), NAVY)


# 给上臂增加深蓝袖章，腕部用白色手套覆盖袖口。
func _trim(side: int):
	var arm = b.ARM + side * 3
	var base = Vector3(b.JOINTS[arm].x, 0, 0)
	b.joint(arm)
	b.loft(base, [[1.234, .074, .083, 0], [1.302, .078, .086, 0]], NAVY, 8)
	b.loft(base, [[1.27, .078, .088, 0], [1.289, .08, .09, 0]], SILVER, 8)
	b.joint(arm + 1)
	b.loft(base, [[.803, .045, .052, 0], [.884, .047, .055, 0]], SILVER, 8)


# 把红白指挥棒绑定到持棒手掌，保留深色握把和两段醒目的白色反光带。
func _baton():
	b.joint(b.ARM + 5)
	var base = b.JOINTS[b.ARM + 5] + Vector3(-.004, -.037, -.031)
	var start = base + Vector3.DOWN * .118
	b.post(base, start, .019, .025, NAVY, 10)
	for i in 5:
		var a = start + Vector3.DOWN * .062 * i
		b.post(
			a, a + Vector3.DOWN * .062, .024, .024, Color("ff3a1d") if i % 2 == 0 else SILVER, 10
		)
