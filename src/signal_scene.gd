extends Node3D
## 每个路口合并为一组固定设施和一组灯面，切换信号时只写入两条道路的灯色。
const Batch = preload("res://src/mesh_builder.gd")
const Cycle = preload("res://src/signal_cycle.gd")
const Island = preload("res://src/island.gd")
const Lens = preload("res://src/signal_lens.gdshader")
const UP = Vector3.UP
const STEEL = Color("536c80")
const METAL = Color("94acb7")
const NIGHT = Color("132534")
const AMBER = Color("ffb532")
const WHITE = Color("faf8ed")
const OFFSET = 1.10
var _city = preload("res://src/city.gd").new()
var _lamps: Array[ShaderMaterial] = []
var _last: Array[Vector2i] = []


# 按路口的两条道路半宽摆放四组灯杆，行人规划时可直接避开杆座。
func setup(g, junctions: Array):
	for junction in junctions:
		var fixtures = Batch.new()
		var glass = Batch.new()
		for heading in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var right = Vector2(-heading.y, heading.x)
			var span = Vector2(absf(heading.dot(junction.half)), absf(right.dot(junction.half)))
			_paint(g.stage, fixtures, junction.center, heading, right, span)
			var corner = junction.center + heading * (span.x + OFFSET) + right * (span.y + OFFSET)
			g.island.block(corner, .235)
			_mast(fixtures, glass, corner, heading, span.y)
		var material := ShaderMaterial.new()
		material.shader = Lens
		_lamps.append(material)
		_last.append(Vector2i(-1, -1))
		fixtures.build(self, g.stage.mat, "TrafficSignal").visibility_range_end = 230.
		glass.build(self, material, "SignalLenses").visibility_range_end = 230.


# 两个方向共用一个材质实例，灯色没变化时跳过 GPU 参数更新。
func refresh(clock):
	for i in _lamps.size():
		var state := Vector2i(clock.color_at(i, true), clock.color_at(i, false))
		if state == _last[i]:
			continue
		_last[i] = state
		_lamps[i].set_shader_parameter("phase", Vector2(state))


# 斑马线横跨整条路，停止线仅落在驶入路口的右侧车道。
func _paint(stage, b, center: Vector2, heading: Vector2, right: Vector2, span: Vector2):
	var edge := center - heading * span.x
	var count := maxi(5, roundi((span.y - .5) * 2.))
	var gap := (span.y - .53) * 2. / count
	for i in count:
		var x := gap * (i + .5 - count * .5)
		stage._strip(
			b,
			edge - heading * .48,
			edge - heading * 3.24,
			right,
			right,
			x - gap * .255,
			x + gap * .255,
			.302,
			WHITE
		)
	var stop := edge - heading * Cycle.LINE
	stage._strip(
		b, stop - heading * .19, stop + heading * .19, right, right, .08, span.y - .42, .302, WHITE
	)


# 在路缘以内使用整块人行道的铺装标高，在街区外侧沿天然地面落脚。
func _footing(p: Vector2) -> Vector3:
	var base := Island.ground(p)
	var x := Island.CITY_X.bsearch(p.x)
	var z := Island.CITY_Z.bsearch(p.y)
	if x > 0 and z > 0 and x < Island.CITY_X.size() and z < Island.CITY_Z.size():
		var center := Vector2(_midpoint(Island.CITY_X, x), _midpoint(Island.CITY_Z, z))
		base.y = maxf(base.y, Island.height(center) + .293)
	return base


# 用街道两侧的退距计算生成铺装平面时所用的中心坐标。
func _midpoint(axis: Array, i: int) -> float:
	var a = axis[i - 1] + _city._margin(axis[i - 1], i - 1, false)
	var b = axis[i] - _city._margin(axis[i], i, false)
	return (a + b) * .5


# 灯杆放在迎车方向的远端路角，悬臂下方和车道内均留出通行净空。
func _mast(b, glass, corner: Vector2, heading: Vector2, width: float):
	var base := _footing(corner)
	var side := Vector3(-heading.y, 0., heading.x)
	var front := Vector3(-heading.x, 0., -heading.y)
	var top := Island.ground(corner, 5.54)
	b.post(base, top + UP * .15, .119, .086, STEEL, 8)
	b.post(base - UP * .21, base + UP * .34, .235, .198, NIGHT, 8)
	b.post(base + UP * .34, base + UP * .42, .199, .125, METAL, 8)
	for h in [.52, .76]:
		b.post(base + UP * h, base + UP * (h + .12), .124, .124, AMBER, 8)
	b.post(top + UP * .145, top + UP * .21, .118, .09, METAL, 8)
	var beam := top - side * (width * .51 + OFFSET)
	b.post(top, beam - side * .95, .091, .059, STEEL, 8)
	b.post(top - UP * .78, top - side * 1.35, .051, .05, METAL, 6)
	for sign_x in [-1., 1.]:
		var link: Vector3 = beam + side * sign_x * .79
		b.post(link, link - UP * .29, .041, .041, METAL, 5)
	var horizontal := heading.x != 0.
	_panel(b, glass, beam - UP * .68, side, front, horizontal, false)
	_panel(b, glass, base + UP * 2.88 + front * .27, side, front, horizontal, true)


# 主灯横向排列，路边副灯竖向排列，三色灯共用方向编码以保持同步。
func _panel(b, glass, at: Vector3, side: Vector3, front: Vector3, horizontal: bool, small: bool):
	var yaw := -atan2(side.z, side.x)
	var dims := Vector3(.58, 1.48, .31) if small else Vector3(2.49, .94, .39)
	var pitch := .445 if small else .755
	var axis := -UP if small else side
	b.box(at, dims, NIGHT, yaw)
	if not small:
		var back := at - front * .207
		b.box(back, Vector3(2.24, .61, .082), Color("2a4155"), yaw)
		for sign_x in [-1., 1.]:
			var clamp_at: Vector3 = back + side * .79 * sign_x - front * .054
			b.box(clamp_at, Vector3(.083, .78, .052), STEEL, yaw)
	var lip := at + front * (dims.z * .5)
	b.box(lip, Vector3(dims.x - .042, dims.y - .042, .034), WHITE, yaw)
	b.box(lip + front * .036, Vector3(dims.x - .11, dims.y - .11, .051), NIGHT, yaw)
	for i in 3:
		var p := lip + axis * pitch * (i - 1.)
		var radius := pitch * .434
		b.box(p + UP * radius + front * .12, Vector3(radius * 2.08, .047, .18), NIGHT, yaw)
		var q := p + front * .073
		var dx := side * radius
		var dy := UP * radius
		var code := Color(i * .5, float(horizontal), float(front.x + front.z > 0.))
		glass.tex(q - dx + dy, q + dx + dy, q + dx - dy, q - dx - dy, code, Rect2(-1, -1, 2, 2))
