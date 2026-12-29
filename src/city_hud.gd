extends RefCounted
const Places = preload("res://src/city_places.gd")
const Cards = preload("res://src/postcards.gd")
const PANEL = Color("071c31f5")
const RIM = Color("a5eaff44")


# 仅在车停稳且没有技巧反馈时展示休闲入口。
static func driving(ui):
	var g = ui.g
	if absf(g.drive.speed) >= .6 or g.skills.notice_time > 0. or g.skills.remaining > 0.:
		return
	var rect = Rect2(ui.margin + 8., 234, 160, 53)
	ui.hit("city", rect)
	ui.box(rect, ui.TEAL if ui.held("city") else PANEL, ui.TEAL, 16)
	var c = ui.INK if ui.held("city") else ui.TEAL
	var p = rect.get_center()
	var envelope = Rect2(p - Vector2(64, 10), Vector2(28, 20))
	ui.box(envelope, Color.TRANSPARENT, c, 4)
	ui.draw_polyline(
		PackedVector2Array(
			[envelope.position, p - Vector2(50, -1), Vector2(envelope.end.x, envelope.position.y)]
		),
		c,
		2.,
		true
	)
	ui.text_at("城市漫游", p + Vector2(18, 0), 20, c)


# 使用现有绘图和触控体系显示手册、步行或交谈界面。
static func render(ui):
	match ui.g.mode:
		"city":
			_book(ui)
		"walk":
			_walking(ui)
		"talk":
			_talk(ui)


# 以三张当地风景卡介绍居民和收集进度。
static func _book(ui):
	var life = ui.g.life
	ui.draw_rect(Rect2(Vector2.ZERO, ui.size), Color("04111ecd"))
	var o = (ui.size - Vector2(1040, 648)) * .5
	ui.box(Rect2(o, Vector2(1040, 648)), PANEL, RIM, 28, 1)
	ui.text_at("城市漫游", o + Vector2(113, 56), 36)
	ui.text_at("明信片   %d / 6" % life.collected(), o + Vector2(311, 61), 21, ui.TEAL)
	ui.text_at("礼让 %d 次" % ui.g.patrol.courtesy, o + Vector2(527, 61), 20, ui.MUTED)
	ui.button("city_post", Rect2(o + Vector2(634, 29), Vector2(220, 58)), "去老街交警岗", true, 21)
	ui.button("back", Rect2(o + Vector2(883, 29), Vector2(121, 58)), "返回")
	for i in Places.POS.size():
		_stop(ui, o + Vector2(34 + i * 328, 113), i)
	if life.exit_pos.is_finite():
		ui.button("city_exit", Rect2(o + Vector2(36, 554), Vector2(245, 64)), "就在这里下车", true)
		ui.text_at("慢慢逛，和居民聊聊天。每个人都准备了两张明信片。", o + Vector2(653, 584), 21, ui.MUTED)
	else:
		ui.text_at("选一个地方，和当地人聊聊天。不同的回答会收到不同的明信片。", o + Vector2(520, 584), 21, ui.MUTED)


# 展示一个居民的两种纪念图案和直接到访或开车前往的入口。
static func _stop(ui, top: Vector2, i: int):
	var life = ui.g.life
	var accent = Places.COLOR[i]
	ui.box(Rect2(top, Vector2(316, 418)), Color("142f46"), RIM, 20, 1)
	var n = Places.card(i, 0)
	Cards.draw(
		ui,
		top + Vector2(12, 12),
		i,
		life.has_card(n + 1) and (not life.has_card(n) or life.alternate[i])
	)
	ui.text_at(Places.NAMES[i], top + Vector2(158, 195), 27)
	ui.text_at(Places.ROLES[i] + "   /   " + Places.HOSTS[i], top + Vector2(158, 232), 19, accent)
	for k in 2:
		var have = life.has_card(n + k)
		var p = top + Vector2(86 + k * 144, 280)
		var col = accent if have else ui.MUTED
		if have:
			ui.hit("city_card%d" % (n + k), Rect2(p - Vector2(69, 27), Vector2(138, 54)))
		ui.box(Rect2(p - Vector2(67, 19), Vector2(134, 38)), Color("0a2136"), Color.TRANSPARENT, 9)
		ui.text_at(("● " if have else "· ") + Places.TITLES[n + k], p, 16, col)
	ui.button("city_route%d" % i, Rect2(top + Vector2(14, 332), Vector2(105, 66)), "导航", false, 21)
	ui.button(
		"city_visit%d" % i,
		Rect2(top + Vector2(128, 332), Vector2(174, 66)),
		Places.INVITE[i],
		true,
		21
	)


# 步行时区分左侧移动和右侧环视，底部保留和近处居民交流的操作。
static func _walking(ui):
	var life = ui.g.life
	var w = ui.size.x
	var h = ui.size.y
	ui.hit("stride", Rect2(0, 0, w * .5, h))
	ui.hit("pan_walk", Rect2(w * .5, 0, w * .5, h))
	ui.button("city", Rect2(ui.margin, 28, 182, 60), "漫游手册")
	ui.button("city_car", Rect2(w - ui.margin - 178, 28, 178, 60), "回到车上", true)
	var available = life.can_talk()
	var place = life.nearby if available else Places.nearest(life.walk.pos)
	_marker(ui, place, available)
	_stick(ui)
	var tip = "左侧滑动走路  ·  右侧拖动环视" if ui.g.steering.mobile else "WASD 走路  ·  拖动右侧环视  ·  E 交谈"
	if life.walk.blocked:
		tip = "前方无法通行  ·  换个方向试试"
	if life.walk.steps < 10. or life.walk.blocked:
		ui._toast(tip, h - 54.)
	var q = Vector2(w - ui.margin - 210, h - 132)
	if available:
		ui.button("city_talk", Rect2(q, Vector2(208, 79)), "和%s聊天" % Places.HOSTS[place], true, 23)
		q.y -= 80.
	ui.button("city_wave", Rect2(q + Vector2(36, 1), Vector2(172, 65)), "打招呼", false, 21)


# 视线内标出人物位置，不在视线内时提示距离和相对方向。
static func _marker(ui, i: int, available: bool):
	var life = ui.g.life
	var delta = Places.POS[i] - life.walk.pos
	var head = life.stands[i].global_position + Vector3.UP * 2.14
	var camera = ui.g.camera
	var label = Places.HOSTS[i] + "  ·  " + Places.ROLES[i]
	var p = Vector2(ui.size.x * .5, 56.)
	var anchored = false
	if not camera.is_position_behind(head) and delta.length() < 26.:
		var q = camera.unproject_position(head) - Vector2(0, 30)
		if Rect2(ui.margin + 122, 123, ui.size.x - ui.margin * 2 - 244, ui.size.y - 356).has_point(
			q
		):
			p = q
			anchored = true
	if not anchored:
		var turn = Vector2.UP.rotated(life.walk.yaw).angle_to(delta)
		var side = "前方" if absf(turn) < .35 else ("右侧" if turn > 0. else "左侧")
		label = "%s  ·  %s %d m" % [Places.HOSTS[i], side, roundi(delta.length())]
	var rect = Rect2(p - Vector2(109, 24), Vector2(218, 48))
	ui.box(rect, PANEL, Places.COLOR[i], 22, 2)
	if available:
		ui.hit("city_name", rect)
	ui.text_at(label, p, 19, Places.COLOR[i])
	if anchored:
		var tri = PackedVector2Array([p + Vector2(-8, 24), p + Vector2(8, 24), p + Vector2(0, 34)])
		ui.draw_colored_polygon(tri, Places.COLOR[i])


# 触点按下后就地显示摇杆，松手即回正。
static func _stick(ui):
	var base = Vector2(ui.margin + 122., ui.size.y - 133.)
	var tip = base
	for t in ui.touches.values():
		if t.key == "stride":
			base = t.start
			tip = base + (t.point - t.start).limit_length(55.)
			break
	ui.draw_circle(base, 76., Color("071c3170"), true, -1., true)
	ui.draw_circle(base, 74., Color("ffffff89"), false, 2., true)
	ui.draw_circle(tip, 30., Color("ffffffad"), true, -1., true)
	ui.draw_circle(tip, 26., ui.TEAL if base != tip else Color("0c3654ce"), true, -1., true)


# 对话面板位于画面下方，先给两个回答，再将对应明信片收入手册。
static func _talk(ui):
	var life = ui.g.life
	var i = life.place
	var done = life.option >= 0
	var index = Places.card(i, life.option)
	var o = Vector2(ui.size.x * .5 - 488., ui.size.y - 223.)
	var accent = Places.COLOR[i]
	if not done:
		ui.button("back", Rect2(ui.size.x - ui.margin - 139, 28, 139, 57), "离开")
	ui.box(Rect2(o, Vector2(976, 195)), PANEL, RIM, 25, 1)
	ui.text_at(Places.HOSTS[i] + "   /   " + Places.ROLES[i], o + Vector2(128, 33), 21, accent)
	if not done:
		ui.text_at(Places.QUESTIONS[i], o + Vector2(488, 76), 25)
		for j in 2:
			var r = Rect2(o + Vector2(32 + 464 * j, 115), Vector2(447, 60))
			ui.button("city_reply%d" % j, r, Places.CHOICES[i][j], false, 21)
	else:
		Cards.draw(ui, o + Vector2(663, 20), i, life.option == 1)
		var prefix = "收到明信片" if life.new_card else "已收藏"
		ui.text_at(prefix + "  ·  " + Places.TITLES[index], o + Vector2(454, 34), 20, ui.TEAL)
		ui.text_at(Places.REPLIES[index], o + Vector2(332, 82), 21)
		ui.button("back", Rect2(o + Vector2(35, 119), Vector2(270, 56)), "继续散步")
		ui.button("city", Rect2(o + Vector2(324, 119), Vector2(290, 56)), "查看手册", true, 20)
