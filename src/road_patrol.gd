extends Node3D
## 自由驾驶时管理路口判断、礼让记录和交警反馈。
const Cycle = preload("res://src/signal_cycle.gd")
var cycle = Cycle.new()
var scenery = preload("res://src/signal_scene.gd").new()
var street = preload("res://src/crosswalk.gd").new()
var current := -1
var approach := Vector2.ZERO
var distance := INF
var waiting := 0.
var ready_to_go := false
var courtesy := 0
var notice := ""
var attention := false
var timer := 0.
var _last := -1
var _last_time := -100.
var _prior := Vector2.INF


# 在城市行人规划路线前放置灯杆和执勤交警。
func setup(g):
	add_child(scenery)
	scenery.setup(g, cycle.junctions)
	add_child(street)
	street.setup(g, cycle)
	scenery.refresh(cycle)


# 清除停车计时，比赛和传送不会继承上一个路口的等待状态。
func clear():
	current = -1
	waiting = 0.
	ready_to_go = false
	distance = INF
	approach = Vector2.ZERO


# 切换到封闭赛道时保留路口设施，熄灭信号并收起人员。
func switched(g):
	cycle.disabled = g.events.active()
	street.visible = not cycle.disabled and g.mode in ["drive", "walk", "talk", "photo"]
	if cycle.disabled or g.mode == "walk":
		clear()
		timer = 0.
		street.warning = 0.
		street.salute = 0.
	scenery.refresh(cycle)
	if street.visible:
		update(g, 0.)


# 漫游手册直接把玩家送到老街岗前，并留出充足的观察和起步距离。
func visit(g):
	if g.mode != "city" or g.events.active():
		return
	g.nav.stop()
	g.skills.reset()
	g.impact_fx.reset()
	g.events.horn.reset()
	var j = cycle.junctions[0]
	g.drive.teleport(j.center + Vector2(j.half.x * .49, 14.4), Vector2.UP)
	clear()
	timer = 0.
	g.intro = false
	g.message_timer = 0.
	g.switch_mode("drive")
	g.banner("老街交警岗  ·  停车鸣笛打招呼")


# 推进街头活动，非驾驶视角不检查停车线和奖励。
func update(g, dt: float):
	if not street.visible or cycle.disabled:
		return
	if g.mode in ["drive", "walk", "talk"]:
		var waiting_here = ready_to_go and current >= 0 and g.mode == "drive"
		var was_red = waiting_here and cycle.color_at(current, approach.x != 0.) == Cycle.RED
		cycle.elapsed += dt
		if was_red and cycle.color_at(current, approach.x != 0.) == Cycle.GREEN:
			g.audio.cue("hello")
		timer = maxf(0., timer - dt)
		scenery.refresh(cycle)
	var focus: Vector2 = g.drive.pos if g.mode == "drive" else g.life.walk.pos
	if g.mode == "drive":
		_observe(g, dt)
	if g.life.honked and (g.mode == "walk" or absf(g.drive.speed) < 1.):
		var index = street.nearest(focus)
		if index >= 0 and street.warning <= 0.:
			street.greeting = index
			street.salute = 1.18
			if g.mode == "drive":
				g.banner("交警向你敬礼")
	street.refresh(g, cycle, focus, dt)


# 在当前车道内寻找沿车头方向最近的停止线，转向时不串用相邻道路的灯色。
func _ahead(driver, axis: Vector2) -> int:
	var best := 45.
	var found := -1
	var side = Vector2(-axis.y, axis.x)
	for i in cycle.junctions.size():
		var j = cycle.junctions[i]
		var delta: Vector2 = j.center - driver.pos
		var across = -delta.dot(side)
		if across < -.46 or across > absf(j.half.dot(side)) + .25:
			continue
		var gap = delta.dot(axis) - absf(j.half.dot(axis)) - Cycle.LINE
		if gap >= 0. and gap < best:
			best = gap
			found = i
	return found


# 沿车道方向投影车辆前缘，只有从线前驶向线后才认定经过。
func _gap(d, point: Vector2, yaw: float) -> float:
	var j = cycle.junctions[current]
	var end = d.BODY_RADIUS + d.HALF_AXIS * absf(approach.dot(Vector2(sin(yaw), -cos(yaw))))
	return (j.center - point).dot(approach) - absf(j.half.dot(approach)) - Cycle.LINE - end


# 持续在红灯前静止片刻后才获得礼让资格，倒退、跳转或跨路口不会触发。
func _observe(g, dt: float):
	var d = g.drive
	if _prior.distance_squared_to(d.previous_pos) > .25:
		clear()
		timer = 0.
	_prior = d.pos
	var forward = d.forward()
	var axis = (
		Vector2.RIGHT * signf(forward.x)
		if absf(forward.x) > .78
		else Vector2.DOWN * signf(forward.y)
	)
	var index = -1 if forward.dot(axis) < .78 or d.speed < -.1 else _ahead(d, axis)
	if index != current or axis != approach:
		clear()
		current = index
		approach = axis
	if current == -1:
		return
	var old_gap = _gap(d, d.previous_pos, d.previous_yaw)
	distance = _gap(d, d.pos, d.yaw)
	var color = cycle.color_at(current, approach.x != 0.)
	if distance >= 0. and distance <= 12. and color == Cycle.RED:
		if absf(d.speed) < .40:
			waiting += dt
			ready_to_go = waiting >= .65
		elif not ready_to_go:
			waiting = 0.
	elif distance > 12. or color == Cycle.AMBER:
		waiting = 0.
		ready_to_go = false
	if old_gap >= 0. and distance < 0. and (d.pos - d.previous_pos).dot(approach) > 0. and dt > 0.:
		_pass(g, color)
	if distance < 0.:
		clear()


# 礼让后绿灯通行补充氮气，闯红灯只吹哨提醒，短时重复压线只判断一次。
func _pass(g, color: int):
	if current == _last and cycle.elapsed - _last_time < Cycle.HALF:
		return
	_last = current
	_last_time = cycle.elapsed
	if color == Cycle.RED:
		street.alert = current
		street.warning = 1.8
		g.audio.cue("whistle")
		notice = "红灯越线  ·  注意行人"
		attention = true
		timer = 2.4
	elif ready_to_go and color == Cycle.GREEN:
		courtesy += 1
		var gain = minf(.15, 1. - g.drive.nitro)
		g.drive.nitro += gain
		g.audio.cue("pass")
		var detail = "氮气 +%d%%" % roundi(gain * 100.) if gain >= .005 else "氮气已满"
		notice = "礼让 %d 次  ·  %s" % [courtesy, detail]
		attention = false
		timer = 2.6
		g.save_game()
