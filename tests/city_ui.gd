extends "res://tests/touch.gd"
## 使用独立存档和真实绘制热区回放城市到访、步行、聊天和回车。


# 从启动界面逐处拜访，核对驾驶、对话和漫游手册之间的可见入口。
func _rendered_tests():
	var sensor = Input.get_accelerometer()
	g.steering.mobile = true
	Input.set_accelerometer(Vector3(0, -9.8, 0))
	_steps(15)
	await screen("city-start")
	await tap("city")
	await screen("city-book")
	for i in 3:
		await _place(i)
	check(g.life.collected() == 3, "three postcards collected")
	await screen("city-stamped")
	await tap("back")
	check(g.mode == "walk", "return to walk")
	await tap("city_car")
	check(g.mode == "drive" and g.car.visible and not g.life.walk.driver.visible, "resume car")
	await tap("atlas")
	await tap("city")
	await tap("city_route1")
	check(g.mode == "drive" and g.nav.caption == "中央广场", "route to plaza")
	g.nav.stop()
	await frame()
	await tap("city")
	await tap("city_visit0")
	await _movement()
	await tap("city_car")
	_steps(35)
	await screen("city-road")
	Input.set_accelerometer(sensor)
	g.set_process(false)
	g.remove_child(g.audio)
	g.audio.queue_free()
	await create_timer(.2).timeout


# 在街区实测普通挥手、双选项、领奖及从回应页打开手册的返回路径。
func _place(i: int):
	await tap("city_visit" + str(i))
	_steps(28)
	check(g.mode == "walk" and g.life.can_talk(), "reachable " + str(i))
	check(not ui.regions.has("gas") and not ui.regions.has("horn"), "no driving controls")
	await screen("city-walk%d" % i)
	await tap("city_wave")
	_steps(22)
	check(g.life.walk.wave > 0., "wave")
	check(ui.regions.has("city_name") and ui.regions.has("city_talk"), "both chat targets")
	await tap("city_name" if i == 1 else "city_talk")
	_steps(34)
	check(g.mode == "talk" and not g.car.visible, "converse")
	await screen("city-talk%d" % i)
	await tap("city_reply" + str(i % 2))
	_steps(16)
	check(g.life.has_card(i * 2 + i % 2), "new souvenir")
	await screen("city-reply%d" % i)
	await tap("city")


# 用左右两指同时移动与环视，抬手后不得继续移动。
func _movement():
	var p = Vector2(260, 470)
	var q = Vector2(ui.size.x - 320, 340)
	var before = g.life.walk.pos
	var yaw = g.life.walk.yaw
	touch(0, p, true)
	touch(1, q, true)
	drag(0, p, p + Vector2(0, -75))
	drag(1, q, q + Vector2(-45, 0))
	_steps(35)
	check(g.life.walk.pos.distance_to(before) > .9, "movement")
	check(absf(g.life.walk.yaw - yaw) > .2, "turn camera")
	touch(0, p, false)
	touch(1, q, false, true)
	var at = g.life.walk.pos
	_steps(28)
	check(at == g.life.walk.pos and ui.touches.is_empty(), "release")
