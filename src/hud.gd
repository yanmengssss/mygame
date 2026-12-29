extends Control
const Atlas = preload("res://src/atlas.gd")
const Island = preload("res://src/island.gd")
const Coupe = preload("res://src/coupe.gd")
const FONT = preload("res://assets/Hud.ttf")
const TEAL = Color("37f2cf")
const SUN = Color("ffce3c")
const WHITE = Color.WHITE
const MUTED = Color("b4cadd")
const INK = Color("091b2e")
const GLASS = Color("081b2dcc")
const HOLD = ["gas", "brake", "boost", "left", "right"]
const MAP = ["map", "locate", "plus", "minus"]
var g
var regions = {}
var touches = {}
var atlas = Atlas.new()
var margin = 36.
var styles = {}
var dirty_time = 0.
var scroll = 0.
var legal = ""
var pinch_distance = 0.


func setup(game):
	g = game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	atlas.setup(self, g)
	legal = (
		FileAccess.get_file_as_string("res://assets/Godot.txt")
		+ "\n\nNoto Sans SC\n"
		+ FileAccess.get_file_as_string("res://assets/OFL.txt")
	)
	if OS.get_name() == "Android":
		var safe = DisplayServer.get_display_safe_area()
		var full = DisplayServer.screen_get_size()
		if full.x > 0:
			margin = maxf(34., maxf(safe.position.x, full.x - safe.end.x) * size.x / full.x + 12.)
	queue_redraw()


func refresh(dt):
	dirty_time += dt
	if g.mode == "drive" and dirty_time >= .015:
		queue_redraw()
		dirty_time = 0.


func hit(key: String, r: Rect2):
	regions[key] = r


func held(key: String) -> bool:
	for t in touches.values():
		if t.key == key or t.get("turn", "") == key:
			return true
	return false


func release_all():
	touches.clear()


func lookup(pos: Vector2):
	var keys = regions.keys()
	keys.reverse()
	for key in keys:
		if regions[key].has_point(pos):
			return key
	return "look" if g.mode == "drive" else ""


# 分开布局中每个触点只在自己的半边操作，按住踏板滑向外侧时同时转向。
func _drag_hold(index: int, t: Dictionary):
	if not g.split_steering:
		var next = lookup(t.point)
		if next in HOLD:
			t.key = next
		elif not regions[t.key].grow(38.).has_point(t.point):
			touches.erase(index)
		return
	if t.key == "boost":
		if not regions.boost.grow(24.).has_point(t.point):
			touches.erase(index)
		return
	var right = t.key == "gas" or t.key == "right"
	var pedal = "gas" if right else "brake"
	var turn = "right" if right else "left"
	var pair = regions[pedal].merge(regions[turn])
	if not pair.grow(32.).has_point(t.point):
		touches.erase(index)
		return
	# 在交界处留出缓冲，避免指尖轻微抖动反复切换。方向键本身不会给油。
	var distance = (t.point.x - pair.get_center().x) * (1. if right else -1.)
	if distance < -8.:
		t.key = pedal
		t.turn = ""
	elif distance > 8. and t.key == pedal:
		t.turn = turn


func _input(e):
	if not g or not g.live:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE, KEY_P:
				g.back()
			KEY_R:
				if g.mode == "drive":
					g.action("reset")
			KEY_C:
				if g.mode == "drive":
					g.action("camera")
			KEY_M:
				if g.mode == "atlas":
					g.action("drive")
				elif g.mode == "drive":
					g.action("atlas")
			KEY_T:
				if g.mode == "drive" and not g.events.active():
					g.action("choose")
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var up = e.button_index == MOUSE_BUTTON_WHEEL_UP
			if g.mode == "atlas":
				atlas.command("plus" if up else "minus", e.position)
			if g.mode == "photo":
				g.photo_distance = clampf(g.photo_distance + (-.9 if up else .9), 4., 19.)
			if g.mode == "credits":
				scroll = maxf(0., scroll + (-74. if up else 74.))
				queue_redraw()
		return
	if e is InputEventScreenTouch:
		if e.canceled:
			touches.erase(e.index)
		elif e.pressed:
			touches[e.index] = {
				"key": lookup(e.position), "start": e.position, "point": e.position, "moved": false
			}
			if touches.size() == 2:
				var points = touches.values()
				pinch_distance = points[0].point.distance_to(points[1].point)
		elif touches.has(e.index):
			var t = touches[e.index]
			touches.erase(e.index)
			if t.key in HOLD or t.key == "look":
				return
			if t.key == lookup(e.position) and not t.moved:
				if t.key in MAP or t.key.begins_with("poi"):
					atlas.command(t.key, e.position)
				else:
					g.action(t.key)
		queue_redraw()
	if e is InputEventScreenDrag and touches.has(e.index):
		var t = touches[e.index]
		t.point = e.position
		if e.position.distance_to(t.start) > 11:
			t.moved = true
		if touches.size() == 2 and g.mode in ["atlas", "photo"]:
			var pair = touches.values()
			pair[0].moved = true
			pair[1].moved = true
			var span = pair[0].point.distance_to(pair[1].point)
			if pinch_distance >= 24. and span >= 24.:
				if g.mode == "photo":
					g.photo_distance = clampf(g.photo_distance * pinch_distance / span, 4., 19.)
				else:
					atlas.zoom = clampf(atlas.zoom * span / pinch_distance, 1., 5.6)
					queue_redraw()
			pinch_distance = span
			return
		if t.key == "shutter" and t.moved:
			g.orbit -= e.relative.x * .0067
			g.photo_height = clampf(g.photo_height + e.relative.y * .0043, .04, 1.14)
		if t.key == "map" and t.moved:
			atlas.pan(e.relative)
		if t.key == "look" and t.moved:
			g.orbit -= e.relative.x * .0064
			g.orbit_time = 1.35
		if t.key in HOLD:
			_drag_hold(e.index, t)
		if g.mode == "credits":
			scroll = maxf(0., scroll - e.relative.y)
			queue_redraw()


func text_at(s: String, p: Vector2, px: int, col: Color = WHITE, outline: int = 0):
	var width = FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var base = (p + Vector2(-width * .5, (FONT.get_ascent(px) - FONT.get_descent(px)) * .5)).round()
	if outline > 0:
		draw_string_outline(
			FONT, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Color("051529b9")
		)
	draw_string(FONT, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func box(r: Rect2, fill: Color, border: Color = Color.TRANSPARENT, rad: int = 15, lw: int = 2):
	var id = hash([fill, border, rad, lw])
	if not styles.has(id):
		var style = StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(lw if border.a > 0 else 0)
		style.set_corner_radius_all(rad)
		style.corner_detail = 9
		styles[id] = style
	draw_style_box(styles[id], r)


func button(key: String, r: Rect2, label: String, accent: bool = false, px: int = 22):
	hit(key, r)
	var active = held(key)
	box(
		r,
		TEAL if accent else (Color("276178") if active else Color("19354be8")),
		WHITE if active else (Color("88ffe5") if accent else Color("8bc5dd48")),
		13
	)
	text_at(label, r.get_center(), px, INK if accent else WHITE)


func _draw():
	if not g:
		return
	regions.clear()
	match g.mode:
		"drive":
			_dash()
		"atlas":
			atlas.render()
		"pause":
			_pause()
		"choose":
			_choose()
		"result":
			_result()
		"credits":
			_credits()
		"photo":
			hit("shutter", Rect2(Vector2.ZERO, size))
			if g.show_camera_bar:
				button("sky", Rect2(margin, 31, 149, 63), "落日" if g.warm else "晴空")
				button("drive", Rect2(size.x - margin - 149, 31, 149, 63), "继续驾驶", true)
				_toast("拖动环顾  ·  双指缩放  ·  轻触隐藏界面", size.y - 54.)


func _circle_button(key: String, p: Vector2):
	hit(key, Rect2(p - Vector2.ONE * 34, Vector2.ONE * 68))
	draw_circle(p, 31., TEAL if held(key) else GLASS, true, -1., true)
	draw_arc(p, 31., 0., TAU, 44, Color("ffffff65"), 1.6, true)
	var c = INK if held(key) else WHITE
	match key:
		"camera":
			box(Rect2(p - Vector2(15, 10), Vector2(30, 22)), c, Color.TRANSPARENT, 4)
			draw_rect(Rect2(p - Vector2(7, 14), Vector2(14, 7)), c)
			draw_circle(p, 8., INK)
			draw_circle(p, 5., c)
		"reset":
			draw_arc(p, 13., -PI * .62, PI * 1.07, 27, c, 4.7, true)
			draw_colored_polygon(
				PackedVector2Array(
					[p + Vector2(-21, -9), p + Vector2(-6, -9), p + Vector2(-13, 2)]
				),
				c
			)
		"pause":
			for s in [-1, 1]:
				box(Rect2(p + Vector2(6 * s - 3, -11), Vector2(7, 23)), c, Color.TRANSPARENT, 2)


func _dash():
	var w = size.x
	var h = size.y
	var d = g.drive
	var e = g.events
	var mid = Vector2(margin + 92, 117)
	atlas.mini(mid, 84)
	box(Rect2(mid + Vector2(-81, 75), Vector2(162, 40)), GLASS, Color("69ebff64"), 18)
	text_at(Island.DISTRICT_NAMES[g.district], mid + Vector2(0, 95), 20, WHITE)
	var corner = w - margin - 32
	_circle_button("pause", Vector2(corner, 61))
	_circle_button("reset", Vector2(corner - 77, 61))
	_circle_button("camera", Vector2(corner - 154, 61))
	if not e.active():
		var r = Rect2(corner - 329, 30, 127, 61)
		hit("choose", r)
		box(r, GLASS, Color("ffdd7899"), 16)
		var m = r.position + Vector2(28, 27)
		draw_line(m + Vector2(-8, 16), m + Vector2(-8, -10), SUN, 2.8)
		for x in 4:
			for y in 3:
				if (x + y) % 2 == 0:
					draw_rect(Rect2(m + Vector2(5 * x - 8, 5 * y - 9), Vector2(5, 5)), SUN)
		text_at("计时赛", r.get_center() + Vector2(17, 0), 20, SUN)
	if d.boosting:
		_rush()
	if e.active():
		_race_status()
	elif not g.nav.path.is_empty():
		_direction(g.nav.aim, g.nav.remaining, g.nav.caption)
	if g.message_timer > 0 and e.countdown <= 0.:
		_toast(g.message, 173. if (e.active() or not g.nav.path.is_empty()) else 103.)
	elif g.intro and not e.active() and g.nav.path.is_empty():
		_toast("按住油门出发  ·  右滑同时右转" if g.split_steering else "按住油门出发  ·  点左上角地图探索", 63.)
	_controls()
	_speed(Vector2(w * .5, h - 54))
	if e.countdown > 0:
		var countdown = mini(3, ceili(e.countdown))
		text_at(str(countdown), Vector2(w * .5, h * .355), 98, SUN, 10)
	elif e.active() and e.elapsed < .74:
		text_at("出发", Vector2(w * .5, h * .355), 62, TEAL, 6)


func _toast(label: String, y: float):
	var width = FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 54
	box(
		Rect2((size.x - width) * .5, y - 23, width, 46), Color("081c30c9"), Color("ffffff42"), 23, 1
	)
	text_at(label, Vector2(size.x * .5, y), 20)


# 热区和图形共用同一套坐标，左右两组以屏幕安全边距对齐。
func control_rects(view: Vector2) -> Dictionary:
	if g.split_steering:
		var pad = Vector2(152, 152)
		var step = Vector2(pad.x, 0)
		var left = Vector2(margin, view.y - pad.y - 33)
		var right = Vector2(view.x - margin - pad.x, left.y)
		return {
			"left": Rect2(left, pad),
			"brake": Rect2(left + step, pad),
			"gas": Rect2(right - step, pad),
			"right": Rect2(right, pad),
			"boost": Rect2(right - step + Vector2(17, -132), Vector2(118, 118)),
		}
	var arrows = Vector2(margin + 8, view.y - 164)
	var gas = Vector2(view.x - margin - 132, view.y - 209)
	return {
		"left": Rect2(arrows, Vector2(123, 123)).grow(7),
		"right": Rect2(arrows + Vector2(140, 0), Vector2(123, 123)).grow(7),
		"gas": Rect2(gas, Vector2(124, 168)).grow(8),
		"brake": Rect2(gas + Vector2(-137, 43), Vector2(118, 125)).grow(8),
		"boost": Rect2(gas + Vector2(-132, -91), Vector2(118, 118)),
	}


func _controls():
	var pads = control_rects(size)
	for key in pads:
		var r = pads[key]
		hit(key, r)
		match key:
			"left", "right":
				_arrow(key, r.grow(-8 if g.split_steering else -7))
			"gas", "brake":
				_pedal(key, r.grow(-8))
			"boost":
				_boost(r.get_center())


func _arrow(key: String, r: Rect2):
	var c = r.get_center()
	var on = held(key)
	box(r, Color("27f0cdde") if on else Color("061b32a3"), TEAL if on else Color("ffffffa6"), 31, 3)
	var side = -1 if key == "left" else 1
	for j in 2:
		var q = c + Vector2((j - .5) * 21., 0)
		draw_polyline(
			PackedVector2Array(
				[
					q + Vector2(-side * 10, -22),
					q + Vector2(side * 10, 0),
					q + Vector2(-side * 10, 22)
				]
			),
			INK if on else WHITE,
			8.5,
			true
		)


func _pedal(key: String, r: Rect2):
	var gas = key == "gas"
	var on = held(key)
	var c = TEAL if gas else Color("ff776b")
	box(
		r,
		c if on else (Color("072c34c9") if gas else Color("2d1929ad")),
		c if not on else WHITE,
		30,
		3
	)
	var p = r.get_center() - Vector2(0, 18)
	if gas:
		var length = 56. if g.split_steering else 70.
		for j in range(-2, 3):
			box(
				Rect2(p + Vector2(j * 12 - 3.5, -length * .5), Vector2(7, length)),
				INK if on else c,
				Color.TRANSPARENT,
				4
			)
	else:
		for j in range(-1, 2):
			box(
				Rect2(p + Vector2(-31, j * 13 - 3.5), Vector2(62, 7.)),
				INK if on else c,
				Color.TRANSPARENT,
				4
			)
	text_at(
		"油门" if gas else "刹车 / 倒车",
		r.end - Vector2(r.size.x * .5, 28),
		22 if gas else 17,
		INK if on else WHITE
	)


func _boost(c: Vector2):
	draw_circle(c, 49., SUN if g.drive.boosting else GLASS, true, -1, true)
	draw_arc(c, 47., -PI * .5, -PI * .5 + TAU * g.drive.nitro, 54, SUN, 5., true)
	var v = PackedVector2Array(
		[
			Vector2(5, -29),
			Vector2(-20, 4),
			Vector2(-3, 4),
			Vector2(-8, 29),
			Vector2(21, -8),
			Vector2(3, -8)
		]
	)
	for j in v.size():
		v[j] += c
	draw_colored_polygon(v, INK if g.drive.boosting else SUN)


func _speed(p: Vector2):
	var speed = absf(g.drive.speed)
	var gear = (
		"R"
		if g.drive.speed < -.35
		else ("N" if speed < .36 else str(mini(6, int(speed / 10.5) + 1)))
	)
	var c = TEAL if not g.drive.boosting else SUN
	box(Rect2(p - Vector2(121, 36), Vector2(242, 76)), Color("071526bf"), Color("c6eeff40"), 21, 1)
	box(Rect2(p - Vector2(101, 18), Vector2(34, 32)), c, Color.TRANSPARENT, 8)
	text_at(gear, p - Vector2(84, 2), 21, INK)
	text_at(str(roundi(speed * 3.6)), p - Vector2(9, 5), 46, WHITE)
	text_at("KM/H", p + Vector2(71, 5), 16, MUTED)
	draw_line(p + Vector2(-99, 24), p + Vector2(99, 24), Color("ffffff36"), 4.)
	if speed > .1:
		draw_line(p + Vector2(-99, 24), p + Vector2(-99 + 198 * speed / 68., 24), c, 4.)


func _rush():
	for i in 35:
		var ang = TAU * float(i) / 35.
		var d = Vector2.from_angle(ang) * size
		var length = .38 + fposmod(g.events.clock * .94 + i * .24, .25)
		draw_line(
			size * .5 + d * length, size * .5 + d * (length + .103), Color("e4fff943"), 2., true
		)


static func stamp(time: float) -> String:
	var ticks = int(round(time * 100))
	return "%02d:%02d.%02d" % [ticks / 6000, (ticks / 100) % 60, ticks % 100]


func _direction(target: Vector2, meters: float, label: String):
	var m = Vector2(size.x * .5 - 40., 59.)
	box(Rect2(m - Vector2(141, 36), Vector2(282, 72)), GLASS, Color("37f2cf95"), 19)
	var arrow = m + Vector2(-103, 0)
	var points = PackedVector2Array(
		[
			Vector2(0, -24),
			Vector2(18, 0),
			Vector2(7, 0),
			Vector2(7, 19),
			Vector2(-7, 19),
			Vector2(-7, 0),
			Vector2(-18, 0)
		]
	)
	var a = g.drive.forward().angle_to(target - g.drive.pos)
	for i in points.size():
		points[i] = points[i].rotated(a) + arrow
	draw_colored_polygon(points, TEAL)
	text_at(label, m + Vector2(25, -14), 17, MUTED)
	text_at(
		"%.2f km" % (meters / 1000.) if meters > 999 else "%d m" % roundi(meters),
		m + Vector2(25, 12),
		26,
		WHITE
	)


func _race_status():
	var e = g.events
	_direction(
		e.target,
		g.drive.pos.distance_to(e.target),
		"检查点   %02d / %02d" % [e.checkpoint + 1, e.route.gates.size()]
	)
	var p = Vector2(size.x * .5 - 40, 121)
	box(Rect2(p - Vector2(123, 22), Vector2(246, 44)), GLASS, Color("7affdd48"), 15)
	text_at(stamp(e.elapsed), p, 24, SUN)


func _sheet(width: float, height: float):
	draw_rect(Rect2(Vector2.ZERO, size), Color("0716288e"))
	var p = (size - Vector2(width, height)) * .5
	box(Rect2(p, Vector2(width, height)), Color("0a1d32f6"), Color("8eddf95c"), 26)
	return p


func _pause():
	var o = _sheet(846, 626)
	text_at("逐风海岸", o + Vector2(148, 63), 40, WHITE)
	text_at("C O A S T   R U S H", o + Vector2(149, 107), 17, TEAL)
	text_at("已暂停", o + Vector2(681, 55), 26, MUTED)
	text_at("已行驶  %.2f km" % (g.drive.odometer / 1000.), o + Vector2(681, 101), 20, TEAL)
	draw_line(o + Vector2(43, 143), o + Vector2(803, 143), Color("b2dff331"), 2.)
	var race = g.events.active()
	var keys = [
		"drive",
		"atlas",
		"retry" if race else "choose",
		"free" if race else "photo",
		"credits",
		"quit"
	]
	var labels = [
		"继续驾驶", "探索地图", "重新比赛" if race else "计时挑战", "结束比赛" if race else "观景模式", "制作与许可", "退出游戏"
	]
	for i in keys.size():
		button(
			keys[i], Rect2(o + Vector2(46, 167 + i * 71), Vector2(298, 58)), labels[i], i == 0, 22
		)
	text_at("车身颜色", o + Vector2(454, 188), 21, WHITE)
	text_at(
		"%d / %d  闪电徽章" % [g.events.found_count(), g.events.medals.size()],
		o + Vector2(700, 188),
		17,
		SUN
	)
	for i in Coupe.PAINT.size():
		var mid = o + Vector2(439 + 76 * i, 246)
		hit("paint" + str(i), Rect2(mid - Vector2.ONE * 31., Vector2.ONE * 62.))
		draw_circle(mid, 23., Coupe.PAINT[i], true, -1., true)
		if g.paint == i:
			draw_arc(mid, 29., 0, TAU, 32, WHITE, 3., true)
		if i == 4 and g.events.found_count() < g.events.medals.size():
			draw_circle(mid, 9., INK, false, 4)
			box(Rect2(mid + Vector2(-12, -1), Vector2(24, 16)), INK, Color.TRANSPARENT, 3)
	text_at("集齐徽章解锁极光紫", o + Vector2(580, 303), 17, MUTED)
	button(
		"audio",
		Rect2(o + Vector2(404, 338), Vector2(178, 61)),
		"音效  " + ("开" if g.audio.enabled else "关"),
		false,
		20
	)
	button(
		"assist",
		Rect2(o + Vector2(596, 338), Vector2(197, 61)),
		"转向辅助  " + ("开" if g.drive.assistance else "关"),
		false,
		20
	)
	button(
		"sky", Rect2(o + Vector2(404, 410), Vector2(178, 61)), "落日" if g.warm else "晴空", false, 20
	)
	button(
		"quality",
		Rect2(o + Vector2(596, 410), Vector2(197, 61)),
		"画质  " + ("精细" if g.high_quality else "流畅"),
		false,
		20
	)
	button(
		"steering",
		Rect2(o + Vector2(404, 482), Vector2(389, 58)),
		"转向键  " + ("左右分开" if g.split_steering else "左侧并排") + "   ·   点按切换",
		false,
		20
	)
	var tip = "按住油门右滑可右转，滑回直行" if g.split_steering else "左手滑动转向，右手控制油门和刹车"
	text_at(tip, o + Vector2(598, 563), 18, WHITE)
	text_at(
		"按住刹车左滑可左转，停稳后长按倒车" if g.split_steering else "转弯时刹车可漂移，停稳后长按倒车",
		o + Vector2(598, 590),
		17,
		MUTED
	)


func _choose():
	var o = _sheet(850, 656)
	text_at("计时挑战", o + Vector2(149, 65), 36, WHITE)
	button("back", Rect2(o + Vector2(681, 35), Vector2(122, 59)), "返回")
	text_at("沿绿色箭头依次过门，挑战红车和自己的最佳成绩", o + Vector2(425, 127), 20, MUTED)
	for i in Island.ROUTE_NAMES.size():
		var a = o + Vector2(48, 163 + 87 * i)
		var r = g.island.routes[i]
		var best = g.events.best[i]
		box(Rect2(a, Vector2(754, 78)), Color("18354d"), Color("42738b"), 15, 1)
		text_at("0" + str(i + 1), a + Vector2(47, 38), 31, SUN)
		text_at(Island.ROUTE_NAMES[i], a + Vector2(172, 24), 24, WHITE)
		text_at(
			"%.2f km   ·   %d 个检查点" % [r.length / 1000., r.gates.size()],
			a + Vector2(192, 54),
			16,
			MUTED
		)
		text_at("个人最佳", a + Vector2(454, 20), 17, MUTED)
		text_at(stamp(best) if best > 0. else "--:--.--", a + Vector2(454, 51), 22, WHITE)
		button("race" + str(i), Rect2(a + Vector2(586, 8), Vector2(149, 62)), "出发", true, 22)
	text_at("比赛中复位加罚 3 秒", o + Vector2(425, 618), 17, MUTED)


func _result():
	var o = _sheet(703, 492)
	var e = g.events
	text_at("赛段完成" if not e.result_won else "率先冲线", o + Vector2(351, 73), 41, SUN)
	text_at(Island.ROUTE_NAMES[e.route_id], o + Vector2(351, 135), 23, MUTED)
	text_at(stamp(e.elapsed), o + Vector2(351, 210), 60, WHITE)
	text_at(
		"刷新个人最佳" if e.new_record else "个人最佳  " + stamp(e.best[e.route_id]),
		o + Vector2(351, 281),
		22,
		TEAL
	)
	text_at("复位罚时  %d 秒" % int(e.timer_penalty), o + Vector2(351, 326), 18, MUTED)
	button("free", Rect2(o + Vector2(58, 382), Vector2(280, 70)), "自由驾驶")
	button("retry", Rect2(o + Vector2(365, 382), Vector2(280, 70)), "再来一局", true)


func _credits():
	draw_rect(Rect2(Vector2.ZERO, size), Color("081b2dfc"))
	var lines = [
		"逐风海岸    /    COAST RUSH    " + ProjectSettings.get_setting("application/config/version"),
		"Mistral GT  ·  Blender 5.2  ·  Godot Engine 4.8",
		"场景贴图  ·  图像生成与 Poly Haven (CC0)",
		""
	]
	for para in legal.split("\n"):
		var line = ""
		for word in para.split(" "):
			if line.length() + word.length() > 97:
				lines.append(line)
				line = ""
			line += word + " "
		lines.append(line)
	scroll = clampf(scroll, 0, maxf(0., lines.size() * 28. - size.y + 180))
	for i in lines.size():
		var y = 138. + i * 28. - scroll
		if y < 113 or y > size.y - 12:
			continue
		draw_string(
			FONT,
			Vector2(margin + 35, y),
			lines[i],
			HORIZONTAL_ALIGNMENT_LEFT,
			size.x - margin * 2 - 60,
			17,
			MUTED
		)
	text_at("制作与许可  ·  滑动阅读", Vector2(margin + 192, 52), 24, TEAL)
	button("back", Rect2(size.x - margin - 151, 23, 148, 60), "返回")
