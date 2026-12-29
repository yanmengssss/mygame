extends SceneTree
const GAME = preload("res://game.tscn")
var g
var ui
var errors = []
var checks = 0


func _initialize():
	run.call_deferred()


func frame():
	ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw


func screen(title: String):
	await frame()
	var image = root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("res://build/" + title + ".png"))


func touch(id: int, point: Vector2, down: bool, canceled: bool = false):
	var e = InputEventScreenTouch.new()
	e.position = point
	e.index = id
	e.pressed = down
	e.canceled = canceled
	ui._input(e)


func drag(id: int, a: Vector2, b: Vector2):
	var e = InputEventScreenDrag.new()
	e.position = b
	e.index = id
	e.relative = b - a
	ui._input(e)


func check(ok: bool, note: String):
	checks += 1
	if not ok:
		errors.append(note)
		printerr("FAIL ", note)


func locate(key: String) -> Vector2:
	check(ui.regions.has(key), "missing " + key + " while " + g.mode)
	return ui.regions.get(key, Rect2(0, 0, 10, 10)).get_center()


func tap(key: String):
	var q = locate(key)
	touch(0, q, true)
	touch(0, q, false)
	await frame()


func run():
	g = GAME.instantiate()
	g.save_path = "user://touch-test-%d.cfg" % Time.get_ticks_usec()
	root.add_child(g)
	ui = g.hud
	g.set_physics_process(false)
	if DisplayServer.get_name() == "headless":
		_test_controls()
	else:
		await _rendered_tests()
	print("Touch test: ", checks, " checks, ", errors.size(), " failed")
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)


func _steps(count: int):
	for i in count:
		g._physics_process(1. / 60.)


func _test_controls():
	check(g.split_steering, "new install uses split steering")
	# Verify upgrades that have trip history but no steering preference yet.
	var old = ConfigFile.new()
	old.set_value("trip", "meters", 2300.)
	old.set_value("options", "color", 2)
	old.save(g.save_path)
	g._load_game()
	check(g.split_steering and g.intro and g.paint == 2, "existing save opens on new layout")
	check(g.drive.odometer == 2300., "upgrade kept mileage")
	for view in [Vector2(1280, 720), Vector2(1616, 720), Vector2(1280, 960)]:
		for inset in [36., 108.]:
			ui.margin = inset
			ui.regions = ui.control_rects(view)
			check(ui.regions.size() == 5, "five distinct controls")
			var speed = Rect2(view.x * .5 - 121, view.y - 90, 242, 76)
			for key in ui.regions:
				var rect = ui.regions[key]
				check(rect.position.x >= inset and rect.end.x <= view.x - inset, "safe edges")
				check(rect.end.y <= view.y - 30 and rect.position.y > 222, "vertical clearance")
				check(not rect.intersects(speed), "speedometer clear")
				for other in ui.regions:
					if key < other:
						check(
							not rect.intersects(ui.regions[other]), key + " separate from " + other
						)
			check(
				locate("left").x < locate("brake").x and locate("brake").x < view.x * .5,
				"left hand"
			)
			check(
				locate("right").x > locate("gas").x and locate("gas").x > view.x * .5, "right hand"
			)
			check(is_equal_approx(locate("left").x + locate("right").x, view.x), "mirror steering")
	ui.margin = 36.
	ui.regions = ui.control_rects(Vector2(1280, 720))
	_test_manual_pedals()
	_test_interruptions()
	g.switch_mode("pause")
	g.action("steering")
	check(not g.split_steering, "classic layout toggle")
	g.split_steering = true
	g._load_game()
	check(not g.split_steering, "remember classic layout")
	g.switch_mode("drive")
	ui.regions = ui.control_rects(Vector2(1280, 720))
	check(locate("right").x < 640 and locate("brake").x > 640, "legacy layout geometry")
	touch(4, locate("gas"), true)
	touch(8, locate("left"), true)
	drag(8, locate("left"), locate("right"))
	check(ui.held("gas") and ui.held("right") and not ui.held("left"), "legacy steering slide")
	g.switch_mode("pause")
	g.action("steering")
	g.split_steering = false
	g._load_game()
	check(g.split_steering and ui.touches.is_empty(), "remember split steering with no stuck pedal")


func _test_manual_pedals():
	var gas = locate("gas")
	var left = locate("left")
	var right = locate("right")
	var brake = locate("brake")
	for dir in [left, right]:
		touch(5, dir, true)
		_steps(22)
		check(g.drive.speed == 0. and not ui.held("gas"), "steering alone never accelerates")
		touch(5, dir, false)
		_steps(15)
	touch(3, gas, true)
	_steps(50)
	check(g.drive.speed > 10. and absf(g.drive.steer) < .01, "held throttle goes straight")
	var before = g.drive.yaw
	touch(7, left, true)
	_steps(14)
	check(g.drive.yaw < before - .15 and ui.held("gas"), "left thumb turns with right on gas")
	touch(7, left, false)
	_steps(12)
	check(g.drive.steer == 0. and ui.held("gas"), "left release recenters with throttle")
	var seam = (gas + right) * .5
	drag(3, gas, seam + Vector2(3, 0))
	check(ui.held("gas") and not ui.held("right"), "ignore seam jitter")
	drag(3, seam, right)
	check(ui.held("gas") and ui.held("right"), "one thumb accelerates and turns right")
	before = g.drive.yaw
	var speed = g.drive.speed
	_steps(14)
	check(g.drive.yaw > before + .15 and g.drive.speed > speed, "accelerating right turn")
	drag(3, right, seam - Vector2(3, 0))
	check(ui.held("right"), "return hysteresis")
	drag(3, seam, gas)
	_steps(12)
	check(ui.held("gas") and g.drive.steer == 0., "slide back to straight throttle")
	drag(3, gas, right)
	touch(3, right, false)
	speed = g.drive.speed
	_steps(7)
	check(g.drive.speed < speed and not ui.held("right") and not ui.held("gas"), "lift to coast")
	g.drive.teleport(g.island.START, Vector2.UP)
	g.drive.speed = 25.
	touch(0, brake, true)
	drag(0, brake, left)
	_steps(12)
	check(g.drive.braking and g.drive.drifting and g.drive.yaw < 0., "braking left drift")
	drag(0, left, brake)
	check(ui.held("brake") and not ui.held("left"), "slide back to brake")
	touch(2, right, true)
	_steps(18)
	check(g.drive.steer > 0. and g.drive.braking and not ui.held("gas"), "brake and turn right")
	touch(2, right, false)
	_steps(90)
	check(g.drive.speed < 0., "hold brake to reverse")
	touch(0, brake, false)


func _test_interruptions():
	var gas = locate("gas")
	var right = locate("right")
	var left = locate("left")
	touch(2, gas, true)
	drag(2, gas, right)
	touch(2, right, false, true)
	check(not ui.held("gas") and not ui.held("right"), "cancel clears a combined press")
	touch(9, gas, true)
	drag(9, gas, left)
	check(ui.touches.is_empty(), "crossing the entire screen cancels instead of steering")
	touch(6, locate("boost"), true)
	drag(6, locate("boost"), gas)
	check(ui.touches.is_empty(), "leaving boost cannot accidentally accelerate")
	touch(1, left, true)
	touch(7, gas, true)
	touch(1, left, false, true)
	check(ui.held("gas") and not ui.held("left"), "cancel keeps the other thumb")
	drag(7, gas, right)
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(g.mode == "pause" and ui.touches.is_empty(), "focus loss releases both inputs")
	g.switch_mode("drive")
	drag(7, right, gas)
	check(not ui.held("gas"), "stale drag cannot resume acceleration")


func _rendered_tests():
	await frame()
	await frame()
	g.switch_mode("drive")
	await screen("coast")
	var gas = locate("gas")
	var turn = locate("left")
	touch(0, gas, true)
	_steps(51)
	touch(1, turn, true)
	_steps(17)
	check(g.drive.speed > 10 and g.drive.yaw < -.25, "accelerator and left steering")
	await screen("steering-left")
	touch(1, turn, false)
	_steps(12)
	drag(0, gas, locate("right"))
	_steps(15)
	check(ui.held("gas") and ui.held("right") and g.drive.steer > 0, "one-thumb throttle and right")
	await screen("steering-right")
	touch(0, locate("right"), false)
	check(ui.touches.is_empty(), "release clears taps")
	await tap("pause")
	check(g.mode == "pause", "pause")
	await screen("steering-settings")
	await tap("steering")
	await tap("drive")
	check(locate("right").x < ui.size.x * .5, "classic layout in game")
	await screen("steering-classic")
	await tap("pause")
	await tap("steering")
	await tap("drive")
	check(locate("right").x > ui.size.x * .5, "split layout in game")
	await tap("pause")
	await tap("paint1")
	check(g.paint == 1, "paint selection")
	await tap("sky")
	check(g.warm, "evening")
	await tap("quality")
	check(g.high_quality, "quality")
	await tap("audio")
	check(not g.audio.enabled, "mute")
	await tap("photo")
	check(g.mode == "photo", "viewpoint")
	var pos = Vector2(493, 504)
	touch(2, pos, true)
	drag(2, pos, pos + Vector2(84, -13))
	touch(2, pos + Vector2(84, -13), false)
	check(g.orbit < g.drive.yaw - .45, "panorama")
	var before = g.photo_distance
	touch(0, pos, true)
	touch(1, pos + Vector2(120, 0), true)
	drag(1, pos + Vector2(120, 0), pos + Vector2(214, 0))
	touch(0, pos, false)
	touch(1, pos + Vector2(214, 0), false)
	check(g.photo_distance < before and g.show_camera_bar, "pinch zoom")
	g.photo_distance = 8.85
	await tap("shutter")
	check(not g.show_camera_bar, "hide HUD")
	await screen("sunset")
	await tap("shutter")
	await tap("drive")
	check(g.mode == "drive", "return to drive")
	await tap("camera")
	check(g.camera_mode == 1, "change camera")
	await tap("atlas")
	await tap("poi5")
	await screen("world-map")
	check(ui.atlas.title == "澄镜湖", "map destination")
	await tap("plus")
	check(ui.atlas.zoom > 1.5, "map zoom")
	await tap("go_nav")
	check(g.nav.path.size() > 2 and g.mode == "drive", "navigation")
	await tap("atlas")
	await tap("travel")
	check(g.drive.pos.distance_to(g.island.LANDMARKS[5][1]) < 18., "travel")
	g.message_timer = 0.
	await screen("sunset-lake")
	await tap("atlas")
	await tap("poi10")
	await tap("travel")
	g.message_timer = 0.
	await screen("scenic-view")
	await tap("choose")
	await screen("races")
	await tap("race3")
	check(g.events.active() and g.events.route_id == 3, "start race")
	await tap("atlas")
	check(not ui.regions.has("travel") and not ui.regions.has("go_nav"), "no warp in race")
	await tap("drive")
	await tap("pause")
	await tap("free")
	check(not g.events.active(), "leave race")
	for i in [1, 2, 6, 8, 11, 12]:
		await tap("atlas")
		await tap("poi" + str(i))
		await tap("travel")
		g.message_timer = 0.
		await screen("point-" + str(i))
	await tap("pause")
	await tap("credits")
	check(g.mode == "credits", "licenses")
	await tap("back")
	check(g.mode == "pause", "from licenses")
