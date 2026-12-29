extends SceneTree
## 独立物理测试，不创建主场景或读写玩家存档。
const Skills = preload("res://src/driving_skills.gd")
const Drive = preload("res://src/drive.gd")
const Island = preload("res://src/island.gd")
const DT = 1.0 / 60.0


class Traffic:
	var last_bump := 0.0
	var racing := false
	var traffic := []
	var horn = preload("res://src/traffic_reaction.gd").new()

	# 以测试状态模拟计时赛开关。
	func active() -> bool:
		return racing


var skills = Skills.new()
var drive = Drive.new()
var events = Traffic.new()
var checks := 0
var failures := 0


# 依次验证实际操控、得分窗口、碰撞和超车判定。
func _initialize():
	_handling()
	_speed()
	_drift()
	_interruption()
	_overtake()
	print("Skill tests: ", checks, " checks, ", failures, " failed")
	quit(1 if failures > 0 else 0)


# 记录失败并继续执行其余用例。
func check(ok: bool, note: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", note)


# 在固定帧率下推进技巧时钟并返回最后一帧的事件。
func _frames(count: int) -> String:
	var result = ""
	for i in count:
		result = skills.tick(DT, self)
	return result


# 使用出生点路网和真实方向、油门及刹车物理触发连击。
func _handling():
	var island = Island.new()
	for i in 255:
		drive.step(DT, island, 0.0, true, false, false)
		skills.tick(DT, self)
	check(skills.combo == 1 and skills.label == "高速巡航", "starter straight awards speed")
	for i in 21:
		drive.step(DT, island, 1.0, false, true, false)
		skills.tick(DT, self)
	check(skills.combo == 2 and skills.points == 400, "braking into the opening turn chains drift")


# 验证高速各档持续时长、低速重置、窗口结算和防止连续刷分。
func _speed():
	skills.reset()
	drive = Drive.new()
	drive.speed = 60.0
	drive.dirt = true
	_frames(120)
	check(skills.combo == 0, "unpaved road excluded")
	drive.dirt = false
	_frames(89)
	check(skills.combo == 0, "must hold speed")
	check(_frames(1) == "gain" and skills.points == 100, "first tier")
	check(_frames(90) == "gain" and skills.points == 400, "second tier")
	check(_frames(90) == "gain" and skills.points == 1000, "third tier")
	drive.nitro = 0.85
	_frames(239)
	check(skills.best == 0 and skills.remaining > 0.0, "unbanked score is provisional")
	check(_frames(1) == "bank" and skills.new_record and skills.best == 1000, "bank after 4s")
	check(is_equal_approx(skills.reward, 0.15) and drive.nitro == 1.0, "actual gain capped")
	_frames(120)
	check(skills.notice_time == 0.0 and not skills.new_record, "record notice clears after 2s")
	_frames(480)
	check(skills.combo == 0 and skills.points == 0, "no farming by holding speed")
	drive.speed = 30.0
	_frames(5)
	drive.speed = 44.0
	_frames(90)
	check(skills.combo == 0, "a small speed dip cannot restart tiers")
	drive.speed = 25.0
	_frames(1)
	drive.speed = 35.0
	_frames(90)
	check(skills.combo == 1, "slowing below 95 km/h rearms tiers")
	check(_frames(240) == "bank" and not skills.new_record, "lower score preserves record")
	check(skills.reward == 0.0 and skills.best == 1000, "full tank gains nothing")


# 验证每次漂移只触发一次且五倍之后仅累计连击数。
func _drift():
	skills.reset()
	drive = Drive.new()
	drive.speed = 23.0
	drive.nitro = 0.0
	drive.drifting = true
	_frames(11)
	check(skills.combo == 0, "brief brake tap ignored")
	check(_frames(1) == "gain" and skills.combo == 1, "drift held for 0.2s")
	_frames(60)
	drive.drifting = false
	_frames(5)
	drive.drifting = true
	_frames(20)
	check(skills.combo == 1, "same slide cannot repeat via tapping")
	for i in 5:
		drive.drifting = false
		_frames(30)
		drive.drifting = true
		_frames(12)
	check(skills.combo == 6 and skills.points == 3000, "multiplier caps at five")
	drive.drifting = false
	check(_frames(240) == "bank" and skills.best == 3000, "bank six drifts")
	check(is_equal_approx(drive.nitro, 0.4), "reward capped at 40 percent")


# 验证碰撞、复位、比赛和清除提示时均不误发奖励或破坏纪录。
func _interruption():
	skills.reset()
	drive = Drive.new()
	drive.speed = 34.0
	drive.nitro = 0.0
	_frames(90)
	drive.shock = 0.3
	check(_frames(1) == "break" and skills.broken and skills.points == 100, "wall impact")
	check(_frames(1) == "" and skills.remaining == 0.0, "impact cues once")
	drive.shock = 0.0
	_frames(90)
	check(skills.combo == 1 and not skills.broken, "new chain supersedes notice")
	events.last_bump = 0.24
	check(_frames(1) == "break" and skills.broken, "traffic impact")
	events.last_bump = 0.0
	_frames(90)
	skills.reset()
	check(skills.remaining == 0.0 and skills.notice_time == 0.0, "reset removes chain")
	_frames(90)
	events.racing = true
	_frames(420)
	check(skills.points == 0 and drive.nitro == 0.0, "race cancels all progress")
	check(skills.best == 3000, "historical best preserved")
	events.racing = false


# 从测试车辆前方开始，模拟玩家以稳定相对速度从邻车侧方超过。
func _pass(npc: Node3D, side: float):
	for i in 49:
		npc.position = Vector3(side, 0.0, -6.0 + i * 0.25)
		skills.tick(DT, self)


# 检查超越方向、横向间距、完整经过和重复计分限制。
func _overtake():
	skills.reset()
	drive = Drive.new()
	drive.pos = Vector2.ZERO
	drive.speed = 29.0
	var npc = Node3D.new()
	events.traffic = [[npc, 0.0, 1, 14.0]]
	npc.position = Vector3(3.0, 0.0, 4.0)
	_frames(1)
	check(skills.combo == 0, "starting ahead is not a pass")
	npc.rotation.y = PI
	_pass(npc, 4.0)
	check(skills.combo == 0, "oncoming car ignored")
	npc.rotation.y = 0.0
	_pass(npc, 7.0)
	_pass(npc, 1.5)
	check(skills.combo == 0, "too wide or too close")
	_pass(npc, 3.0)
	check(skills.points == 200 and skills.label == "精准超车", "clean overtake")
	_pass(npc, -3.0)
	check(skills.combo == 1, "same car on cooldown")
	_frames(720)
	_pass(npc, -3.0)
	check(skills.combo == 1 and skills.remaining > 0.0, "same car eligible after cooldown")
	events.traffic.clear()
	npc.free()
