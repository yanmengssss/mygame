extends SceneTree


class Mark:
	extends Control
	const FONT = preload("res://assets/Hud.ttf")

	func _draw():
		var w = size.x
		var h = size.y
		for i in range(170):
			var f = i / 170.
			var a = round(w * f * .79)
			var b = round(w * (i + 1) * .79 / 170.)
			draw_rect(
				Rect2(a, 0, b - a, h), Color(.025, .06, .142, .88 * (1. - smoothstep(.1, .96, f)))
			)
		for i in 3:
			var p = Vector2(90 + 17 * i, 158)
			draw_colored_polygon(
				PackedVector2Array(
					[p, p + Vector2(12, 0), p + Vector2(25, -22), p + Vector2(13, -22)]
				),
				Color("1eeaca")
			)
		draw_string(
			FONT,
			Vector2(166, 157),
			"COAST    RUSH",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			24,
			Color("f4ffff")
		)
		draw_set_transform(Vector2(76, 314))
		draw_string(
			FONT, Vector2(4, 6), "逐风海岸", HORIZONTAL_ALIGNMENT_LEFT, -1, 102, Color("10283b")
		)
		draw_string(FONT, Vector2.ZERO, "逐风", HORIZONTAL_ALIGNMENT_LEFT, -1, 102, Color.WHITE)
		draw_string(
			FONT, Vector2(206, 0), "海岸", HORIZONTAL_ALIGNMENT_LEFT, -1, 102, Color("ffce38")
		)
		draw_set_transform(Vector2.ZERO)
		draw_line(Vector2(92, 364), Vector2(188, 364), Color("26eec3"), 5.)
		draw_string(
			FONT, Vector2(92, 607), "正在驶入海湾 …", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color("d1f6ff")
		)
		draw_string(
			FONT,
			Vector2(94, 639),
			"OPEN ROAD   /   01",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color("78a1be")
		)


func _initialize():
	run.call_deferred()


func run():
	var g = load("res://game.tscn").instantiate()
	g.save_path = "user://splash-%d.cfg" % Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.hud.hide()
	g.stage.lighting(true)
	g.camera.fov = 55.
	g.camera.position = g.car.position + Vector3(3.82, 1.88, 4.93)
	g.camera.look_at(g.car.position + Vector3(-3.07, 1.42, .3))
	g.camera.fov = 46.
	var logo = Mark.new()
	root.add_child(logo)
	logo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	print(
		"Boot image saved ", img.save_png(ProjectSettings.globalize_path("res://assets/splash.png"))
	)
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	quit()
