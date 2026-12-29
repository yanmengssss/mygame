extends SceneTree
## 使用真实道路和玩家物理，在无窗口模式下连续推演车流接触。
const Drive = preload("res://src/drive.gd")
const Island = preload("res://src/island.gd")
const Traffic = preload("res://src/traffic.gd")
const DT = 1. / 60.
var game
var drive = Drive.new()
var island = Island.new()
var horn = preload("res://src/traffic_reaction.gd").new()
var traffic = []
var last_bump = 0.
var audio
var road = island.roads[1]
var checks = 0
var errors = 0


# 执行无需图形和玩家存档的连续物理场景。
func _initialize():
	game = self
	drive.assistance = false
	_rear_end()
	_oncoming()
	_parked()
	_steer_clear()
	_glancing()
	_sweep()
	_crossing()
	_uturn()
	_offsets()
	_clear()
	print("Traffic collision: ", checks, " checks, ", errors, " failed")
	quit(1 if errors else 0)


# 保留车流实际显示的姿态，用来检查碰撞结果和车模位置是否一致。
func place_car(model: Node3D, pos: Vector2, angle: float, _on_road: bool):
	model.position = Vector3(pos.x, 0., pos.y)
	model.rotation.y = -angle


# 汇总断言，避免第一项失败影响其他工况的测试。
func check(ok: bool, label: String):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ", label)


# 删除上轮车辆，并清除碰撞标识。
func _clear():
	for item in traffic:
		item[0].free()
	traffic.clear()
	last_bump = 0.


# 在指定车道的真实里程处生成测试车辆。
func _spawn(path, meters: float, sign_dir: int, speed: float):
	var npc = Node3D.new()
	traffic.append([npc, meters, sign_dir, speed, path, false])
	Traffic.update(self, 0.)
	return traffic[-1][6]


# 将玩家摆在直线路段上的测试车后方或来车前方。
func _start(sign_dir: int, pace: float, speed: float, delta: Vector2, axis = Vector2.RIGHT):
	_clear()
	drive.teleport(road.at(310.), axis)
	var body = _spawn(road, 310., sign_dir, pace)
	drive.teleport(body.center + delta, axis)
	drive.speed = speed
	return body


# 按照主场景的调用顺序先推进玩家，再推进车流。
func _step():
	drive.step(DT, island, 0., false, false, false)
	Traffic.update(self, DT)


# 找到第一帧碰撞并检查声画反馈所需的接触数据。
func _impact(label: String):
	for i in 120:
		_step()
		if drive.impact_kind == "car":
			print(
				label,
				": normal=",
				drive.impact_normal,
				" closing=",
				snappedf(drive.impact_speed, .1),
				" speed=",
				snappedf(drive.speed, .1)
			)
			check(is_equal_approx(drive.impact_normal.length(), 1.), "unit normal")
			check(drive.pos.distance_to(drive.impact_point) < 3.5, "world contact")
			return
	check(false, label + " impact missing")


# 追尾时按相对速度明显减速，避免与前车粘连。
func _rear_end():
	var lead = _start(1, 12., 68., Vector2(-28., 0.))
	_impact("rear")
	check(drive.impact_speed > 45. and drive.speed < 10., "rear impact loses speed")
	check(drive.impact_normal.x < -.96 and drive.shock > .95, "rear impact force")
	check(lead.center.x - drive.pos.x > 4.57, "rear clearance")
	for i in 45:
		_step()
	check(lead.center.x - drive.pos.x > 9., "separate after impact")


# 高速对撞必须回弹，停车或倒车后可以脱离。
func _oncoming():
	var other = _start(-1, 16., 54., Vector2(-30., 0.))
	_impact("head-on")
	check(drive.speed < -4. and drive.impact_speed > 48., "head-on rebound")
	check(other.blocked and other.speed == 0., "opponent stops")
	var x = drive.pos.x
	for i in 24:
		_step()
	check(drive.pos.x < x - 1., "separated by recoil")
	for i in 100:
		drive.step(DT, island, .3, false, true, false)
		Traffic.update(self, DT)
	check(drive.speed < -5. and drive.pos.x < x - 7., "reverse escape")


# 后方车流应主动停车，玩家让开后继续行驶。
func _parked():
	var other = _start(1, 17.5, 0., Vector2(25., 0.))
	var initial = drive.pos
	for i in 300:
		_step()
	check(drive.pos == initial and last_bump == 0., "never push a parked player")
	check(other.speed < .01 and other.center.distance_to(initial) > 4.8, "stops short")
	drive.teleport(drive.pos + Vector2(0., 6.), Vector2.RIGHT)
	for i in 90:
		_step()
	check(other.speed > 5., "traffic resumes")


# 保持油门并轻打转向，即使正面相撞也可以脱离静止的前车。
func _steer_clear():
	var other = _start(-1, 14., 62., Vector2(-20., 0.))
	var impacts = 0
	for i in 240:
		drive.step(DT, island, -.34 if impacts > 0 else 0., true, false, false)
		Traffic.update(self, DT)
		if drive.impact_kind == "car":
			impacts += 1
	check(impacts > 0 and impacts < 4, "no impact loop")
	check(drive.speed > 12. and drive.pos.x > other.center.x + 5., "steering escape")


# 斜擦车身保留切向动量，并给出离开车侧的反向分量。
func _glancing():
	var axis = Vector2(1., .24).normalized()
	var other = _start(1, 0., 42., Vector2(-12., -4.1), axis)
	_impact("glance")
	check(drive.speed > 18. and drive.speed < 40., "glancing friction")
	check(drive.impact_normal.y < -.65, "side normal")
	var after = Vector2(sin(drive.travel), -cos(drive.travel)) * drive.speed
	check(after.dot(drive.impact_normal) > 1., "side separation")
	for i in 32:
		_step()
	check(drive.pos.x > other.center.x + 4., "no adhesive side contact")


# 整步越过车身也必须被截停，上一辆车的反馈计时不影响本次检测。
func _sweep():
	var other = _start(1, 0., 68., Vector2(-8., 0.))
	last_bump = .24
	drive.pos.x += 16.
	Traffic.update(self, .22)
	check(drive.pos.x < other.center.x - 4.57, "swept impact")
	check(drive.speed < 0. and drive.impact_kind == "car", "prior impact never masks contact")
	var model = traffic[0][0]
	check(Vector2(model.position.x, model.position.z) == other.center, "mesh follows collision")


# 十字路口的来车不能沿其车道横推玩家穿过路口。
func _crossing():
	_clear()
	var route = island.roads[2]
	drive.teleport(route.at(278.), Vector2.RIGHT)
	var other = _spawn(route, 278., 1, 17.)
	drive.teleport(other.center + Vector2(-13., 9.), Vector2.RIGHT)
	drive.speed = 24.
	_impact("crossing")
	check(other.blocked, "crossing traffic halts")
	check(drive.impact_speed > 10., "crossing impulse")


# 路端掉头时车辆沿弧线连续行驶，不横穿相邻车道。
func _uturn():
	_clear()
	drive.teleport(road.at(road.length - 42.), Vector2.RIGHT)
	var other = _spawn(road, road.length - 6., 1, 16.)
	var farthest = 0.
	for i in 190:
		var before = other.center
		_step()
		farthest = maxf(farthest, before.distance_to(other.center))
	check(traffic[0][2] == -1 and farthest < .25, "continuous U-turn")


# 在不同横向重叠量的碰撞中按实际车身姿态逐帧复核，防止撞后仍有交叠。
func _offsets():
	for direction in [-1, 1]:
		var worst = 0.
		var count = 0
		var repeats = 0
		for side in range(-10, 11):
			var other = _start(direction, 16., 68., Vector2(-24., side * .2))
			var hits = 0
			for i in 90:
				_step()
				if drive.impact_kind == "car":
					hits += 1
				var a = drive.forward() * drive.HALF_AXIS
				var b = other.heading * other.half_axis
				var pair = Geometry2D.get_closest_points_between_segments(
					drive.pos - a, drive.pos + a, other.center - b, other.center + b
				)
				var depth = drive.BODY_RADIUS + other.radius - pair[0].distance_to(pair[1])
				worst = maxf(worst, depth)
			if hits > 0:
				count += 1
			repeats = maxi(repeats, hits)
		print("Offset sweep: direction=", direction, " worst depth=", worst, " hits=", repeats)
		check(count == 21, "all offsets collide")
		check(worst < .001, "no residual overlap")
		check(repeats == 1, "no repeated force while separating")
