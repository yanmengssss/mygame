extends RefCounted
## 暂停时保留原地风景，旋转预览只改变相机。
const Coupe = preload("res://src/coupe.gd")
const Island = preload("res://src/island.gd")
const PANEL = Color("081a2df5")
const HAIRLINE = Color("b4d7ee35")
var angle := 0.
var paint_focus := 0
var last_size := Vector2.ZERO


# 每次打开车库时恢复当前车漆说明和可见的预览方向。
func open(g):
	g.steering.calibration_note = ""
	paint_focus = g.paint
	angle = g.camera.preview_angle(g)
	_preview(g)


# 横向拖动以查看车身前后左右的涂装。
func rotate(g, distance: float):
	angle -= distance * .008
	_preview(g)


# 在侧栏与设置面板之间留出预览区域。
func _area(ui) -> Rect2:
	var edge = ui.margin + 316.
	return Rect2(edge, 0., ui.size.x - edge, ui.size.y - 205.)


# 窗口尺寸改变时重新构图。
func _preview(g):
	last_size = g.hud.size
	g.camera.preview(g, angle, _area(g.hud))


# 绘制暂停菜单、车漆和常用设置。
func render(ui):
	if last_size != ui.size:
		_preview(ui.g)
	var view = _area(ui)
	ui.hit("preview", view)
	_sidebar(ui, view.position.x)
	if ui.g.steering.active():
		_calibration(ui)
	var hint = view.get_center()
	hint.y = view.end.y - 29.
	ui.text_at("‹    左右拖动查看车身    ›", hint, 17, ui.WHITE, 5)
	var base = Vector2(view.position.x + 22, view.end.y)
	var width = ui.size.x - base.x - ui.margin
	ui.box(Rect2(base, Vector2(width, 178)), PANEL, HAIRLINE, 22, 1)
	_colors(ui, base, width)
	_options(ui, base, width)


# 在预览区顶部提供校准入口和握姿反馈，避开车身与换色控件。
func _calibration(ui):
	var edge = ui.size.x - ui.margin
	var note = ui.g.steering.calibration_note
	if note.is_empty():
		note = "握稳手机后校准"
	ui.box(Rect2(edge - 372, 28, 372, 64), PANEL, HAIRLINE, 16, 1)
	ui.text_at(note, Vector2(edge - 259, 60), 19)
	ui.button("calibrate", Rect2(edge - 146, 32, 142, 56), "校准回正", true, 20)


# 展示当前位置、自由驾驶纪录与比赛对应的操作。
func _sidebar(ui, edge: float):
	var g = ui.g
	var racing = g.events.active()
	ui.draw_rect(Rect2(0, 0, edge, ui.size.y), PANEL)
	ui.draw_line(Vector2(edge, 0), Vector2(edge, ui.size.y), HAIRLINE, 2.)
	var x = ui.margin + 141.
	var y = (ui.size.y - 720.) * .5
	for i in 3:
		var a = Vector2(x - 127 + i * 15, y + 76)
		ui.draw_line(a, a + Vector2(15, -36), ui.SUN if i == 2 else ui.TEAL, 10., true)
	ui.text_at("逐风海岸", Vector2(x + 34, y + 58), 40)
	var where = (
		Island.ROUTE_NAMES[g.events.route_id] if racing else Island.DISTRICT_NAMES[g.district]
	)
	ui.text_at("已暂停   /   " + where, Vector2(x, y + 114), 19, ui.MUTED)
	var items = [
		["drive", "继续比赛" if racing else "继续驾驶"],
		["atlas", "探索地图"],
		["retry", "重新比赛"] if racing else ["choose", "选择赛事"],
		["free", "结束比赛"] if racing else ["photo", "观景模式"],
		["guide", "驾驶手册"]
	]
	for i in items.size():
		var r = Rect2(x - 141, y + 155 + i * 76, 282, 62)
		var key = items[i][0]
		ui.button(key, r, items[i][1], i == 0, 22)
		var ink = ui.INK if i == 0 else ui.TEAL
		_icon(ui, key, r.get_center() - Vector2(106, 0), ink)
		ui.text_at("›", r.get_center() + Vector2(109, -1), 23, ui.INK if i == 0 else ui.MUTED)
	ui.draw_line(Vector2(x - 140, y + 549), Vector2(x + 140, y + 549), HAIRLINE, 1.)
	for i in 2:
		var p = Vector2(x - 72 + i * 144, y + 574)
		ui.text_at(["累计里程", "技巧最佳"][i], p, 16, ui.MUTED)
		var stat = "%.2f km" % (g.drive.odometer / 1000.) if i == 0 else "%d 分" % g.skills.best
		ui.text_at(stat, p + Vector2(0, 28), 20, ui.TEAL)
	ui.button("credits", Rect2(x - 141, y + 638, 137, 51), "制作与许可", false, 17)
	ui.button("quit", Rect2(x + 5, y + 638, 136, 51), "退出游戏", false, 17)


# 用简洁线图对应继续、地图、赛道、相机和手册。
func _icon(ui, key: String, p: Vector2, c: Color):
	match key:
		"drive":
			ui.draw_colored_polygon(
				PackedVector2Array([p + Vector2(-7, -12), p + Vector2(12, 0), p + Vector2(-7, 12)]),
				c
			)
		"atlas":
			ui.draw_arc(p - Vector2(0, 3), 9., -.56 * PI, 1.56 * PI, 28, c, 2.6, true)
			ui.draw_circle(p - Vector2(0, 3), 3., c)
			ui.draw_line(p + Vector2(-7, 3), p + Vector2(0, 12), c, 2.5, true)
			ui.draw_line(p + Vector2(7, 3), p + Vector2(0, 12), c, 2.5, true)
		"choose", "retry":
			ui.draw_line(p - Vector2(9, 11), p + Vector2(-9, 12), c, 3.)
			for j in 12:
				if (j + j / 4) % 2 == 0:
					ui.draw_rect(
						Rect2(p + Vector2(-8 + 5 * (j % 4), -11 + 5 * (j / 4)), Vector2(5, 5)), c
					)
		"photo":
			ui.box(Rect2(p - Vector2(12, 8), Vector2(24, 18)), Color.TRANSPARENT, c, 4)
			ui.draw_circle(p + Vector2(0, 1), 4.5, c, false, 2., true)
			ui.draw_line(p + Vector2(-5, -10), p + Vector2(5, -10), c, 3.)
		"free":
			ui.draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), c)
		"guide":
			ui.box(Rect2(p - Vector2(10, 12), Vector2(20, 24)), Color.TRANSPARENT, c, 4)
			for j in 2:
				var a = p + Vector2(-5, -5 + 6 * j)
				ui.draw_line(a, a + Vector2(10, 0), c, 2.)


# 锁定色可点按查询解锁条件，只有可用色才更新实车。
func _colors(ui, base: Vector2, width: float):
	var g = ui.g
	var start = base + Vector2(width - 396, 49)
	ui.text_at("MISTRAL GT", base + Vector2(103, 30), 23)
	ui.text_at(Coupe.COLOR_NAMES[g.paint], base + Vector2(233, 30), 18, ui.TEAL)
	var hint = "闪电徽章   %d / %d" % [g.events.found_count(), g.events.medals.size()]
	if not g.Profile.paint_available(g, Coupe.MINT):
		hint += "     绿漆目标   %d 分" % Coupe.MINT_SCORE
	else:
		hint += "     薄荷绿已解锁"
	if not g.Profile.paint_available(g, paint_focus):
		if paint_focus == Coupe.PURPLE:
			hint = "极光紫  ·  集齐 %d 枚闪电徽章解锁" % g.events.medals.size()
		elif paint_focus == Coupe.OBSIDIAN:
			hint = "曜石黑  ·  首次赢得八车竞技赛解锁"
		else:
			hint = "薄荷绿  ·  单次技巧结算达到 %d 分解锁" % Coupe.MINT_SCORE
	ui.text_at(hint, base + Vector2(176, 65), 17, ui.MUTED)
	for i in Coupe.PAINT.size():
		var mid = start + Vector2(i * 55, 0)
		ui.hit("paint" + str(i), Rect2(mid - Vector2(27, 32), Vector2(54, 64)))
		ui.draw_circle(mid, 21., Coupe.PAINT[i], true, -1., true)
		if i == Coupe.OBSIDIAN:
			ui.draw_arc(mid, 21., 0., TAU, 40, ui.SUN, 2., true)
		if i == g.paint:
			ui.draw_arc(mid, 26., 0, TAU, 44, ui.WHITE, 3., true)
		if not g.Profile.paint_available(g, i):
			var ink = ui.SUN if i == Coupe.OBSIDIAN else ui.INK
			ui.draw_circle(mid - Vector2(0, 3), 7., ink, false, 3., true)
			ui.box(Rect2(mid - Vector2(10, 1), Vector2(20, 13)), ink, Color.TRANSPARENT, 3)


# 为每个设置同时提供常驻名称和当前值。
func _options(ui, base: Vector2, width: float):
	var g = ui.g
	var opts = [
		["audio", "音效", "开启" if g.audio.enabled else "关闭"],
		["assist", "转向辅助", "开启" if g.drive.assistance else "关闭"],
		["sky", "光照", "落日" if g.warm else "晴空"],
		["quality", "画质", "精细" if g.high_quality else "流畅"],
		["steering", "转向方式", g.steering.label(g)]
	]
	if OS.get_name() == "Android":
		opts.insert(1, ["haptics", "碰撞振动", "开启" if g.haptics else "关闭"])
	var stride = (width - 32.) / opts.size()
	for i in opts.size():
		var opt = opts[i]
		var r = Rect2(base + Vector2(20 + i * stride, 93), Vector2(stride - 8, 68))
		ui.hit(opt[0], r)
		ui.box(r, Color("276178") if ui.held(opt[0]) else Color("18354d"), Color.TRANSPARENT, 12)
		ui.text_at(opt[1], r.get_center() - Vector2(0, 13), 16, ui.MUTED)
		ui.text_at(opt[2], r.get_center() + Vector2(0, 12), 20, ui.WHITE)
