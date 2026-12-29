extends RefCounted
## 车身由前后轮附近的两点及其间的线段扫出胶囊，坐标在 XZ 平面。
const Island = preload("res://src/island.gd")
const STRIDE = .52
const SKIN = .007
var recoil := Vector2.ZERO
var spin := 0.0
var _normal := Vector2.ZERO
var _depth := 0.0
var _point := Vector2.ZERO
var _kind := ""


# 复位和传送后停止上一处碰撞引起的运动。
func reset():
	recoil = Vector2.ZERO
	spin = 0.0


# 回弹与车轮前进速度分开衰减，允许撞墙时松油、转向或倒车。
func move(drive, island, dt: float):
	var twist = spin * dt
	drive.yaw += twist
	drive.travel += twist
	spin *= exp(-5.5 * dt)
	recoil *= exp(-4.1 * dt)
	if absf(spin) < .002:
		spin = 0.0
	if recoil.length_squared() < .0004:
		recoil = Vector2.ZERO
	var count = maxi(1, ceili(_velocity(drive).length() * dt / STRIDE))
	for i in count:
		drive.pos += _velocity(drive) * (dt / count)
		_resolve(drive, island, true)


# 分段施加来自其他车辆的推挤，避免推过窄护栏或树干。
func displace(drive, island, offset: Vector2):
	var count = maxi(1, ceili(offset.length() / STRIDE))
	for i in count:
		drive.pos += offset / count
		_resolve(drive, island, false)


# 合成轮胎行进与离开碰撞面的瞬时速度。
func _velocity(drive) -> Vector2:
	return Vector2(sin(drive.travel), -cos(drive.travel)) * drive.speed + recoil


# 先修正最深接触，再重查相邻表面，以便脱离直角、窄巷和护栏接缝。
func _resolve(drive, island, respond: bool):
	var axis = drive.forward() * drive.HALF_AXIS
	for i in 5:
		_probe(island, drive.pos, axis, drive.BODY_RADIUS)
		if _depth <= 0.0:
			break
		drive.pos += _normal * (_depth + SKIN)
		if respond:
			_bounce(drive)


# 按入射角削减动能，法向冲量弹开车身，偏心碰撞产生短暂的反向转动。
func _bounce(drive):
	var v = _velocity(drive)
	var closing = -v.dot(_normal)
	if closing <= 0.0:
		return
	drive.impact(_point, _normal, closing, _kind)
	var incidence = clampf(closing / v.length(), 0.0, 1.0)
	var fraction = maxf(0.0, 1.0 - 1.16 * incidence)
	drive.speed *= fraction
	if absf(drive.speed) < .65:
		drive.speed = 0.0
	var spring = 0.0
	if closing > 1.5:
		var elasticity = .16 if _kind == "shore" else .30 + .16 * (1.0 - incidence)
		spring = minf(10.0, closing * elasticity)
		var lever = (_point - drive.pos).cross(_normal)
		spin = clampf(spin + lever * closing * .115, -3.5, 3.5)
	var tangent = v.slide(_normal) * fraction
	var rolling = Vector2(sin(drive.travel), -cos(drive.travel)) * drive.speed
	recoil = tangent + _normal * spring - rolling


# 仅记录当前子步中需要最大修正量的表面。
func _offer(n: Vector2, penetration: float, point: Vector2, kind: String):
	if penetration > _depth:
		_normal = n
		_depth = penetration
		_point = point
		_kind = kind


# 在空间网格内检测车身轴线与建筑、护栏和圆形障碍的最短距离。
func _probe(island, center: Vector2, axis: Vector2, radius: float):
	_depth = 0.0
	var a = center + axis
	var b = center - axis
	var key = Island._cell(center)
	var span = radius + axis.length()
	for box in island.walls.get(key, []):
		if box.grow(span).has_point(center):
			_wall(a, b, radius, box)
	for rail in island.rails.get(key, []):
		var pair = Geometry2D.get_closest_points_between_segments(a, b, rail[0], rail[1])
		_round(pair[0], pair[1], radius, Island.RAIL_RADIUS, "rail")
	for obj in island.obstacles.get(key, []):
		var obstacle = Vector2(obj.x, obj.z)
		if center.distance_squared_to(obstacle) > (span + obj.y) * (span + obj.y):
			continue
		var near = Geometry2D.get_closest_point_to_segment(obstacle, a, b)
		_round(near, obstacle, radius, obj.y, "tree")
	if Island.shore(center) < 6.0 or Island.bank(center) < 11.0:
		_water(island, a, radius)
		_water(island, b, radius)
		_water(island, center, radius)


# 两条线段的最近点分别作为车身与障碍半径的圆心。
func _round(car: Vector2, other: Vector2, radius: float, extra: float, kind: String):
	var delta = car - other
	var reach = radius + extra
	if delta.length_squared() >= reach * reach:
		return
	var normal = delta.normalized() if delta != Vector2.ZERO else Vector2.UP
	_offer(normal, reach - delta.length(), other + normal * extra, kind)


# 除了车头和车尾，还检测墙角到车身中段的距离。
func _wall(a: Vector2, b: Vector2, radius: float, box: Rect2):
	for p in [a, b]:
		var hit = Island.rect_hit(p, radius, box)
		if hit.y > _depth:
			var n = Vector2(hit.x, hit.z)
			_offer(n, hit.y, p - n * (radius - hit.y), "wall")
	for x in [box.position.x, box.end.x]:
		for y in [box.position.y, box.end.y]:
			var corner = Vector2(x, y)
			var near = Geometry2D.get_closest_point_to_segment(corner, a, b)
			_round(near, corner, radius, 0.0, "wall")


# 取陆地与桥面可行区域的并集，让桥梁边缘优先由实体护栏承接碰撞。
func _clearance(island, p: Vector2) -> float:
	var bank = Island.bank(p) - 4.2
	if bank < 2.5:
		var near = island.nearest(p)
		bank = maxf(bank, near.width - near.dist)
	return minf(Island.shore(p) - 1.2, bank)


# 仅在接近岸线时沿距离梯度求法线，保留沿岸方向的运动。
func _water(island, p: Vector2, radius: float):
	var clearance = _clearance(island, p)
	if clearance > 2.35:
		return
	var dx = Vector2(.1, 0.0)
	var dy = Vector2(0.0, .1)
	var gradient = (
		Vector2(
			_clearance(island, p + dx) - _clearance(island, p - dx),
			_clearance(island, p + dy) - _clearance(island, p - dy)
		)
		/ .2
	)
	var normal = gradient.normalized() if gradient != Vector2.ZERO else Vector2.UP
	var distance = clearance / clampf(gradient.length(), .35, 2.2)
	_offer(normal, radius - distance, p - normal * distance, "shore")
