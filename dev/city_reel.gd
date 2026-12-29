extends "res://tests/touch.gd"
## 在独立存档中通过游戏内的触点和摇杆录制三处城市漫游。


# 以每帧两次物理更新同步三十帧的实机画面和声音。
func _hold(frames: int):
	for i in frames:
		_steps(2)
		g.audio.update(g.drive, g.mode == "drive", 1. / 30.)
		ui.queue_redraw()
		await process_frame


# 从自由驾驶页打开手册，步行到咖啡摊，再拜访摄影师和冲浪教练。
func _rendered_tests():
	var sensor = Input.get_accelerometer()
	g.set_process(false)
	g.steering.mobile = true
	Input.set_accelerometer(Vector3(0, -9.8, 0))
	await _hold(24)
	await tap("city")
	await _hold(42)
	await tap("city_visit0")
	await _hold(12)
	var stick = Vector2(169, 567)
	touch(1, stick, true)
	drag(1, stick, stick - Vector2(0, 64))
	await _hold(24)
	touch(1, stick - Vector2(0, 64), false)
	await _hold(9)
	await tap("city_name")
	await _hold(58)
	await tap("city_reply0")
	await _hold(47)
	for i in [1, 2]:
		await tap("city")
		await _hold(12)
		await tap("city_visit" + str(i))
		await _hold(9)
		await tap("city_wave")
		await _hold(32)
		await tap("city_talk")
		await _hold(43)
		await tap("city_reply1")
		await _hold(40)
	check(g.life.collected() == 3, "three city souvenirs")
	await tap("city")
	await _hold(34)
	await tap("city_visit0")
	await tap("city_car")
	await _hold(14)
	await tap("horn")
	await _hold(47)
	Input.set_accelerometer(sensor)
	g.remove_child(g.audio)
	g.audio.queue_free()
	await create_timer(.12).timeout
