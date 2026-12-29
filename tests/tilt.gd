extends SceneTree
## 无需手机或玩家存档即可验证横屏加速度计输入。
const Tilt = preload("res://src/tilt_steering.gd")
const Drive = preload("res://src/drive.gd")
const Island = preload("res://src/island.gd")
const DT = 1. / 60.
var checks := 0
var errors := 0


# 在无窗口模式依次验证传感器滤波和真实车辆转向。
func _initialize():
	_response()
	_stability()
	_calibration()
	_loss()
	_rates()
	_vehicle()
	print("Tilt: ", checks, " checks, ", errors, " failed")
	quit(1 if errors else 0)


# 汇总各次断言结果以便同时检查多种姿态。
func check(ok: bool, note: String):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ", note)


# 生成横向倾角和握持俯仰角对应的屏幕坐标重力向量。
func _gravity(roll: float, pitch: float = 0.) -> Vector3:
	var a = deg_to_rad(roll)
	var b = deg_to_rad(pitch)
	return Vector3(sin(a), -cos(a) * cos(b), -cos(a) * sin(b)) * 9.81


# 以指定采样率维持固定姿态并返回最后一帧方向输出。
func _hold(tilt, angle: float, seconds: float, hz: int = 60, pitch: float = 0.) -> float:
	var g = _gravity(angle, pitch)
	for i in roundi(hz * seconds):
		tilt.sample(1. / hz, g)
	return tilt.axis


# 验证首次斜握、线性映射、持续弯、快速反打及完全回正。
func _response():
	var tilt = Tilt.new()
	check(not tilt.available and tilt.axis == 0., "inactive at startup")
	_hold(tilt, 25., .05)
	check(not tilt.available and tilt.axis == 0., "debounce first samples")
	check(tilt.sample(DT, _gravity(25.)) > 0. and tilt.available, "first turn preserved")
	check(_hold(tilt, 25., .35) == 1., "full right")
	check(_hold(tilt, 55., .50) == 1., "right clamped")
	check(_hold(tilt, -25., .15) < -.6, "reverses promptly")
	check(_hold(tilt, -41., .40) == -1., "left clamped")
	check(_hold(tilt, 0., .25) == 0., "steering releases fully")
	check(is_equal_approx(_hold(tilt, -13.75, .40), -.5), "linear half left")
	check(is_equal_approx(_hold(tilt, 13.75, 12.), .5), "no self-centering while turning")
	for angle in [-90., -60., -30., 0., 30., 60., 90.]:
		check(is_equal_approx(_hold(tilt, 13.75, .25, 60, angle), .5), "pitch independent")


# 验证手抖、瞬时甩动及短时加速度冲击不会触发错误的满舵。
func _stability():
	var tilt = Tilt.new()
	_hold(tilt, 0., .25)
	var peak = 0.
	for i in 120:
		peak = maxf(peak, absf(tilt.sample(DT, _gravity(2.4 * sin(i * .5)))))
	check(peak == 0., "dead zone")
	tilt.sample(DT, _gravity(60.))
	tilt.sample(DT, _gravity(60.))
	check(tilt.sample(DT, _gravity(0.)) == 0., "two-frame spike")
	tilt.sample(DT, Vector3(-16., 0., -9.8))
	check(tilt.available and tilt.axis == 0., "physical shock ignored")
	for i in 14:
		peak = maxf(peak, absf(tilt.sample(DT, _gravity(44. if i % 2 else -44.))))
	check(peak == 0., "alternating shock")
	check(_hold(tilt, 25., .45) == 1., "intentional steering after shake")
	tilt.sample(DT, _gravity(-35.))
	check(tilt.axis == 1., "impulse does not interrupt sustained turn")


# 校准需要稳定握持，失败、信号中断和切换页面不会覆盖已有的中位。
func _calibration():
	var tilt = Tilt.new()
	check(not tilt.calibrate(), "no sensor to calibrate")
	_hold(tilt, 9., .15)
	check(not tilt.calibrate(), "wait for stable posture")
	_hold(tilt, 9., .05)
	check(tilt.calibrate() and tilt.axis == 0., "new neutral")
	check(_hold(tilt, 9., .40) == 0., "calibrated neutral")
	check(is_equal_approx(_hold(tilt, -16., .45), -1.), "left from calibrated center")
	_hold(tilt, 34., .45)
	check(is_equal_approx(tilt.axis, 1.) and not tilt.calibrate(), "reject excessive center bias")
	for i in 24:
		tilt.sample(DT, _gravity(.6 * i))
	check(not tilt.calibrate(), "no calibration during deliberate motion")
	tilt.reset()
	check(not tilt.available and tilt.axis == 0., "reset clears transient steering")
	check(_hold(tilt, 9., .3) == 0., "reset keeps chosen neutral")


# 短暂缺失保持模式，持续无效读数自动回正，恢复后再次去抖。
func _loss():
	var tilt = Tilt.new()
	for i in 60:
		tilt.sample(DT, Vector3.ZERO)
	check(not tilt.available and tilt.axis == 0., "missing sensor")
	_hold(tilt, -25., .5)
	tilt.sample(DT, Vector3(NAN, INF, 0.))
	check(tilt.axis == -1. and tilt.available, "non-finite sample")
	check(not tilt.calibrate(), "cannot calibrate missing data")
	for i in 19:
		tilt.sample(DT, Vector3.ZERO)
	check(tilt.available and tilt.axis == 0., "soft release before fallback")
	tilt.sample(DT, Vector3.ZERO)
	check(not tilt.available and tilt.axis == 0., "fallback after signal loss")
	_hold(tilt, 25., .05)
	check(not tilt.available, "recovery debounce")
	check(_hold(tilt, 25., .40) == 1. and tilt.available, "recovery turn")


# 对比不同帧率下同一时刻的转向量及回正延迟。
func _rates():
	for hz in [30, 60, 90, 120]:
		var tilt = Tilt.new()
		_hold(tilt, 0., .3, hz)
		var axis = _hold(tilt, 25., .1, hz)
		check(absf(axis - .67) < .05, "100ms response at %d Hz" % hz)
		check(_hold(tilt, 0., .25, hz) == 0., "return at %d Hz" % hz)


# 将滤波后的输入注入实际驾驶逻辑，验证方向正确且倾斜不会产生油门。
func _vehicle():
	var island = Island.new()
	for sign_dir in [-1., 1.]:
		var drive = Drive.new()
		var tilt = Tilt.new()
		for i in 30:
			var axis = tilt.sample(DT, _gravity(sign_dir * 20.))
			drive.step(DT, island, axis, false, false, false)
		check(drive.pos == Island.START and drive.speed == 0., "tilt alone does not accelerate")
		for i in 30:
			drive.step(DT, island, tilt.axis, true, false, false)
		check(drive.yaw * sign_dir > .2, "throttle and tilt")
		for i in 24:
			var axis = tilt.sample(DT, _gravity(0.))
			drive.step(DT, island, axis, true, false, false)
		check(drive.steer == 0., "wheel centered after release")
