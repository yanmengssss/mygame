extends "res://dev/city_reel.gd"
## 用独立存档和连续的真实路口相位回放礼让行人、鸣笛敬礼和绿灯放行。


# 从城市漫游进入老街，等行人过街与信号切换后按下油门。
func _rendered_tests():
	var previous = Input.get_accelerometer()
	g.set_process(false)
	g.steering.mobile = true
	Input.set_accelerometer(Vector3(0, -9.8, 0))
	await _hold(22)
	await tap("city")
	await _hold(39)
	await tap("city_post")
	await _hold(70)
	check(g.patrol.ready_to_go, "stopped before line")
	await tap("horn")
	await _hold(18)
	check(g.patrol.street.salute > 0., "salute")
	await _hold(266)
	check(g.patrol.cycle.color_at(0, false) == g.patrol.cycle.GREEN, "light changed")
	var gas = locate("gas")
	touch(0, gas, true)
	await _hold(31)
	touch(0, gas, false)
	await _hold(45)
	check(g.patrol.courtesy == 1, "credited crossing")
	Input.set_accelerometer(previous)
	g.remove_child(g.audio)
	g.audio.queue_free()
	await create_timer(.16).timeout
