extends SceneTree
## Reproducible views of the same assets used on Android, independent of the player's save.
const Island = preload("res://src/island.gd")
var g


func _initialize():
	run.call_deferred()


func shot(
	name: String,
	azimuth: float,
	elevation: float,
	distance_m: float,
	fov: float,
	target: Vector3 = Vector3(0., .62, 0.)
):
	var center = g.car.global_transform * target
	var offset = (
		Vector3(sin(azimuth) * cos(elevation), sin(elevation), cos(azimuth) * cos(elevation))
		* distance_m
	)
	g.camera.position = center + g.car.basis * offset
	g.camera.look_at(center)
	g.camera.fov = fov
	await snap(name)


func snap(name):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(
		ProjectSettings.globalize_path("res://build/" + name + ".png")
	)


func run():
	g = load("res://game.tscn").instantiate()
	g.save_path = "user://stills-%d.cfg" % Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.hud.visible = false
	g.intro = false
	g.switch_mode("drive")
	await process_frame
	await process_frame
	await shot("mistral", -.85, .215, 7.95, 24.)
	await shot("nose", 2.42, .24, 7.89, 24.)
	await shot("profile", 1.571, .07, 7.81, 24.)
	await shot("tail", .06, .11, 6.7, 20.)
	g.car.repaint(2)
	await shot("red", 2.33, .082, 6.83, 26.)
	g.car.visible = false
	for j in [0, 1, 3]:
		var m = g.events.traffic[j][0]
		var pos = m.position
		var angles = m.rotation
		var shown = m.visible
		m.visible = true
		m.position = g.car.position
		m.rotation = g.car.rotation
		await shot("traffic-%d" % j, -.82, .224, 7.85, 24.)
		await shot("traffic-front-%d" % j, 2.32, .13, 8., 24.)
		m.visible = shown
		m.position = pos
		m.rotation = angles
	g.car.visible = true
	g.car.repaint(0)
	for k in [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]:
		var item = g.island.LANDMARKS[k]
		var n = g.island.nearest(item[1])
		g.drive.teleport(n.p, n.dir)
		g.reset_view()
		g.events.tick(.0)
		await snap("landmark-%02d" % k)
	var rd = g.island.by_name("沿湖公路")
	g.drive.teleport(rd.at(rd.length - 90.), rd.direction(rd.length - 90.))
	g.reset_view()
	await shot("shoreline", -.81, .183, 8.8, 39.)
	g.stage.lighting(true)
	await shot("dusk", .72, .145, 8.1, 36.)
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	quit()
