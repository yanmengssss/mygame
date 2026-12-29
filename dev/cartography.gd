extends SceneTree
const Island = preload("res://src/island.gd")
const OUT = "res://assets/atlas.png"


class MapLayer:
	extends Control
	const WATER = Color("246885")
	const LAND = Color("427869")
	var iso = Island.new()

	func _draw():
		draw_set_transform(Vector2(512, 1152))
		draw_rect(Rect2(-512, -1152, 2944, 2304), WATER)
		draw_colored_polygon(iso.map_outline, LAND)
		var border = iso.map_outline.duplicate()
		border.append(border[0])
		draw_polyline(border, Color("d4c99a"), 11., true)
		# Topographic bands
		for x in range(-368, 2258, 12):
			for z in range(-1040, 994, 12):
				var p = Vector2(x, z)
				if Island.shore(p) < 13.:
					continue
				var h = Island.height(p)
				var c = LAND
				if h > 19:
					c = Color("37705d")
				if h > 33:
					c = Color("306558")
				if h > 59:
					c = Color("305a50")
				if h > 90:
					c = Color("526a62")
				if h > 117:
					c = Color("718479")
				if h > 142:
					c = Color("9dafa1")
				draw_rect(Rect2(p - Vector2.ONE * 6, Vector2(12, 12)), c)
		for i in range(iso.river_line.size() - 1):
			var a = iso.river_line[i]
			var b = iso.river_line[i + 1]
			var r = Island.river_width(a.y)
			draw_circle(a, r, WATER)
			draw_line(a, b, WATER, r * 2)
		draw_colored_polygon(iso.lake_outline, WATER)
		draw_polyline(iso.lake_outline, Color("41a4af"), 4, true)
		for i in Island.CITY_X.size() - 1:
			for j in Island.CITY_Z.size() - 1:
				var a = Vector2(Island.CITY_X[i], Island.CITY_Z[j])
				var b = Vector2(Island.CITY_X[i + 1], Island.CITY_Z[j + 1])
				draw_rect(
					Rect2(a, b - a).grow(-2.),
					Color("526c72") if (i + j) % 3 != 0 else Color("596b79")
				)
		draw_rect(Rect2(1459, -54, 163, 216), Color("566f76"))
		for r in iso.roads:
			draw_polyline(r.points, Color("233f51"), r.width * 1.84, true)
		for r in iso.roads:
			var col = Color("d2ecde")
			if r.style == "trail":
				col = Color("e2b47f")
			if r.style == "alley":
				col = Color("a8cbd2")
			if r.style == "highway":
				col = Color("fff5c9")
			draw_polyline(r.points, col, r.width * 1.4, true)


func _initialize():
	build.call_deferred()


func build():
	var viewport = SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(2944, 2304)
	root.add_child(viewport)
	var layer = MapLayer.new()
	layer.size = viewport.size
	viewport.add_child(layer)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img = viewport.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	print("Map saved ", img.save_png(ProjectSettings.globalize_path(OUT)))
	quit()
