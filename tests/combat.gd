extends SceneTree
## 真实发车后用近距离交锋验证护甲、反击和冷却。
const GAME = preload("res://game.tscn")
const DT = 1. / 60.
var g
var e
var a
var checks = 0
var failures = 0


# 等待根窗口初始化完成后加载测试场景。
func _initialize():
	run.call_deferred()


# 记录验证结果并输出所有失败项。
func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


# 固定六十帧物理时钟，独立于桌面渲染速率。
func _step(frames: int):
	for i in frames:
		g._physics_process(DT)


# 独立存档覆盖实战、躲避、破甲、冷却、暂停和离场清理。
func run():
	g = GAME.instantiate()
	g.save_path = "user://combat-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	e = g.events
	a = e.arena
	_normal()
	_counter()
	_escape()
	_armor()
	g.action("free")
	check(a.pack.cars.is_empty() and a.warning < 0 and a.stun == 0., "exit resets attack state")
	g.action("strike")
	check(a.cooldown == 0. and a.flash == 0., "free driving cannot attack")
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	print("Combat: ", checks, " checks, ", failures, " failed")
	quit(int(failures > 0))


# 发车时模拟持续按住油门，等待第一个有效攻击目标。
func _launch():
	g.start_race(0, true)
	g.hud.touches[1] = {"key": "gas"}
	_step(200)
	g.action("strike")
	check(a.hits == 0 and a.armor == 3 and a.cooldown == 0., "minimum attack speed")
	_step(35)
	check(a.target >= 0 and a.warning == -1, "active attack window")


# 验证首次命中对速度、位置、护甲、氮气和冷却的真实作用。
func _normal():
	_launch()
	var i = a.target
	var car = a.pack.cars[i]
	var before = car.speed
	var side = car.lane
	g.drive.nitro = .5
	g.Commands.keyboard(g, KEY_H)
	check(a.health[i] == 2 and a.hits == 1, "normal hit removes one armor")
	check(car.speed < before - 3., "opponent slows")
	check(g.drive.nitro > .5, "earn nitro")
	_step(1)
	check(g.drive.impact_kind == "car" and g.impact_fx.strength > .25, "physical feedback")
	_step(5)
	check(absf(car.lane - side) > .25, "side shove")
	g.action("strike")
	check(a.hits == 1 and a.cooldown > 0., "spam blocked")
	check(g.hud.held("gas") and a.armor == 3, "attack does not drop pedal or harm player")


# 等待真实对手发出预警，并确认暂停完全冻结反击窗口。
func _warning():
	for i in 135:
		_step(1)
		if a.warning >= 0:
			break
	check(a.warning >= 0 and a.warning == a.target, "one telegraphed rival")
	var left = a.warn_left
	g.action("pause")
	g.action("strike")
	_step(70)
	check(a.warn_left == left and a.counters == 0 and a.armor == 3, "pause freezes warning")
	g.action("drive")
	g.hud.touches[1] = {"key": "gas"}


# 反击能够打断冷却，破甲时对手短时失控并自动补甲。
func _counter():
	_launch()
	_warning()
	var i = a.warning
	a.cooldown = .8
	g.action("strike")
	check(a.counters == 1 and a.health[i] == 1 and a.armor == 3, "counter hits twice")
	check(a.warning == -1 and a.cooldown == a.COOLDOWN, "counter cancels threat")
	a._hit(e, i, false, false)
	check(a.health[i] == 0 and a.breaks == 1 and a.pack.cars[i].stun > 1., "break armor")
	check(not a._reachable(e, i), "broken rival invulnerable")
	_step(93)
	check(a.health[i] == 3 and a.pack.cars[i].stun <= 0., "rival recovers")


# 玩家在预警期间脱离射程后不受伤也不能隔空反击。
func _escape():
	_launch()
	_warning()
	g.drive.teleport(e.route.at(67.), e.route.direction(67.))
	g.action("strike")
	check(a.hits == 0, "out of range")
	_step(1)
	check(a.warning < 0 and a.armor == 3, "evade warning")
	g.action("strike")
	check(a.cooldown == 0., "no cooldown on miss")


# 放过一次真实预警，再用连续受击覆盖玩家破甲、失控和恢复边界。
func _armor():
	_launch()
	_warning()
	for frame in 68:
		_step(1)
		if a.armor < 3:
			break
	check(a.armor == 2 and a.hurt and a.flash > 0., "missed counter costs armor")
	check(a.warning < 0 and a._next_attack >= 2., "grace after incoming attack")
	var before = g.drive.speed
	a._hit(e, 0, true, false)
	a._hit(e, 0, true, false)
	check(a.stun == 1.5 and a.armor == 0, "player armor broken")
	check(g.drive.speed < before * .4, "player slowed")
	g.hud.touches[2] = {"key": "boost"}
	var reduced = g.drive.speed
	_step(30)
	g.action("strike")
	check(not g.drive.boosting and g.drive.speed <= reduced, "no boost or gas while broken")
	check(a.hits == 0 and a.warning == -1, "no more attacks during stun")
	_step(65)
	check(a.armor == 3 and a.stun == 0. and g.drive.boosting, "restore controls and armor")
