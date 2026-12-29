extends RefCounted
## 竞技赛的七辆对手车独立受击和换线，退出后不影响普通计时赛的参考车。
const Racer = preload("res://src/arena_racer.gd")
const COLORS = [
	Color("fb233d"),
	Color("a068f7"),
	Color("00cee0"),
	Color("e7effd"),
	Color("16eb92"),
	Color("ff701e"),
	Color("ff518f")
]
const GRID = [
	Vector2(1.3, -2.4),
	Vector2(7.7, 2.25),
	Vector2(9.1, -2.65),
	Vector2(15.7, 2.65),
	Vector2(17.1, -2.2),
	Vector2(23.7, 2.15),
	Vector2(25.1, -2.55)
]
var cars := []
var _order := []
var _visible := true


# 用四排双车错开的发车阵列在玩家左侧和前方生成七名对手。
func start(e):
	stop()
	_visible = true
	for i in GRID.size():
		var car = Racer.new()
		car.spawn(e, i, COLORS[i], GRID[i])
		cars.append(car)
		_order.append(car)


# 退出竞技赛时立即移除碰撞和车辆显示，并释放本场实例。
func stop():
	for car in cars:
		car.node.visible = false
		car.node.queue_free()
	cars.clear()
	_order.clear()


# 暂停时隐藏全部模型，继续时仅恢复赛道上尚未冲线的可见车辆。
func show_cars(e, enabled: bool):
	_visible = enabled
	for car in cars:
		car.draw(e, enabled)


# 让前车先行，从而避免后车被前车上一帧的碰撞体挡住。
static func _leader_first(a, b) -> bool:
	return a.distance > b.distance


# 保持车手索引稳定，按每车当前的弯道、净距和车速推进比赛。
func tick(e, dt: float, progress: float):
	if dt <= 0.:
		return
	e.last_bump = maxf(0., e.last_bump - dt)
	_order.sort_custom(_leader_first)
	for car in _order:
		if car.finished:
			continue
		car.pace(e, dt, progress, cars)
		car.move(e, dt, cars)
		car.draw(e, _visible)


# 在指定对手尚未冲线时施加普通命中、反击或破甲的冲量。
func strike(i: int, side: float, broken: bool, counter: bool = false):
	if i >= 0 and i < cars.size() and not cars[i].finished:
		cars[i].strike(side, broken, counter)


# 如果检查点被占用就沿赛道向后试探空位，避免玩家复位时与对手重叠。
func respawn(e):
	var start = 0. if e.checkpoint == 0 else e.route.gates[e.checkpoint - 1]
	for row in 8:
		var d = start - row * 6.
		var dir = e.route.direction(maxf(d, 0.))
		var origin = e.route.at(d) + dir * minf(0., d)
		for side in [0., 3.1, -3.1]:
			var p = origin + Vector2(-dir.y, dir.x) * side
			if not e.island.navigable(p) or e.island.hits(p, 1.2) != Vector3.ZERO:
				continue
			var clear = true
			for car in cars:
				if not car.finished and car.pos.distance_squared_to(p) < 30.25:
					clear = false
					break
			if clear:
				e.game.drive.teleport(p, dir)
				return
