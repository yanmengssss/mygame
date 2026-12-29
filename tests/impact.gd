extends SceneTree
## 可用 Godot Movie Maker 录制，从每段起点开始只推进真实物理和相机。
const GAME = preload("res://game.tscn")
const DT = 1. / 60.
var g
var failures = []
var checks := 0
var video := false


# 等待根窗口就绪。
func _initialize():
	run.call_deferred()


# 统计用例并保留每个失败原因。
func check(ok: bool, description: String):
	checks += 1
	if not ok:
		failures.append(description)
		printerr("FAIL ", description)


# 以独立进度重放三个实景碰撞，测试停顿和恢复后的反馈清理。
func run():
	g = GAME.instantiate()
	g.save_path = "user://impact-%d.cfg" % Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.intro = false
	g.drive.assistance = false
	video = DisplayServer.get_name() != "headless"
	if video:
		await process_frame
		await process_frame
	g.switch_mode("drive")
	await _case("car", Vector2(-325.4, 152.), Vector2.UP, 47., 1.2, 0)
	await _case("rail", Vector2(1060, 469), Vector2(1., .30).normalized(), 41., 1.3, 1)
	await _case("wall", Vector2(-192, -94), Vector2.from_angle(deg_to_rad(-105.)), 34., .8, 2)
	_decay()
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	await process_frame
	await process_frame
	print("Impact: ", checks, " checks, ", failures.size(), " failed")
	quit(1 if failures else 0)


# 每段只预置初始位姿和车速，碰撞由随后的自然滑行触发。
func _case(kind: String, start: Vector2, dir: Vector2, speed: float, approach: float, paint: int):
	var d = g.drive
	d.teleport(start, dir)
	d.speed = speed
	g.car.repaint(paint)
	g.impact_fx.reset()
	g.switch_mode("drive")
	g.message_timer = 0.
	var impact = -1
	var best = 0.
	var steps = int((approach + 1.3) * 60.)
	for frame in steps:
		g._physics_process(DT)
		if d.impact_speed > best:
			best = d.impact_speed
			print(
				kind,
				" step=",
				frame,
				" surface=",
				d.impact_kind,
				" speed=",
				d.speed,
				" normal speed=",
				best,
				" location=",
				d.pos,
				" bounce=",
				d.contact.recoil
			)
		if impact < 0 and d.impact_speed > 1.6:
			impact = frame
			check(d.impact_kind == kind, "expected " + kind)
			check(g.impact_fx.age == 0. and g.impact_fx.strength > .15, "impact impulse")
			check(g.impact_fx.multimesh.visible_instance_count > 0, "particles on contact")
			check(g.impact_fx.tilt().length() > .001, "body responds")
			check(absf(d.speed) < speed * .85, "deceleration")
			var angle = g.camera.rotation
			var center = g.camera.position
			g.camera_update(0.)
			check(
				g.camera.position.distance_to(center) > .02 and g.camera.rotation != angle,
				"directional kick"
			)
			g.impact_fx.kick(g.camera, false)
		if video and frame % 2 == 0:
			g.audio.update(d, true, 2. * DT)
			g.hud.queue_redraw()
			await process_frame
			if impact >= 0 and frame - impact in [7, 8]:
				await RenderingServer.frame_post_draw
				var path = ProjectSettings.globalize_path("res://build/impact-" + kind + ".png")
				root.get_texture().get_image().save_png(path)
	check(impact >= 0, "physical contact " + kind)
	check(g.impact_fx.tilt() == Vector2.ZERO, "suspension settles")
	check(g.impact_fx.multimesh.visible_instance_count == 0, "clear particles")


# 模拟同一次碰撞多帧重叠，验证抑制重复反馈和复位清理。
func _decay():
	var fx = g.impact_fx
	g.drive.impact(g.drive.pos, Vector2.RIGHT, 18., "rail")
	fx.update(DT, g)
	fx.update(DT, g)
	check(fx.age > 0., "no repeated impulse")
	g.action("reset")
	check(fx.fragments.is_empty() and fx.tilt() == Vector2.ZERO, "return to road clears contact")
	g.start_race(0)
	g.drive.contact.recoil = Vector2(0., 8.)
	g.drive.contact.spin = 2.5
	g.drive.impact(g.drive.pos, Vector2.DOWN, 24., "wall")
	fx.update(DT, g)
	g.switch_mode("pause")
	check(not g.hud.regions.has("gas"), "no stale pedal while paused")
	g.action("free")
	var stopped = g.drive.pos
	var yaw = g.drive.yaw
	g._physics_process(DT)
	check(g.drive.pos == stopped and g.drive.yaw == yaw, "quitting race clears recoil")
	check(fx.fragments.is_empty() and fx.tilt() == Vector2.ZERO, "quitting race clears effects")
