extends Control
const Layout = preload("res://src/control_layout.gd")
const Atlas = preload("res://src/atlas.gd")
const CityHud = preload("res://src/city_hud.gd")
const Menus = preload("res://src/menus.gd")
const FreeDrive = preload("res://src/free_drive_hud.gd")
const FONT = preload("res://assets/Hud.ttf")
const TEAL = Color("37f2cf")
const SUN = Color("ffce3c")
const WHITE = Color.WHITE
const MUTED = Color("b4cadd")
const INK = Color("091b2e")
const GLASS = Color("081b2dcc")
const HOLD = ["gas", "brake", "boost", "left", "right"]
const MAP = ["map", "locate", "plus", "minus"]
var g
var competition := false
var regions = {}
var touches = {}
var atlas = Atlas.new()
var dashboard = preload("res://src/dashboard.gd").new()
var garage = preload("res://src/garage.gd").new()
var margin = 36.
var styles = {}
var dirty_time = 0.
var scroll = 0.
var legal = ""
var pinch_distance = 0.


# 初始化地图、许可文本和安全边距。
func setup(game):
	g = game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	atlas.setup(self, g)
	legal = (
		FileAccess.get_file_as_string("res://assets/Godot.txt")
		+ "\n\nNoto Sans SC\n"
		+ FileAccess.get_file_as_string("res://assets/OFL.txt")
	)
	if OS.get_name() == "Android":
		var safe = DisplayServer.get_display_safe_area()
		var full = DisplayServer.screen_get_size()
		if full.x > 0:
			margin = maxf(34., maxf(safe.position.x, full.x - safe.end.x) * size.x / full.x + 12.)
	queue_redraw()


# 驾驶时按刷新间隔重绘动态控件。
func refresh(dt):
	dirty_time += dt
	if g.mode in ["drive", "walk", "talk"] and dirty_time >= .015:
		queue_redraw()
		dirty_time = 0.


# 注册与绘制区域一致的触摸热区。
func hit(key: String, r: Rect2):
	regions[key] = r


# 判断任一触点是否按下指定按键或组合转向。
func held(key: String) -> bool:
	for t in touches.values():
		if t.key == key or t.get("turn", "") == key:
			return true
	return false


# 在模式切换时释放所有触点。
func release_all():
	touches.clear()


# 从最后绘制的控件开始命中测试。
func lookup(pos: Vector2):
	var keys = regions.keys()
	keys.reverse()
	for key in keys:
		if regions[key].has_point(pos):
			return key
	return "look" if g.mode == "drive" else ""


# 体感模式允许踏板内小幅滑动，按键模式才响应滑动转向。
func _drag_hold(index: int, t: Dictionary):
	if g.steering.active():
		if not regions[t.key].grow(32.).has_point(t.point):
			touches.erase(index)
		return
	if not g.split_steering:
		var next = lookup(t.point)
		if next in HOLD:
			t.key = next
		elif not regions[t.key].grow(38.).has_point(t.point):
			touches.erase(index)
		return
	if t.key == "boost":
		if not regions.boost.grow(24.).has_point(t.point):
			touches.erase(index)
		return
	var right = t.key == "gas" or t.key == "right"
	var pedal = "gas" if right else "brake"
	var turn = "right" if right else "left"
	var pair = regions[pedal].merge(regions[turn])
	if not pair.grow(32.).has_point(t.point):
		touches.erase(index)
		return
	# 在交界处留出缓冲，避免指尖轻微抖动反复切换。方向键本身不会给油。
	var distance = (t.point.x - pair.get_center().x) * (1. if right else -1.)
	if distance < -8.:
		t.key = pedal
		t.turn = ""
	elif distance > 8. and t.key == pedal:
		t.turn = turn


# 将键盘、滚轮和多点手势分发给当前模式。
func _input(e):
	if not g or not g.live:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		g.Commands.keyboard(g, e.keycode)
		return
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var up = e.button_index == MOUSE_BUTTON_WHEEL_UP
			if g.mode == "atlas":
				atlas.command("plus" if up else "minus", e.position)
			if g.mode == "photo":
				g.photo_distance = clampf(g.photo_distance + (-.9 if up else .9), 4., 19.)
			if g.mode == "credits":
				scroll = maxf(0., scroll + (-74. if up else 74.))
				queue_redraw()
		return
	if e is InputEventScreenTouch:
		if e.canceled:
			touches.erase(e.index)
		elif e.pressed:
			touches[e.index] = {
				"key": lookup(e.position), "start": e.position, "point": e.position, "moved": false
			}
			if touches[e.index].key == "strike":
				g.action("strike")
			if touches.size() == 2:
				var points = touches.values()
				pinch_distance = points[0].point.distance_to(points[1].point)
		elif touches.has(e.index):
			var t = touches[e.index]
			touches.erase(e.index)
			if t.key in HOLD or t.key in ["look", "preview", "strike", "stride", "pan_walk"]:
				return
			if t.key == lookup(e.position) and not t.moved:
				if t.key in MAP or t.key.begins_with("poi"):
					atlas.command(t.key, e.position)
				else:
					g.action(t.key)
		queue_redraw()
	if e is InputEventScreenDrag and touches.has(e.index):
		var t = touches[e.index]
		t.point = e.position
		if e.position.distance_to(t.start) > 11:
			t.moved = true
		if touches.size() == 2 and g.mode in ["atlas", "photo"]:
			var pair = touches.values()
			pair[0].moved = true
			pair[1].moved = true
			var span = pair[0].point.distance_to(pair[1].point)
			if pinch_distance >= 24. and span >= 24.:
				if g.mode == "photo":
					g.photo_distance = clampf(g.photo_distance * pinch_distance / span, 4., 19.)
				else:
					atlas.zoom = clampf(atlas.zoom * span / pinch_distance, 1., 5.6)
					queue_redraw()
			pinch_distance = span
			return
		if t.key == "pan_walk" and t.moved:
			g.life.walk.rotate(e.relative)
		if t.key == "preview" and t.moved:
			garage.rotate(g, e.relative.x)
		if t.key == "shutter" and t.moved:
			g.orbit -= e.relative.x * .0067
			g.photo_height = clampf(g.photo_height + e.relative.y * .0043, .04, 1.14)
		if t.key == "map" and t.moved:
			atlas.pan(e.relative)
		if t.key == "look" and t.moved:
			g.orbit -= e.relative.x * .0064
			g.orbit_time = 1.35
		if t.key in HOLD:
			_drag_hold(e.index, t)
		if g.mode == "credits":
			scroll = maxf(0., scroll - e.relative.y)
			queue_redraw()


# 以中心点定位文字及可选描边。
func text_at(s: String, p: Vector2, px: int, col: Color = WHITE, outline: int = 0):
	var width = FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var base = (p + Vector2(-width * .5, (FONT.get_ascent(px) - FONT.get_descent(px)) * .5)).round()
	if outline > 0:
		draw_string_outline(
			FONT, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, outline, Color("051529b9")
		)
	draw_string(FONT, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


# 复用同一外观的圆角背景样式。
func box(r: Rect2, fill: Color, border: Color = Color.TRANSPARENT, rad: int = 15, lw: int = 2):
	var id = hash([fill, border, rad, lw])
	if not styles.has(id):
		var style = StyleBoxFlat.new()
		style.bg_color = fill
		style.border_color = border
		style.set_border_width_all(lw if border.a > 0 else 0)
		style.set_corner_radius_all(rad)
		style.corner_detail = 9
		styles[id] = style
	draw_style_box(styles[id], r)


# 绘制按钮并同步触摸范围。
func button(key: String, r: Rect2, label: String, accent: bool = false, px: int = 22):
	hit(key, r)
	var active = held(key)
	box(
		r,
		(
			(Color("95ffec") if active else TEAL)
			if accent
			else (Color("276178") if active else Color("19354be8"))
		),
		WHITE if active else (Color("88ffe5") if accent else Color("8bc5dd48")),
		13
	)
	text_at(label, r.get_center(), px, INK if accent else WHITE)


# 根据当前模式构建热区并绘制界面。
func _draw():
	if not g:
		return
	regions.clear()
	match g.mode:
		"drive":
			dashboard.render(self)
			if g.events.competitive:
				preload("res://src/arena_hud.gd").render(self)
			elif not g.events.active():
				FreeDrive.render(self)
				CityHud.driving(self)
		"walk", "talk", "city":
			CityHud.render(self)
		"atlas":
			atlas.render()
		"pause":
			garage.render(self)
		"guide":
			Menus.guide(self)
		"choose":
			Menus.choose(self)
		"result":
			Menus.result(self)
		"credits":
			Menus.credits(self)
		"photo":
			hit("shutter", Rect2(Vector2.ZERO, size))
			if g.show_camera_bar:
				button("sky", Rect2(margin, 31, 149, 63), "落日" if g.warm else "晴空")
				button("drive", Rect2(size.x - margin - 149, 31, 149, 63), "继续驾驶", true)
				_toast("拖动环顾  ·  双指缩放  ·  轻触隐藏界面", size.y - 54.)


# 在指定高度居中显示短消息。
func _toast(label: String, y: float):
	var width = FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 54
	box(
		Rect2((size.x - width) * .5, y - 23, width, 46), Color("081c30c9"), Color("ffffff42"), 23, 1
	)
	text_at(label, Vector2(size.x * .5, y), 20)


# 热区和图形共用同一套坐标，左右两组以屏幕安全边距对齐。
func control_rects(view: Vector2) -> Dictionary:
	return Layout.pads(g, margin, view)


# 将赛段用时转换为分、秒和百分之一秒。
static func stamp(time: float) -> String:
	var ticks = int(round(time * 100))
	return "%02d:%02d.%02d" % [ticks / 6000, (ticks / 100) % 60, ticks % 100]
