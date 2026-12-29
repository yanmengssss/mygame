extends RefCounted
## 每辆车独立跟踪前一帧姿态、跟车速度及碰撞，避免一辆车的接触屏蔽其他车辆。
const STEP = .32
const SKIN = .015
var radius = 1.03
var half_axis = 1.20
var center = Vector2.ZERO
var heading = Vector2.UP
var speed = 0.
var blocked = false
var ready = false
var _brake = 0.


# 按跑车、两厢车、SUV 的模型尺寸和车流缩放设置胶囊半径及中轴半长。
func _init(model: int = 0):
	radius = [1.09, .99, 1.06][model] * .94
	half_axis = [1.30, 1.09, 1.28][model] * .94


# 初始化或恢复视距内的车辆，不把传送产生的位置变化当成速度。
func place(p: Vector2, d: Vector2, pace: float):
	center = p
	heading = d
	if not ready:
		speed = pace
		_brake = 0.
	ready = true
	blocked = false


# 估算当前车道净距，给前方停驶或慢行的玩家留出刹车空间。
func cruise(driver, dt: float, limit: float) -> float:
	if not ready:
		return limit
	_brake = maxf(0., _brake - dt)
	var target = 0. if _brake > 0. else limit
	var delta = driver.previous_pos - center
	var ahead = delta.dot(heading)
	if ahead > 0. and ahead < 32.:
		var axis = Vector2(sin(driver.previous_yaw), -cos(driver.previous_yaw))
		var clearance = driver.BODY_RADIUS + radius
		var side = clearance + driver.HALF_AXIS * absf(axis.cross(heading))
		if absf(delta.cross(heading)) < side + .08:
			var hull = clearance + half_axis + driver.HALF_AXIS * absf(axis.dot(heading))
			var gap = maxf(0., ahead - hull - .85)
			var lead = maxf(0., axis.dot(heading) * driver.speed)
			target = minf(target, sqrt(lead * lead + 18. * gap))
	speed = move_toward(speed, target, dt * (14. if target < speed else 4.5))
	return speed


# 在双方相对运动路径上逐步检查，返回首次相交时的接触信息。
func _sweep(driver, start: Vector2, yaw: float, p: Vector2, d: Vector2) -> Dictionary:
	var a = start - center
	var b = driver.pos - p
	var reach = half_axis + radius + driver.HALF_AXIS + driver.BODY_RADIUS
	var near = Geometry2D.get_closest_point_to_segment(Vector2.ZERO, a, b)
	if near.length_squared() > reach * reach:
		return {}
	var turn = angle_difference(yaw, driver.yaw)
	var bend = heading.angle_to(d)
	var travel = a.distance_to(b) + absf(turn) * driver.HALF_AXIS + absf(bend) * half_axis
	var steps = maxi(1, ceili(travel / STEP))
	for i in steps + 1:
		var t = float(i) / steps
		var angle = yaw + turn * t
		var axis = Vector2(sin(angle), -cos(angle))
		var contact = _overlap(
			driver, start.lerp(driver.pos, t), axis, center.lerp(p, t), heading.rotated(bend * t)
		)
		if not contact.is_empty():
			contact.t = t
			return contact
	return {}


# 两条有限中轴的最近点给出车头、车尾与侧面的统一接触法线。
func _overlap(driver, pos: Vector2, axis: Vector2, p: Vector2, d: Vector2) -> Dictionary:
	var tail = axis * driver.HALF_AXIS
	var rear = d * half_axis
	var pair = Geometry2D.get_closest_points_between_segments(
		pos - tail, pos + tail, p - rear, p + rear
	)
	var delta = pair[0] - pair[1]
	var depth = driver.BODY_RADIUS + radius - delta.length()
	if depth <= 0.:
		return {}
	var normal = delta.normalized()
	if delta.length_squared() < .000001:
		# 传送后中轴可能已重叠，沿两车中心连线推出完整投影深度。
		normal = (pos - p).normalized() if pos != p else -axis
		depth += absf(tail.dot(normal)) + absf(rear.dot(normal)) - pos.distance_to(p)
	return {"normal": normal, "depth": depth, "point": pair[1] + normal * radius}


# 以相对法向速度决定碰撞强度，保留部分切向速度并把正撞变成短促回弹。
func _respond(driver, hit: Dictionary, velocity: Vector2) -> float:
	var normal = hit.normal
	var facing = Vector2(sin(driver.travel), -cos(driver.travel))
	var movement = facing * driver.speed + driver.contact.recoil
	var closing = maxf(0., (velocity - movement).dot(normal))
	if closing <= .01:
		return 0.
	var kick = minf(10., maxf(0., closing - 1.5) * .26)
	var follow = minf(0., velocity.dot(normal))
	var friction = clampf(1. - closing * .013, .58, 1.)
	var result = movement.slide(normal) * friction + normal * (follow + kick)
	# 若前一击来自护栏，旧的回弹速度已合入本次冲量，后续不能重复施加。
	driver.contact.recoil = Vector2.ZERO
	var reverse = result.dot(driver.forward()) < 0.
	var aligned = -result if reverse else result
	driver.speed = result.length() * (-1. if reverse else 1.)
	if absf(driver.speed) > .1:
		var angle = atan2(aligned.x, -aligned.y)
		driver.travel = angle
		driver.yaw = rotate_toward(driver.yaw, angle, minf(.24, closing * .014))
	if closing > 1.5:
		driver.impact(hit.point, normal, closing, "car")
	return kick


# 拒绝会推着玩家走的车流步长，对玩家的剩余位移只截断侵入接触面的部分。
func advance(driver, island, p: Vector2, d: Vector2, dt: float) -> bool:
	blocked = false
	var start = driver.previous_pos
	var hit = _sweep(driver, start, driver.previous_yaw, p, d)
	if not hit.is_empty():
		var normal = hit.normal
		var at = center.lerp(p, hit.t)
		var movement = p - center
		var kick = _respond(driver, hit, movement / dt)
		if movement.dot(normal) > .0001:
			blocked = true
			speed = 0.
			_brake = .45
			p = center
			d = heading
		var left = driver.pos - start.lerp(driver.pos, hit.t) - (p - at)
		var push = maxf(0., hit.depth - left.dot(normal) + SKIN + kick * .016)
		if push > 0.:
			driver.slide_external(island, normal * push)
	center = p
	heading = d
	return not hit.is_empty()


# 直接对给定姿态检测单辆车，用于无车流历史的即时碰撞入口。
func collide(driver, island, p: Vector2, d: Vector2, pace: float) -> bool:
	var hit = _overlap(driver, driver.pos, driver.forward(), p, d)
	if hit.is_empty():
		return false
	var kick = _respond(driver, hit, d * pace)
	driver.slide_external(island, hit.normal * (hit.depth + SKIN + kick * .016))
	return true
