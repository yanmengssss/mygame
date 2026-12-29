extends SceneTree
## 用横屏体感、油门与冲撞触点重放八车赛开局，供 Godot Movie Maker 录制。
const GAME = preload("res://game.tscn")
const DT = 1. / 60.
var g
var attack = -1
var attacks = 0


# 等待根视口初始化，随后把物理时钟固定在每秒六十步。
func _initialize():
	run.call_deferred()


# 复用真实触控判定和游戏物理，不在比赛途中移动或替换任何车辆。
func run():
	g = GAME.instantiate()
	g.save_path = "user://arena-reel-%d.cfg" % Time.get_ticks_usec()
	g.steering.mobile = true
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	var video = DisplayServer.get_name() != "headless"
	var sensor = Input.get_accelerometer()
	g.start_race(0, true)
	if video:
		await process_frame
		await RenderingServer.frame_post_draw
	var a = g.events.arena
	for frame in 645:
		if frame == 145:
			_touch(1, "gas", true, video)
		if frame == 340:
			_touch(2, "boost", true, video)
		if frame == 462:
			_touch(2, "boost", false, video)
		_steer(a)
		if _ready_to_attack(a) and attack < 0:
			_touch(0, "strike", true, video)
			attack = frame
			attacks += 1
		if attack >= 0 and frame - attack >= 6:
			_touch(0, "strike", false, video)
			attack = -1
		g._physics_process(DT)
		if frame % 60 == 0:
			print(
				"GRID ",
				frame,
				" km/h=",
				roundi(g.drive.speed * 3.6),
				" rank=",
				a.rank,
				" hits=",
				a.hits,
				" counters=",
				a.counters,
				" s=",
				int(a.progress)
			)
		if video and frame % 2 == 0:
			g.audio.update(g.drive, true, DT * 2.)
			g.hud.queue_redraw()
			await process_frame
	print(
		"Crossed ",
		g.events.checkpoint,
		" gates with ",
		a.hits,
		" attacks and ",
		a.counters,
		" counters."
	)
	var ok = a.counters > 0 and a.hits >= 2 and g.events.checkpoint > 0
	Input.set_accelerometer(sensor)
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	await process_frame
	await process_frame
	quit(0 if ok else 1)


# 起步先等待对手发起攻击，反击后遇到近身目标就主动出手。
func _ready_to_attack(a) -> bool:
	if a.warning >= 0:
		return a.warn_left < a.WARN_TIME - .42
	return attacks > 0 and a.target >= 0 and a.cooldown <= 0.


# 由前方道路方向计算所需倾角，经过手机同款输入滤波和回正曲线。
func _steer(a):
	var path = g.events.route
	var look = clampf(g.drive.speed * .50, 10., 25.)
	var goal = path.at(a.progress + look)
	var error = g.drive.forward().angle_to(goal - g.drive.pos)
	var angle = deg_to_rad(clampf(error * 37., -19., 19.))
	if g.events.elapsed < 2.:
		angle = 0.
	Input.set_accelerometer(Vector3(sin(angle), -cos(angle), 0.) * 9.8)


# 图形模式从实际控件中心派发按压事件，无窗口模式使用相同动作预检时序。
func _touch(id: int, key: String, down: bool, video: bool):
	if video:
		var touch = InputEventScreenTouch.new()
		touch.index = id
		touch.position = g.hud.regions[key].get_center()
		touch.pressed = down
		g.hud._input(touch)
	elif not down:
		g.hud.touches.erase(id)
	elif key == "strike":
		g.action(key)
	else:
		g.hud.touches[id] = {"key": key}
