extends "res://tests/touch.gd"
## 在独立存档中验证灯面、玩家体验、交警和赛事之间的联动。
const Cycle = preload("res://src/signal_cycle.gd")
var patrol
var clock


# 运行路口相位、通行奖励、步行互动及比赛隔离测试。
func _test_controls():
	patrol = g.patrol
	clock = patrol.cycle
	_lights()
	_wait_and_go()
	_violation()
	_on_foot()
	_race()
	print("Road patrol: ", checks, " checks, ", errors.size(), " failed")


# 两个方向不得同时放行，四组主副灯显示的状态必须与车流一致。
func _lights():
	check(
		clock.junctions.size() == 12 and patrol.street.posts.size() == 4, "size of signal network"
	)
	var exclusive = true
	var synced = true
	var clearance = true
	for tick in range(96):
		clock.elapsed = tick * .25
		patrol.scenery.refresh(clock)
		for i in clock.junctions.size():
			var first = clock.color_at(i, true)
			var second = clock.color_at(i, false)
			if first != Cycle.RED and second != Cycle.RED:
				exclusive = false
			var phase = patrol.scenery._lamps[i].get_shader_parameter("phase")
			if phase != Vector2(first, second) or clock.seconds(i, false) <= 0:
				synced = false
			if (
				fmod(clock.phase(i, true), Cycle.HALF) >= Cycle.CLEAR
				and (first != 0 or second != 0)
			):
				clearance = false
	check(exclusive and clearance, "no conflicting green or amber")
	check(synced, "display matches permitted vehicle movement")
	for post in patrol.street.posts:
		check(g.island.hits(post.pos, .46) == Vector3.ZERO, "safe officer position")
		check(not g.life.walk.can_walk(g, post.pos), "walkers avoid officer")


# 通过手册进入老街，精确复现相位而不移动任何一辆环境车。
func _visit(start: float):
	clock.elapsed = start
	g.action("city")
	g.action("city_post")
	_steps(2)
	check(patrol.current == 0 and patrol.approach == Vector2.UP, "post arrival")
	check(patrol.distance > 3. and patrol.distance < 6., "stop before the line")


# 从入口停车、鸣笛再过线，检查实际增量、关卡间记录和旧档默认值。
func _wait_and_go():
	check(patrol.courtesy == 0, "no previous stops")
	_visit(.0)
	var walker = patrol.street.walkers[0]
	_steps(95)
	check(patrol.ready_to_go and walker.travel > 0., "walker crossing")
	g.action("horn")
	_steps(23)
	check(patrol.street.greeting == 0 and patrol.street.salute > 0., "nearby salutation")
	g.action("pause")
	var before = clock.elapsed
	_steps(45)
	check(clock.elapsed == before and patrol.ready_to_go, "freeze on pause")
	g.action("drive")
	_steps(ceili((12.4 - clock.elapsed) * 60.))
	check(walker.travel == 0. and clock.color_at(0, false) == Cycle.GREEN, "crossing clear")
	g.drive.nitro = .43
	g.drive.speed = 12.
	_steps(30)
	check(patrol.courtesy == 1 and patrol.timer > 0 and not patrol.attention, "one reward")
	check(g.drive.nitro > .57 and g.drive.nitro < .64, "nitro gained")
	var stored = ConfigFile.new()
	check(stored.load(g.save_path) == OK and stored.get_value("progress", "courtesy") == 1, "saved")
	patrol.courtesy = 0
	g._load_game()
	check(patrol.courtesy == 1, "stored count reloaded")


# 检查前保险杠压线、闯灯后的提醒、重复越线及倒车保护。
func _violation():
	_visit(25.)
	g.drive.speed = 23.
	_steps(15)
	check(patrol.attention and patrol.street.warning > 0. and patrol.street.alert == 0, "warning")
	check(patrol.courtesy == 1, "no reward for red")
	_visit(26.)
	g.drive.speed = -2.
	_steps(10)
	check(not patrol.ready_to_go and patrol.current < 0, "backing up")
	g.drive.teleport(Vector2(-190.45, -85.), Vector2.UP)
	_steps(1)
	check(patrol.timer == 0. and patrol.courtesy == 1, "teleport does not cross")
	_visit(39.)
	g.drive.speed = 15.
	_steps(26)
	check(patrol.courtesy == 1 and patrol.timer == 0., "green with no wait")


# 将手册内下车位置作为交警互动距离的基准。
func _on_foot():
	_visit(49.)
	g.action("city")
	g.action("city_exit")
	check(g.mode == "walk" and not patrol.ready_to_go, "exit by post")
	g.action("city_wave")
	_steps(9)
	check(patrol.street.greeting == 0 and patrol.street.salute > 0., "wave on foot")
	g.action("city_car")
	check(g.mode == "drive" and not patrol.ready_to_go, "fresh wait after return")


# 封闭赛道恢复驾驶后重新点亮信号，沿用原有礼让记录。
func _race():
	for battle in [false, true]:
		g.start_race(0, battle)
		var p = g.drive.pos
		g.action("city_post")
		_steps(2)
		check(not patrol.street.visible and clock.color_at(0, true) == -1, "closed course")
		check(g.mode == "drive" and g.drive.pos == p and patrol.current == -1, "no race teleport")
		g.action("free")
		check(patrol.street.visible and clock.color_at(0, true) >= 0, "signals restored")
	check(patrol.courtesy == 1, "races have no impact")
