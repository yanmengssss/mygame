extends SceneTree
## 以项目原有跑车图作填充，按 Android 启动器规格打包四份图标资源。
const EDGE = 432
const LEGACY = 192
const FOLDER = "res://assets/launcher/"
const CAR_WIDTH = 264


# 原图和工程图标保持不变，安卓各层由各自的遮罩和安全区控制。
func _initialize():
	var source := Image.load_from_file(ProjectSettings.globalize_path("res://assets/icon.png"))
	if source == null or source.get_size() != Vector2i(1254, 1254):
		push_error("图标模板需要 1254 × 1254 的原始跑车图")
		quit(1)
		return
	source.convert(Image.FORMAT_RGBA8)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	var layers := {
		"legacy": _legacy(source),
		"coast": _vector("coast"),
		"car": _foreground(source),
		"themed": _vector("theme")
	}
	for key in layers:
		if layers[key].save_png(FOLDER + key + ".png") != OK:
			push_error("无法写入图层 " + key)
			quit(1)
			return
		print(key, " ", layers[key].get_size(), " ", layers[key].get_used_rect())
	quit()


# 将矢量图层栅格化至目标尺寸，并平滑处理轮廓边缘。
func _vector(name: String) -> Image:
	var image := Image.new()
	var svg := FileAccess.get_file_as_string("res://dev/launcher/" + name + ".svg")
	var status := image.load_svg_from_string(svg, 3.)
	assert(status == OK)
	image.resize(EDGE, EDGE, Image.INTERPOLATE_LANCZOS)
	if name == "coast":
		image.convert(Image.FORMAT_RGB8)
	if name == "theme":
		for y in EDGE:
			for x in EDGE:
				image.set_pixel(x, y, Color(Color.WHITE, image.get_pixel(x, y).a))
	return image


# 将黄车放入 66 dp 安全圆，供系统在不同遮罩和视差下独立移动。
func _foreground(source: Image) -> Image:
	var shape := _vector("car_mask")
	var layer := Image.create_empty(EDGE, EDGE, false, Image.FORMAT_RGBA8)
	var fill := source.duplicate() as Image
	fill.resize(EDGE, EDGE, Image.INTERPOLATE_LANCZOS)
	for y in EDGE:
		for x in EDGE:
			var color := fill.get_pixel(x, y)
			color.a = shape.get_pixel(x, y).a
			fill.set_pixel(x, y, color)
	fill.fix_alpha_edges()
	fill.resize(CAR_WIDTH, CAR_WIDTH, Image.INTERPOLATE_LANCZOS)
	layer.blit_rect(fill, Rect2i(Vector2i.ZERO, fill.get_size()), Vector2i(84, 79))
	return layer


# 旧版桌面直接使用带透明圆角的 192 像素图标。
func _legacy(source: Image) -> Image:
	var icon := source.duplicate() as Image
	icon.resize(LEGACY, LEGACY, Image.INTERPOLATE_LANCZOS)
	var center := Vector2.ONE * LEGACY * .5
	var radius := 45.
	for y in LEGACY:
		for x in LEGACY:
			var d := (Vector2(x + .5, y + .5) - center).abs() - center + Vector2.ONE * radius
			var color := icon.get_pixel(x, y)
			color.a *= clampf(radius + .5 - d.max(Vector2.ZERO).length(), 0., 1.)
			icon.set_pixel(x, y, color)
	return icon
