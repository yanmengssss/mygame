extends RefCounted
const Island = preload("res://src/island.gd")


# 显示可滑动阅读的开源许可。
static func credits(ui):
	ui.draw_rect(Rect2(Vector2.ZERO, ui.size), Color("081b2dfc"))
	var lines = [
		"逐风海岸    /    COAST RUSH    " + ProjectSettings.get_setting("application/config/version"),
		"Mistral GT  ·  Blender 5.2  ·  Godot Engine 4.8",
		"场景贴图  ·  图像生成与 Poly Haven (CC0)",
		""
	]
	for para in ui.legal.split("\n"):
		var line = ""
		for word in para.split(" "):
			if line.length() + word.length() > 97:
				lines.append(line)
				line = ""
			line += word + " "
		lines.append(line)
	ui.scroll = clampf(ui.scroll, 0, maxf(0., lines.size() * 28. - ui.size.y + 180))
	for i in lines.size():
		var y = 138. + i * 28. - ui.scroll
		if y < 113 or y > ui.size.y - 12:
			continue
		ui.draw_string(
			ui.FONT,
			Vector2(ui.margin + 35, y),
			lines[i],
			HORIZONTAL_ALIGNMENT_LEFT,
			ui.size.x - ui.margin * 2 - 60,
			17,
			ui.MUTED
		)
	ui.text_at("制作与许可  ·  滑动阅读", Vector2(ui.margin + 192, 52), 24, ui.TEAL)
	ui.button("back", Rect2(ui.size.x - ui.margin - 151, 23, 148, 60), "返回")


# 给赛道、手册和结算页提供统一的深色面板。
static func _sheet(ui, w: float, h: float) -> Vector2:
	ui.draw_rect(Rect2(Vector2.ZERO, ui.size), Color("0716289e"))
	var p = (ui.size - Vector2(w, h)) * .5
	ui.box(Rect2(p, Vector2(w, h)), Color("091d31fa"), Color("8eddf94c"), 25, 1)
	return p


# 从真实赛道采样路径，等比例绘制缩略图和出发点。
static func _track(ui, route, center: Vector2, bounds: Vector2):
	var line = PackedVector2Array()
	var extents = Rect2(route.points[0], Vector2.ZERO)
	for i in 101:
		var pt = route.at(route.length * i / 100.)
		extents = extents.expand(pt)
		line.append(pt)
	var scale_xy = bounds / extents.size.max(Vector2.ONE)
	for i in line.size():
		line[i] = center + (line[i] - extents.get_center()) * minf(scale_xy.x, scale_xy.y)
	ui.draw_polyline(line, ui.TEAL, 3., true)
	ui.draw_circle(line[0], 6., ui.INK, true, -1., true)
	ui.draw_circle(line[0], 4., ui.SUN, true, -1., true)


# 赛道列表显示路线形状、个人成绩与可直接点按的整行入口。
static func choose(ui):
	var o = _sheet(ui, 938, 646)
	var battle = ui.competition
	var arena = ui.g.events.arena
	ui.button("trial", Rect2(o + Vector2(35, 30), Vector2(140, 58)), "计时赛", not battle)
	ui.button("competition", Rect2(o + Vector2(183, 30), Vector2(140, 58)), "竞技赛", battle)
	var hint = "沿绿色箭头过门，挑战红车和个人最佳"
	if battle:
		hint = "八车同场   /   首冠解锁曜石黑"
		if arena.wins > 0:
			hint = "八车同场   /   已夺冠 %d 次" % arena.wins
	ui.text_at(hint, o + Vector2(545, 58), 20, ui.SUN if battle else ui.MUTED)
	ui.button("back", Rect2(o + Vector2(773, 30), Vector2(126, 58)), "返回")
	for i in Island.ROUTE_NAMES.size():
		var a = o + Vector2(35, 116 + 94 * i)
		var key = "race" + str(i)
		var r = ui.g.island.routes[i]
		var best = ui.g.events.best[i]
		var row = Rect2(a, Vector2(868, 84))
		ui.box(row, Color("276178") if ui.held(key) else Color("16334c"), Color.TRANSPARENT, 14)
		_track(ui, r, a + Vector2(76, 42), Vector2(95, 54))
		ui.text_at(Island.ROUTE_NAMES[i], a + Vector2(223, 28), 24)
		ui.text_at(
			"%.2f km   ·   %d 个检查点" % [r.length / 1000., r.gates.size()],
			a + Vector2(243, 59),
			17,
			ui.MUTED
		)
		var value = ui.stamp(best) if best > 0. else "--:--.--"
		if battle:
			best = arena.best[i]
			value = "第 %d 名" % best if best > 0 else "未完赛"
		var label = "最佳名次" if battle else "个人最佳"
		ui.text_at(label, a + Vector2(536, 26), 16, ui.MUTED)
		ui.text_at(value, a + Vector2(536, 56), 23, ui.SUN if best > 0. else ui.MUTED)
		var action = "参赛   ›" if battle else "出发   ›"
		ui.button(key, Rect2(a + Vector2(694, 12), Vector2(157, 60)), action, true)
		ui.hit(key, row)
	var tip = "比赛中复位加罚 3 秒   ·   自由驾驶技巧和鸣笛暂时关闭"
	if battle:
		tip = "近身点冲撞   ·   红色预警时反击   ·   破甲减速   ·   复位罚停 3 秒"
	ui.text_at(tip, o + Vector2(469, 609), 18, ui.MUTED)


# 在终点同时显示赛道、胜负、用时与复位罚时。
static func result(ui):
	if ui.g.events.competitive:
		_standings(ui)
		return
	var o = _sheet(ui, 736, 482)
	var e = ui.g.events
	var mid = o + Vector2(368, 0)
	_track(ui, e.route, o + Vector2(134, 107), Vector2(142, 85))
	ui.text_at("率先冲线" if e.result_won else "赛段完成", mid + Vector2(0, 79), 41, ui.SUN)
	ui.text_at(Island.ROUTE_NAMES[e.route_id], mid + Vector2(0, 135), 23, ui.MUTED)
	ui.text_at(ui.stamp(e.elapsed), mid + Vector2(0, 214), 64)
	ui.text_at(
		"刷新个人最佳" if e.new_record else "个人最佳  " + ui.stamp(e.best[e.route_id]),
		mid + Vector2(0, 287),
		22,
		ui.TEAL
	)
	ui.text_at("复位罚时  %d 秒" % int(e.timer_penalty), mid + Vector2(0, 329), 18, ui.MUTED)
	ui.button("free", Rect2(o + Vector2(62, 378), Vector2(294, 68)), "自由驾驶")
	ui.button("retry", Rect2(o + Vector2(380, 378), Vector2(294, 68)), "再来一局", true)


# 竞技赛以名次为主，单独展示本场交锋数据和首胜奖励。
static func _standings(ui):
	var e = ui.g.events
	var a = e.arena
	var o = _sheet(ui, 760, 510)
	var center = o + Vector2(380, 0)
	ui.text_at("竞技赛   /   " + Island.ROUTE_NAMES[e.route_id], center + Vector2(0, 49), 23, ui.MUTED)
	var title = "冠军" if e.result_won else "第 %d 名" % a.rank
	ui.text_at(title, center + Vector2(0, 124), 67, ui.SUN)
	var info = (
		"用时 %s   ·   最佳第 %d 名   ·   累计 %d 冠" % [ui.stamp(e.elapsed), a.best[e.route_id], a.wins]
	)
	ui.text_at(info, center + Vector2(0, 191), 20)
	for i in 3:
		var p = o + Vector2(159 + 221 * i, 275)
		ui.box(
			Rect2(p - Vector2(104, 49), Vector2(208, 98)), Color("17394f"), Color.TRANSPARENT, 15
		)
		ui.text_at(["命中", "反击", "击破护甲"][i], p - Vector2(0, 21), 18, ui.MUTED)
		ui.text_at(str([a.hits, a.counters, a.breaks][i]), p + Vector2(0, 15), 33, ui.TEAL)
	var note = "个人最佳名次已刷新" if e.new_record else "复位罚停  %d 秒" % int(e.timer_penalty)
	if a.first_win:
		note = "首冠奖励   ·   曜石黑已解锁，暂停即可换色"
	elif a.wins == 0:
		note = "夺得冠军，解锁曜石黑车漆"
	ui.text_at(note, center + Vector2(0, 365), 21, ui.SUN)
	ui.button("free", Rect2(o + Vector2(55, 407), Vector2(317, 68)), "自由驾驶")
	ui.button("retry", Rect2(o + Vector2(388, 407), Vector2(317, 68)), "再来一局", true)


# 结合当前转向设置说明操作、连击规则和可见的解锁进度。
static func guide(ui):
	var g = ui.g
	var o = _sheet(ui, 940, 624)
	ui.text_at("驾驶手册", o + Vector2(112, 61), 36)
	var battle = g.events.competitive
	ui.text_at("竞技赛" if battle else "自由驾驶", o + Vector2(276, 67), 20, ui.TEAL)
	ui.button("back", Rect2(o + Vector2(769, 30), Vector2(130, 59)), "返回")
	var controls = "油门向右滑可加速右转，刹车向左滑可带刹左转。" if g.split_steering else "左手滑动转向，右手控制油门和刹车。"
	if g.steering.active():
		controls = "左右倾斜手机转向，暂停时可校准回正。"
	var tips = [
		["起步", controls + "停稳后长按刹车倒车。"],
		["鸣笛", "轻点喇叭或按 H，前车会回鸣让行。停在岗前鸣笛，交警会敬礼。"],
		["路口", "点城市漫游去交警岗。红灯线前停稳，等绿灯通行可补充 15% 氮气。"],
		["高速", "在铺装路上依次达到 120、160、200 km/h，每档保持 1.5 秒。"],
		["漂移", "在铺装路上加速入弯，转向时短按刹车，持续漂移 0.2 秒。"],
		["超车", "在铺装路上从近处超过同向车，留出车距，避免擦碰。"],
		["连击", "4 秒内接上下一招，单招最高 5 倍。撞车会中断，复位或传送会清空。"],
		["结算", "4 秒内没有新动作就自动结算，最多补充 40% 氮气。"]
	]
	if battle:
		tips = [
			["起步", controls + "依次过门，争取率先冲线。"],
			["冲撞", "起步加速后，靠近对手 8 米内，点冲撞或按 H，打掉一格护甲。"],
			["反击", "红色预警亮起时再点冲撞，反击能打掉两格护甲，冷却中也能用。"],
			["躲避", "利用氮气拉开距离，也可以避开对手的冲撞。"],
			["破甲", "三格护甲耗尽后减速 1.5 秒，仍可转向和刹车，随后恢复护甲。"],
			["氮气", "冲撞命中能补充氮气，反击和击破护甲补充得更多。"],
			["复位", "返回上一道检查门并罚停 3 秒，其他车手继续比赛。"]
		]
	for i in tips.size():
		var p = o + Vector2(80, 130 + i * (54 if battle else 49))
		ui.text_at(tips[i][0], p, 20, ui.TEAL)
		var line = tips[i][1]
		var width = ui.FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		ui.text_at(line, p + Vector2(64 + width * .5, 0), 19)
	ui.box(Rect2(o + Vector2(40, 508), Vector2(860, 79)), Color("19374e"), Color.TRANSPARENT, 15)
	var reward = (
		"薄荷绿已解锁"
		if g.skills.best >= g.Coupe.MINT_SCORE
		else ("单次结算达到 %d 分解锁薄荷绿" % g.Coupe.MINT_SCORE)
	)
	if battle:
		wins_summary(ui, o, g.events.arena.wins)
		return
	ui.text_at(reward, o + Vector2(270, 547), 22, ui.TEAL)
	ui.text_at("技巧最佳   %d 分" % g.skills.best, o + Vector2(724, 547), 22, ui.SUN)


# 说明首冠车漆解锁状态和全部赛道的累计胜场。
static func wins_summary(ui, o: Vector2, wins: int):
	var label = "曜石黑已解锁" if wins > 0 else "首次夺冠解锁曜石黑"
	ui.text_at(label, o + Vector2(270, 547), 22, ui.TEAL)
	ui.text_at("累计 %d 冠" % wins, o + Vector2(720, 547), 22, ui.SUN)
