extends "res://tests/touch.gd"
## 用真实的触点和重力输入检查竞技赛的操作与布局。


# 用两个独立触点踩油门并在预警出现时反击，检查暂停重试和首胜换色。
func _rendered_tests():
	var previous = Input.get_accelerometer()
	g.steering.mobile = true
	Input.set_accelerometer(Vector3(0., -9.8, 0.))
	_steps(12)
	await frame()
	await tap("choose")
	await tap("competition")
	check(ui.competition and ui.regions.has("trial"), "competition tab")
	await screen("arena-choose")
	await tap("race0")
	var a = g.events.arena
	check(g.events.competitive and a.pack.cars.size() == 7, "eight-car grid")
	check(ui.regions.has_all(["strike", "brake", "gas", "boost"]), "competition controls")
	for name in ["horn", "left", "right"]:
		check(not ui.regions.has(name), "hidden " + name)
	for name in ["brake", "gas", "boost", "atlas"]:
		check(not ui.regions.strike.intersects(ui.regions[name]), "strike clear of " + name)
	await screen("arena-start")
	touch(1, locate("gas"), true)
	await tap("strike")
	check(a.hits == 0 and ui.held("gas"), "countdown locks attacks")
	for step in 375:
		_steps(1)
		if a.warning >= 0:
			break
	check(a.warning >= 0 and g.drive.speed > 4., "first opponent threatens")
	await screen("arena-war")
	var target = a.warning
	var strike = locate("strike")
	touch(0, strike, true)
	check(a.counters == 1 and a.hits == 1 and a.health[target] == 1, "instant counter")
	_steps(5)
	await screen("arena-counter")
	touch(0, strike, false)
	check(ui.held("gas") and a.hits == 1, "release keeps throttle without second strike")
	await tap("pause")
	await tap("guide")
	await screen("arena-handbook")
	await tap("back")
	await tap("retry")
	check(a.hits == 0 and a.counters == 0 and a.rank == 8, "new heat")
	_steps(200)
	# 用固定过门位置查看结算页，实车全赛道验证由 arena.gd 负责。
	for d in g.events.route.gates:
		g.drive.teleport(g.events.route.at(d), g.events.route.direction(d))
		_steps(1)
	check(g.mode == "result" and a.rank == 1, "champion screen")
	if g.mode == "result":
		await screen("arena-result")
		await tap("free")
		await tap("pause")
		await tap("paint6")
		check(g.paint == g.Coupe.OBSIDIAN, "championship paint")
		await screen("arena-champion")
		await tap("drive")
		check(ui.regions.has("horn") and not ui.regions.has("strike"), "free drive restored")
	Input.set_accelerometer(previous)
	# 让音频线程在测试场景立即释放前处理完停止播放的请求。
	g.set_process(false)
	g.remove_child(g.audio)
	g.audio.queue_free()
	await create_timer(.18).timeout
