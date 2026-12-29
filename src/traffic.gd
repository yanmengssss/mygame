extends RefCounted
const Coupe = preload("res://src/coupe.gd")
const Contact = preload("res://src/vehicle_contact.gd")
const LANE = .49


# 初始化各道路上的车型、里程、方向、速度及环路标志。
static func spawn(parent):
	var island = parent.island
	var traffic = parent.traffic
	for region in [
		[island.roads[0], 6],
		[island.by_name("沿湖公路"), 5],
		[island.routes[0], 4],
		[island.by_name("南岸大桥"), 3],
		[island.by_name("红杉大道"), 3],
		[island.by_name("云脊公路"), 3],
		[island.roads[1], 2],
		[island.roads[2], 2],
		[island.by_name("青岚盘山路"), 4],
		[island.by_name("风车公路"), 2],
		[island.by_name("湖西大道"), 2],
		[island.roads[6], 2],
		[island.roads[8], 4],
		[island.roads[15], 4]
	]:
		var road = region[0]
		# 环路上的车辆循环行驶，其余车辆在终点掉头。
		for i in region[1]:
			var npc = Coupe.new()
			parent.add_child(npc)
			var model = [1, 2, 1, 0, 2, 1, 2][traffic.size() % 7]
			npc.create(
				parent.game.stage, [3, 1, 0, 2, 5, 6, 4][traffic.size() % 7], true, "traffic", model
			)
			npc.scale = Vector3.ONE * .94
			var start = (i + .57) * road.length / region[1]
			var sign_dir = -1 if i % 2 == 0 else 1
			# 让首辆车循右侧车道从玩家前方驶离，便于起步时试用鸣笛。
			if road == island.roads[0] and i == 0:
				start = 38.
				sign_dir = 1
			traffic.append(
				[
					npc,
					start,
					sign_dir,
					12.0 + (i % 4) * 1.85,
					road,
					road.points[0].distance_to(road.points[-1]) < 3.,
					Contact.new(model)
				]
			)
			parent.game.patrol.cycle.register(traffic[-1])


# 按车道和礼让偏移同步车辆的可见位置与碰撞位置。
static func update(parent, dt: float, cycle = null):
	var game = parent.game
	var traffic = parent.traffic
	var horn = parent.horn
	horn.tick(dt, game.audio)
	parent.last_bump = maxf(0., parent.last_bump - dt)
	for data in traffic:
		if data.size() == 6:
			data.append(Contact.new())
		_tick_car(parent, data, dt, cycle)
	horn.refresh(game, traffic, dt)


# 每车分别制动、试探前进并处理接触，只有实际完成的步长会写回车道里程。
static func _tick_car(parent, data: Array, dt: float, cycle):
	var game = parent.game
	var road = data[4]
	var npc = data[0]
	var body = data[6]
	var previous = data[1]
	var sign_dir = data[2]
	var pace = data[3]
	if not data[5]:
		var to_end = minf(previous, road.length - previous)
		pace = lerpf(4., pace, smoothstep(road.width * LANE, 22., to_end))
	var gap = cycle.clearance(data) if cycle else INF
	if gap < INF:
		pace = minf(pace, sqrt(13. * gap))
	var movement = minf(gap, dt * body.cruise(game.drive, dt, pace))
	data[1] += data[2] * movement
	if data[5]:
		data[1] = fposmod(data[1], road.length)
	elif data[1] < 0. or data[1] > road.length:
		data[1] = clampf(data[1], 0., road.length)
		data[2] *= -1.
	var p = road.at(data[1])
	npc.visible = game.drive.pos.distance_squared_to(p) < 63000
	if not npc.visible:
		body.ready = false
		return
	var d = road.direction(data[1]) * data[2]
	var shift = parent.horn.displacement(npc)
	var lane = road.width * LANE
	var edge = minf(data[1], road.length - data[1])
	if not data[5] and edge < lane:
		# 在尽头画半圆掉头，避免车流瞬移到另一车道时扫过玩家。
		var at_start = data[1] < road.length * .5
		var origin = lane if at_start else road.length - lane
		var tangent = road.direction(origin) * data[2]
		var facing_end = -data[2] if at_start else data[2]
		var theta = (1. - edge / lane) * PI * .5
		d = tangent.rotated(-theta * facing_end)
		p = road.at(origin) + Vector2(-d.y, d.x) * lane
	else:
		p += Vector2(-d.y, d.x) * (lane + shift.x)
		d = d.rotated(atan2(shift.y, data[3]))
	if dt == 0. or not body.ready:
		body.place(p, d, pace)
	elif body.advance(game.drive, parent.island, p, d, dt):
		parent.last_bump = .24
		if body.blocked:
			data[1] = previous
			data[2] = sign_dir
	game.place_car(npc, body.center, atan2(body.heading.x, -body.heading.y), true)
	if npc is Coupe:
		npc.traffic_brake(body.speed < .25 or (gap < 24. and pace < data[3] - .35))


# 支持没有历史轨迹时对单个车身直接求解接触。
static func bump(parent, p: Vector2, dir: Vector2, speed: float):
	if Contact.new().collide(parent.game.drive, parent.island, p, dir, speed):
		parent.last_bump = .24
