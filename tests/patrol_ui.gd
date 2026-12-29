extends "res://tests/touch.gd"
## 在独立存档回放交警岗入口、鸣笛、灯色转换与两种过线反馈。


# 通过实际触点进入路口，从停车等待一直跑到绿灯起步与再次到访。
func _rendered_tests():
	g.steering.mobile = true
	var saved = Input.get_accelerometer()
	Input.set_accelerometer(Vector3(0, -9.8, 0))
	_steps(18)
	await frame()
	await tap("city")
	await screen("patrol-book")
	await tap("city_post")
	var patrol = g.patrol
	var clock = patrol.cycle
	_steps(153)
	check(g.mode == "drive" and patrol.current == 0, "approach shows correct signal")
	check(patrol.ready_to_go and patrol.street.walkers[0].travel > 0., "yield and crossing")
	await screen("patrol-wait")
	await tap("horn")
	_steps(35)
	check(patrol.street.salute > 0. and patrol.street.greeting == 0, "officer salutes")
	await screen("patrol-salute")
	await tap("pause")
	var elapsed = clock.elapsed
	_steps(120)
	check(elapsed == clock.elapsed, "pause freezes signal")
	await tap("drive")
	_steps(ceili((12.3 - clock.elapsed) * 60.))
	check(clock.color_at(0, false) == clock.GREEN and patrol.ready_to_go, "ready to go")
	await screen("patrol-go")
	var gas = locate("gas")
	touch(0, gas, true)
	_steps(64)
	touch(0, gas, false)
	check(patrol.courtesy == 1 and not patrol.attention, "green reward")
	await screen("patrol-success")
	await tap("atlas")
	await tap("city")
	clock.elapsed = 25.
	await tap("city_post")
	g.message_timer = 0.
	touch(1, locate("gas"), true)
	_steps(62)
	touch(1, gas, false)
	check(patrol.courtesy == 1 and patrol.attention and patrol.street.warning > 0., "whistle")
	check(patrol.street.walkers[0].travel == 0., "walker yields to approaching car")
	await screen("patrol-alert")
	Input.set_accelerometer(saved)
	g.set_process(false)
	g.remove_child(g.audio)
	g.audio.queue_free()
	await create_timer(.2).timeout
