extends SceneTree
## 在真实跑车、道路与场景内验证七名对手的发车、受击、接触和冲线。
const GAME = preload("res://game.tscn")
const DT = 1. / 60.
var temp = "user://test-arena-pack-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
var g
var e
var pack
var checks := 0
var failed := 0


# 等待窗口初始化后载入比赛场景。
func _initialize():
	run.call_deferred()


# 汇总独立工况的检查结果。
func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ", label)


# 使用临时存档，在相同环境中依次验证五个赛道。
func run():
	g = GAME.instantiate()
	g.save_path = temp
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	e = g.events
	pack = e.arena.pack
	g.start_race(0, true)
	_grid()
	_strike()
	_rear()
	var total = g.stage.materials.size()
	for i in g.island.routes.size():
		_race(i)
		await process_frame
	check(g.stage.materials.size() == total, "reuse materials")
	g.action("free")
	check(pack.cars.is_empty(), "remove opponents after race")
	g.free()
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	print("Arena pack: ", checks, " checks, ", failed, " failed")
	quit(1 if failed else 0)


# 核对车手颜色、近距目标和暂停恢复后的显示。
func _grid():
	check(pack.cars.size() == 7, "eight entrants")
	var first = pack.cars[0]
	check(first.pos.distance_to(g.drive.pos) < 8., "first opponent reachable")
	for car in pack.cars:
		check(car.node.simple, "low-poly model")
		check(car.pos.distance_to(g.drive.pos) >= 3., "grid avoids player")
		var color = car.node.bodywork.get_shader_parameter("tint")
		check(color == pack.COLORS[car.index], "unique color")
		check(car.node.visible and car.pos == car.body.center, "visible collider")
	pack.show_cars(e, false)
	check(not first.node.visible, "hide for garage")
	pack.show_cars(e, true)
	check(first.node.visible, "resume race")
	pack.respawn(e)
	check(g.drive.pos.distance_to(first.pos) > 5., "respawn avoids opponent")


# 检查每种交锋的独立减速、横移与破甲后的恢复时机。
func _strike():
	g.start_race(0, true)
	g.drive.teleport(g.drive.pos - Vector2.UP * 8., Vector2.UP)
	for i in 100:
		pack.tick(e, DT, 0.)
	var car = pack.cars[0]
	var speed = car.speed
	var lane = car.lane
	pack.strike(0, -1., false)
	check(is_equal_approx(speed - car.speed, 3.8) and car.stun == 0., "normal hit")
	for i in 9:
		pack.tick(e, DT, 0.)
	check(car.lane < lane - .28 and car.node.shell.rotation.z < 0., "physical swerve")
	speed = car.speed
	pack.strike(0, 1., false, true)
	check(is_equal_approx(speed - car.speed, 6.3), "counter hit")
	for i in 90:
		pack.tick(e, DT, 50.)
	speed = car.speed
	pack.strike(0, 1., true)
	check(car.speed <= maxf(0., speed - 11.9) and car.stun == 1.5, "armor broken")
	for i in 95:
		pack.tick(e, DT, 80.)
	check(car.stun == 0. and car.speed > 0., "recover control")


# 从发车位高速追尾实体对手，确认车速和冲击反馈发生变化。
func _rear():
	g.start_race(0, true)
	g.drive.speed = 55.
	for i in 10:
		g.drive.step(DT, g.island, 0., false, false, false)
		pack.tick(e, DT, 0.)
		if g.drive.impact_kind == "car":
			check(g.drive.speed < 25. and g.drive.impact_speed > 35., "physical car collision")
			return
	check(false, "missed high-speed collision")


# 连续推演每条赛道并检查车队动态间距、受击恢复、模型可见性和最终冲线。
func _race(id: int):
	g.start_race(id, true)
	g.drive.teleport(Vector2.ZERO, Vector2.UP)
	var closest = INF
	var outside = 0
	var seconds = 0.
	var steps = int(e.route.length * 60. / 16.)
	for frame in steps:
		if frame % 344 == 275:
			var target = (frame / 344) % 7
			pack.strike(target, -1. if target % 2 else 1., target % 3 == 0)
		pack.tick(e, DT, minf(e.route.length, frame * DT * 30.))
		var done = true
		for car in pack.cars:
			if car.finished:
				continue
			done = false
			if frame % 6 == 0 and g.island.hits(car.pos, 1.) != Vector3.ZERO:
				outside += 1
			for i in car.index:
				var other = pack.cars[i]
				if not other.finished:
					closest = minf(closest, car.pos.distance_to(other.pos))
		seconds += DT
		if done:
			break
	print(
		"Pack route ",
		id,
		" time ",
		snappedf(seconds, .01),
		" min gap ",
		closest,
		" outside ",
		outside
	)
	check(closest > 2.18, "no overlapping centers")
	check(outside == 0, "stay on roads")
	for car in pack.cars:
		if not car.finished:
			print(
				"Stuck ", car.index, " d=", car.distance, " lane=", car.lane, " speed=", car.speed
			)
		check(car.finished and not car.node.visible, "cross and hide %s" % car.index)
