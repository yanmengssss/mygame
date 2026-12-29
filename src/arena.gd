extends RefCounted
## 八车同场按通过的检查点和路程排位，近距离交锋只改变车辆状态。
const NAMES = ["赤焰", "幻影", "飞鱼", "极昼", "雷鸣", "疾风", "黑曜"]
const FIELD_SIZE = 8
const ARMOR = 3
const REACH = 8.
const COOLDOWN = 1.65
const WARN_TIME = .98
const FLASH_TIME = .82
var pack = preload("res://src/arena_pack.gd").new()
var pulse = preload("res://src/arena_pulse.gd").new()
var best = [0, 0, 0, 0, 0]
var wins = 0
var first_win = false
var rank = FIELD_SIZE
var progress = 0.
var armor = ARMOR
var health = []
var hits = 0
var breaks = 0
var counters = 0
var target = -1
var cooldown = 0.
var warning = -1
var warn_left = 0.
var stun = 0.
var respawn_left = 0.
var notice = ""
var flash = 0.
var hurt = false
var countered = false
var hit_index = -1
var _next_attack = 0.
var _pending = 0.
var _normal = Vector2.ZERO


# 重开只清空本场数据，保留所有赛道的历史最佳。
func start(e):
	hits = 0
	breaks = 0
	counters = 0
	first_win = false
	armor = ARMOR
	health.resize(NAMES.size())
	health.fill(ARMOR)
	progress = 0.
	_clear()
	pack.start(e)
	_rank()


# 切断上一场或上次复位前尚未落下的攻击与镜头反馈。
func _clear():
	cooldown = 0.
	stun = 0.
	respawn_left = 0.
	target = -1
	warning = -1
	warn_left = 0.
	flash = 0.
	hit_index = -1
	hurt = false
	countered = false
	notice = ""
	_next_attack = 1.45
	_pending = 0.
	pulse.reset()


# 比赛结束或切换模式时隐藏全部对手和冲击光效。
func stop():
	pack.stop()
	_clear()


# 切换车库和地图时同时隐藏对手与尚未消散的光弧。
func show_cars(e, showing: bool):
	pack.show_cars(e, showing)
	if pulse.beam:
		pulse.beam.visible = showing and pulse.lifetime > 0.


# 复位时让对手继续前进，玩家原地罚停三秒。
func respawn(e):
	_clear()
	armor = maxi(1, armor)
	respawn_left = 3.
	progress = _project(e)
	pack.respawn(e)
	_rank()


# 仅在已过门与下一扇门之间投影，避免抄近路跳过检查点抢名次。
func _project(e) -> float:
	var route = e.route
	var begin = route.gates[e.checkpoint - 1] if e.checkpoint > 0 else 0.
	var end = route.gates[e.checkpoint]
	var index = maxi(1, route.lengths.bsearch(begin))
	var pos = e.game.drive.pos
	var nearest = INF
	var along = begin
	while index < route.points.size() and route.lengths[index - 1] < end:
		var from = route.points[index - 1]
		var pt = Geometry2D.get_closest_point_to_segment(pos, from, route.points[index])
		var dist = pos.distance_squared_to(pt)
		if dist < nearest:
			nearest = dist
			along = route.lengths[index - 1] + pt.distance_to(from)
		index += 1
	return clampf(along, begin, end)


# 已经冲线的对手保持领先，其他车按当前赛段投影排名。
func _rank():
	rank = 1
	for car in pack.cars:
		if car.finished or car.distance > progress:
			rank += 1


# 结算时只计算先于玩家冲线的对手，并记录首胜车漆与最佳名次。
func finish(e):
	progress = e.route.length
	_rank()
	e.result_won = rank == 1
	e.new_record = best[e.route_id] == 0 or rank < best[e.route_id]
	if e.new_record:
		best[e.route_id] = rank
	if e.result_won:
		first_win = wins == 0
		wins += 1
	_clear()


# 每帧更新七位对手与攻防时机，同时只允许一位对手发起有预警的冲撞。
func tick(e, dt: float):
	var d = e.game.drive
	progress = _project(e)
	pack.tick(e, dt, progress)
	_rank()
	cooldown = maxf(0., cooldown - dt)
	flash = maxf(0., flash - dt)
	respawn_left = maxf(0., respawn_left - dt)
	if stun > 0.:
		stun = maxf(0., stun - dt)
		if stun <= 0.:
			armor = ARMOR
	for i in health.size():
		if health[i] == 0 and pack.cars[i].stun <= 0.:
			health[i] = ARMOR
	if respawn_left <= 0. and stun <= 0.:
		_engage(e, dt)
	if _pending > 0.:
		d.impact(d.pos - _normal * 1.1, _normal, _pending, "car")
		_pending = 0.
	pulse.update(e, dt)


# 排除已冲线、失控、相隔过远或中间有实体障碍的对手。
func _reachable(e, i: int) -> bool:
	var car = pack.cars[i]
	var p = e.game.drive.pos
	if car.finished or car.stun > 0. or p.distance_squared_to(car.pos) > REACH * REACH:
		return false
	for f in [.25, .5, .75]:
		if e.island.hits(p.lerp(car.pos, f), .18) != Vector3.ZERO:
			return false
	return true


# 启用最近目标并为正在蓄力的车锁定反击机会，主动拉开距离也可躲过。
func _engage(e, dt: float):
	var d = e.game.drive
	if warning >= 0:
		if not _reachable(e, warning):
			warning = -1
			warn_left = 0.
			_next_attack = 1.
		else:
			warn_left = maxf(0., warn_left - dt)
			if warn_left <= 0.:
				_hit(e, warning, true, false)
			return
	_next_attack = maxf(0., _next_attack - dt)
	var nearest = INF
	var chosen = -1
	for i in pack.cars.size():
		if _reachable(e, i):
			var offset = pack.cars[i].pos - d.pos
			var weight = offset.length() + (1.3 if d.forward().dot(offset) < -2. else 0.)
			if weight < nearest:
				nearest = weight
				chosen = i
	target = chosen if d.speed >= 4. else -1
	if chosen >= 0 and _next_attack <= 0. and pack.cars[chosen].speed >= 5.:
		warning = chosen
		target = chosen
		warn_left = WARN_TIME
		e.game.audio.cue("threat")


# 同一个动作在红色预警期间变为反击，允许玩家打断尚未结束的冷却。
func strike(e) -> bool:
	if not e.competitive or e.game.mode != "drive" or e.race_over or e.countdown > 0.:
		return false
	if stun > 0. or respawn_left > 0. or target < 0 or not _reachable(e, target):
		return false
	if warning < 0 and (cooldown > 0. or e.game.drive.speed < 4.):
		return false
	_hit(e, target, false, warning >= 0)
	return true


# 计算攻防双方的护甲、反冲与短时失控，并同步音画反馈。
func _hit(e, i: int, incoming: bool, counter: bool):
	var d = e.game.drive
	var car = pack.cars[i]
	var away = (car.pos - d.pos).normalized()
	var direction = e.route.direction(progress)
	var side = 1. if direction.cross(away) >= 0. else -1.
	hit_index = i
	countered = counter
	hurt = incoming
	flash = FLASH_TIME
	warning = -1
	target = -1
	warn_left = 0.
	_next_attack = 2.75 if incoming or counter else maxf(.55, _next_attack)
	var broken = false
	_normal = -away
	if incoming:
		armor -= 1
		broken = armor == 0
		stun = 1.5 if broken else 0.
		d.speed *= .36 if broken else .83
		d.contact.recoil = -away * (8. if broken else 4.)
		d.contact.spin = -side * (.92 if broken else .31)
		notice = "护甲击破" if broken else NAMES[i] + " 撞击"
	else:
		hits += 1
		counters += int(counter)
		health[i] = maxi(0, health[i] - (2 if counter else 1))
		broken = health[i] == 0
		breaks += int(broken)
		pack.strike(i, side, broken, counter)
		cooldown = COOLDOWN
		d.nitro = minf(1., d.nitro + (.27 if broken else (.16 if counter else .08)))
		d.contact.recoil += away * 2.4
		notice = ("反击" if counter else "命中") + "  " + NAMES[i]
		if broken:
			notice = ("反击破甲" if counter else "击破护甲") + "  " + NAMES[i]
	_pending = 22. if broken else (16. if counter or incoming else 11.)
	e.game.audio.cue("fracture" if broken else "pulse")
	pulse.fire(e, i, incoming, broken, counter)
