extends "res://src/mesh_builder.gd"
## 所有部位合并为一个骨骼网格，按关节分配顶点，不为服装或五官创建额外的渲染节点。
const HIP = 0
const BODY = 1
const HEAD = 2
const ARM = 3
const LEG = 9
const JOINTS = [
	Vector3(0, .88, 0),
	Vector3(0, 1.01, 0),
	Vector3(0, 1.425, 0),
	Vector3(-.201, 1.337, 0),
	Vector3(-.201, 1.058, 0),
	Vector3(-.201, .815, 0),
	Vector3(.201, 1.337, 0),
	Vector3(.201, 1.058, 0),
	Vector3(.201, .815, 0),
	Vector3(-.089, .87, 0),
	Vector3(-.089, .488, 0),
	Vector3(-.089, .10, 0),
	Vector3(.089, .87, 0),
	Vector3(.089, .488, 0),
	Vector3(.089, .10, 0)
]
const PARENTS = [-1, 0, 1, 1, 3, 4, 1, 6, 7, 0, 9, 10, 0, 12, 13]
const CREAM = Color("fff4da")
const INK = Color("22233a")
const GOLD = Color("ffc559")
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()
var _joint := 0


# 将上一个关节的几何体绑定到骨骼索引，再开始下一段。
func joint(id: int):
	var first = _bones.size() / 4
	_bones.resize(verts.size() * 4)
	_weights.resize(verts.size() * 4)
	for i in range(first, verts.size()):
		_bones[i * 4] = _joint
		_weights[i * 4] = 1.
	_joint = id


# 使用统一顶点颜色和每顶点四个骨骼槽构建单表面角色。
func bake() -> ArrayMesh:
	joint(0)
	var data = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = indices
	data[Mesh.ARRAY_BONES] = _bones
	data[Mesh.ARRAY_WEIGHTS] = _weights
	var result = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return result


# 连接各截面的椭圆环，截面依次给出高度、半宽、半深和沿前后的偏移。
func loft(at: Vector3, profile: Array, color: Color, sides: int = 10, roll: float = 0.):
	var basis = Basis(Vector3.BACK, roll)
	var previous = PackedVector3Array()
	for row in profile:
		var ring = PackedVector3Array()
		for j in sides:
			var angle = TAU * j / sides
			var point = Vector3(sin(angle) * row[1], row[0], row[3] - cos(angle) * row[2])
			ring.append(at + basis * point)
		if not previous.is_empty():
			for j in sides:
				var shade = .984 + .055 * cos(TAU * (j - .5) / sides)
				var paint = Color(color.r * shade, color.g * shade, color.b * shade)
				quad(previous[j - 1], previous[j], ring[j], ring[j - 1], paint)
		else:
			for j in range(2, sides):
				tri(ring[0], ring[j], ring[j - 1], color.darkened(.18))
		previous = ring
	for j in range(2, sides):
		tri(previous[0], previous[j - 1], previous[j], color.lightened(.035))


# 生成圆润低面数轮廓，允许长轴绕人物前方旋转。
func oval(at: Vector3, radius: Vector3, color: Color, sides: int = 8, roll: float = 0.):
	var rows = []
	for t in [-.93, -.5, .13, .72, .97]:
		var f = sqrt(1. - t * t)
		rows.append([t * radius.y, f * radius.x, f * radius.z, 0.])
	loft(at, rows, color, sides, roll)


# 用细带将衣领、发卡或相机挂绳贴合到人物正面。
func tape(a: Vector3, b: Vector3, width: float, color: Color):
	var edge = (b - a).cross(Vector3.FORWARD).normalized() * width * .5
	quad(a - edge, a + edge, b + edge, b - edge, color)
