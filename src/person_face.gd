extends RefCounted
const HAIR = [Color("402538"), Color("232237"), Color("9e4c25"), Color("282136")]
const HUES = ["39232d", "503229", "dd8240", "232033", "482739", "181d31", "886756", "e0a44c"]
const INK = Color("2c2031")
var b
var tint: Color
var locks: Color
var style: int


# 根据角色造型制作面部、头发和帽饰。
func draw(batch, id: int, skin: Color, accent: Color):
	b = batch
	style = id
	tint = skin
	locks = HAIR[id] if id < 4 else Color(HUES[id % HUES.size()])
	b.joint(b.HEAD)
	b.loft(
		Vector3.ZERO,
		[
			[1.421, .043, .055, -.045],
			[1.454, .086, .09, -.03],
			[1.516, .122, .127, -.008],
			[1.606, .125, .13, .001],
			[1.68, .101, .095, .003],
			[1.706, .055, .064, .005]
		],
		tint,
		14
	)
	for side in [-1, 1]:
		var ear = Vector3(side * .123, 1.519, .002)
		b.oval(ear, Vector3(.025, .035, .018), tint.darkened(.05), 6)
		if id in [0, 6, 8, 10, 13]:
			b.oval(ear + Vector3(0, -.027, -.009), Vector3(.011, .014, .009), b.GOLD, 6)
	_eye_line()
	_smile()
	_hair(accent)


# 用高光、眉弓和鼻尖表达眼神，墨镜款额外绘制反光镜片。
func _eye_line():
	var shades = style in [2, 9, 15]
	for s in [-1., 1.]:
		var p = Vector3(.052 * s, 1.546, -.124)
		if shades:
			b.oval(p, Vector3(.054, .041, .019), INK, 8)
			b.oval(p + Vector3(0, .002, -.007), Vector3(.047, .033, .017), Color("12536c"))
			b.tape(
				p + Vector3(-.02, -.011, -.023), p + Vector3(.001, .02, -.023), .01, Color("73cfdb")
			)
			b.post(
				p + Vector3(s * .034, .006, .002),
				Vector3(s * .125, 1.543, .005),
				.007,
				.004,
				INK,
				5
			)
		else:
			b.oval(p, Vector3(.019, .025, .01), INK, 8)
			b.oval(p + Vector3(.004, .009, -.011), Vector3(.006, .006, .002), b.CREAM, 6)
			if style in [0, 5, 10, 14]:
				b.oval(
					Vector3(s * .078, 1.497, -.096),
					Vector3(.025, .012, .008),
					tint.lerp(Color("ef634b"), .4),
					6
				)
		var brow = Vector3(.054 * s, 1.591, -.119)
		b.tape(brow + Vector3(s * .027, -.004, .015), brow + Vector3(0, .005, -.006), .01, locks)
		b.tape(brow + Vector3(0, .005, -.006), brow + Vector3(-s * .021, 0, -.011), .012, locks)
	if shades:
		b.box(Vector3(0, 1.55, -.131), Vector3(.035, .009, .008), b.GOLD)
	b.oval(Vector3(0, 1.511, -.135), Vector3(.015, .014, .014), tint.darkened(.11), 6)


# 以弯曲嘴角和可选胡须区分不同人物的面部轮廓。
func _smile():
	if style in [1, 7, 15]:
		b.loft(
			Vector3.ZERO,
			[
				[1.408, .044, .065, -.043],
				[1.448, .092, .106, -.022],
				[1.469, .103, .114, -.017],
				[1.482, .115, .113, -.016]
			],
			locks.lightened(.065),
			12
		)
	for side in [-1, 1]:
		var col = Color("a5413a") if style == 0 else Color("6c3030")
		if style in [1, 7, 15]:
			col = b.CREAM
		b.tape(Vector3(-side * .004, 1.466, -.136), Vector3(side * .032, 1.476, -.128), .008, col)


# 头发用后脑和斜刘海塑形，再追加发髻、发箍或帽檐。
func _hair(accent: Color):
	var long_hair = style in [0, 6, 8, 10, 12, 14]
	var hat = style in [1, 2, 4, 9, 11]
	var curly = style in [5, 7, 13, 15]
	var lower = 1.36 if long_hair and style != 0 else 1.471
	b.loft(
		Vector3.ZERO,
		[
			[lower, .111, .079, .081],
			[1.542, .135, .101, .055],
			[1.618, .137, .117, .038],
			[1.677, .13, .14, .007],
			[1.724, .089, .098, .008],
			[1.74, .044, .051, .008]
		],
		locks,
		12
	)
	if hat:
		_hat(accent)
	elif curly:
		for i in 9:
			var t = TAU * i / 9.
			b.oval(
				Vector3(sin(t) * .096, 1.658 + sin(t * 3.) * .02, cos(t) * .102),
				Vector3.ONE * .076,
				locks,
				6
			)
	else:
		b.oval(
			Vector3(.047, 1.662, -.075), Vector3(.111, .052, .077), locks.lightened(.05), 10, -.45
		)
		b.oval(Vector3(-.082, 1.654, -.063), Vector3(.077, .044, .068), locks, 8, .64)
		for s in [-1., 1.]:
			b.oval(Vector3(.116 * s, 1.583, -.026), Vector3(.022, .079, .039), locks, 6, s * .13)
	if style in [0, 10]:
		b.oval(Vector3(0, 1.733, .113), Vector3(.089, .081, .085), locks.lightened(.04), 10)
		b.oval(Vector3(.04, 1.701, .086), Vector3(.077, .027, .052), accent, 8, -.64)
		b.oval(Vector3(-.04, 1.701, .086), Vector3(.077, .027, .052), accent, 8, .64)
		b.oval(Vector3(0, 1.705, .087), Vector3.ONE * .031, accent, 6)


# 摄影师佩戴针织翻边帽，海边与街头角色佩戴运动遮阳帽。
func _hat(accent: Color):
	var knit = style in [1, 11]
	var color = accent if knit else b.CREAM
	b.loft(
		Vector3.ZERO,
		[
			[1.603, .144, .153, .008],
			[1.692, .141, .147, .009],
			[1.747, .102, .105, .01],
			[1.765, .054, .061, .013]
		],
		color,
		12
	)
	if knit:
		b.loft(
			Vector3.ZERO,
			[[1.601, .153, .157, .005], [1.656, .151, .16, .005]],
			color.darkened(.1),
			12
		)
		b.box(Vector3(-.041, 1.631, -.149), Vector3(.04, .028, .007), b.CREAM)
	else:
		b.oval(Vector3(0, 1.615, -.128), Vector3(.134, .013, .105), accent, 12)
		b.oval(Vector3(0, 1.692, -.138), Vector3(.029, .025, .007), accent, 8)
