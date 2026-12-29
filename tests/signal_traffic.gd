extends SceneTree
## 在真实城区路网上按物理帧推演红灯排队、黄灯决策和绿灯放行。
const Island = preload("res://src/island.gd")
const Traffic = preload("res://src/traffic.gd")
const Contact = preload("res://src/vehicle_contact.gd")
const Cycle = preload("res://src/signal_cycle.gd")
const DT = 1. / 60.
const OLD_TOWN = Vector2(-192, -94)
const NEXT_EAST = Vector2(-124, -94)
var island = Island.new()
var drive = preload("res://src/drive.gd").new()
var horn = preload("res://src/traffic_reaction.gd").new()
var cycle = Cycle.new()
var game
var audio
var last_bump = 0.
var traffic := []
var checks := 0
var errors := 0
var east
var south
var first := Cycle.CENTERS.find(OLD_TOWN)
var second := Cycle.CENTERS.find(NEXT_EAST)


# 把玩家留在测试路口视距内的另一条街，单独观察环境车流。
func _initialize():
	game = self
	drive.teleport(OLD_TOWN + Vector2(68., 54.), Vector2.RIGHT)
	_map()
	if errors == 0:
		for direction in [1, -1]:
			_queue(direction)
		_amber()
		_crossing()
		_next_signal()
		_disabled()
	_reset()
	print("Signal traffic: ", checks, " checks, ", errors, " failed")
	quit(1 if errors else 0)


# 保存与碰撞体同步的车模姿态，避免依赖图形和音频资源。
func place_car(model: Node3D, pos: Vector2, angle: float, _on_road: bool):
	model.position = Vector3(pos.x, 0., pos.y)
	model.rotation.y = -angle


# 汇总断言并打印失败场景。
func check(ok: bool, label: String):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ", label)


# 逐个路口对照道路中心、方向与交叉道路实际宽度，重复映射不得增加停止线。
func _map():
	var axes := {}
	for road in island.roads:
		cycle.map_lane(road)
		cycle.map_lane(road)
		for link in cycle.links[road]:
			var point = Cycle.CENTERS[link[0]]
			var tag = str(point) + " " + road.label
			var tangent = road.direction(link[2])
			check(road.at(link[2]).distance_to(point) < .32, "center " + tag)
			check((absf(tangent.x) > absf(tangent.y)) == link[1], "axis " + tag)
			if not axes.has(point):
				axes[point] = {}
			check(not axes[point].has(link[1]), "duplicate stop " + tag)
			axes[point][link[1]] = [road, link[3]]
	for point in Cycle.CENTERS:
		if not axes.has(point) or axes[point].size() != 2:
			check(false, "missing axis " + str(point))
			continue
		var pair = axes[point]
		for axis in [false, true]:
			check(
				is_equal_approx(pair[axis][1], pair[not axis][0].width + Cycle.LINE),
				"line " + str(point)
			)
		if point == OLD_TOWN:
			east = pair[true][0]
			south = pair[false][0]
	check(east != null and south != null and second >= 0, "old town crossing")
	check(cycle.links[island.by_name("沿湖公路")].is_empty(), "outside district")


# 在各场景之间解除车辆引用并重新登记测试街道。
func _reset():
	for data in traffic:
		data[0].free()
	traffic.clear()
	cycle = Cycle.new()
	horn.reset()
	last_bump = .0
	if east != null:
		cycle.map_lane(east)
		cycle.map_lane(south)


# 以车辆的实际行进方向选择路口近端的停止线里程。
func _line(path, index: int, direction: int) -> float:
	for link in cycle.links[path]:
		if link[0] == index:
			return link[2] - direction * link[3]
	check(false, "stop missing on " + path.label)
	return INF


# 依照真实车型的胶囊尺寸计算车头至车身中心的距离。
func _nose(data: Array) -> float:
	return data[6].half_axis + data[6].radius


# 让测试车辆以每秒十四米进入指定车道，初始间距从前保险杠起算。
func _car(path, direction: int, gap: float, model: int = 1) -> Array:
	var data = [Node3D.new(), .0, direction, 14., path, false, Contact.new(model)]
	data[1] = _line(path, first, direction) - direction * (gap + _nose(data))
	traffic.append(data)
	cycle.register(data)
	Traffic.update(self, .0)
	return data


# 计算车头至当前方向停止线的有符号距离，负值表示已经通过。
func _remaining(data: Array, index: int) -> float:
	return (_line(data[4], index, data[2]) - data[1]) * data[2] - _nose(data)


# 按主场景的物理步同步推进信号时钟与在途车辆。
func _tick(frames: int):
	for i in frames:
		cycle.elapsed += DT
		Traffic.update(self, DT, cycle)


# 检查双向排队和前后车不同的更新顺序，并验证放行时没有追尾。
func _queue(direction: int):
	_reset()
	cycle.elapsed = 12.
	var lead = _car(east, direction, 28.)
	var rear = _car(east, direction, 46., 2)
	if direction < 0:
		traffic.reverse()
	var separation := INF
	var margin := INF
	var tag := " direction " + str(direction)
	for i in 420:
		_tick(1)
		margin = minf(margin, _remaining(lead, first))
		separation = minf(separation, _spacing(lead, rear))
	check(margin >= .0 and margin < 1.1, "lead stops at line" + tag)
	check(lead[6].speed < .1 and rear[6].speed < .1, "both stopped" + tag)
	check(_spacing(lead, rear) > .7 and _spacing(lead, rear) < 2.2, "waiting gap" + tag)
	for car in [lead, rear]:
		var p = car[0].position
		check(car[6].center == Vector2(p.x, p.z), "model follows body" + tag)
	while cycle.elapsed < Cycle.PERIOD + 3.8:
		_tick(1)
		separation = minf(separation, _spacing(lead, rear))
	check(separation > .5, "no overlap" + tag)
	check(_remaining(rear, first) < -4. and lead[6].speed > 9., "green restarts queue" + tag)


# 使用车辆实际长度修正前后车的中心间距。
func _spacing(lead: Array, rear: Array) -> float:
	return (lead[1] - rear[1]) * lead[2] - _nose(lead) - _nose(rear)


# 黄灯亮起时无法稳停的车辆继续通过，留有余量的后车须及时停下。
func _amber():
	_reset()
	cycle.elapsed = Cycle.GO + .1
	var near = _car(east, 1, 3.)
	var far = _car(east, 1, 32.)
	check(cycle.color_at(first, true) == Cycle.AMBER, "amber start")
	_tick(60)
	check(_remaining(near, first) < -8. and near[6].speed > 12., "amber clears near car")
	_tick(225)
	check(cycle.color_at(first, true) == Cycle.RED, "amber turns red")
	check(far[6].speed < .1 and absf(_remaining(far, first) - .5) < .5, "amber stops far car")


# 同一交叉口横向来车停车时，纵向来车应按自己的灯色通行。
func _crossing():
	_reset()
	cycle.elapsed = Cycle.HALF + .1
	var hold = _car(east, -1, 24.)
	var go = _car(south, 1, 24.)
	_tick(220)
	check(_remaining(hold, first) >= .0 and hold[6].speed < .1, "horizontal red")
	check(_remaining(go, first) < -16. and go[6].speed > 10., "vertical green")


# 通过绿灯后忽略已经越过的路口，并在下一处错峰红灯前停车。
func _next_signal():
	_reset()
	cycle.elapsed = 4.
	var car = _car(east, 1, 14.)
	_tick(150)
	check(_remaining(car, first) < -15. and car[6].speed > 12., "first crossing cleared")
	_tick(270)
	var gap = _remaining(car, second)
	check(cycle.color_at(second, true) == Cycle.RED, "next light is red")
	check(gap >= .0 and gap < 1.1 and car[6].speed < .1, "next crossing stops")


# 关闭信号管制后，同一段道路的车辆应保持原有巡航速度。
func _disabled():
	_reset()
	cycle.elapsed = 13.
	cycle.disabled = true
	var car = _car(east, 1, 22.)
	_tick(165)
	check(_remaining(car, first) < -10. and car[6].speed > 13.9, "signals disabled")
