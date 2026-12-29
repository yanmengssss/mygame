extends RefCounted

const Island = preload("res://src/island.gd")
const TEAL = Color("37f2cf")
const SUN = Color("ffce3c")
const RED = Color("ff8275")
const INK = Color("081b30")
const GLASS = Color("081b2dd9")
const RIM = Color("c1e6ff66")
const WHITE = Color.WHITE
const MUTED = Color("c3d9e7")
var ui


# 将驾驶信息绘制在速度线之上，让当前操作始终清晰可读。
func render(hud):
	ui = hud
	var g = ui.g
	if g.drive.boosting:
		_rush(g.events.clock)
	_map()
	_toolbar()
	var guided = g.events.active() or not g.nav.path.is_empty()
	if guided:
		_guidance()
	if g.message_timer > 0 and g.events.countdown <= 0. and not g.events.competitive:
		ui._toast(g.message, 142. if guided else 66.)
	elif g.intro and not guided:
		var hint = "右滑同时右转" if g.split_steering else "轻触地图探索"
		if g.steering.active():
			hint = "左右倾斜手机转向"
		ui._toast("按住油门出发  ·  " + hint, 60.)
	_controls()
	_speed(Vector2(ui.size.x * .5, ui.size.y - 60))
	if g.steering.active():
		_tilt(Vector2(ui.size.x * .5, ui.size.y - 113), g.steering.tilt.axis)
	if g.events.competitive:
		return
	if g.events.countdown > 0:
		var count = mini(3, ceili(g.events.countdown))
		ui.text_at(str(count), ui.size * Vector2(.5, .35), 98, SUN, 10)
	elif g.events.active() and g.events.elapsed < .74:
		ui.text_at("出发", ui.size * Vector2(.5, .35), 62, TEAL, 6)


# 把地名和展开箭头纳入小地图的触摸范围。
func _map():
	var center = Vector2(ui.margin + 88, 110)
	ui.atlas.mini(center, 80)
	var chip = Rect2(center + Vector2(-80, 70), Vector2(160, 42))
	ui.hit("atlas", ui.regions.atlas.merge(chip))
	var on = ui.held("atlas")
	ui.box(chip, TEAL if on else GLASS, RIM, 21, 1)
	var c = chip.get_center()
	ui.text_at(Island.DISTRICT_NAMES[ui.g.district], c - Vector2(7, 0), 20, INK if on else WHITE)
	var p = c + Vector2(54, 0)
	var tip = PackedVector2Array([p + Vector2(-3, -6), p + Vector2(3, 0), p + Vector2(-3, 6)])
	ui.draw_polyline(tip, INK if on else TEAL, 3., true)


# 将计时挑战与镜头、复位、暂停排成一行并保留触摸间隔。
func _toolbar():
	var p = Vector2(ui.size.x - ui.margin - 32, 60)
	_tool("pause", p)
	_tool("reset", p - Vector2(74, 0))
	_tool("camera", p - Vector2(148, 0))
	if ui.g.events.active():
		return
	var r = Rect2(p - Vector2(322, 31), Vector2(128, 62))
	ui.hit("choose", r.grow(3))
	ui.box(r, Color("ffe28a") if ui.held("choose") else SUN, Color("fff1b6"), 19, 1)
	var flag = r.position + Vector2(20, 19)
	ui.draw_line(flag, flag + Vector2(0, 26), INK, 3., true)
	for x in 4:
		for y in 3:
			if (x + y) % 2 == 0:
				ui.draw_rect(Rect2(flag + Vector2(x * 6, y * 6), Vector2(6, 6)), INK)
	ui.text_at("赛事", r.get_center() + Vector2(18, 0), 20, INK)


# 用互相独立的图标表现常用工具和按压状态。
func _tool(key: String, p: Vector2):
	ui.hit(key, Rect2(p - Vector2.ONE * 34, Vector2.ONE * 68))
	var on = ui.held(key)
	ui.box(ui.regions[key].grow(-3), TEAL if on else GLASS, RIM, 19, 1)
	var c = INK if on else WHITE
	match key:
		"camera":
			ui.box(Rect2(p - Vector2(15, 10), Vector2(30, 22)), c, Color.TRANSPARENT, 5)
			ui.draw_rect(Rect2(p - Vector2(7, 14), Vector2(14, 7)), c)
			ui.draw_circle(p, 8., TEAL if on else INK)
			ui.draw_circle(p, 5., c)
		"reset":
			ui.draw_arc(p, 12., -PI * .77, PI * .84, 28, c, 4., true)
			var tip = PackedVector2Array(
				[p + Vector2(-18, -13), p + Vector2(-3, -10), p + Vector2(-13, 1)]
			)
			ui.draw_colored_polygon(tip, c)
		"pause":
			for side in [-1, 1]:
				ui.box(
					Rect2(p + Vector2(6 * side - 3, -11), Vector2(7, 23)), c, Color.TRANSPARENT, 2
				)


# 导航和比赛共享方向与距离区域，比赛额外显示计时与已过门数。
func _guidance():
	var g = ui.g
	var e = g.events
	var race = e.active()
	var center = Vector2(ui.size.x * .5, 62)
	var half = Vector2(203 if race else 119, 41)
	var left = center - Vector2(half.x, 0)
	ui.box(Rect2(center - half, half * 2), GLASS, RIM, 21, 1)
	var target = e.target if race else g.nav.aim
	var meters = g.drive.pos.distance_to(target) if race else g.nav.remaining
	var label = g.nav.caption
	if race:
		label = "检查点  %02d / %02d" % [e.checkpoint + 1, e.route.gates.size()]
	var distance = "%.2f km" % (meters / 1000.) if meters > 999 else "%d m" % roundi(meters)
	var angle = g.drive.forward().angle_to(target - g.drive.pos)
	var p = left + Vector2(42, 0)
	ui.draw_circle(p, 27., Color("1d4656"), true, -1., true)
	var arrow = PackedVector2Array(
		[Vector2(0, -21), Vector2(16, 14), Vector2(0, 7), Vector2(-16, 14)]
	)
	for i in arrow.size():
		arrow[i] = p + arrow[i].rotated(angle)
	ui.draw_colored_polygon(arrow, TEAL)
	ui.text_at(label, left + Vector2(147, -16), 17, MUTED)
	ui.text_at(distance, left + Vector2(147, 11), 28, WHITE)
	if race:
		var timer = left + Vector2(310, 0)
		ui.draw_line(left + Vector2(220, -22), left + Vector2(220, 22), RIM, 1.)
		ui.text_at(ui.stamp(e.elapsed), timer - Vector2(0, 7), 29, SUN)
		var start = timer + Vector2(-67, 18)
		var width = Vector2(134, 0)
		ui.draw_line(start, start + width, RIM, 5.)
		if e.checkpoint > 0:
			ui.draw_line(start, start + width * e.checkpoint / e.route.gates.size(), TEAL, 5.)


# 从触摸热区内缩绘制控件，避免按钮和手势错位。
func _controls():
	var pads = ui.control_rects(ui.size)
	for key in pads:
		var r = pads[key]
		ui.hit(key, r)
		match key:
			"left", "right":
				_steering(key, r.grow(-9))
			"gas", "brake":
				_pedal(key, r.grow(-9))
			"boost":
				_boost(r.get_center())


# 在按键下沿绘制短行程阴影，按下时键面下沉并点亮。
func _face(r: Rect2, on: bool, base: Color, accent: Color) -> Vector2:
	var radius = 27
	var surface = Rect2(r.position, r.size - Vector2(0, 5))
	surface.position.y += 4 if on else 0
	var shadow = Rect2(r.position + Vector2(0, 5), surface.size)
	ui.box(shadow, Color("03122490"), Color.TRANSPARENT, radius)
	ui.box(surface, accent if on else base, WHITE if on else accent, radius, 2)
	return surface.get_center()


# 方向键的双箭头跟随车轮实际转向小幅移动。
func _steering(key: String, r: Rect2):
	var on = ui.held(key)
	var side = -1 if key == "left" else 1
	var p = _face(r, on, Color("071b30aa"), TEAL if on else Color("d4ebff98"))
	p.x += side * maxf(0., ui.g.drive.steer * side) * 6.
	for j in 2:
		var q = p + Vector2(side * (j - .5) * 24., 0)
		var chevron = PackedVector2Array(
			[q + Vector2(-side * 11, -21), q + Vector2(side * 10, 0), q + Vector2(-side * 11, 21)]
		)
		var ink = INK if on else WHITE
		ui.draw_polyline(chevron, Color(ink, .56) if j == 0 else ink, 9., true)


# 油门和刹车分别用纵向与横向踏板纹理区分，配合文字提示倒车功能。
func _pedal(key: String, r: Rect2):
	var gas = key == "gas"
	var on = ui.held(key)
	var c = TEAL if gas else RED
	var p = _face(r, on, Color("05333dd4") if gas else Color("341f31ce"), c)
	var glyph = p - Vector2(0, 17)
	var ink = INK if on else c
	if gas:
		for i in range(-2, 3):
			var at = glyph + Vector2(i * 12, 0)
			ui.draw_line(at + Vector2(4, -24), at + Vector2(-4, 24), ink, 7., true)
	else:
		for i in range(-1, 2):
			var at = glyph + Vector2(0, i * 14)
			ui.box(Rect2(at - Vector2(30, 4), Vector2(60, 8)), ink, Color.TRANSPARENT, 4)
	ui.text_at(
		"油门" if gas else "刹车 / 倒车", p + Vector2(0, 32), 21 if gas else 17, INK if on else WHITE
	)


# 外圈显示剩余氮气，无法加速时显示当前限制。
func _boost(p: Vector2):
	var d = ui.g.drive
	var reason = ""
	if d.dirt:
		reason = "驶回公路"
	elif d.drained:
		reason = "回充中"
	elif d.speed < -1.:
		reason = "倒车中"
	elif ui.held("boost") and ui.held("brake"):
		reason = "松开刹车"
	var c = SUN if reason.is_empty() else MUTED
	ui.draw_circle(p, 51., SUN if d.boosting else GLASS, true, -1., true)
	ui.draw_arc(p, 46., 0., TAU, 60, Color("ffffff38"), 5., true)
	if d.nitro > 0.:
		ui.draw_arc(
			p, 46., -PI * .5, TAU * d.nitro - PI * .5, 60, INK if d.boosting else c, 5., true
		)
	var bolt = PackedVector2Array(
		[
			Vector2(6, -28),
			Vector2(-19, 4),
			Vector2(-3, 4),
			Vector2(-7, 28),
			Vector2(20, -7),
			Vector2(3, -7)
		]
	)
	for i in bolt.size():
		bolt[i] = p + (bolt[i] if reason.is_empty() else bolt[i] * .64 - Vector2(0, 12))
	ui.draw_colored_polygon(bolt, INK if d.boosting else c)
	if not reason.is_empty():
		ui.text_at(reason, p + Vector2(0, 18), 15, WHITE)


# 在切角仪表上显示档位、时速和相对于加速极限的分段速度条。
func _speed(p: Vector2):
	var d = ui.g.drive
	var speed = absf(d.speed)
	var gear = "N" if speed < .36 else str(mini(6, int(speed / 10.5) + 1))
	if d.speed < -.35:
		gear = "R"
	var c = RED if gear == "R" else (SUN if d.boosting else TEAL)
	var frame = PackedVector2Array(
		[
			Vector2(-148, -22),
			Vector2(-126, -42),
			Vector2(126, -42),
			Vector2(148, -22),
			Vector2(127, 33),
			Vector2(111, 42),
			Vector2(-111, 42),
			Vector2(-127, 33)
		]
	)
	for i in frame.size():
		frame[i] += p
	ui.draw_colored_polygon(frame, Color("06182ae8"))
	frame.append(frame[0])
	ui.draw_polyline(frame, RIM, 1.5, true)
	ui.box(Rect2(p - Vector2(113, 24), Vector2(37, 35)), c, Color.TRANSPARENT, 9)
	ui.text_at(gear, p - Vector2(95, 7), 23, INK)
	ui.text_at(str(roundi(speed * 3.6)), p - Vector2(8, 10), 51, WHITE)
	ui.text_at("KM/H", p + Vector2(83, 1), 17, MUTED)
	for i in 22:
		var v = p + Vector2(i * 10 - 105, 25)
		var active = speed / d.NITRO_TOP > i / 22.
		var color = c if active else Color("bbdfff40")
		ui.draw_line(v + Vector2(2, -5), v + Vector2(-2, 5), color, 6., true)


# 以仪表上方的光点反馈倾斜幅度和校准后的中位。
func _tilt(p: Vector2, axis: float):
	var tip = p + Vector2(axis * 95, 0)
	ui.box(Rect2(p - Vector2(104, 8), Vector2(208, 16)), GLASS, Color.TRANSPARENT, 8)
	ui.draw_line(p - Vector2(95, 0), p + Vector2(95, 0), RIM, 3.)
	ui.draw_line(p - Vector2(0, 5), p + Vector2(0, 5), WHITE, 2.)
	if absf(axis) > .01:
		ui.draw_line(p, tip, TEAL, 4.)
	ui.draw_circle(tip, 5.5, TEAL, true, -1., true)


# 沿屏幕外缘放射加速线，避开中心路况和车辆。
func _rush(clock: float):
	for i in 35:
		var d = Vector2.from_angle(TAU * float(i) / 35.) * ui.size
		var length = .38 + fposmod(clock * .94 + i * .24, .25)
		var p = ui.size * .5 + d * length
		ui.draw_line(p, p + d * .103, Color("e4fff943"), 2., true)
