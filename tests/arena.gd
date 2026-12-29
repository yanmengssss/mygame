extends SceneTree
## 使用独立旧档并通过主场景运行八车竞技赛，检查操作、名次、奖励和赛事隔离。
const GAME = preload("res://game.tscn")
const DT = 1. / 60.
var temp = "user://arena-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
var g
var e
var a
var failures := 0
var checks := 0


# 在根视口准备好后建立临时测试场景。
func _initialize():
	run.call_deferred()


# 记录失败原因并让彼此独立的后续检查继续执行。
func check(ok: bool, note: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", note)


# 从独立存档启动游戏并接管物理时钟。
func _open():
	g = GAME.instantiate()
	g.save_path = temp
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	e = g.events
	a = e.arena


# 从只含计时纪录的旧档升级，完成五条路线后重启并核对两个模式的进度。
func run():
	var old = ConfigFile.new()
	old.set_value("race", "0", 97.5)
	old.set_value("trip", "meters", 323.)
	old.save(temp)
	_open()
	check(e.best[0] == 97.5 and g.drive.odometer == 323., "load previous progress")
	check(a.wins == 0 and a.best.count(0) == 5, "no inherited arena medals")
	check(not g.Profile.paint_available(g, g.Coupe.OBSIDIAN), "paint locked until first win")
	_controls()
	_placements()
	for id in g.island.routes.size():
		_race(id)
		await process_frame
	_trials()
	g.action("paint" + str(g.Coupe.OBSIDIAN))
	var standings = a.best.duplicate()
	var wins = a.wins
	var trial_times = e.best.duplicate()
	g.free()
	_open()
	check(g.mode == "drive" and not e.active(), "startup outside competition")
	check(a.best == standings and a.wins == wins, "reload standings and wins")
	check(not a.best.has(0) and wins > 0, "five tracks completed")
	check(e.best == trial_times, "reload trial times separately")
	check(g.paint == g.Coupe.OBSIDIAN, "championship paint persists")
	g.free()
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	print("Arena: ", checks, " checks, ", failures, " failed")
	quit(1 if failures else 0)


# 固定步长推进主循环以检查暂停和倒计时是否约束所有车辆。
func _steps(frames: int):
	for i in frames:
		g._physics_process(DT)


# 采集场上七名对手的位置，避免只检查其中一辆的状态。
func _positions() -> Array:
	var positions = []
	for car in a.pack.cars:
		positions.append(car.pos)
	return positions


# 验证八个独立参赛实体均已上场且未混入计时赛参考车或自由驾驶车流。
func _grid():
	check(e.active() and e.competitive and not e.rival.visible, "arena replaces trial ghost")
	check(a.FIELD_SIZE == 8 and a.pack.cars.size() == 7, "eight vehicles")
	check(a.health.size() == 7 and a.health.count(3) == 7, "all rivals fully armored")
	check(a.NAMES.size() == 7 and a.armor == 3, "all drivers on grid")
	var nodes = {g.car: true}
	for car in a.pack.cars:
		nodes[car.node] = car.node.is_visible_in_tree() and not car.finished
	check(nodes.size() == 8 and not nodes.values().has(false), "eight visible cars")
	check(e.traffic.all(func(data): return not data[0].visible), "ordinary traffic hidden")


# 从赛事选择页进入竞技赛，检查倒数、暂停、罚停、重赛和退赛。
func _controls():
	g.action("choose")
	g.action("competition")
	check(g.mode == "choose" and g.hud.competition, "select competition")
	g.action("race0")
	_grid()
	var grid = _positions()
	var start = g.drive.pos
	g.hud.touches[1] = {"key": "gas"}
	_steps(115)
	g.action("strike")
	check(e.countdown > 0. and grid == _positions() and g.drive.pos == start, "grid frozen")
	check(a.hits == 0 and a.cooldown == 0., "no early strike")
	_steps(117)
	check(e.countdown <= 0. and g.drive.speed > 4. and grid != _positions(), "rolling start")
	var now = e.elapsed
	var race = _positions()
	g.action("pause")
	g.action("strike")
	_steps(75)
	check(e.elapsed == now and race == _positions() and a.hits == 0, "pause freezes all")
	check(g.hud.touches.is_empty(), "pause clears throttle")
	check(a.pack.cars.all(func(car): return not car.node.visible), "garage hides cars")
	g.action("drive")
	check(a.pack.cars.all(func(car): return car.node.visible), "resume restores cars")
	g.action("strike")
	check(a.hits == 1 and a.cooldown > 0., "first strike on near rival")
	g.action("reset")
	var reset_at = g.drive.pos
	check(a.respawn_left == 3. and e.elapsed == now, "reset costs three real seconds")
	g.hud.touches[1] = {"key": "gas"}
	_steps(135)
	check(g.drive.pos == reset_at and race != _positions(), "only player immobilized")
	g.action("reset")
	check(a.respawn_left < 1. and e.timer_penalty == 3., "no overlapping penalties")
	_steps(72)
	check(g.drive.speed > 0. and a.respawn_left == 0., "launch after penalty")
	g.action("pause")
	g.action("retry")
	_grid()
	check(e.countdown > 0. and e.route_id == 0 and e.checkpoint == 0, "retry same track")
	check(a.hits == 0 and a.warning == -1 and a.cooldown == 0., "retry resets combat")
	var nodes = []
	for car in a.pack.cars:
		nodes.append(car.node)
	g.action("free")
	check(not e.active() and not e.competitive and a.best[0] == 0, "quit without award")
	for node in nodes:
		check(not is_instance_valid(node) or not node.is_visible_in_tree(), "remove rival")


# 只在名次边界测试中把玩家依次放到各个检查门，避免依赖驾驶员速度。
func _cross_gates():
	for gate in e.route.gates:
		if e.competitive and gate == e.route.gates[-1]:
			g.drive.teleport(e.route.at(gate - 2.), e.route.direction(gate))
			g._physics_process(DT)
			check(not e.race_over, "last gate requires crossing the finish line")
		g.drive.teleport(e.route.at(gate), e.route.direction(gate))
		g._physics_process(DT)
	check(e.race_over and g.mode == "result", "all gates trigger finish")


# 让玩家原地等待，检测赛道拐角和回环终点是否会让任何一辆对手车卡死。
func _wait_for_field(id: int):
	g.start_race(id, true)
	for frame in ceili(e.route.length * 60. / 10.):
		if e.countdown <= 0.:
			g.drive.step(DT, g.island, 0., false, false, false)
		e.tick(DT)
		if a.pack.cars.all(func(car): return car.finished):
			break
	for car in a.pack.cars:
		if not car.finished:
			print(
				"STALLED route ",
				id,
				" car ",
				car.index,
				" progress ",
				car.distance,
				" pos ",
				car.pos,
				" speed ",
				car.speed,
				" player ",
				g.drive.pos
			)
	check(a.pack.cars.all(func(car): return car.finished), "seven finish on track " + str(id))
	check(a.rank == 8 and not e.race_over, "keep racing in eighth")


# 对手全部跑完后再过门取得末名，随后立刻重赛并抢先冲线。
func _placements():
	for id in range(1, g.island.routes.size()):
		_wait_for_field(id)
		g.action("free")
	_wait_for_field(0)
	_cross_gates()
	check(a.rank == 8 and not e.result_won and a.best[0] == 8, "eighth place recorded")
	check(a.wins == 0 and not a.first_win, "no win for last place")
	g.action("retry")
	_steps(200)
	var skip = e.route.gates[4]
	g.drive.teleport(e.route.at(skip), e.route.direction(skip))
	g._physics_process(DT)
	check(e.checkpoint == 0 and a.progress <= e.route.gates[0], "no skipping gates")
	_cross_gates()
	check(e.result_won and e.new_record and a.best[0] == 1, "improve from last to first")
	check(a.wins == 1 and a.first_win, "first championship")
	check(g.Profile.paint_available(g, g.Coupe.OBSIDIAN), "championship unlock")
	_steps(60)
	check(a.wins == 1 and a.rank == 1, "no double counting in result")
	g.action("free")


# 沿当前检查门范围内的赛道投影提前看弯，向车辆模型施加正常转向和踏板输入。
func _pilot():
	var d = g.drive
	var route = e.route
	var s = a.progress
	var direction = route.direction(s)
	var bend = maxf(
		absf(direction.angle_to(route.direction(s + 14.))),
		absf(direction.angle_to(route.direction(s + 26.)))
	)
	var pace = clampf(42. - bend * 38., 10., 42.)
	var ahead = clampf(d.speed * .43, 6., 17.)
	var aim = route.at(minf(s + ahead, route.gates[e.checkpoint]))
	var error = d.forward().angle_to(aim - d.pos)
	var axis = clampf(error * 2.69 - d.steer * .22, -1., 1.)
	d.step(DT, g.island, axis, d.speed < pace and a.stun == 0., d.speed > pace + 1.4, false)
	if a.target >= 0 and (a.warning >= 0 or a.cooldown <= 0.):
		g.action("strike")


# 在每条赛道上让八辆车实际竞速，按先冲线的对手数核对名次和历史最佳。
func _race(id: int):
	g.start_race(id, true)
	_grid()
	var best = a.best[id]
	var wins = a.wins
	var times = e.best.duplicate()
	for frame in ceili(e.route.length * 60. / 10.):
		if e.countdown <= 0.:
			_pilot()
		e.tick(DT)
		if e.race_over:
			break
	print(
		"ARENA ",
		id,
		" gates ",
		e.checkpoint,
		"/",
		e.route.gates.size(),
		" rank ",
		a.rank,
		" attacks ",
		a.hits,
		" time ",
		snappedf(e.elapsed, .01)
	)
	check(e.checkpoint == e.route.gates.size() and e.race_over, "complete track " + str(id))
	var place = 1
	for car in a.pack.cars:
		place += int(car.finished)
	check(place == a.rank and e.result_won == (place == 1), "finish rank " + str(id))
	check(a.best[id] == (mini(best, place) if best else place), "retain best place " + str(id))
	check(a.wins == wins + int(place == 1) and not a.first_win, "update win count once")
	check(e.best == times, "trial times unchanged")
	g.action("free")


# 切回计时赛后只与参考车比用时，验证主动攻击和竞技履历不受影响。
func _trials():
	var standings = a.best.duplicate()
	var wins = a.wins
	g.action("choose")
	g.action("trial")
	g.action("race0")
	check(not e.competitive and e.rival.visible, "trial restores single ghost")
	_steps(205)
	g.action("strike")
	g.action("reset")
	check(e.timer_penalty == 3. and e.elapsed > 3., "trial adds time instead of stopping")
	_cross_gates()
	check(a.best == standings and a.wins == wins, "trial does not update standings")
	check(e.best[0] > 0. and e.best[0] < 97.5, "trial updates its record")
	g.action("free")
