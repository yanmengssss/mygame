extends "res://tests/touch.gd"
## 在实际渲染和触摸热区上检查体感布局、校准和按钮回退。


# 让游戏逐帧读取当前模拟握姿并保留真实绘制顺序。
func _hold(angle: float, frames: int = 24):
	var radians = deg_to_rad(angle)
	Input.set_accelerometer(Vector3(sin(radians), -cos(radians), 0.) * 9.8)
	_steps(frames)
	await frame()


# 通过可见控件完成出发、鸣笛、校准、切换转向方式与计时赛发车。
func _rendered_tests():
	var original = Input.get_accelerometer()
	g.steering.mobile = true
	await _hold(0.)
	check(ui.regions.has_all(["brake", "gas", "boost", "horn"]), "pedals and actions")
	check(not ui.regions.has("left") and not ui.regions.has("right"), "no arrow hitboxes")
	for key in ui.control_rects(ui.size):
		check(not ui.regions.horn.intersects(ui.regions[key]), "horn clear of " + key)
	await screen("tilt-home")
	var gas = locate("gas")
	touch(1, gas, true)
	await _hold(0., 36)
	await tap("horn")
	check(ui.held("gas") and g.events.horn.cooldown > 0., "second thumb honks")
	await _hold(14., 16)
	check(ui.held("gas") and g.drive.steer > .35, "steer while accelerating")
	await screen("tilt-right")
	await tap("pause")
	check(not ui.held("gas"), "pause releases throttle")
	await _hold(7.)
	await tap("calibrate")
	check(is_zero_approx(g.steering.tilt.axis), "tap calibration")
	check(not ui.regions.calibrate.intersects(ui.regions.steering), "separate settings")
	await screen("tilt-calibrated")
	await tap("guide")
	await screen("tilt-guide")
	await tap("back")
	await tap("steering")
	check(not ui.regions.has("calibrate"), "hide calibration for buttons")
	await tap("drive")
	check(ui.regions.has_all(["left", "right"]), "split steering restored")
	await tap("pause")
	await tap("steering")
	await tap("steering")
	await _hold(7.)
	check(ui.regions.has("calibrate"), "restore calibration")
	await tap("choose")
	await tap("race0")
	check(not ui.regions.has("left") and not ui.regions.has("right"), "race hides arrows")
	check(ui.regions.has_all(["brake", "gas", "boost"]), "race pedals")
	touch(1, locate("gas"), true)
	await _hold(7., 220)
	await _hold(-7., 14)
	check(g.drive.speed > 1. and g.drive.steer < -.4, "tilt and gas after countdown")
	await screen("tilt-race")
	touch(1, locate("gas"), false)
	Input.set_accelerometer(original)
