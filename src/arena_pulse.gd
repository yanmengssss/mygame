extends RefCounted
## 用两车的实时世界坐标绘制近战冲击弧，不依赖屏幕分辨率或摄像机朝向。
const DURATION = .34
var beam: MeshInstance3D
var mesh: ImmediateMesh
var lifetime = 0.
var index = -1
var toward_player = false
var tint = Color.WHITE
var force = 1.


# 首次交锋时建立可复用的自发光网格。
func _create(e):
	beam = MeshInstance3D.new()
	mesh = ImmediateMesh.new()
	beam.mesh = mesh
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.material_override = material
	e.add_child(beam)


# 传送或退出时不保留旧场地的光带。
func reset():
	lifetime = 0.
	index = -1
	if beam:
		beam.visible = false


# 按主动出击、反击和挨打设置不同的弧光颜色与力度。
func fire(e, i: int, incoming: bool, broken: bool, counter: bool):
	if DisplayServer.get_name() == "headless":
		return
	if not beam:
		_create(e)
	lifetime = DURATION
	toward_player = incoming
	index = i
	force = 1.42 if broken else 1.
	tint = Color("ff351c") if incoming else (Color("ffd335") if counter else Color("13e6ff"))


# 在弧线前沿和消散的拖尾之间绘制一块渐隐光面。
func _facet(a: Vector3, b: Vector3, back: Vector3, alpha: float):
	var color = Color(tint, alpha)
	var tail = Color(tint, 0.)
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(a)
	mesh.surface_add_vertex(b)
	mesh.surface_set_color(tail)
	mesh.surface_add_vertex(a - back)
	mesh.surface_add_vertex(a - back)
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(b)
	mesh.surface_set_color(tail)
	mesh.surface_add_vertex(b - back)


# 冲击波从攻击车侧面扫向目标，在受击侧展开两道弧光后淡出。
func update(e, dt: float):
	if lifetime <= 0.:
		return
	lifetime = maxf(0., lifetime - dt)
	if lifetime == 0.:
		reset()
		return
	var p = e.game.drive.pos
	var car = e.arena.pack.cars[index]
	var driver = Vector3(p.x, e.Island.height(p) + 1.14, p.y)
	var opponent = car.node.position + Vector3.UP * .88
	var origin = opponent if toward_player else driver
	var end = driver if toward_player else opponent
	var f = origin.direction_to(end)
	var side = f.cross(Vector3.UP).normalized()
	var age = 1. - lifetime / DURATION
	var fade = 1. - smoothstep(.34, 1., age)
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 2:
		var t = clampf(age * 2.85 - k * .25, 0., 1.)
		var center = (origin + f * .86).lerp(end - f * .85, t)
		var size = (.56 + t * .87 + age * .49) * force * (1. - k * .18)
		var last = center
		for j in 17:
			var x = (j - 8.) / 8.
			var tip = (
				center + (side * x + Vector3.UP * (x * .31 - k * .35) - f * x * x * .42) * size
			)
			if j > 0:
				_facet(last, tip, f * .91 + Vector3.UP * .22, fade * .78)
				_facet(last, tip, Vector3.UP * .13, fade)
			last = tip
	mesh.surface_end()
	beam.visible = true
