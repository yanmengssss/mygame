extends RefCounted
## 城区直行信号按路口错峰，灯面、车流、交警和倒计时共享一个时钟。
const Island = preload("res://src/island.gd")
const RED = 0
const AMBER = 1
const GREEN = 2
const GO = 8.
const CLEAR = 10.5
const HALF = 12.
const PERIOD = 2. * HALF
const LINE = 4.
const CENTERS = [
	Vector2(-192, -94),
	Vector2(-124, 56),
	Vector2(4, -40),
	Vector2(-192, 56),
	Vector2(-246, -40),
	Vector2(-246, 166),
	Vector2(-124, -138),
	Vector2(4, 166),
	Vector2(-124, -40),
	Vector2(4, 56),
	Vector2(-124, -94),
	Vector2(4, -94)
]
var junctions := []
var elapsed := 0.
var disabled := false
var links := {}
var lanes := {}


# 用道路半宽将停止线与实际横纵路缘对齐。
func _init():
	for i in CENTERS.size():
		var p: Vector2 = CENTERS[i]
		var x = Island.CITY_X.find(int(p.x))
		var y = Island.CITY_Z.find(int(p.y))
		var across = 8. if p.x == 4. else (6.35 if x % 2 == 0 else 3.15)
		var along = 8. if p.y == -40. else (6.1 if y % 2 == 0 else 3.35)
		junctions.append(
			{"center": p, "half": Vector2(across, along), "offset": fmod(i * 5.7, PERIOD)}
		)


# 将两组信号错开半个周期，保留双向全红的清场时间。
func phase(i: int, horizontal: bool) -> float:
	return fposmod(elapsed + junctions[i].offset + (0. if horizontal else HALF), PERIOD)


# 返回红黄绿灯序号，封闭赛道期间让灯面熄灭。
func color_at(i: int, horizontal: bool) -> int:
	if disabled:
		return -1
	var t = phase(i, horizontal)
	return GREEN if t < GO else (AMBER if t < CLEAR else RED)


# 显示当前灯色剩余的整秒数。
func seconds(i: int, horizontal: bool) -> int:
	var t = phase(i, horizontal)
	return ceili((GO if t < GO else (CLEAR if t < CLEAR else PERIOD)) - t)


# 将进入每个路口的距离投影到车流所在道路，避免逐帧全城搜索。
func map_lane(road):
	if links.has(road):
		return
	var stops = []
	links[road] = stops
	lanes[road] = []
	for i in junctions.size():
		var j = junctions[i]
		for n in range(1, road.points.size()):
			var a: Vector2 = road.points[n - 1]
			var b: Vector2 = road.points[n]
			var p = Geometry2D.get_closest_point_to_segment(j.center, a, b)
			if p.distance_squared_to(j.center) > .10:
				continue
			var horizontal = absf(a.x - b.x) > absf(a.y - b.y)
			var edge = (j.half.x if horizontal else j.half.y) + LINE
			stops.append([i, horizontal, road.lengths[n - 1] + a.distance_to(p), edge])
			break


# 给车流登记同路车辆，待红灯时按车身实际长度排队。
func register(data: Array):
	var road = data[4]
	map_lane(road)
	if not links[road].is_empty():
		lanes[road].append(data)


# 按前方停止线和同向前车计算净距，黄灯已经来不及停稳时让车辆通过。
func clearance(data: Array) -> float:
	var path = data[4]
	if disabled or not links.has(path) or links[path].is_empty():
		return INF
	var body = data[6]
	var nose = body.radius + body.half_axis
	var gap = INF
	for stop in links[path]:
		var distance = (stop[2] - data[1]) * data[2] - stop[3] - nose
		if distance < -.05 or distance > 56.:
			continue
		var state = color_at(stop[0], stop[1])
		if state == GREEN or (state == AMBER and distance < body.speed * body.speed / 19.):
			continue
		gap = minf(gap, maxf(0., distance - .48))
	for other in lanes[path]:
		if other[2] != data[2]:
			continue
		var ahead = (other[1] - data[1]) * data[2]
		if ahead > 0. and ahead < 52.:
			var lead = other[6]
			gap = minf(gap, maxf(.0, ahead - nose - lead.radius - lead.half_axis - 1.45))
	return gap
