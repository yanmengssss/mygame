extends SceneTree
## Run on an isolated save. The test pilot only sends acceleration, brake and steering.
const GAME = preload("res://game.tscn")
const Drive = preload("res://src/drive.gd")
const Island = preload("res://src/island.gd")
const DT = 1. / 60.
var failures = []
var checks = 0
var g
var temp = "user://test-%d.cfg" % Time.get_ticks_usec()


func _initialize():
	run.call_deferred()


func check(ok: bool, note: String):
	checks += 1
	if not ok:
		failures.append(note)
		printerr("FAIL ", note)


func run():
	g = GAME.instantiate()
	g.save_path = temp
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	_handling()
	_traffic()
	_progress()
	for i in g.island.routes.size():
		_race(i)
		await process_frame
	_dnf()
	print("Gameplay tests: ", checks, " checks, ", failures.size(), " failed")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	g.free()
	quit(1 if not failures.is_empty() else 0)


func _handling():
	var drive = Drive.new()
	var island = g.island
	for i in 120:
		drive.step(DT, island, 0., true, false, false)
	check(drive.speed > 24 and drive.pos.y < 130, "acceleration")
	var speed = drive.speed
	for i in 30:
		drive.step(DT, island, 0., false, false, true)
	check(drive.nitro < .91 and drive.speed > speed and drive.boosting, "nitro")
	for i in 14:
		drive.step(DT, island, 1., false, true, false)
	check(drive.drifting and drive.yaw > .19, "slide")
	for i in 190:
		drive.step(DT, island, 0., false, true, false)
	check(drive.speed < 0, "reverse")
	drive.teleport(Vector2(627, -99), Vector2.RIGHT)
	for i in 330:
		drive.step(DT, island, 0., true, false, false)
	check(
		drive.pos.x < 720 and island.navigable(drive.pos), "lake is not driveable without a bridge"
	)
	drive.teleport(Vector2(-192, -74), Vector2.RIGHT)
	for i in 150:
		drive.step(DT, island, 0., true, false, false)
	check(
		drive.pos.x < -178 and island.hits(drive.pos, 1.1) == Vector3.ZERO,
		"buildings have collision"
	)
	var d = Drive.new()
	d.teleport(Vector2(950, 473), Vector2.RIGHT)
	for i in 440:
		d.step(DT, island, 0., true, false, false)
	check(d.pos.x > 1170, "south bridge traversable")
	for i in 120:
		var q = g.island.roads[0].at(g.island.roads[0].length * i / 120.)
		check(island.navigable(q), "outer loop connected")


func _traffic():
	var stage = g.events
	stage._update_traffic(1.)
	for item in stage.traffic:
		check(item[1] >= 0 and item[1] <= item[4].length, "traffic position in range")
	var dir = Vector2.UP
	g.drive.teleport(Island.START, dir)
	g.drive.speed = 42
	stage._bump(Island.START + Vector2.UP * 2, Vector2.DOWN, 14)
	check(g.drive.speed < 40 and g.drive.shock > 0, "traffic impact")
	g.drive.teleport(Island.START, dir)


func _progress():
	var e = g.events
	for i in g.island.beacons.size():
		var p = g.island.beacons[i]
		g.drive.teleport(p, Vector2.UP)
		e.tick(DT)
		check(e.found_count() == i + 1 and not e.medals[i].visible, "collect emblem " + str(i))
	g.action("paint4")
	check(g.paint == 4, "paint unlocked")
	g.drive.teleport(Island.START, Vector2.UP)
	g.save_game()
	var found = e.found
	e.found = 0
	g.paint = 0
	g._load_game()
	check(
		e.found == found and g.paint == 4 and g.drive.pos.distance_to(Island.START) < .1,
		"saved values restored"
	)
	for item in Island.LANDMARKS:
		var dest = item[1]
		g.nav.begin(Island.START, dest, item[0])
		check(g.nav.path.size() >= 2, "route computed " + item[0])
		check(g.nav.update(dest, DT) and g.nav.path.size() == 0, "arrival " + item[0])
	g.nav.begin(Island.START, Island.LANDMARKS[-1][1], "off course")
	g.nav.update(Vector2(1410, 54), 1.4)
	check(g.nav.path[0].distance_to(Vector2(1410, 54)) < 4, "route re-planned")
	g.nav.stop()


func _race(id: int):
	g.start_race(id)
	var e = g.events
	var r = e.route
	var d = g.drive
	var previous = 0.
	var idx = 0
	var hits = 0
	var limit = int(r.length * 60 / 10)
	for frame in limit:
		if e.countdown <= 0.:
			var min_d = INF
			for k in range(maxi(0, idx - 3), mini(idx + 14, r.points.size())):
				var value = d.pos.distance_squared_to(r.points[k])
				if value < min_d:
					min_d = value
					idx = k
			var s = r.lengths[idx]
			var dir = r.direction(s)
			var bend = maxf(
				absf(dir.angle_to(r.direction(s + 26.))), absf(dir.angle_to(r.direction(s + 14.)))
			)
			var allowed = clampf(41. - bend * 37., 10., 41.)
			if min_d > 36:
				allowed = 12.
			var ahead = clampf(d.speed * .43, 6., 17.)
			var aim = r.at(minf(s + ahead, e.target.distance_to(r.at(s)) + .5 + s))
			if e.target.distance_to(d.pos) < 16.:
				aim = e.target
			var error = d.forward().angle_to((aim - d.pos).normalized())
			var axis = clampf(error * 2.69 - d.steer * .22, -1, 1)
			d.step(DT, g.island, axis, d.speed < allowed, d.speed > allowed + 1.4, false)
			if d.shock > 0:
				hits += 1
		e.tick(DT)
		if e.race_over:
			break
		previous = e.elapsed
	print(
		"RACE ",
		id,
		" passed ",
		e.checkpoint,
		"/",
		r.gates.size(),
		" time ",
		snappedf(e.elapsed, .01),
		" impacts ",
		hits,
		" pos=",
		d.pos,
		" target=",
		e.target
	)
	check(e.race_over and g.mode == "result", "finish race " + str(id))
	check(e.best[id] > 0, "save race " + str(id))
	g.action("free")


func _dnf():
	g.start_race(0)
	var e = g.events
	var at = g.drive.pos
	g.hud.touches[1] = {"key": "gas"}
	for i in 30:
		g._physics_process(DT)
	check(g.drive.pos == at and e.countdown > 0, "countdown prevents movement")
	for i in 181:
		g._physics_process(DT)
	check(g.drive.speed > 0, "start from held accelerator")
	g.switch_mode("pause")
	var paused = e.elapsed
	for i in 40:
		g._physics_process(DT)
	check(g.hud.touches.is_empty() and e.elapsed == paused, "pause freezes time and clears touches")
	g.switch_mode("drive")
	g.action("reset")
	check(e.elapsed > paused + 2.99 and g.drive.speed == 0, "reset penalty")
	g.action("free")
	check(not e.active() and not e.line.visible and not e.gate.visible, "leave race")
