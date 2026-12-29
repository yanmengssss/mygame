extends RefCounted
## 竞技对手沿赛道路程推进，碰撞体和可见车辆始终共享位置与朝向。
const Coupe = preload("res://src/coupe.gd")
const Contact = preload("res://src/vehicle_contact.gd")
const LANE = 3.1
const REACH = 5.
var node = Coupe.new()
var body = Contact.new()
var pos := Vector2.ZERO
var distance := 0.
var speed := 0.
var finished := false
var stun := 0.
var lane := 0.
var goal := 0.
var index := 0
var throttle := 0.
var braking := false
var _spare_time := 0.
var _kick := 0.
var _yaw := 0.
var _roll := 0.
var _change := 0.


# 在低面数跑车上独立绑定车漆和尾灯，复用其余材质及上一场的着色器。
func spawn(e, id: int, paint: Color, start: Vector2):
	index = id
	distance = start.x
	lane = start.y
	goal = signf(lane) * LANE
	node.name = "ArenaRacer%d" % id
	e.add_child(node)
	var stage = e.game.stage
	node.create(stage, 0, true)
	for i in node.body.mesh.get_surface_count():
		var part = node.body.mesh.surface_get_material(i).resource_name
		if part not in ["Lacquer", "Ribbon"]:
			continue
		var key = "arena%d" % id + part
		if not stage.coats.has(key):
			var m = node.body.get_surface_override_material(i).duplicate()
			stage.coats[key] = m
			stage.materials.append(m)
		var material = stage.coats[key]
		node.body.set_surface_override_material(i, material)
		if part == "Lacquer":
			node.bodywork = material
			material.set_shader_parameter("tint", paint)
		else:
			node.lights = material
			material.set_shader_parameter("braking", false)
	body.radius = 1.09
	body.half_axis = 1.30
	var dir = e.route.direction(distance)
	pos = e.route.at(distance) + Vector2(-dir.y, dir.x) * lane
	body.place(pos, dir, 0.)
	draw(e, true)


# 根据受击方向产生横向速度和甩尾，击破护甲才会暂时失去主动控制。
func strike(side: float, broken: bool, counter: bool):
	var loss = 12. if broken else (6.3 if counter else 3.8)
	speed = maxf(0., speed - loss)
	_kick = signf(side) * (12. if broken else (9.5 if counter else 7.))
	_roll = signf(side) * (.17 if broken else .095)
	_yaw = signf(side) * (.49 if broken else .21)
	_spare_time = .36
	if broken:
		stun = 1.5


# 利用弯道预瞄和各自的加速差异调整车速，终点前取消追赶补偿。
func pace(e, dt: float, progress: float, fleet: Array):
	stun = maxf(0., stun - dt)
	_spare_time = maxf(0., _spare_time - dt)
	_change = maxf(0., _change - dt)
	_kick *= exp(-4.1 * dt)
	_roll *= exp(-6. * dt)
	_yaw *= exp(-(1.9 if stun > 0. else 5.8) * dt)
	var path = e.route
	var dir = path.direction(distance)
	var turn = absf(dir.angle_to(path.direction(distance + 25.)))
	var gap = progress - distance
	var boost = smoothstep(8., 65., absf(gap)) * signf(gap)
	boost *= smoothstep(25., 150., path.length - distance)
	var top = [35., 39., 32., 40., 38.][e.route_id] + (index * 3 % 7 - 3) * .8
	var limit = (top + boost * 13.) * clampf(1.08 - turn * .47, .42, 1.)
	var player = e.game.drive
	var delta = player.pos - pos
	var lead = delta.dot(dir)
	var cross = lane + dir.cross(delta)
	if stun <= 0. and _change <= 0.:
		_pick_lane(fleet, lead, cross, player.speed)
	for car in fleet:
		if car != self and not car.finished:
			limit = _follow(limit, car.distance - distance, car.lane, car.speed)
	limit = _follow(limit, lead, cross, player.speed * dir.dot(player.forward()))
	if stun > 0.:
		limit = minf(speed, limit)
	var acceleration = 11.4 + (index * 5 % 7) * .59 + maxf(boost, 0.) * 4.5
	if _spare_time > 0.:
		acceleration = 0.
	braking = limit < speed - .9 or _spare_time > 0.
	throttle = maxf(0., limit - speed)
	speed = move_toward(speed, limit, dt * (24. if speed > limit else acceleration))


# 只在前方存在慢车且目标车道有完整车身间隔时发起超车。
func _pick_lane(fleet: Array, lead: float, cross: float, player_speed: float):
	var blocked = _slower(lead, cross, player_speed)
	for car in fleet:
		if car != self and not car.finished:
			blocked = blocked or _slower(car.distance - distance, car.lane, car.speed)
	if not blocked:
		return
	for target in [0., -LANE, LANE]:
		if absf(target - goal) < 1. or absf(target - lane) > LANE + .6:
			continue
		var clear = absf(cross - target) > 2.7 or lead < -8. or lead > 15.
		for car in fleet:
			if not clear or car == self or car.finished:
				continue
			var offset = car.distance - distance
			if offset > -8. and offset < 15.:
				clear = minf(absf(target - car.goal), absf(target - car.lane)) > 2.6
		if clear:
			goal = target
			_change = 1.15
			return


# 以纵向净距、当前目标线和相对车速筛选需要超越的前车。
func _slower(gap: float, offset: float, pace_ahead: float) -> bool:
	return gap > .1 and gap < 19. and absf(goal - offset) < 2.5 and speed > pace_ahead - .4


# 按可用刹车距离限制同一车道的速度，保留并排行驶的空间。
func _follow(limit: float, gap: float, offset: float, ahead_speed: float) -> float:
	if gap <= .1 or gap > 38. or absf(lane - offset) > 2.46:
		return limit
	var lead = maxf(0., ahead_speed)
	return minf(limit, sqrt(lead * lead + 38. * maxf(0., gap - 5.6)))


# 把纵向进度、转向和受击冲量合成一步，并拒绝会让两个对手重叠的步长。
func move(e, dt: float, fleet: Array):
	var path = e.route
	var next = minf(path.length, distance + speed * dt)
	var reach = minf(11., minf(next, path.length - next))
	var a = path.at(next - reach)
	var b = path.at(next + reach)
	var dir = (b - a).normalized() if reach > .75 else path.direction(next)
	var mid = path.at(next - reach * .5) + path.at(next + reach * .5)
	var center = (a + b + (mid + path.at(next)) * 2.) * .125
	var right = Vector2(-dir.y, dir.x)
	var edge = minf(path.width - 1.48, 5.55)
	var sidestep = 0. if stun > 0. else clampf((goal - lane) * 3., -4.9, 4.9)
	var shift = clampf(lane + (sidestep + _kick) * dt, -edge, edge)
	var heading = dir.rotated(_yaw + atan2(sidestep, maxf(16., speed)))
	var to = center + right * shift
	if _occupied(fleet, to, heading):
		shift = lane
		heading = dir
		to = center + right * lane
		if _occupied(fleet, to, heading):
			# 急弯中前后轴同时被卡住时，暂缓车头转动并尝试沿空侧退让。
			heading = body.heading
			var escaped = false
			for nudge in [0., 1., -1.]:
				shift = clampf(lane + nudge * dt * 3.6, -edge, edge)
				to = center + right * shift
				if not _occupied(fleet, to, heading):
					escaped = true
					break
			if not escaped:
				speed = maxf(0., speed - dt * 45.)
				braking = true
				return
	body.speed = speed
	if body.advance(e.game.drive, e.island, to, heading, dt):
		e.last_bump = .24
		if body.blocked:
			speed = maxf(0., speed - 4.)
			braking = true
			return
	pos = to
	distance = next
	lane = shift
	finished = next >= path.length


# 先按圆形范围排除远车，再用两车前后轴之间的距离确认接触。
func _occupied(fleet: Array, to: Vector2, heading: Vector2) -> bool:
	for car in fleet:
		if car == self or car.finished or to.distance_squared_to(car.pos) > REACH * REACH:
			continue
		var a = heading * body.half_axis
		var b = car.body.heading * car.body.half_axis
		var points = Geometry2D.get_closest_points_between_segments(
			to - a, to + a, car.pos - b, car.pos + b
		)
		if points[0].distance_squared_to(points[1]) < 4.91:
			return true
	return false


# 按车距裁剪模型并给可见车辆施加侧倾、刹车俯仰和制动灯反馈。
func draw(e, enabled: bool):
	node.visible = enabled and not finished and e.game.drive.pos.distance_squared_to(pos) < 40000.
	if not node.visible:
		return
	var heading = body.heading
	e.game.place_car(node, pos, atan2(heading.x, -heading.y), true)
	node.shell.rotation = Vector3(-.026 if braking else minf(.014, throttle * .001), 0, _roll)
	node.lights.set_shader_parameter("braking", braking)
	node.contact.set_shader_parameter("braking", braking)
