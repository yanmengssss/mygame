extends RefCounted
## Coordinates on the horizontal XZ plane, north = -Z.
const CELL = 32.0
const RAIL_RADIUS = .16
const START = Vector2(-328, 152)
const CROSS = Vector2(4, -40)
const LOOP = [
	START,
	Vector2(-328, 44),
	Vector2(-310, -40),
	Vector2(-323, -140),
	Vector2(-281, -242),
	Vector2(-235, -296),
	Vector2(-95, -323),
	Vector2(4, -318),
	Vector2(103, -281),
	Vector2(194, -318),
	Vector2(289, -282),
	Vector2(342, -178),
	Vector2(320, -40),
	Vector2(347, 75),
	Vector2(318, 177),
	Vector2(228, 230),
	Vector2(176, 303),
	Vector2(54, 319),
	Vector2(-54, 283),
	Vector2(-177, 320),
	Vector2(-275, 298),
	Vector2(-324, 237)
]
const EAST_WEST = [
	LOOP[2],
	Vector2(-240, -40),
	Vector2(-120, -40),
	Vector2(-55, -40),
	CROSS,
	Vector2(88, -40),
	Vector2(169, -40),
	Vector2(222, -40),
	LOOP[12]
]
const NORTH_SOUTH = [
	LOOP[7],
	Vector2(4, -224),
	Vector2(4, -136),
	CROSS,
	Vector2(4, 62),
	Vector2(4, 156),
	Vector2(6, 246),
	LOOP[17]
]
const DISTRICT_NAMES = [
	"珊瑚湾",
	"白帆港",
	"城东公园",
	"风车岭",
	"金砂海滩",
	"星港市中心",
	"澄镜湖",
	"白鹭河谷",
	"云脊雪峰",
	"红杉林场",
	"湖滨小镇",
	"青岚山",
	"南岸大桥",
	"松风牧场",
	"溪涧瀑布"
]
const ROUTE_NAMES = ["海湾短途赛", "星港环城赛", "青岚爬坡赛", "澄镜湖环线", "跨区拉力赛"]
const LAKE = Vector2(982, -52)
const CITY_X = [-246, -192, -124, -70, 4, 57, 112]
const CITY_Z = [-237, -189, -138, -94, -40, 7, 56, 108, 166, 209, 254]
const LANDMARKS = [
	["珊瑚湾", Vector2(-328, 69)],
	["星港老街", Vector2(-192, -94)],
	["中央广场", Vector2(-124, 56)],
	["金砂海滩", Vector2(-177, 320)],
	["风车岭", Vector2(468, 233)],
	["澄镜湖", Vector2(639, -108)],
	["溪涧瀑布", Vector2(1307, -710)],
	["白鹭河谷", Vector2(941, 568)],
	["南岸大桥", Vector2(1058, 473)],
	["湖滨小镇", Vector2(1410, 54)],
	["青岚山顶", Vector2(1844, -415)],
	["云脊雪峰", Vector2(1898, -743)],
	["红杉林场", Vector2(1754, 552)],
	["松风牧场", Vector2(662, 707)]
]
const BEACON_ORDER = [0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 13, 8]
# First matching area wins. Specific districts come before the wider surrounding regions.
const REGIONS = [
	[10, Rect2(1320, -96, 340, 310)],
	[8, Rect2(1390, -1100, 1000, 500)],
	[11, Rect2(1430, -1100, 1000, 1100)],
	[9, Rect2(1460, 0, 1000, 1100)],
	[14, Rect2(877, -1100, 600, 539)],
	[6, Rect2(600, -451, 860, 754)],
	[12, Rect2(900, 420, 340, 100)],
	[13, Rect2(350, 360, 500, 750)],
	[7, Rect2(845, -1100, 690, 2220)],
	[0, Rect2(-430, -95, 160, 332)],
	[1, Rect2(-430, -1100, 566, 970)],
	[2, Rect2(342, -1100, 540, 1045)],
	[3, Rect2(240, -1100, 645, 2220)],
	[4, Rect2(-430, 238, 670, 840)],
	[2, Rect2(116, -1100, 134, 2175)]
]
const BOUNDS = Rect2(-390, -1080, 2670, 2100)
var roads: Array = []
var routes: Array = []
var beacons := PackedVector2Array()
var map_outline := PackedVector2Array()
var junctions := [LOOP[2], LOOP[7], LOOP[12], LOOP[17], CROSS]
var road_cells := {}
var junction_cells := {}
var graph = AStar2D.new()
var nav_count = 0
var lake_outline = PackedVector2Array()
var river_line = PackedVector2Array()
var obstacles := {}
var walls := {}
var rails := {}


class Road:
	var points := PackedVector2Array()
	var ends := PackedInt32Array([0])
	var lengths := PackedFloat32Array([0.0])
	var gates := PackedFloat32Array()
	var length := 0.0
	var width := 8.0
	var style := "highway"
	var label := ""

	func add(p: Vector2):
		if points.size() > 0:
			var d = points[-1].distance_to(p)
			if d < 0.02:
				return
			length += d
			lengths.append(length)
		points.append(p)

	func section(other: Road, start: int, finish: int):
		var i = other.ends[start]
		var end = other.ends[finish]
		var inc = signi(end - i)
		while i != end:
			add(other.points[i])
			i += inc
		add(other.points[end])

	func at(d: float) -> Vector2:
		d = clampf(d, 0.0, length)
		var i = clampi(lengths.bsearch(d), 1, points.size() - 1)
		return points[i - 1].lerp(points[i], (d - lengths[i - 1]) / (lengths[i] - lengths[i - 1]))

	func direction(d: float) -> Vector2:
		return (at(d + 2) - at(d - 2)).normalized()

	func mark():
		var n = ceili(length / 92.0)
		for k in range(1, n + 1):
			gates.append(length * k / n)


func _init():
	roads = [_sample(LOOP, true), _sample(EAST_WEST, false), _sample(NORTH_SOUTH, false)]
	_expand()
	_index()
	var short = Road.new()
	short.section(roads[0], 0, 2)
	short.section(roads[1], 0, 4)
	short.section(roads[2], 3, 7)
	short.section(roads[0], 17, -1)
	var sprint = by_name("青岚盘山路")
	var shore_lap = by_name("沿湖公路")
	var rally = Road.new()
	rally.section(roads[0], 12, 15)
	rally.section(by_name("南岸大桥"), 0, -1)
	rally.section(by_name("红杉大道"), -1, 0)
	routes = [short, roads[0], sprint, shore_lap, rally]
	for r in routes:
		r.mark()
	# Save bits retain their order even if destinations in the map menu move.
	for index in BEACON_ORDER:
		beacons.append(LANDMARKS[index][1])
	_outlines()


func by_name(label: String) -> Road:
	for road in roads:
		if road.label == label:
			return road
	return null


func _add(
	label: String, keys: Array, half: float = 6.0, style: String = "country", closed: bool = false
):
	var road = _sample(keys, closed)
	road.width = half
	road.style = style
	road.label = label
	roads.append(road)


func _expand():
	roads[0].label = "滨海大道"
	roads[1].label = "港城路"
	roads[2].label = "中央大道"
	# A connected grid. Even-numbered streets handle through traffic.
	for i in CITY_Z.size():
		var z = CITY_Z[i]
		if z == -40:
			continue
		var a = _loop_edge(z, true)
		var c = _loop_edge(z, false)
		_add(
			"横街",
			[a, Vector2(-200, z), Vector2(48, z), c],
			3.35 if i % 2 else 6.1,
			"alley" if i % 2 else "avenue"
		)
	for i in CITY_X.size():
		var x = CITY_X[i]
		if x == 4:
			continue
		var a = _loop_edge(x, true, true)
		var c = _loop_edge(x, false, true)
		_add(
			"纵街",
			[a, Vector2(x, -130), Vector2(x, 126), c],
			3.15 if i % 2 else 6.35,
			"alley" if i % 2 else "avenue"
		)
	_add("港湾东路", [Vector2(216, -306), Vector2(216, -40), Vector2(216, 236)], 5.0, "avenue")
	_add("湖西大道", [LOOP[12], Vector2(448, -55), Vector2(554, -122), Vector2(639, -108)], 8.0)
	_add(
		"沿湖公路",
		[
			Vector2(639, -108),
			Vector2(699, -230),
			Vector2(819, -324),
			Vector2(952, -347),
			Vector2(1111, -386),
			Vector2(1281, -313),
			Vector2(1358, -176),
			Vector2(1410, 54),
			Vector2(1327, 168),
			Vector2(1200, 246),
			Vector2(1065, 276),
			Vector2(906, 264),
			Vector2(733, 216),
			Vector2(649, 112),
			Vector2(618, 21)
		],
		6.7,
		"country",
		true
	)
	_add(
		"风车公路",
		[LOOP[14], Vector2(396, 183), Vector2(468, 233), Vector2(571, 195), Vector2(649, 112)],
		6.4
	)
	_add(
		"北郊公路",
		[
			LOOP[10],
			Vector2(363, -373),
			Vector2(440, -431),
			Vector2(546, -402),
			Vector2(593, -312),
			Vector2(699, -230)
		]
	)
	_add(
		"西岭林道",
		[
			Vector2(440, -431),
			Vector2(407, -563),
			Vector2(531, -661),
			Vector2(676, -636),
			Vector2(797, -712),
			Vector2(938, -629),
			Vector2(922, -500),
			Vector2(952, -347)
		],
		4.75,
		"trail"
	)
	_add(
		"白鹭北桥",
		[Vector2(922, -500), Vector2(1061, -490), Vector2(1264, -484), Vector2(1372, -534)],
		6.4
	)
	_add(
		"瀑布小径",
		[
			Vector2(1264, -484),
			Vector2(1267, -573),
			Vector2(1172, -626),
			Vector2(1208, -693),
			Vector2(1307, -710),
			Vector2(1386, -653),
			Vector2(1372, -534)
		],
		4.4,
		"trail"
	)
	_add(
		"云脊公路",
		[
			Vector2(1372, -534),
			Vector2(1443, -675),
			Vector2(1500, -824),
			Vector2(1653, -873),
			Vector2(1817, -822),
			Vector2(1898, -743),
			Vector2(2046, -662),
			Vector2(2088, -488),
			Vector2(2022, -371),
			Vector2(2063, -233),
			Vector2(2016, -72),
			Vector2(2074, 134),
			Vector2(1923, 246)
		],
		6.3
	)
	_add(
		"青岚盘山路",
		[
			Vector2(1358, -176),
			Vector2(1473, -137),
			Vector2(1559, -191),
			Vector2(1629, -247),
			Vector2(1645, -335),
			Vector2(1573, -418),
			Vector2(1613, -477),
			Vector2(1730, -432),
			Vector2(1762, -334),
			Vector2(1835, -279),
			Vector2(1904, -334),
			Vector2(1844, -415),
			Vector2(1784, -507),
			Vector2(1860, -568),
			Vector2(1976, -503),
			Vector2(2022, -371)
		],
		6.0
	)
	_add(
		"银松山道",
		[Vector2(1372, -534), Vector2(1424, -430), Vector2(1410, -282), Vector2(1358, -176)],
		4.4,
		"trail"
	)
	_add(
		"红杉大道",
		[
			Vector2(1410, 54),
			Vector2(1514, 54),
			Vector2(1622, 54),
			Vector2(1742, 10),
			Vector2(1840, 119),
			Vector2(1923, 246),
			Vector2(1903, 398),
			Vector2(1754, 552),
			Vector2(1636, 517),
			Vector2(1520, 447),
			Vector2(1357, 485)
		],
		7.0
	)
	_add(
		"南岸大桥",
		[
			Vector2(228, 230),
			Vector2(331, 343),
			Vector2(455, 437),
			Vector2(639, 393),
			Vector2(809, 467),
			Vector2(947, 473),
			Vector2(1220, 473),
			Vector2(1357, 485)
		],
		8.0
	)
	_add(
		"白鹭西岸",
		[
			Vector2(906, 264),
			Vector2(936, 348),
			Vector2(947, 473),
			Vector2(941, 568),
			Vector2(834, 686),
			Vector2(775, 817),
			Vector2(696, 902),
			Vector2(587, 851),
			Vector2(662, 707),
			Vector2(686, 568),
			Vector2(639, 393)
		],
		5.1
	)
	_add(
		"牧场小路",
		[
			Vector2(331, 343),
			Vector2(356, 530),
			Vector2(477, 668),
			Vector2(662, 707),
			Vector2(834, 686)
		],
		4.4,
		"trail"
	)
	_add(
		"白鹭东岸",
		[
			Vector2(1200, 246),
			Vector2(1256, 352),
			Vector2(1220, 473),
			Vector2(1127, 644),
			Vector2(1079, 801),
			Vector2(1253, 886),
			Vector2(1472, 808),
			Vector2(1696, 814),
			Vector2(1856, 703),
			Vector2(1754, 552)
		],
		5.7
	)
	_add(
		"南湾林道",
		[
			Vector2(1253, 886),
			Vector2(1315, 746),
			Vector2(1302, 658),
			Vector2(1357, 485),
			Vector2(1473, 317),
			Vector2(1514, 201),
			Vector2(1514, 162)
		],
		4.8,
		"trail"
	)
	_add(
		"观湖台",
		[Vector2(639, -108), Vector2(533, -220), Vector2(501, -302), Vector2(593, -312)],
		4.0,
		"trail"
	)
	for z in [-54, 0, 108, 162]:
		_add(
			"湖滨街",
			[Vector2(1408 if z < 100 else 1360, z), Vector2(1514, z), Vector2(1622, z)],
			4.1,
			"avenue"
		)
	for x in [1459, 1514, 1568, 1622]:
		_add(
			"湖滨巷",
			[Vector2(x, -54), Vector2(x, 54), Vector2(x, 162)],
			3.25 if x != 1514 else 5.5,
			"alley" if x != 1514 else "avenue"
		)


func _loop_edge(value: float, low: bool, vertical: bool = false) -> Vector2:
	var pts = roads[0].points
	for i in range(1, pts.size()):
		var a = pts[i - 1]
		var b = pts[i]
		if (a.y < 0 if vertical else a.x < 0) != low:
			continue
		var u = a.x if vertical else a.y
		var v = b.x if vertical else b.y
		if (value - u) * (value - v) <= 0 and u != v:
			return a.lerp(b, (value - u) / (v - u))
	return Vector2.ZERO


func _index():
	var samples = {}
	graph.reserve_space(12500)
	for road in roads:
		var first = nav_count
		for i in road.points.size():
			var p = road.points[i]
			var id = nav_count
			graph.add_point(id, p, 1.23 if road.style == "trail" else 1.0)
			nav_count += 1
			if i > 0:
				graph.connect_points(id - 1, id)
			var s = Vector2i((p / 6.0).floor())
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					for other in samples.get(s + Vector2i(dx, dz), []):
						if (
							other >= first
							or p.distance_squared_to(graph.get_point_position(other)) > 17.7
						):
							continue
						graph.connect_points(other, id)
						if not near_junction(p, 9.0):
							_add_junction(p)
			if not samples.has(s):
				samples[s] = []
			samples[s].append(id)
			if i == 0:
				continue
			var a = road.points[i - 1]
			var entry = [a, p, (p - a).normalized(), road, i - 1]
			var key = _cell(a)
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var c = key + Vector2i(dx, dz)
					if not road_cells.has(c):
						road_cells[c] = []
					road_cells[c].append(entry)
		if road.points[0].distance_to(road.points[-1]) < 2:
			graph.connect_points(first, nav_count - 1)
	for j in junctions:
		_add_junction(j)


func _add_junction(p: Vector2):
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var c = _cell(p) + Vector2i(dx, dz)
			if not junction_cells.has(c):
				junction_cells[c] = []
			junction_cells[c].append(p)


func navigate(from: Vector2, to: Vector2) -> PackedVector2Array:
	return graph.get_point_path(graph.get_closest_point(from), graph.get_closest_point(to))


func _outlines():
	for x in range(-365, 2260, 12):
		var top = -30.0
		for i in 9:
			top -= shore(Vector2(x, top))
		map_outline.append(Vector2(x, top))
	for x in range(2259, -366, -12):
		var bottom = 0.0
		for i in 9:
			bottom += shore(Vector2(x, bottom))
		map_outline.append(Vector2(x, bottom))
	for i in 120:
		var v = Vector2.from_angle(i * TAU / 120)
		var d = 285.0
		for n in 6:
			d -= lake(LAKE + v * d)
		lake_outline.append(LAKE + v * d)
	for z in range(-759, 1001, 11):
		river_line.append(Vector2(river_x(z), z))


func _sample(keys: Array, loop: bool) -> Road:
	var road = Road.new()
	var n = keys.size()
	for i in range(n if loop else n - 1):
		var a = keys[(i - 1 + n) % n] if loop or i > 0 else keys[i] * 2 - keys[i + 1]
		var b = keys[i]
		var c = keys[(i + 1) % n]
		var d = keys[(i + 2) % n] if loop or i + 2 < n else c * 2 - b
		var steps = ceili(b.distance_to(c) / 4.2)
		for j in steps:
			road.add(b.cubic_interpolate(c, a, d, float(j) / steps))
		road.ends.append(road.points.size())
	road.add(keys[0] if loop else keys[-1])
	return road


static func _cell(p: Vector2) -> Vector2i:
	return Vector2i((p / CELL).floor())


static func shore(p: Vector2) -> float:
	var q = p.abs() - Vector2(218, 210)
	var q2 = (p - Vector2(1200, -30)).abs() - Vector2(724, 684)
	var d = 151.0 - minf(maxf(q.x, q.y), 0.0) - q.max(Vector2.ZERO).length()
	var e = 334.0 - minf(maxf(q2.x, q2.y), 0.0) - q2.max(Vector2.ZERO).length()
	return maxf(d, e) + sin(p.y * 0.031) * 6 + sin(p.x * 0.039) * 5


static func lake(p: Vector2) -> float:
	var d = (p - LAKE) / Vector2(311, 238)
	return (d.length() - 1.0) * 252.0 + 10 * sin(p.x * .029) + 9 * cos(p.y * .038)


static func river_x(z: float) -> float:
	if z < 0:
		return 1050.0 + 84.0 * sin((z + 270.0) * .011) - .35 * (z + 260.0)
	return 1015.0 + 93.0 * sin((z - 200.0) / 113.0) + 24.0 * sin(z / 66.0)


static func river_width(z: float) -> float:
	return (
		15. + 6. * sin(z * .023)
		if z < 0
		else 29. + 8. * cos(z * .022) + maxf(0.0, (z - 795.0) * .19)
	)


static func bank(p: Vector2) -> float:
	if p.x < 480 or p.x > 1590:
		return 600.0
	var q = absf(p.x - river_x(p.y)) - river_width(p.y)
	return minf(lake(p), maxf(q, -757. - p.y))


static func height(p: Vector2) -> float:
	var border = shore(p)
	var base = 3.18 + .72 * sin(p.x * .018) * cos(p.y * .022) + .41 * cos(p.y * .032 + p.x * .022)
	if p.x > 106:
		var u = (p - Vector2(1820, -430)) / Vector2(306, 360)
		var v = (p - Vector2(1650, -837)) / Vector2(270, 169)
		var w = (p - Vector2(1770, 515)) / Vector2(317, 332)
		var q = (p - Vector2(552, -656)) / Vector2(277, 314)
		var m = (p - Vector2(438, 235)) / Vector2(196, 169)
		var ridges = (
			153. * exp(-u.length_squared())
			+ 118. * exp(-v.length_squared())
			+ 51. * exp(-w.length_squared())
		)
		ridges += 90. * exp(-q.length_squared()) + 22. * exp(-m.length_squared())
		var fall = .5 + .5 * sin(p.x * .013) * cos(p.y * .017)
		var hills = (
			(4.8 + fall * 8 + sin(p.y * .033 + p.x * .018) * 2.75) * smoothstep(60., 185., bank(p))
		)
		var rise = (
			smoothstep(106., 341., p.x)
			* (2.6 + (ridges * (.951 + fall * .063) + hills * .76) * smoothstep(4., 116., bank(p)))
		)
		var town = (p - Vector2(1517, 54)).abs() - Vector2(117, 122)
		base += lerpf(10.0, rise, smoothstep(0., 92., maxf(town.x, town.y)))
	return base * smoothstep(-6., 28., border) - maxf(0., -border) * .48


static func land(p: Vector2) -> float:
	var b = bank(p)
	return height(p) * smoothstep(-1., 15., b) - maxf(-b, 0.) * .23


static func ground(p: Vector2, lift: float = 0.0) -> Vector3:
	return Vector3(p.x, height(p) + lift, p.y)


static func district(p: Vector2) -> int:
	if p.distance_to(Vector2(1307, -710)) < 142:
		return 14
	for area in REGIONS:
		if area[1].has_point(p):
			return area[0]
	return 5


func navigable(p: Vector2, road = null) -> bool:
	if shore(p) < 1.2:
		return false
	if bank(p) > 4.2:
		return true
	if road == null:
		road = nearest(p)
	return road.dist < road.width - .25


func near_junction(p: Vector2, r: float = 21.0) -> bool:
	for j in junction_cells.get(_cell(p), []):
		if p.distance_squared_to(j) < r * r:
			return true
	return false


func nearest(p: Vector2, global: bool = false) -> Dictionary:
	var best = INF
	var point = Vector2.ZERO
	var tangent = Vector2.UP
	var segment = null
	for s in road_cells.get(_cell(p), []):
		var q = Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
		var d = p.distance_squared_to(q)
		if d < best:
			best = d
			point = q
			tangent = s[2]
			segment = s
	if global and segment == null:
		for road in roads:
			for i in range(1, road.points.size()):
				var a = road.points[i - 1]
				var b = road.points[i]
				var q = Geometry2D.get_closest_point_to_segment(p, a, b)
				var d = p.distance_squared_to(q)
				if d < best:
					best = d
					point = q
					tangent = (b - a).normalized()
	return {
		"p": point,
		"dir": tangent,
		"dist": sqrt(best),
		"width": segment[3].width if segment else 0.0,
		"road": segment[3] if segment else null
	}


func block(p: Vector2, r: float) -> void:
	var k = _cell(p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var index = k + Vector2i(dx, dz)
			if not obstacles.has(index):
				obstacles[index] = []
			obstacles[index].append(Vector3(p.x, r, p.y))


func block_rect(box: Rect2) -> void:
	var start = _cell(box.position - Vector2.ONE * 3.)
	var finish = _cell(box.end + Vector2.ONE * 3.)
	for x in range(start.x, finish.x + 1):
		for z in range(start.y, finish.y + 1):
			var k = Vector2i(x, z)
			if not walls.has(k):
				walls[k] = []
			walls[k].append(box)


# 将护栏全长录入覆盖车身半径的邻近网格，保留连续的接触面。
func block_rail(a: Vector2, b: Vector2):
	var start = _cell(a.min(b) - Vector2.ONE * 3.0)
	var finish = _cell(a.max(b) + Vector2.ONE * 3.0)
	var segment = [a, b]
	for x in range(start.x, finish.x + 1):
		for z in range(start.y, finish.y + 1):
			var key = Vector2i(x, z)
			if not rails.has(key):
				rails[key] = []
			rails[key].append(segment)


# 圆心位于墙内时按最短离开方向解穿，避免在中心或墙角得到零法线。
static func rect_hit(p: Vector2, radius: float, box: Rect2) -> Vector3:
	var delta = p - p.clamp(box.position, box.end)
	if delta.length_squared() >= radius * radius:
		return Vector3.ZERO
	if delta != Vector2.ZERO:
		var n = delta.normalized()
		return Vector3(n.x, radius - delta.length(), n.y)
	var offset = p - box.get_center()
	var depth = box.size * .5 - offset.abs()
	if depth.x < depth.y:
		return Vector3(1.0 if offset.x >= 0.0 else -1.0, radius + depth.x, 0.0)
	return Vector3(0.0, radius + depth.y, 1.0 if offset.y >= 0.0 else -1.0)


# 检查建筑、护栏和圆形障碍物对点状探针的阻挡。
func hits(p: Vector2, radius: float) -> Vector3:
	var key = _cell(p)
	for box in walls.get(key, []):
		var hit = rect_hit(p, radius, box)
		if hit != Vector3.ZERO:
			return hit
	for rail in rails.get(key, []):
		var delta = p - Geometry2D.get_closest_point_to_segment(p, rail[0], rail[1])
		if delta.length_squared() < (radius + RAIL_RADIUS) ** 2:
			var n = (
				delta.normalized()
				if delta != Vector2.ZERO
				else (rail[1] - rail[0]).orthogonal().normalized()
			)
			return Vector3(n.x, radius + RAIL_RADIUS - delta.length(), n.y)
	for obj in obstacles.get(key, []):
		var delta = p - Vector2(obj.x, obj.z)
		var reach = obj.y + radius
		if delta.length_squared() < reach * reach:
			var norm = delta.normalized() if delta.length_squared() > 0.00001 else Vector2.UP
			return Vector3(norm.x, reach - delta.length(), norm.y)
	return Vector3.ZERO
