extends RefCounted
## Indexed world chunk. Texture coordinates are only allocated on textured layers.
var verts := PackedVector3Array()
var uvs := PackedVector2Array()
var offsets := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()


func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var i := verts.size()
	verts.append(a)
	verts.append(b)
	verts.append(c)
	colors.append(col)
	colors.append(col)
	colors.append(col)
	indices.append(i)
	indices.append(i + 1)
	indices.append(i + 2)


func gradient_tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color):
	var i := verts.size()
	verts.append(a)
	verts.append(b)
	verts.append(c)
	colors.append(ca)
	colors.append(cb)
	colors.append(cc)
	indices.append(i)
	indices.append(i + 1)
	indices.append(i + 2)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var i := verts.size()
	verts.append(a)
	verts.append(b)
	verts.append(c)
	verts.append(d)
	colors.append(col)
	colors.append(col)
	colors.append(col)
	colors.append(col)
	indices.append(i)
	indices.append(i + 1)
	indices.append(i + 2)
	indices.append(i)
	indices.append(i + 2)
	indices.append(i + 3)


func tex(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, uv: Rect2):
	quad(a, b, c, d, tint)
	uvs.append(uv.position)
	uvs.append(Vector2(uv.end.x, uv.position.y))
	uvs.append(uv.end)
	uvs.append(Vector2(uv.position.x, uv.end.y))


func sprite(base: Vector3, height: float, left: float, right: float, tint: Color, uv: Rect2):
	var top = base + Vector3.UP * height
	tex(top, top, base, base, tint, uv)
	offsets.append(Vector2(left, 1))
	offsets.append(Vector2(right, 1))
	offsets.append(Vector2(right, 0))
	offsets.append(Vector2(left, 0))


func box(center: Vector3, size: Vector3, col: Color, yaw: float = 0.0) -> void:
	var x := Vector3(cos(yaw), 0, -sin(yaw)) * size.x * 0.5
	var z := Vector3(sin(yaw), 0, cos(yaw)) * size.z * 0.5
	var up := Vector3.UP * size.y
	var a := center - x - z - up * 0.5
	var b := a + x * 2
	var c := b + z * 2
	var d := a + z * 2
	quad(a, b, c, d, col.darkened(0.39))
	quad(a, b, b + up, a + up, col.darkened(0.28))
	quad(b, c, c + up, b + up, col.darkened(0.22))
	quad(c, d, d + up, c + up, col.darkened(0.09))
	quad(d, a, a + up, d + up, col.darkened(0.03))
	quad(a + up, b + up, c + up, d + up, col.lightened(0.10))


func post(a: Vector3, b: Vector3, r: float, top: float, col: Color, sides: int = 7) -> void:
	var axis := (b - a).normalized()
	var e := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.88 else Vector3.FORWARD).normalized()
	var f := axis.cross(e)
	var prev := e
	for j in range(1, sides + 1):
		var t := TAU * j / sides
		var u := e * cos(t) + f * sin(t)
		var k := clampf(0.15 + (u.x - u.y * 0.8 - u.z * 0.35) * 0.19, 0, 0.39)
		if top > 0:
			quad(a + prev * r, a + u * r, b + u * top, b + prev * top, col.darkened(k))
			tri(b, b + prev * top, b + u * top, col.lightened(0.05))
		else:
			tri(a + prev * r, a + u * r, b, col.darkened(k))
		prev = u


func build(parent: Node3D, mat: Material, label: String) -> MeshInstance3D:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = indices
	if not uvs.is_empty():
		assert(verts.size() == uvs.size())
		data[Mesh.ARRAY_TEX_UV] = uvs
	if not offsets.is_empty():
		assert(verts.size() == offsets.size())
		data[Mesh.ARRAY_TEX_UV2] = offsets
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var n := MeshInstance3D.new()
	n.name = label
	n.mesh = mesh
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n
