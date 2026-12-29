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


func touch(id: int, point: Vector2, down: bool):
	var e = InputEventScreenTouch.new()
	e.position = point
	e.index = id
	e.pressed = down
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
	await frame()
	await frame()
	g.switch_mode("drive")
	await screen("coast")
	var gas = locate("gas")
	var turn = locate("right")
	touch(0, gas, true)
	for i in 51:
		g._physics_process(1. / 60.)
	touch(1, turn, true)
	for i in 17:
		g._physics_process(1. / 60.)
	check(g.drive.speed > 10 and g.drive.yaw > .25, "multi-touch accelerator + steering")
	drag(1, turn, locate("left"))
	check(ui.held("gas") and ui.held("left") and not ui.held("right"), "slide between turn buttons")
	touch(1, locate("left"), false)
	touch(0, gas, false)
	check(not ui.held("gas") and not ui.held("left"), "release clears taps")
	await tap("pause")
	check(g.mode == "pause", "pause")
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
	print("Touch test: ", checks, " checks, ", errors.size(), " failed")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	await process_frame
	await process_frame
	quit(1 if errors else 0)
