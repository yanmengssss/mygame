extends RefCounted
const Traffic = preload("res://src/traffic.gd")
const COOLDOWN = 2.8
const REPLY_DELAY = .22
const HEARING = 85.
var cooldown = 0.
var responder: Node3D
var yielding = false
var in_range = false
var _target: Node3D
var _offset = 0.
var _scan_delay = 0.


# 清除上一段旅程的应答、礼让动作和冷却时间。
func reset():
	cooldown = 0.
	responder = null
	yielding = false
	in_range = false
	_target = null
	_offset = 0.
	_scan_delay = 0.


# 以较低频率更新鸣笛提示，并在打开驾驶界面时立即检查一次。
func refresh(game, traffic: Array, dt: float):
	if cooldown > 0.:
		return
	_scan_delay -= dt
	if dt == 0. or _scan_delay <= 0.:
		_scan_delay = .10
		in_range = not _nearest(game, traffic).is_empty()


# 玩家可以独自鸣笛，前方有车辆时才安排延迟回鸣和礼让。
func honk(game, traffic: Array) -> bool:
	if cooldown > 0.:
		return false
	game.audio.cue("horn")
	cooldown = COOLDOWN
	in_range = false
	var data = _nearest(game, traffic)
	if not data.is_empty():
		_target = data[0]
		_offset = _safe_offset(game, data)
	return true


# 从前方同向或对向的可见车辆中选出最近且未被街区阻隔的一辆。
func _nearest(game, traffic: Array) -> Array:
	var driver = game.drive
	var forward = driver.forward()
	var best = HEARING * HEARING
	var found = []
	for data in traffic:
		var npc = data[0]
		if not npc.visible:
			continue
		var delta = Vector2(npc.position.x, npc.position.z) - driver.pos
		var distance = delta.length_squared()
		if distance > best or delta.dot(forward) <= 2. or absf(delta.cross(forward)) > 14.:
			continue
		var heading = data[4].direction(data[1]) * data[2]
		if absf(heading.dot(forward)) < .66:
			continue
		if not _clear_path(game.island, driver.pos, delta):
			continue
		found = data
		best = distance
	return found


# 在两车之间采样通行空间，避免隔着建筑或河道回应。
func _clear_path(island, origin: Vector2, delta: Vector2) -> bool:
	var steps = ceili(delta.length() / 4.)
	for i in range(1, steps):
		var p = origin + delta * (float(i) / steps)
		if not island.navigable(p) or island.hits(p, .4) != Vector3.ZERO:
			return false
	return true


# 仅当同向车辆在整个变道期间有足够路肩且不用掉头时才允许礼让。
func _safe_offset(game, data: Array) -> float:
	var road = data[4]
	var dir = road.direction(data[1]) * data[2]
	var lane = road.width * Traffic.LANE
	var side = dir.cross(game.drive.pos - road.at(data[1]))
	if dir.dot(game.drive.forward()) <= 0. or side > lane + .6:
		return 0.
	var offset = minf(1.95, road.width - lane - 1.85)
	if offset <= 0.:
		return 0.
	var distance = data[3] * COOLDOWN
	var steps = ceili(distance / 2.)
	for i in steps + 1:
		var s = data[1] + data[2] * distance * i / steps
		if data[5]:
			s = fposmod(s, road.length)
		elif s < 0. or s > road.length:
			return 0.
		var d = road.direction(s) * data[2]
		if dir.dot(d) < .68:
			return 0.
		var p = road.at(s) + Vector2(-d.y, d.x) * (lane + offset)
		if not game.island.navigable(p) or game.island.hits(p, 1.32) != Vector3.ZERO:
			return 0.
	return offset


# 用驾驶物理时间推进一次回鸣，暂停和地图界面不消耗冷却时间。
func tick(dt: float, audio):
	if cooldown <= 0. or dt <= 0.:
		return
	var before = COOLDOWN - cooldown
	cooldown = maxf(0., cooldown - dt)
	if cooldown < .00001:
		reset()
		return
	var elapsed = COOLDOWN - cooldown
	if _target and before < REPLY_DELAY and elapsed >= REPLY_DELAY:
		responder = _target
		yielding = _offset > 0.
		audio.cue("reply")
	if elapsed >= 1.68:
		responder = null


# 以平滑曲线完成靠边、保持及归位，返回横向位移和用于车头转向的横向速度。
func displacement(npc: Node3D) -> Vector2:
	if npc != _target or _offset <= 0.:
		return Vector2.ZERO
	var elapsed = COOLDOWN - cooldown
	var out = clampf((elapsed - REPLY_DELAY) / .86, 0., 1.)
	var back = clampf((elapsed - (COOLDOWN - .9)) / .9, 0., 1.)
	var shift = smoothstep(0., 1., out) - smoothstep(0., 1., back)
	var speed = 6. * (out * (1. - out) / .86 - back * (1. - back) / .9)
	return _offset * Vector2(shift, speed)
