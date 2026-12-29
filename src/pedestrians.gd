extends Node3D
## 市民走在预先检查过的短路段上，靠近玩家的街区才使用人物实例。
const Island = preload("res://src/island.gd")
const Person = preload("res://src/person.gd")
const CAPACITY = 20
const DISTRICT = Rect2(-422, -310, 610, 635)
const PLAZA = Vector2i(2, 6)
var _island
var _reserved: Array
var _blocks := {}
var _routes := []
var _active := {}
var _spare := []
var _clock := 0.
var _camera := Vector2.INF
var _focus := Vector2.INF
var _rng := RandomNumberGenerator.new()


# 依照现有街区和摊位位置划出步行路线，保持城市生成的随机序列不变。
func setup(g, reserved: Array):
	_island = g.island
	_reserved = reserved
	_rng.seed = 5172
	var city = preload("res://src/city.gd").new()
	for i in Island.CITY_X.size() - 1:
		for j in Island.CITY_Z.size() - 1:
			_block(city, i, j)
	for x in [-344., -340., -313., -308.]:
		_scan(Vector2(x, 54), Vector2(x, 202), true)
	for i in CAPACITY:
		var node = Person.new()
		add_child(node)
		node.create(g.stage, 4 + i % 12)
		node.visible = false
		_spare.append(node)


# 对齐市区模型的砖面、广场和人行道，给街角留出退让空间。
func _block(city, i: int, j: int):
	var xs = Island.CITY_X
	var zs = Island.CITY_Z
	var start = Vector2(
		xs[i] + city._margin(xs[i], i, false), zs[j] + city._margin(zs[j], j, false)
	)
	var end = Vector2(
		xs[i + 1] - city._margin(xs[i + 1], i + 1, false),
		zs[j + 1] - city._margin(zs[j + 1], j + 1, false)
	)
	var key = Vector2i(i, j)
	var rect = Rect2(start, end - start)
	var park = key == PLAZA or (i * 3 + j * 7) % 19 == 3
	_blocks[key] = {"rect": rect, "y": Island.height(rect.get_center()), "park": park}
	for x in [start.x + .87, end.x - .87]:
		_scan(Vector2(x, start.y + 3.4), Vector2(x, end.y - 3.4))
	for z in [start.y + .87, end.y - .87]:
		_scan(Vector2(start.x + 3.4, z), Vector2(end.x - 3.4, z))
	if park:
		for z in [start.y + 6., end.y - 6.]:
			_scan(Vector2(start.x + 4., z), Vector2(end.x - 4., z))


# 采用人物脚下可见的铺装高度，铺装外依次检查车道和天然地面。
func floor_y(p: Vector2) -> float:
	var key = Vector2i(Island.CITY_X.bsearch(p.x) - 1, Island.CITY_Z.bsearch(p.y) - 1)
	var block = _blocks.get(key)
	if block and block.rect.grow(.325).has_point(p):
		var inner = block.park and block.rect.grow(-1.5).has_point(p)
		return maxf(Island.land(p), block.y + (.395 if inner else .293))
	var road = _island.nearest(p)
	if road.dist <= road.width:
		var lift = .19 if road.road.style in ["alley", "trail"] else .23
		return Island.height(p) + lift
	return Island.land(p)


# 跳过墙、树池、街边摊位和剧情人物所在区域，沿海额外检查弯道距离。
func _clear(p: Vector2, coast: bool, straight: bool = false) -> bool:
	if _island.hits(p, .71) != Vector3.ZERO:
		return false
	for npc in _reserved:
		if p.distance_squared_to(npc) < 6.76:
			return false
	if straight:
		return true
	var road = _island.nearest(p)
	return road.dist > road.width + (1.15 if coast else .6) and (not coast or Island.shore(p) > 4.)


# 逐段检查街道边缘，将被花坛等物体分隔的步道拆成独立路线。
func _scan(a: Vector2, b: Vector2, coast: bool = false):
	var steps = ceili(a.distance_to(b) / .81)
	# 纵横街巷使用直线网格，经过两条弯曲干道时再逐点测量沥青边界。
	var offset = (Island.CROSS - Island.CROSS.clamp(a.min(b), a.max(b))).abs()
	var straight = not coast and minf(offset.x, offset.y) > 14.
	var prev = -1
	for k in steps + 2:
		if k <= steps and _clear(a.lerp(b, float(k) / steps), coast, straight):
			if prev < 0:
				prev = k
			continue
		if prev >= 0:
			var first = a.lerp(b, float(prev) / steps)
			var last = a.lerp(b, float(k - 1) / steps)
			_routes_on(first, last)
			prev = -1


# 长步道分组使用，聊天的两人面对面站在同一路段中央。
func _routes_on(a: Vector2, b: Vector2):
	var span = a.distance_to(b)
	if span < 3.8:
		return
	var groups = maxi(1, roundi(span / 17.))
	var length = span / groups
	var dir = a.direction_to(b)
	for i in groups:
		var center = a + dir * ((i + .5) * length)
		var pair = _rng.randf() < .175
		var members = [-.72, .72] if pair else [0.]
		for offset in members:
			_routes.append(
				{
					"center": center + dir * offset,
					"dir": dir * (-signf(offset) if pair else 1.),
					"span": 0. if pair else length - 1.5,
					"pace": _rng.randf_range(1.06, 1.41),
					"phase": _rng.randf_range(0., 50.)
				}
			)


# 仅在跨过若干米或快速传送后更换远端人选，已有近处市民沿用同一个模型。
func _choose(focus: Vector2):
	_focus = focus
	var nearby = []
	if DISTRICT.has_point(focus):
		for i in _routes.size():
			var d = _routes[i].center.distance_squared_to(focus)
			if d < 68. * 68.:
				nearby.append(Vector2(d * (.79 if _active.has(i) else 1.), i))
		nearby.sort()
	var chosen = {}
	for j in mini(CAPACITY, nearby.size()):
		chosen[int(nearby[j].y)] = true
	for i in _active.keys():
		if not chosen.has(i):
			var person = _active[i].node
			person.visible = false
			_spare.append(person)
			_active.erase(i)
	for i in chosen:
		if not _active.has(i):
			_active[i] = {
				"node": _spare.pop_back(),
				"wave": 0.,
				"greet": 0.,
				"wait": 0.,
				"offset": 0.,
				"next": 0.,
				"stride": 0.
			}


# 城外只在离开街区时回收一次模型，城内根据距离调整动画更新频率。
func update(g, dt: float, focus: Vector2, honk: bool):
	_clock += dt
	if not DISTRICT.has_point(focus) and _active.is_empty():
		_focus = Vector2.INF
		return
	_camera = Vector2.INF
	if focus != g.drive.pos:
		_camera = Vector2(g.camera.position.x, g.camera.position.z)
	if focus.distance_squared_to(_focus) >= 25.:
		_choose(focus)
	for i in _active:
		var item = _active[i]
		var route = _routes[i]
		var far = route.center.distance_squared_to(focus) > 27. * 27.
		item.next -= dt
		if far and item.next > 0. and not honk:
			continue
		item.next = .083 if far else 0.
		_move(g.drive, route, item, focus, honk, maxf(dt, item.next))


# 按步长往返散步，端点驻足片刻，聊天的两人偶尔配合手势。
func _move(d, r, item, focus: Vector2, honk: bool, dt: float):
	var t = _clock + r.phase
	var trip = r.span / r.pace
	if item.greet > 0.:
		item.wait += dt
	var cycle = fposmod(t - item.wait, (trip + 2.25) * 2.)
	var forward = cycle < trip + 2.25
	var phase = fmod(cycle, trip + 2.25)
	var dir = r.dir if forward or r.span == 0. else -r.dir
	var along = clampf(phase * r.pace, 0., r.span) - r.span * .5
	var p = r.center + dir * along
	var moving = phase < trip
	item.greet = maxf(0., item.greet - dt)
	if honk and p.distance_squared_to(focus) <= 21. * 21.:
		item.greet = 1.9
	var greeting = item.greet > .0
	if greeting:
		dir = p.direction_to(focus)
		moving = false
	elif not moving and r.span > 0.:
		dir = dir.rotated(.64)
	var offset = _dodge(d, p, r.dir, focus)
	item.offset = move_toward(item.offset, offset, (5. if offset != 0. else 1.25) * dt)
	p += r.dir.orthogonal() * item.offset
	var node = item.node
	var delta = p - d.pos
	var near_car = absf(delta.dot(d.forward())) < 2.85 and absf(delta.cross(d.forward())) < 1.57
	if near_car or _obscures(p, focus) or (item.offset != 0. and not _clear(p, false)):
		node.visible = false
		return
	var yaw = atan2(-dir.x, -dir.y)
	node.rotation.y = rotate_toward(node.rotation.y, yaw, dt * 5.) if node.visible else yaw
	node.position = Vector3(p.x, floor_y(p), p.y)
	node.visible = true
	var talk = r.span == 0. and fmod(t, 8.7) < 1.55
	item.wave = move_toward(item.wave, 1. if greeting else (.42 if talk else 0.), dt * 4.)
	item.stride = move_toward(item.stride, 1. if moving else 0., dt * 5.)
	node.animate(t * r.pace / 1.27, item.stride, item.wave)


# 步行和交谈时确保贴近镜头的人物不会与车手重叠或挡住说话者。
func _obscures(p: Vector2, focus: Vector2) -> bool:
	if _camera == Vector2.INF or p.distance_squared_to(focus) > 49.:
		return false
	var near = Geometry2D.get_closest_point_to_segment(p, _camera, focus)
	return p.distance_squared_to(near) < .61


# 预判车辆短时轨迹并向人行道空闲一侧退让，步行遇到玩家时也会避开。
func _dodge(d, p: Vector2, dir: Vector2, focus: Vector2) -> float:
	var ahead = d.pos + d.forward() * d.speed * .48
	var near = Geometry2D.get_closest_point_to_segment(p, d.pos, ahead)
	var delta = p - near
	if _camera != Vector2.INF and p.distance_squared_to(focus) < 2.5 * 2.5:
		delta = p - focus
	elif delta.length_squared() >= 3.25 * 3.25:
		return 0.
	var side = dir.orthogonal()
	var sign_dir = -1. if side.dot(delta) < 0. else 1.
	for offset in [sign_dir, .83 * sign_dir, -sign_dir, -.83 * sign_dir]:
		var q = p + side * offset
		if _clear(q, false):
			return offset
	return 0.
