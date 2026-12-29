extends SceneTree
## In-engine gameplay capture. The camera and scenery use the same code as the APK.
const Island = preload("res://src/island.gd")
const DT = 1. / 60.
const RATE = 30
var g
var d
var e
var iso
var frames = 0


# 录屏专用的触点标记，跟随真实传给 HUD 的位置，不进入安卓包。
class ThumbMarks:
	extends Control
	var hud

	func _draw():
		for finger in hud.touches.values():
			var p = finger.point
			draw_circle(p, 22., Color("081425a0"), true, -1., true)
			draw_circle(p, 19., Color("ffdf63"), false, 3., true)
			draw_circle(p, 10., Color.WHITE, true, -1., true)


func _initialize():
	root.content_scale_size = Vector2i(1280, 720)
	run.call_deferred()


func run():
	g = load("res://game.tscn").instantiate()
	g.save_path = "user://capture-%d.cfg" % Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	d = g.drive
	e = g.events
	iso = g.island
	g.intro = false
	e.found = 0
	g.switch_mode("drive")
	await process_frame
	await process_frame
	# Each section drives the actual car without changing its position inside the shot.
	await _show_controls()
	var lane = iso.nearest(Vector2(-192, -184)).road
	await _run_route(lane, _at(lane, Vector2(-192, -179)), 3.3, 19., 0, 0., "星港老街")
	await _run_route(iso.roads[1], 107., 3.1, 31., 1, 0., "穿过市中心")
	g.hud.visible = false
	g.car.repaint(2)
	var lake = iso.by_name("沿湖公路")
	await _run_route(lake, lake.length - 131., 4.2, 26., 0, .54, "澄镜湖")
	var falls = iso.by_name("瀑布小径")
	await _run_route(falls, _at(falls, Vector2(1307, -710)) - 24., 3.4, 13., 0, -1.54, "溪涧瀑布")
	g.hud.visible = true
	g.car.repaint(3)
	var snow = iso.by_name("青岚盘山路")
	await _run_route(snow, _at(snow, Vector2(1844, -415)) - 85., 3.8, 24., 0, .0, "青岚盘山路")
	g.stage.lighting(true)
	g.hud.visible = false
	var bridge = iso.by_name("南岸大桥")
	await _run_route(bridge, _at(bridge, Vector2(1046, 473)) - 38., 3.85, 36., 1, .0, "南岸大桥")
	g.camera_mode = 0
	g.car.repaint(0)
	g.hud.visible = true
	g.stage.lighting(false)
	g.start_race(1)
	e.countdown = 1.
	g.hud.touches[0] = {"key": "gas"}
	for j in int(4.52 * RATE):
		for k in 2:
			g._physics_process(DT)
		g.audio.update(d, true, 1. / RATE)
		g.hud.queue_redraw()
		frames += 1
		await process_frame
	g.action("free")
	g.hud.touches.clear()
	g.stage.lighting(true)
	d.teleport(Island.START, Vector2.UP)
	g.reset_view()
	g.car.repaint(1)
	g.switch_mode("photo")
	g.show_camera_bar = false
	for j in int(3.35 * RATE):
		g.orbit = -.8 + j * .0051
		g.photo_height = .156 + j * .0011
		g.photo_distance = 6.3 - j * .016
		g.photo_update()
		g.stage.spin(1. / RATE)
		g.audio.update(d, false, 1. / RATE)
		g.hud.queue_redraw()
		frames += 1
		await process_frame
	print("REEL frames ", frames)
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	quit()


func _press(id: int, pos: Vector2, down: bool):
	var input = InputEventScreenTouch.new()
	input.index = id
	input.position = pos
	input.pressed = down
	g.hud._input(input)


func _slide_to(pos: Vector2):
	var motion = InputEventScreenDrag.new()
	motion.index = 0
	motion.position = pos
	motion.relative = pos - g.hud.touches[0].point
	g.hud._input(motion)


# 先以半速演示手指位置，方向和油门仍通过游戏的触控处理进入物理步进。
func _show_controls():
	var marks = ThumbMarks.new()
	marks.hud = g.hud
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(marks)
	marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gas = g.hud.regions.gas.get_center()
	var right = g.hud.regions.right.get_center()
	var left = g.hud.regions.left.get_center()
	for tick in 240:
		match tick:
			0:
				g.banner("左手左转  ·  右手右转")
			29:
				g.banner("按住油门出发")
				_press(0, gas, true)
			64:
				g.banner("按住油门右滑  ·  加速右转")
			102:
				g.banner("滑回油门  ·  继续直行")
			133:
				g.banner("右手按住油门  ·  左手左转")
			141:
				_press(1, left, true)
			149:
				_press(1, left, false)
			185:
				g.banner("松开油门  ·  滑行")
				_press(0, gas, false)
		if tick >= 74 and tick <= 84:
			_slide_to(gas.lerp(right, (tick - 74) / 10.))
		if tick >= 88 and tick <= 98:
			_slide_to(right.lerp(gas, (tick - 88) / 10.))
		g._physics_process(DT)
		if tick in [41, 85, 118, 146, 208, 239]:
			print("Controls ", tick, " ", g.hud.touches, " speed=", d.speed, " pos=", d.pos)
		marks.queue_redraw()
		g.hud.queue_redraw()
		g.audio.update(d, true, 1. / RATE)
		frames += 1
		await process_frame
	marks.queue_free()


func _at(r, p):
	var dist = INF
	var s = 0.
	for i in r.points.size():
		var delta = p.distance_to(r.points[i])
		if delta < dist:
			dist = delta
			s = r.lengths[i]
	return s


func _run_route(
	r, start: float, seconds: float, pace: float, cam: int, orbit: float, caption: String
):
	d.teleport(r.at(start), r.direction(start))
	d.speed = pace * .74
	g.mode = "drive"
	g.camera_mode = cam
	g.reset_view()
	g.orbit = orbit
	g.orbit_time = 9.
	g.camera_update(.02, true)
	g.message_timer = 0.
	g.district = Island.district(d.pos)
	g.hud.touches.clear()
	g.banner(caption)
	var index = clampi(r.lengths.bsearch(start), 0, r.points.size() - 1)
	for frame in int(seconds * RATE):
		for k in 2:
			var dist = INF
			for i in range(maxi(0, index - 4), mini(index + 12, r.points.size())):
				var q = r.points[i].distance_to(d.pos)
				if q < dist:
					index = i
					dist = q
			var target = r.at(r.lengths[index] + clampf(pace * .48, 6., 15.))
			var axis = clampf(
				d.forward().angle_to((target - d.pos).normalized()) * 2.53 - d.steer * .24, -1., 1.
			)
			d.step(DT, iso, axis, d.speed < pace, false, false)
			g.place_car(g.car, d.pos, d.yaw)
			g.car.animate(DT, d.speed, d.steer, d.braking, d.boosting)
			g.stage.spin(DT)
			g.trails.update(DT, d, g.car)
			e.tick(DT)
			g.camera_update(DT)
			g.message_timer = maxf(0., g.message_timer - DT)
		g.audio.update(d, true, 1. / RATE)
		g.hud.queue_redraw()
		frames += 1
		await process_frame
	print(caption, "   ", frames, "   v=", d.speed, "   point=", d.pos)
