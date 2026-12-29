extends RefCounted
const SKINS = ["ffbe8e", "cc865f", "db8852", "f3af79", "e99e70", "9e583d", "e59871", "ab6951"]
const SHIRTS = [
	"fff0ce",
	"204155",
	"078c91",
	"ffb713",
	"f27050",
	"20748d",
	"cd3355",
	"dd9058",
	"347bac",
	"f6ce37",
	"22baab",
	"5b436f",
	"e47862",
	"c8dcda",
	"4c4678",
	"ed995f"
]
const ACCENTS = [
	"057164",
	"f37536",
	"ff7328",
	"fffdda",
	"243749",
	"ffab37",
	"fff7dc",
	"272842",
	"f6e5c3",
	"078c91",
	"ffb443",
	"943349",
	"ffd29a",
	"824851",
	"f8825e",
	"eee8dd"
]
var b
var style: int
var skin: Color
var top: Color
var accent: Color
var jeans: Color


# 选择肤色和着装，再按骨骼分段裁出衣衫与四肢。
func draw(builder, id: int):
	b = builder
	style = id
	skin = Color(SKINS[id % SKINS.size()])
	top = Color(SHIRTS[id])
	accent = Color(ACCENTS[id])
	jeans = Color(["253347", "4c667a", "243962", "2f2e3a"][id % 4])
	if id in [4, 7, 11, 13]:
		jeans = Color("b98959")
	_body()
	for side in 2:
		_leg(side)
		_arm(side)
	b.joint(b.BODY)
	match style:
		0:
			_apron()
		1:
			_camera()
		2, 9, 15:
			_floral()
		3:
			_driver()
		_:
			_casual()


# 衣料按腰线、胸围和肩宽逐层收放，领口露出颈部。
func _body():
	b.joint(b.HIP)
	b.loft(
		Vector3.ZERO,
		[[.79, .142, .10, .01], [.873, .166, .125, .007], [.965, .147, .116, 0]],
		jeans,
		12
	)
	b.joint(b.BODY)
	b.loft(
		Vector3.ZERO,
		[
			[.902, .169, .131, 0],
			[.978, .171, .133, 0],
			[1.106, .153, .118, 0],
			[1.273, .189, .143, -.012],
			[1.348, .213, .118, 0],
			[1.372, .175, .094, 0],
			[1.399, .078, .082, 0]
		],
		top,
		12
	)
	b.loft(Vector3.ZERO, [[1.367, .081, .077, 0], [1.48, .069, .07, 0]], skin.darkened(.127))
	b.loft(Vector3.ZERO, [[1.371, .155, .103, 0], [1.406, .085, .085, 0]], accent)


# 连结袖口、前臂与手腕，手掌以拇指和四指的整体外形塑造。
func _arm(side: int):
	var sign_dir = 1. if side else -1.
	var arm = b.ARM + 3 * side
	var base = Vector3(sign_dir * .201, 0, 0)
	var long = style in [1, 3, 6, 8, 11, 14]
	b.joint(arm)
	b.loft(
		base,
		[
			[1.193, .066, .072, 0],
			[1.297, .073, .084, 0],
			[1.343, .069, .071, 0],
			[1.379, .041, .05, .0]
		],
		top,
		8
	)
	b.loft(base, [[1.17, .067, .071, 0], [1.204, .069, .074, 0]], accent, 8)
	var arm_color = top if long else skin
	b.loft(
		base, [[1.02, .048, .052, 0], [1.117, .058, .058, 0], [1.184, .057, .064, 0]], arm_color, 8
	)
	b.joint(arm + 1)
	b.loft(base, [[.8, .032, .038, 0], [.973, .051, .063, 0], [1.079, .05, .056, 0]], arm_color, 8)
	if long or style in [2, 9]:
		b.loft(base, [[.804, .041, .046, 0], [.849, .043, .049, 0]], accent, 8)
	b.joint(arm + 2)
	b.oval(base + Vector3(0, .762, 0), Vector3(.034, .081, .054), skin, 7)
	b.oval(
		base + Vector3(-sign_dir * .012, .771, -.042),
		Vector3(.023, .046, .02),
		skin,
		6,
		.34 * sign_dir
	)


# 将长裤或短裤分配给上下腿，并在鞋面上叠加鞋底和鞋舌。
func _leg(side: int):
	var leg = b.LEG + 3 * side
	var base = Vector3(.089 if side else -.089, 0, 0)
	var shorts = style in [2, 5, 9, 13, 15]
	b.joint(leg)
	b.loft(
		base,
		[
			[.47, .063, .072, 0],
			[.591, .074, .087, 0],
			[.793, .086, .101, .01],
			[.893, .081, .11, 0]
		],
		jeans,
		8
	)
	if shorts:
		b.loft(base, [[.466, .071, .078, 0], [.494, .071, .08, 0]], accent, 8)
	b.joint(leg + 1)
	b.loft(
		base,
		[
			[.105, .046, .055, 0],
			[.317, .062, .079, .019],
			[.403, .06, .071, .008],
			[.516, .063, .073, 0]
		],
		skin if shorts else jeans,
		8
	)
	b.loft(
		base,
		[[.092, .051, .061, 0], [.167, .055, .067, .006]],
		b.CREAM if shorts else jeans.lightened(.14),
		8
	)
	b.joint(leg + 2)
	b.loft(base, [[.006, .075, .133, -.053], [.041, .076, .136, -.052]], b.CREAM, 10)
	b.loft(
		base,
		[[.04, .075, .133, -.052], [.085, .072, .117, -.038], [.123, .061, .071, 0]],
		b.INK,
		10
	)
	for z in [-.094, -.126]:
		b.box(base + Vector3(0, .139 + z * .354, z), Vector3(.08, .01, .014), accent)


# 从背部沿肩峰向胸口铺设连续的肩带。
func _strap(side: float, width: float, endpoint: Vector3):
	var points = [
		Vector3(side * .117, 1.277, .118),
		Vector3(side * .12, 1.367, .099),
		Vector3(side * .119, 1.404, .02),
		Vector3(side * .118, 1.378, -.088),
		Vector3(side * .115, 1.335, -.129),
		Vector3(side * .111, 1.284, -.149),
		endpoint
	]
	var edge = Vector3(width * .5, 0, 0)
	for i in range(1, points.size()):
		var start = points[i - 1]
		var finish = points[i]
		b.quad(start - edge, start + edge, finish + edge, finish - edge, accent)


# 老街咖啡师佩戴双肩围裙、金色纽扣和缝有咖啡豆图案的围兜。
func _apron():
	b.loft(
		Vector3.ZERO,
		[[.741, .201, .151, 0], [.921, .181, .141, 0], [1.065, .171, .131, 0]],
		accent,
		12
	)
	b.loft(Vector3.ZERO, [[1.025, .175, .137, 0], [1.07, .172, .135, 0]], accent.darkened(.23), 12)
	for s in [-1., 1.]:
		_strap(s, .036, Vector3(.094 * s, 1.254, -.161))
		b.oval(Vector3(.093 * s, 1.255, -.168), Vector3(.012, .012, .006), b.GOLD, 6)
	var left = Vector3(.118, 0, 0)
	var p = Vector3(0, 1.271, -.161)
	var q = Vector3(0, 1.054, -.136)
	b.quad(p - left, p + left, q + left, q - left, accent)
	b.oval(Vector3(0, 1.185, -.155), Vector3(.031, .045, .006), b.CREAM, 8, -.48)
	b.tape(Vector3(-.017, 1.149, -.162), Vector3(.015, 1.22, -.162), .006, accent)
	b.box(Vector3(.025, .925, -.142), Vector3(.18, .107, .018), accent.darkened(.13))


# 摄影师胸前挂复古相机，镜筒同心层区分逆光罩和镜片。
func _camera():
	for s in [-1., 1.]:
		_strap(s, .027, Vector3(s * .102, 1.106, -.171))
	var p = Vector3(0, 1.097, -.166)
	b.box(p, Vector3(.237, .14, .087), b.INK)
	b.box(p + Vector3(0, .051, 0), Vector3(.239, .041, .09), b.CREAM)
	b.box(p + Vector3(.032, .082, 0), Vector3(.067, .026, .058), b.INK)
	b.post(p, p + Vector3(0, 0, -.106), .073, .069, b.INK, 12)
	b.post(p + Vector3(0, 0, -.107), p + Vector3(0, 0, -.113), .059, .059, b.CREAM, 12)
	b.post(p + Vector3(0, 0, -.114), p + Vector3(0, 0, -.117), .047, .047, Color("146482"), 12)
	b.oval(p + Vector3(.018, .016, -.119), Vector3(.012, .012, .004), b.CREAM, 6)


# 海滨短袖用撞色衣领、门襟和散布的小花点缀。
func _floral():
	for s in [-1., 1.]:
		b.tri(
			Vector3(s * .103, 1.382, -.112),
			Vector3(s * .084, 1.264, -.151),
			Vector3(0, 1.313, -.154),
			b.CREAM
		)
		for i in 3:
			var p = Vector3((.064 + .018 * (i % 2)) * s, .98 + i * .122, .0)
			p.z = [-.132, -.118, -.147][i]
			for j in 5:
				var step = Vector3(cos(TAU * j / 5.), sin(TAU * j / 5.), 0) * .024
				b.tri(p, p + step, p + step.rotated(Vector3.BACK, .86), b.CREAM)
	b.tape(Vector3(0, 1.264, -.163), Vector3(0, .929, -.139), .014, accent)


# 司机夹克正反面带有对比色赛车条纹与斜杠标志。
func _driver():
	b.loft(Vector3.ZERO, [[.909, .176, .138, 0], [.968, .175, .138, 0]], b.INK, 12)
	b.loft(Vector3.ZERO, [[1.213, .192, .146, -.012], [1.302, .201, .152, -.009]], accent, 12)
	for s in [-1., 1.]:
		b.tape(Vector3(0, 1.308, s * .167), Vector3(0, .918, s * .148), .019, b.INK)
		for k in 3:
			var p = Vector3(s * (.052 + .022 * k), 1.23, s * (.16 - .009 * k) - .009)
			b.tape(p, p + Vector3(.014, .053, -.004), .012, b.INK)


# 市民穿着在拼色上衣、便装和斜挎包之间变化。
func _casual():
	if style % 3 == 1:
		b.loft(Vector3.ZERO, [[1.208, .189, .143, -.011], [1.298, .199, .145, -.011]], accent, 12)
	elif style % 3 == 2:
		var shoulder = Vector3(-.122, 1.384, .01)
		var corner = Vector3(-.113, 1.337, -.132)
		b.tape(shoulder, corner, .032, b.INK)
		b.tape(corner, Vector3(0, 1.242, -.173), .033, b.INK)
		b.tape(Vector3(0, 1.242, -.173), Vector3(.113, .939, -.132), .031, b.INK)
		b.box(Vector3(.118, .933, -.132), Vector3(.147, .153, .075), accent)
		b.box(Vector3(.118, .961, -.152), Vector3(.15, .079, .05), accent.darkened(.18))
	else:
		b.box(Vector3(.082, 1.268, -.145), Vector3(.075, .074, .012), accent)
