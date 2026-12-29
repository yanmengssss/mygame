extends RefCounted
## 竞技赛沿用原驾驶仪表，只在喇叭位置接收额外的攻防操作。
const PLATE := Color("081b30ef")
const RIM := Color("c1e6ff66")
const ALERT := Color("ff5053")
const EMPTY := Color("557087")


# 屏幕上只保留一条即时消息，反击机会优先于上一回合交锋结果。
static func render(ui):
	var e = ui.g.events
	var a = e.arena
	if a.respawn_left <= 0.:
		_edges(ui, a)
	_position(ui, a)
	var p = _button(ui, a)
	if a.respawn_left > 0.:
		ui.text_at("原地罚停  %d" % ceili(a.respawn_left), ui.size * Vector2(.5, .35), 43, ui.SUN, 6)
		return
	if e.countdown > 0. or e.elapsed < .74:
		_start_light(ui, e.countdown)
	if e.countdown > 0.:
		_tutorial(ui, a, p)
		return
	_tags(ui, a, p)
	if a.warning >= 0:
		_threat(ui, a)
	elif a.flash > 0.:
		_feedback(ui, a)


# 将发车灯放在右侧，完整展示八辆车从俯视到追尾的起步过程。
static func _start_light(ui, countdown: float):
	var p = ui.size * Vector2(.76, .35)
	var go = countdown <= 0.
	var label = "出发" if go else str(mini(3, ceili(countdown)))
	var color = ui.TEAL if go else ui.SUN
	var progress = 1. if go else fmod(minf(countdown, 2.999), 1.)
	ui.draw_circle(p, 61., PLATE, true, -1., true)
	ui.draw_circle(p, 55., RIM, false, 5., true)
	if progress > .001:
		ui.draw_arc(p, 55., -.5 * PI, TAU * progress - .5 * PI, 68, color, 6., true)
	ui.text_at(label, p, 34 if go else 70, color)


# 倒数时在操作键上方说明距离和反击时机，给中央的八车阵列让出空间。
static func _tutorial(ui, a, button: Vector2):
	var p = Vector2(maxf(button.x, ui.margin + 101.), button.y - 114.)
	var key = "" if ui.g.steering.mobile else "按 H "
	var first = "%d 米内%s冲撞" % [int(a.REACH), key]
	ui.box(Rect2(p - Vector2(101, 39), Vector2(202, 78)), PLATE, RIM, 15, 1)
	ui.text_at(first, p - Vector2(0, 15), 19, ui.SUN)
	ui.text_at("红色预警时反击", p + Vector2(0, 14), 18, Color("ff9590"))
	var q = p + Vector2(0, 38)
	ui.draw_colored_polygon(
		PackedVector2Array([q - Vector2(10, 0), q + Vector2(10, 0), q + Vector2(0, 9)]), PLATE
	)


# 在导航左侧对齐名次和护甲，玩家只剩一格护甲时改用警戒色。
static func _position(ui, a):
	var p = Vector2(ui.size.x * .5 - 288., 62.)
	ui.box(Rect2(p - Vector2(72, 41), Vector2(144, 82)), PLATE, RIM, 21, 1)
	ui.text_at("名次", p + Vector2(-37, -11), 16, ui.MUTED)
	ui.text_at(str(a.rank), p + Vector2(5, -13), 38, ui.SUN)
	ui.text_at("/ %d" % a.FIELD_SIZE, p + Vector2(40, -9), 20)
	var c = ui.TEAL if a.armor >= 2 else ALERT
	var q = p + Vector2(-45, 19)
	var shield = PackedVector2Array(
		[
			q + Vector2(-9, -6),
			q + Vector2(0, -9),
			q + Vector2(9, -6),
			q + Vector2(7, 4),
			q + Vector2(0, 10),
			q + Vector2(-7, 4),
			q + Vector2(-9, -6)
		]
	)
	ui.draw_polyline(shield, c, 2.5, true)
	_armor(ui, p + Vector2(14, 20), a.armor, c, 28., 10.)


# 用斜切的三段色块同时表达自己与对手的剩余护甲。
static func _armor(ui, p: Vector2, amount: int, c: Color, pitch: float, height: float):
	var slant = Vector2(height * .24, -height * .5)
	var edge = Vector2((pitch - 4.) * .5, 0.)
	for i in 3:
		var q = p + Vector2((i - 1) * pitch, 0.)
		var shape = PackedVector2Array(
			[q - edge + slant, q + edge + slant, q + edge - slant, q - edge - slant]
		)
		ui.draw_colored_polygon(shape, c if i < amount else EMPTY)


# 把冲撞与反击合并在同一热区，遭遇攻击时以红色时限环取代冷却环。
static func _button(ui, a) -> Vector2:
	var p = Vector2(ui.margin + (228. if ui.g.split_steering else 76.), ui.size.y - 258.)
	if ui.g.steering.active():
		p = Vector2(ui.regions.brake.get_center().x, ui.regions.boost.get_center().y)
	ui.hit("strike", Rect2(p - Vector2.ONE * 59., Vector2.ONE * 118.))
	var counter = a.warning >= 0
	var ready = counter or (a.target >= 0 and a.cooldown <= 0.)
	var color = ALERT if counter else ui.SUN
	var ink = ui.INK if ready else ui.MUTED
	var fill = color if ready else PLATE
	var label = "反击" if counter else "冲撞"
	var fraction = 1.
	if counter:
		fraction = a.warn_left / a.WARN_TIME
	elif a.stun > 0.:
		label = "失控"
	elif a.cooldown > 0.:
		fraction = 1. - a.cooldown / a.COOLDOWN
		label = "%.1f s" % (ceilf(a.cooldown * 10.) * .1)
	if ready:
		var wave = .5 + .5 * sin(ui.g.events.clock * (16. if counter else 7.))
		ui.draw_circle(p, 53. + 6. * wave, Color(color, .26), true, -1., true)
	ui.draw_circle(p, 51., PLATE, true, -1., true)
	ui.draw_circle(p, 43., ui.WHITE if ui.held("strike") else fill, true, -1., true)
	ui.draw_circle(p, 46., RIM, false, 3., true)
	if fraction > 0. and (ready or a.cooldown > 0.):
		ui.draw_arc(p, 47., -.5 * PI, fraction * TAU - .5 * PI, 64, color, 5., true)
	ink = ui.INK if ui.held("strike") else ink
	_impact_icon(ui, p - Vector2(0, 10), ink)
	ui.text_at(label, p + Vector2(0, 19), 18, ink)
	return p


# 两道相向的撞角与碰撞火花组成攻防键的标识。
static func _impact_icon(ui, p: Vector2, ink: Color):
	for side in [-1., 1.]:
		var v = Vector2(side, 0)
		var q = p + v * 6.
		var arm = PackedVector2Array(
			[q + v * 10. - Vector2(0, 11), q, q + v * 10. + Vector2(0, 11)]
		)
		ui.draw_polyline(arm, ink, 5., true)
		ui.draw_line(p + v * 16., p + v * 24., ink, 4., true)
		ui.draw_line(p + Vector2(0, 6) * side, p + Vector2(0, 14) * side, ink, 3., true)


# 优先显示正在交锋的车辆，其余只取近处互不遮挡的两三辆。
static func _tags(ui, a, button: Vector2):
	var g = ui.g
	var start = g.events.elapsed < .74
	var reserved = [ui.regions.atlas, ui.regions.strike, ui.regions.boost]
	if g.car.visible:
		var player = g.camera.unproject_position(g.car.global_position + Vector3.UP * 1.35)
		reserved.append(Rect2(player - Vector2(114, 0), Vector2(228, 222)))
	if start:
		reserved.append(Rect2(ui.size * Vector2(.76, .35) - Vector2(90, 80), Vector2(180, 160)))
	var bounds = Rect2(ui.margin, 171., ui.size.x - 2. * ui.margin, ui.size.y - 381.)
	var cars = []
	for i in a.pack.cars.size():
		var car = a.pack.cars[i]
		var dist = car.pos.distance_to(g.drive.pos)
		if car.finished or not car.node.visible or dist > 37.:
			continue
		cars.append(Vector2(-1. if i == a.target else dist, i))
	cars.sort()
	var limit = 2 if start else 3
	var locked = false
	var bearing = Rect2(button - Vector2(65, 94), Vector2(130, 36))
	for entry in cars:
		var i = int(entry.y)
		var roof = a.pack.cars[i].node.global_position + Vector3.UP * 1.26
		if g.camera.is_position_behind(roof):
			continue
		var p = g.camera.unproject_position(roof) - Vector2(0, 35)
		var box = Rect2(p - Vector2(47, 23), Vector2(94, 58))
		if not bounds.encloses(box) or _covered(box, reserved):
			continue
		if a.target >= 0 and i != a.target and not locked and box.intersects(bearing):
			continue
		_nameplate(ui, a, i, p)
		locked = locked or i == a.target
		reserved.append(box.grow(5.))
		limit -= 1
		if limit == 0:
			break
	if not locked and a.target >= 0 and a.warning < 0 and a.cooldown <= 0.:
		var side = _bearing(ui, a.pack.cars[a.target].pos)
		ui.text_at(side + " · " + a.NAMES[a.target], button - Vector2(0, 76), 18, ui.SUN, 6)


# 禁止名牌压住其他名牌、发车指示或触摸控件。
static func _covered(box: Rect2, reserved: Array) -> bool:
	for other in reserved:
		if box.intersects(other):
			return true
	return false


# 车顶标记使用与攻防键一致的锁定色和反击色。
static func _nameplate(ui, a, i: int, p: Vector2):
	var locked = i == a.target and (a.cooldown <= 0. or i == a.warning)
	var c = ALERT if i == a.warning else (ui.SUN if locked else ui.WHITE)
	var r = Rect2(p - Vector2(38, 22), Vector2(76, 44))
	ui.box(r, PLATE, c if locked else RIM, 10, 2 if locked else 1)
	ui.text_at(a.NAMES[i], p - Vector2(0, 6), 18, c)
	var tint = c if locked else a.pack.COLORS[i].lerp(ui.WHITE, .22)
	_armor(ui, p + Vector2(0, 11), a.health[i], tint, 18., 5.)
	if locked:
		for side in [-1., 1.]:
			var q = p + Vector2(side * 45., 0.)
			ui.draw_line(q - Vector2(0, 10), q + Vector2(0, 10), c, 4., true)
	var tip = p + Vector2(0, 31)
	ui.draw_colored_polygon(
		PackedVector2Array([tip, tip + Vector2(-7, -9), tip + Vector2(7, -9)]), c
	)


# 以实际车头为准指明屏幕外或侧后方的目标。
static func _bearing(ui, pos: Vector2) -> String:
	var delta = pos - ui.g.drive.pos
	var forward = ui.g.drive.forward()
	var side = forward.cross(delta)
	var ahead = forward.dot(delta)
	if absf(side) > absf(ahead) * .65:
		return "右侧" if side > 0. else "左侧"
	return "前方" if ahead > 0. else "后方"


# 预警同时显示来袭方向和反击的剩余时间。
static func _threat(ui, a):
	var p = Vector2(ui.size.x * .5, 142.)
	var from = _bearing(ui, a.pack.cars[a.warning].pos)
	var fraction = a.warn_left / a.WARN_TIME
	var key = "立即反击" if ui.g.steering.mobile else "按 H 反击"
	ui.box(Rect2(p - Vector2(136, 25), Vector2(272, 50)), Color("4c101df5"), ALERT, 12)
	ui.text_at(from + "来袭   ·   " + key, p - Vector2(0, 3), 21)
	var v = Vector2(121. * fraction, 0)
	var q = p + Vector2(0, 19)
	ui.draw_line(q - v, q + v, ALERT, 4., true)


# 命中反馈沿着屏幕外缘快速收束，保留前方路况和车身的可见性。
static func _feedback(ui, a):
	var age = 1. - a.flash / a.FLASH_TIME
	var c = ALERT if a.hurt else (ui.TEAL if a.countered else ui.SUN)
	var p = Vector2(ui.size.x * .5, 142. + 9. * exp(-age * 18.))
	var half = Vector2(118., 22.)
	ui.box(Rect2(p - half, half * 2.), PLATE, c, 13)
	ui.text_at(a.notice, p, 22, c)


# 先绘制边缘闪光，避免短促的动效盖住反击按钮和对手名牌。
static func _edges(ui, a):
	if a.warning >= 0:
		_flares(ui, ALERT, .28 + .12 * sin(a.warn_left / a.WARN_TIME * 19.))
	elif a.flash > 0.:
		var c = ALERT if a.hurt else (ui.TEAL if a.countered else ui.SUN)
		_flares(ui, c, maxf(0., 1. - (1. - a.flash / a.FLASH_TIME) * 2.8))


# 在视口两侧绘制转瞬即逝的短光束，区分来袭、命中和成功反击。
static func _flares(ui, color: Color, power: float):
	if power <= 0.:
		return
	var mid = ui.size * .5
	for sign_x in [-1., 1.]:
		for i in range(-4, 5):
			var edge = Vector2(mid.x * sign_x, mid.y * i * .185)
			var depth = (.16 if i % 2 else .28) * power
			var start = mid + edge
			var end = mid + edge * (1. - depth)
			var width = Vector2(0, 12. * power)
			var points = PackedVector2Array([start - width, start + width, end])
			ui.draw_colored_polygon(points, Color(color, .73 * power))
