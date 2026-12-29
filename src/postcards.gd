extends RefCounted
## 在 292 × 152 的卡纸上绘制六个星港小景，手册与对话使用同一份画稿。
const PAPER = Color("fff1d9")
const NIGHT = Color("18364b")
const CORAL = Color("e76148")
const SEA = Color("178689")
const GOLD = Color("ffb644")


# 每个地点共用轮廓，按对话选择切换日照、景物与前景。
static func draw(ui, o: Vector2, place: int, alternate: bool):
	ui.box(Rect2(o, Vector2(292, 152)), PAPER, Color.TRANSPARENT, 9)
	var sky = [Color("ffd190"), Color("8be1da"), Color("ff9775")][place]
	if alternate:
		sky = [Color("96dccc"), Color("ffbd81"), Color("83e2e4")][place]
	o += Vector2(6, 6)
	_rect(ui, o, 0, 0, 280, 140, sky)
	_disk(ui, o, 210, 45, 32., PAPER)
	for p in [Vector2(17, 24), Vector2(93, 40), Vector2(228, 60)]:
		var base = o + p
		_disk(ui, base, 10, 0, 8., PAPER)
		_disk(ui, base, 21, -4, 10., PAPER)
		ui.box(Rect2(base - Vector2(0, 3), Vector2(42, 8)), PAPER, Color.TRANSPARENT, 4)
	match place:
		0:
			_coffee(ui, o, alternate)
		1:
			_park(ui, o, alternate)
		2:
			_bay(ui, o, alternate)
	for i in 3:
		var p = o + Vector2(240 + i * 10, 16 - (i % 2) * 5)
		ui.draw_line(p - Vector2(3, 2), p, NIGHT, 1.5, true)
		ui.draw_line(p, p + Vector2(4, -3), NIGHT, 1.5, true)


# 在卡纸的本地坐标内填充色块。
static func _rect(ui, o: Vector2, x: float, y: float, w: float, h: float, c: Color):
	ui.draw_rect(Rect2(o + Vector2(x, y), Vector2(w, h)), c)


# 在画面中绘制有平滑边缘的圆形。
static func _disk(ui, o: Vector2, x: float, y: float, r: float, c: Color):
	ui.draw_circle(o + Vector2(x, y), r, c, true, -1., true)


# 在远景添加带窗格、屋顶和树影的海港建筑群。
static func _town(ui, o: Vector2):
	for i in 10:
		var h = 14 + (i * 17) % 27
		var x = i * 28
		_rect(ui, o, x, 90 - h, 28, h, Color("e39867") if i % 2 == 0 else Color("f4d5a4"))
		_rect(ui, o, x, 87 - h, 28, 4, CORAL)
		for j in 3:
			_rect(ui, o, x + 4 + j * 8, 95 - h, 4, 6, NIGHT)


# 用条纹雨棚、橙子和咖啡杯描画老街的午后。
static func _coffee(ui, o: Vector2, milk: bool):
	_town(ui, o)
	_rect(ui, o, 0, 89, 280, 51, Color("ab5d41"))
	_rect(ui, o, 0, 97, 280, 17, Color("763c2f"))
	_rect(ui, o, 0, 9, 143, 115, SEA)
	_rect(ui, o, 12, 36, 119, 83, NIGHT)
	_rect(ui, o, 24, 54, 5, 41, PAPER)
	_rect(ui, o, 95, 54, 5, 41, PAPER)
	for i in 9:
		var c = CORAL if i % 2 == 0 else PAPER
		_rect(ui, o, 17 * i, 0, 17, 42, c)
		_disk(ui, o, 8.5 + i * 17, 42, 8.5, c)
	ui.text_at("CAFE", o + Vector2(62, 71), 16, GOLD)
	_rect(ui, o, 0, 113, 280, 27, Color("da9b5b"))
	var cup = o + Vector2(168, 94)
	ui.draw_circle(cup + Vector2(26, -3), 13, PAPER, false, 6., true)
	ui.box(Rect2(cup - Vector2(27, 24), Vector2(54, 50)), PAPER, Color.TRANSPARENT, 13)
	ui.box(
		Rect2(cup - Vector2(24, 23), Vector2(48, 10)),
		Color("a75c39") if milk else Color("562e2d"),
		Color.TRANSPARENT,
		5
	)
	_rect(ui, o, 134, 119, 70, 4, PAPER)
	_disk(ui, o, 227, 106, 21., Color("794229") if milk else GOLD)
	_disk(ui, o, 235, 110, 14., PAPER if milk else Color("ff7a22"))
	ui.draw_line(o + Vector2(226, 86), o + Vector2(242, 78), SEA, 8., true)


# 以同一片林荫为背景绘制喷泉彩虹或公园长椅。
static func _park(ui, o: Vector2, bench: bool):
	_town(ui, o)
	_rect(ui, o, 0, 87, 280, 53, Color("78ae70"))
	_rect(ui, o, 0, 113, 280, 27, Color("ecb87f"))
	for x in [33, 64, 224, 252]:
		_rect(ui, o, x - 3, 65, 6, 52, NIGHT)
		_disk(ui, o, x, 58, 26., SEA)
		_disk(ui, o, x - 6, 46, 18., Color("6cbd83"))
	if bench:
		for x in [88, 180]:
			_rect(ui, o, x, 77, 6, 48, NIGHT)
		for i in 3:
			_rect(ui, o, 80, 78 + 12 * i, 114, 9, Color("a74832"))
		for i in 2:
			_disk(ui, o, 121 + 33 * i, 79, 11, NIGHT)
			ui.box(
				Rect2(o + Vector2(106 + 33 * i, 88), Vector2(30, 21)),
				[GOLD, CORAL][i],
				Color.TRANSPARENT,
				9
			)
	else:
		for i in 3:
			ui.draw_arc(
				o + Vector2(141, 91), 73 - 6 * i, PI, TAU, 32, [CORAL, GOLD, PAPER][i], 6., true
			)
		for x in [117, 163]:
			ui.draw_arc(o + Vector2(x, 85), 23., PI, TAU, 22, PAPER, 3., true)
		_rect(ui, o, 131, 66, 18, 46, PAPER)
		_rect(ui, o, 111, 67, 58, 9, Color("258aaf"))
		_rect(ui, o, 73, 102, 134, 20, PAPER)
		_rect(ui, o, 73, 102, 134, 9, Color("39c3d9"))


# 用海浪、远山和灯塔或跃出水面的海豚表现海湾。
static func _bay(ui, o: Vector2, dolphin: bool):
	for x in [44, 90, 143]:
		_disk(ui, o, x, 92, 43., Color("489799"))
	_rect(ui, o, 0, 79, 280, 61, SEA)
	for i in 18:
		_rect(ui, o, (i * 89) % 244, 83 + (i * 13) % 53, 24 + i % 4 * 4, 3, Color("89ece0"))
	if dolphin:
		var c = o + Vector2(145, 89)
		ui.draw_arc(c, 42., 3.5, 5.75, 28, NIGHT, 21., true)
		ui.draw_colored_polygon(
			PackedVector2Array([c + Vector2(-23, -36), c + Vector2(-25, -64), c + Vector2(5, -40)]),
			NIGHT
		)
		ui.draw_line(c + Vector2(27, -34), c + Vector2(50, -14), NIGHT, 7., true)
		_disk(ui, c, 24, -36, 2.4, PAPER)
	else:
		_disk(ui, o, 61, 102, 28, NIGHT)
		_rect(ui, o, 49, 26, 24, 59, PAPER)
		for y in [33, 60]:
			_rect(ui, o, 49, y, 24, 12, CORAL)
		_rect(ui, o, 46, 12, 30, 17, NIGHT)
		_rect(ui, o, 53, 15, 16, 10, GOLD)
	_rect(ui, o, 0, 128, 280, 12, Color("ffd08d"))
