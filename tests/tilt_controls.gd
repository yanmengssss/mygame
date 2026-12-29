extends SceneTree
## 在主场景中用模拟加速度和真实踏板触点验证手机体感驾驶。
const GAME = preload("res://game.tscn")
const DT = 1.0 / 60.0
const VIEW = Vector2(1280, 720)
var temp = "user://tilt-controls-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var failures := 0
var g


# 等待主窗口初始化后再载入游戏。
func _initialize():
	run.call_deferred()


# 在场景读取临时进度前模拟手机平台，随后只按固定步长手动推进物理。
func _open():
	g = GAME.instantiate()
	g.save_path = temp
	g.steering.mobile = true
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)


# 执行驾驶、校准、自动回退和偏好重载检查并清理本次测试的传感器与存档。
func run():
	var original = Input.get_accelerometer()
	_open()
	check(g.steering.prefer_tilt, "new mobile player prefers tilt")
	_startup()
	_sample(60)
	check(g.steering.active(), "valid accelerometer enables tilt")
	_layouts()
	_drive()
	_calibrate()
	_fallback()
	_preferences()
	_race()
	g.free()
	Input.set_accelerometer(original)
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	print("Tilt controls: ", checks, " checks, ", failures, " failed")
	quit(1 if failures else 0)


# 累计检查结果并让后续独立检查继续运行。
func check(ok: bool, note: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", note)


# 将固定长度的模拟重力绕屏幕法线旋转并通过游戏物理循环连续采样。
func _sample(frames: int, degrees: float = 0., missing: bool = false):
	var angle = deg_to_rad(degrees)
	var gravity = Vector3(sin(angle), -cos(angle), 0.) * 9.8
	Input.set_accelerometer(Vector3.ZERO if missing else gravity)
	for i in frames:
		g._physics_process(DT)


# 从真实控件中心发送手指按下或抬起事件。
func _touch(key: String, down: bool, id: int = 0):
	var event = InputEventScreenTouch.new()
	check(g.hud.regions.has(key), "available touch target " + key)
	event.position = g.hud.regions.get(key, Rect2()).get_center()
	event.index = id
	event.pressed = down
	g.hud._input(event)


# 先模拟没有首帧读数的新设备，再从仅设置按键布局的旧版存档恢复进度。
func _startup():
	var first = g.hud.control_rects(VIEW)
	check(not first.has("left") and not first.has("right"), "no arrow flash at startup")
	_sample(63, 0., true)
	check(not g.steering.active() and g.hud.regions.has("right"), "no sensor at startup")
	var old = ConfigFile.new()
	old.set_value("trip", "meters", 1234.)
	old.set_value("options", "split_steering", true)
	old.save(temp)
	g.steering.prefer_tilt = false
	g._load_game()
	check(g.steering.prefer_tilt and g.intro, "upgrade shows tilt tutorial")
	check(g.drive.odometer == 1234., "upgrade preserves mileage")


# 验证不同横屏尺寸下不再注册方向热区且两个踏板均可触达。
func _layouts():
	for view in [VIEW, Vector2(1616, 720), Vector2(1280, 960)]:
		for inset in [36., 108.]:
			g.hud.margin = inset
			var regions = g.hud.control_rects(view)
			check(not regions.has("left") and not regions.has("right"), "no arrow targets")
			check(regions.has_all(["gas", "brake"]), "both pedals remain")
			var safe = Rect2(inset, 0, view.x - 2. * inset, view.y)
			for key in ["gas", "brake"]:
				var pedal = regions.get(key, Rect2())
				check(safe.encloses(pedal), "safe area for " + key)
				for other in regions:
					if other != key:
						check(not pedal.intersects(regions[other]), key + " clear of " + other)
	g.hud.margin = 36.
	g.hud.regions = g.hud.control_rects(VIEW)


# 验证踩油门时手指滑动不会打方向，右倾、回正、左倾与制动均实际影响车辆。
func _drive():
	_sample(24, 18.)
	check(is_zero_approx(g.drive.speed), "tilting never applies throttle")
	_sample(30)
	_touch("gas", true)
	var drag = InputEventScreenDrag.new()
	drag.index = 0
	drag.relative = Vector2(38, 0)
	drag.position = g.hud.regions.gas.get_center() + drag.relative
	g.hud._input(drag)
	_sample(30)
	check(g.hud.held("gas") and g.drive.speed > 5., "pedal drag maintains throttle")
	check(is_zero_approx(g.drive.steer), "pedal drag does not steer")
	var before = g.drive.yaw
	_sample(16, 18.)
	check(g.drive.steer > .45 and g.drive.yaw > before + .10, "right tilt turns car right")
	_sample(22)
	check(absf(g.drive.steer) < .01, "level phone centers steering")
	before = g.drive.yaw
	_sample(17, -18.)
	check(g.drive.steer < -.45 and g.drive.yaw < before - .10, "left tilt turns car left")
	_touch("brake", true, 1)
	var speed = g.drive.speed
	_sample(6, -18.)
	check(g.hud.held("gas") and g.hud.held("brake"), "independent pedal touches")
	check(g.drive.braking and g.drive.speed < speed, "braking wins while turning")
	_touch("gas", false)
	_sample(4)
	check(not g.hud.held("gas") and g.hud.held("brake"), "release only one pedal")
	g.action("pause")
	check(g.hud.touches.is_empty(), "pause clears held brake")


# 暂停时按稳定握姿重新设定中位并确认驾驶中不会误校准。
func _calibrate():
	var pos = g.drive.pos
	_sample(60, 8.)
	check(g.drive.pos == pos and g.steering.tilt.axis > .1, "only sensor updates on pause")
	g.action("calibrate")
	g.action("drive")
	_sample(30, 8.)
	check(absf(g.drive.steer) < .01, "calibrated neutral survives resume")
	_sample(32)
	check(g.drive.steer < -.1, "previous neutral now turns left")
	g.action("calibrate")
	_sample(24)
	check(g.steering.tilt.axis < -.1, "calibration blocked in drive")
	g.action("pause")
	_sample(32)
	g.action("calibrate")
	g.action("drive")
	_sample(24)
	check(absf(g.drive.steer) < .01, "restore level neutral")


# 模拟传感器断流及恢复，确认回退期间的触控可用且不会覆盖体感偏好。
func _fallback():
	_touch("brake", true)
	_sample(6, 0., true)
	check(g.steering.active() and g.hud.held("brake"), "short dropout keeps pedal")
	_sample(57, 0., true)
	check(not g.steering.active() and g.steering.prefer_tilt, "temporary touch fallback")
	check(g.hud.touches.is_empty(), "dropout clears held pedal")
	check(g.hud.regions.has_all(["left", "right", "gas", "brake"]), "fallback arrows")
	_touch("right", true)
	_sample(15, 0., true)
	check(g.drive.steer > .6, "fallback arrow steers")
	_sample(60)
	check(g.steering.active() and absf(g.drive.steer) < .01, "automatic tilt recovery")
	check(g.hud.touches.is_empty() and not g.hud.regions.has("right"), "remove stale arrow")


# 从暂停页轮换三种布局并在独立主场景里确认手动选择可跨启动保留。
func _preferences():
	g.action("pause")
	g.action("steering")
	check(not g.steering.prefer_tilt and g.split_steering, "select split controls")
	g.free()
	_open()
	_sample(60, 16.)
	check(not g.steering.active() and g.split_steering, "reload split controls")
	check(is_zero_approx(g.drive.steer), "manual controls ignore motion")
	g.hud.regions = g.hud.control_rects(VIEW)
	_touch("gas", true)
	_touch("left", true, 1)
	g.action("pause")
	g.action("steering")
	check(g.hud.touches.is_empty(), "switch clears steering and throttle")
	check(not g.steering.prefer_tilt and not g.split_steering, "select classic controls")
	g.split_steering = true
	g._load_game()
	check(not g.steering.prefer_tilt and not g.split_steering, "reload classic controls")
	_sample(36)
	g.action("steering")
	check(g.steering.prefer_tilt, "return to tilt")
	var cfg = ConfigFile.new()
	check(
		cfg.load(temp) == OK and cfg.get_value("options", "tilt_steering", false),
		"explicit tilt preference saved"
	)
	g.steering.prefer_tilt = false
	g._load_game()
	check(g.steering.prefer_tilt, "reload tilt preference")
	g.action("drive")
	_sample(60)
	check(g.steering.active() and g.hud.touches.is_empty(), "resume tilt with clean inputs")


# 用体感和油门通过计时赛倒数并确认发车后可以实际转弯。
func _race():
	g.action("choose")
	g.action("race0")
	g.hud.regions = g.hud.control_rects(VIEW)
	check(not g.hud.regions.has("left") and not g.hud.regions.has("right"), "race hides arrows")
	_touch("gas", true)
	var start = g.drive.pos
	_sample(60, 15.)
	check(g.events.countdown > 0. and g.drive.pos == start, "countdown holds car")
	_sample(166)
	check(g.events.active() and g.drive.speed > 3., "gas held through countdown")
	var yaw = g.drive.yaw
	_sample(18, -18.)
	check(g.drive.steer < -.45 and g.drive.yaw < yaw - .1, "tilt steers in race")
	_touch("gas", false)
