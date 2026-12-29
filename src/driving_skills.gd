extends RefCounted
## 自由驾驶的连击按物理时间推进，暂停和地图界面不会消耗窗口。
const WINDOW = 4.0
const SPEED_TIERS = [
	{"kmh": 120, "title": "高速巡航", "points": 100},
	{"kmh": 160, "title": "极速飞驰", "points": 150},
	{"kmh": 200, "title": "极限冲刺", "points": 200},
]
const MAX_MULTIPLIER = 5
const TIME_EPSILON = 0.00001

var best := 0
var label := ""
var combo := 0
var points := 0
var remaining := 0.0
var notice_time := 0.0
var reward := 0.0
var new_record := false
var broken := false

var _tier := 0
var _fast_time := 0.0
var _slide_time := 0.0
var _slide_locked := false
var _grip_time := 0.0
var _clock := 0.0
var _approaching := {}
var _passed_until := {}


# 清除未结算的技巧、车辆跟踪与短暂提示，保留历史最佳。
func reset():
	_clear_chain()
	_clear_attempts()
	_passed_until.clear()
	_clock = 0.0


# 丢弃上次连击的显示数据。
func _clear_chain():
	label = ""
	combo = 0
	points = 0
	remaining = 0.0
	notice_time = 0.0
	reward = 0.0
	new_record = false
	broken = false


# 停止高速、漂移和超车判定，防止跨碰撞累计动作。
func _clear_attempts():
	_tier = 0
	_fast_time = 0.0
	_slide_time = 0.0
	_slide_locked = false
	_grip_time = 0.0
	_approaching.clear()


# 在车流和碰撞更新后推进连击并返回本帧的反馈事件。
func tick(dt: float, game) -> String:
	if game.events.active():
		reset()
		return ""
	if dt <= 0.0:
		return ""
	_clock += dt
	if notice_time > 0.0:
		notice_time = maxf(0.0, notice_time - dt)
		if notice_time < TIME_EPSILON:
			_clear_chain()
	var drive = game.drive
	if drive.shock > 0.0 or game.events.last_bump > 0.0:
		_clear_attempts()
		if remaining > 0.0:
			remaining = 0.0
			broken = true
			label = "连击中断"
			notice_time = 2.0
			return "break"
		return ""
	var previous = combo if remaining > 0.0 else 0
	_speed(dt, drive)
	_drift(dt, drive)
	_overtake(drive, game.events)
	return _resolve_window(dt, drive, previous)


# 成功动作保留完整续击时间，否则倒计时至本次连击结算。
func _resolve_window(dt: float, drive, previous: int) -> String:
	if remaining <= 0.0:
		return ""
	if combo != previous:
		return "gain"
	remaining = maxf(0.0, remaining - dt)
	if remaining < TIME_EPSILON:
		_bank(drive)
		return "bank"
	return ""


# 每次成功动作只放大本次得分，并延长续击时间。
func _gain(title: String, base: int):
	if remaining <= 0.0:
		_clear_chain()
	combo += 1
	points += base * mini(MAX_MULTIPLIER, combo)
	label = title
	remaining = WINDOW


# 无碰撞地结束连击时刷新纪录，并仅向界面报告实际补充的氮气量。
func _bank(drive):
	remaining = 0.0
	notice_time = 2.0
	new_record = points > best
	best = maxi(points, best)
	label = "刷新纪录" if new_record else "技巧结算"
	reward = minf(1.0 - drive.nitro, minf(0.4, combo * 0.1))
	drive.nitro += reward


# 每个速度档需连续保持一段时间，降至回差阈值以下才能重跑低档。
func _speed(dt: float, drive):
	var kmh = drive.speed * 3.6
	if kmh < 95.0:
		_tier = 0
	if drive.dirt or _tier >= SPEED_TIERS.size() or kmh < SPEED_TIERS[_tier].kmh:
		_fast_time = 0.0
		return
	_fast_time += dt
	if _fast_time + TIME_EPSILON >= 1.5:
		_gain(SPEED_TIERS[_tier].title, SPEED_TIERS[_tier].points)
		_tier += 1
		_fast_time = 0.0


# 一段有效漂移只记一次，恢复抓地后才能衔接下一段。
func _drift(dt: float, drive):
	if not drive.drifting or drive.dirt or drive.speed <= 0.0:
		_slide_time = 0.0
		_grip_time += dt
		if _grip_time + TIME_EPSILON >= 0.5:
			_slide_locked = false
		return
	_grip_time = 0.0
	_slide_time += dt
	if not _slide_locked and _slide_time + TIME_EPSILON >= 0.2:
		_slide_locked = true
		_gain("弯道漂移", 150)


# 跟踪同向邻车由前至后的完整经过，过滤逆向、擦撞和反复超越。
func _overtake(drive, events):
	if drive.dirt or drive.speed < 15.0:
		_approaching.clear()
		return
	var facing = drive.forward()
	for car in events.traffic:
		var npc: Node3D = car[0]
		var id = npc.get_instance_id()
		if not npc.visible or drive.speed <= car[3] + 2.0:
			_approaching.erase(id)
			continue
		var delta = Vector2(npc.position.x, npc.position.z) - drive.pos
		if delta.length_squared() > 225.0 or _passed_until.get(id, 0.0) > _clock:
			_approaching.erase(id)
			continue
		var direction = Vector2(-sin(npc.rotation.y), -cos(npc.rotation.y))
		# 礼让时按道路方向衡量超越进度，车流主动腾出的距离不计入过宽判定。
		var shift = events.horn.displacement(npc).x
		if shift > 0.:
			direction = car[4].direction(car[1]) * car[2]
		var ahead = delta.dot(direction)
		var side = absf(delta.cross(direction))
		if (
			facing.dot(direction) < 0.85
			or side > 5.8 + shift
			or (absf(ahead) < 2.5 and side < 2.22)
		):
			_approaching.erase(id)
		elif ahead >= 3.0:
			_approaching[id] = true
		elif ahead <= -3.0 and _approaching.has(id):
			_approaching.erase(id)
			_passed_until[id] = _clock + 12.0
			_gain("精准超车", 200)


# 自由驾驶按技巧事件反馈音效，并在破纪录时立即存档。
func update_rewards(g, dt: float):
	var locked = best < g.Coupe.MINT_SCORE
	match tick(dt, g):
		"gain":
			g.audio.cue("pass")
		"bank":
			var unlocked = locked and best >= g.Coupe.MINT_SCORE
			g.audio.cue("win" if unlocked else "coin")
			if unlocked:
				g.banner("已解锁薄荷绿  ·  暂停换色")
			if new_record:
				g.save_game()
