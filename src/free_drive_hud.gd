extends RefCounted
## 自由驾驶专用反馈，不占用计时赛和导航指示区。


# 仅在有实际反馈时显示技巧信息或前车的回复。
static func render(ui):
	var g = ui.g
	var horn = g.events.horn
	_horn(ui, horn)
	_intersection(ui, g.patrol)
	if horn.responder != null and horn.responder.visible:
		_reply(ui, horn)
	if g.skills.remaining > 0. or g.skills.notice_time > 0.:
		_chain(ui, g.skills)


# 用喇叭轮廓和声波区分鸣笛与全局音效开关。
static func _trumpet(ui, p: Vector2, col: Color):
	var shape = PackedVector2Array(
		[
			Vector2(-19, -5),
			Vector2(-12, -5),
			Vector2(2, -13),
			Vector2(2, 13),
			Vector2(-12, 5),
			Vector2(-19, 5)
		]
	)
	for i in shape.size():
		shape[i] += p
	ui.draw_colored_polygon(shape, col)
	ui.draw_line(p + Vector2(-14, 3), p + Vector2(-10, 14), col, 5., true)
	for r in [10., 17.]:
		ui.draw_arc(p + Vector2(2, 0), r, -.73, .73, 16, col, 3., true)


# 有可互动前车时点亮按钮，鸣笛后用环形进度表示冷却。
static func _horn(ui, horn):
	var p = Vector2(ui.margin + (228. if ui.g.split_steering else 76.), ui.size.y - 258.)
	if ui.g.steering.active():
		p = Vector2(ui.regions.brake.get_center().x, ui.regions.boost.get_center().y)
	ui.hit("horn", Rect2(p - Vector2.ONE * 49., Vector2.ONE * 98.))
	var down = ui.held("horn") or horn.cooldown > horn.COOLDOWN - .22
	var ready = horn.cooldown <= 0.
	var salute = absf(ui.g.drive.speed) < 1. and ui.g.patrol.street.nearest(ui.g.drive.pos) >= 0
	var accent = ui.TEAL if horn.in_range or salute else ui.WHITE
	var ink = ui.INK if down else (accent if ready else ui.MUTED)
	ui.draw_circle(p, 42., ui.TEAL if down else ui.GLASS, true, -1., true)
	ui.draw_arc(p, 42., 0., TAU, 64, accent if horn.in_range else Color("c1e6ff66"), 2., true)
	if not ready:
		var progress = 1. - horn.cooldown / horn.COOLDOWN
		ui.draw_arc(p, 42., -PI * .5, TAU * progress - PI * .5, 58, ui.TEAL, 4., true)
	_trumpet(ui, p - Vector2(0, 10), ink)
	ui.text_at("鸣笛", p + Vector2(0, 19), 16, ink)


# 将回应气泡锚定在前车上方，并排除视口外和背后的车辆。
static func _reply(ui, horn):
	var camera = ui.g.camera
	var point = horn.responder.global_position + Vector3.UP * 2.35
	if camera.is_position_behind(point):
		return
	var p = camera.unproject_position(point)
	if not Rect2(0, 144, ui.size.x, ui.size.y - 340).grow(-48.).has_point(p):
		return
	var col = ui.TEAL if horn.yielding else ui.SUN
	ui.box(Rect2(p - Vector2(43, 46), Vector2(86, 35)), Color("071c30ec"), col, 12, 1)
	ui.draw_colored_polygon(
		PackedVector2Array([p - Vector2(7, 11), p + Vector2(7, -11), p - Vector2(0, 3)]), col
	)
	ui.text_at("请先行" if horn.yielding else "嘀嘀！", p - Vector2(0, 29), 17, col)


# 把连击剩余时间、当前倍率和实际结算奖励放在同一个区域。
static func _chain(ui, s):
	var active = s.remaining > 0.
	var col = ui.TEAL if active else ui.SUN
	if s.broken:
		col = Color("ff897d")
	var p = Vector2(ui.margin, 250.)
	var w = 222.
	ui.box(Rect2(p, Vector2(w, 91)), Color("06182be3"), Color("badff345"), 16, 1)
	ui.text_at(s.label, p + Vector2(58, 24), 19, col)
	var mult = mini(s.combo, s.MAX_MULTIPLIER)
	var value = "x%d" % mult if active else "%d 连击" % s.combo
	ui.text_at(value, p + Vector2(172, 24), 20, ui.WHITE)
	var detail = "%.1f s" % s.remaining
	if not active:
		detail = "氮气已满" if s.reward < .005 else "氮气 +%d%%" % roundi(s.reward * 100.)
		if s.broken:
			detail = "未结算"
	ui.text_at(str(s.points), p + Vector2(58, 58), 31 if s.points < 10000 else 24, ui.WHITE)
	ui.text_at(detail, p + Vector2(159, 59), 17, ui.MUTED)
	if active:
		var start = p + Vector2(16, 79)
		var length = Vector2(w - 32., 0.)
		ui.draw_line(start, start + length, Color("ffffff33"), 4.)
		ui.draw_line(start, start + length * s.remaining / s.WINDOW, col, 4.)


# 在工具栏下显示本车道灯色、距离和倒计时，文字同步提示色觉受限的玩家。
static func _intersection(ui, patrol):
	if patrol.current < 0 and patrol.timer <= 0.:
		return
	var edge := Vector2(ui.size.x - ui.margin, 111.)
	if patrol.timer > 0.:
		var ink = Color("ff7771") if patrol.attention else ui.TEAL
		ui.box(Rect2(edge - Vector2(288, 0), Vector2(288, 56)), ui.GLASS, ink, 18, 1)
		ui.text_at(patrol.notice, edge + Vector2(-144, 28), 20, ink)
		return
	var idx = patrol.current
	var across = patrol.approach.x != 0.
	var state = patrol.cycle.color_at(idx, across)
	var palette = [Color("ff6c68"), ui.SUN, ui.TEAL]
	var label = ["红灯停车", "黄灯减速", "绿灯通行"][state]
	if patrol.ready_to_go:
		label = "等候放行" if state == 0 else "请起步"
	var p = edge - Vector2(224, 0)
	ui.box(Rect2(p, Vector2(224, 78)), ui.GLASS, Color("a5eaff44"), 17, 1)
	for i in 3:
		var xy = p + Vector2(23., 18. + 21. * i)
		ui.draw_circle(xy, 8., palette[i] if i == state else Color("354554"), true, -1., true)
	ui.text_at(label, p + Vector2(94, 25), 21, palette[state])
	ui.text_at("距线 %d m" % ceili(patrol.distance), p + Vector2(94, 55), 18, ui.MUTED)
	var seconds = patrol.cycle.seconds(idx, across)
	ui.text_at("%ds" % seconds, p + Vector2(182, 39), 26, palette[state])
