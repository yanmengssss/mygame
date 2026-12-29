extends Node3D
## Fixed-size pools. Instances are reused even after long drives.
const COUNT = 48
const TREADS = 160
var smoke: MultiMesh
var streak: MultiMesh
var dust = []
var tread = []
var emission = 0.
var rng = RandomNumberGenerator.new()
var last_left = Vector3.ZERO
var last_right = Vector3.ZERO
var was_skidding = false
var active = false


func _ready():
	rng.seed = 2817
	var puff = SphereMesh.new()
	puff.radius = .5
	puff.height = 1.
	puff.radial_segments = 6
	puff.rings = 3
	smoke = _instances(puff, COUNT)
	var mark = BoxMesh.new()
	mark.size = Vector3(.265, .017, 1.03)
	streak = _instances(mark, TREADS)


func _instances(mesh: Mesh, num: int) -> MultiMesh:
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	var pool = MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_colors = true
	pool.mesh = mesh
	pool.instance_count = num
	pool.visible_instance_count = 0
	var node = MultiMeshInstance3D.new()
	node.multimesh = pool
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return pool


func _emit(p: Vector3, dirt: bool):
	if dust.size() >= COUNT:
		dust.pop_front()
	var velocity = Vector3(
		rng.randf_range(-1.4, 1.4), rng.randf_range(1.1, 2.6), rng.randf_range(-1.2, 1.2)
	)
	dust.append([p, velocity, .65, Color("f7c588") if dirt else Color("e1f1fa")])


func _track(a: Vector3, b: Vector3):
	var delta = a - b
	if delta.length() < .015 or delta.length() > 2.5:
		return
	if tread.size() >= TREADS:
		tread.pop_front()
	var transform = Transform3D(
		Basis.looking_at(delta).scaled_local(Vector3(1., 1., delta.length() + .056)), (a + b) * .5
	)
	tread.append([transform, 4.6])


func update(dt: float, drive, car):
	var emitting = absf(drive.speed) > 8. and (drive.drifting or drive.dirt or drive.braking)
	if not emitting and not active:
		return
	if emitting:
		var x = car.global_basis.x
		var axle = car.global_position + car.global_basis.z * 1.35 + car.global_basis.y * .06
		var left = axle - x * .972
		var right = axle + x * .972
		emission -= dt
		if emission <= 0.:
			_emit(left, drive.dirt)
			_emit(right, drive.dirt)
			emission = .047
		if not drive.dirt and was_skidding:
			_track(last_left, left)
			_track(last_right, right)
		last_left = left
		last_right = right
	was_skidding = emitting and not drive.dirt
	for i in range(dust.size() - 1, -1, -1):
		var puff = dust[i]
		puff[2] -= dt
		if puff[2] <= 0.:
			dust.remove_at(i)
			continue
		puff[0] += puff[1] * dt
		var t = puff[2] / .65
		var s = 1.23 - .97 * t
		var col = puff[3]
		col.a = .30 * t * t
		smoke.set_instance_transform(
			i, Transform3D(Basis.IDENTITY.scaled(Vector3(s, s * .82, s)), puff[0])
		)
		smoke.set_instance_color(i, col)
	smoke.visible_instance_count = dust.size()
	for i in range(tread.size() - 1, -1, -1):
		var strip = tread[i]
		strip[1] -= dt
		if strip[1] <= 0.:
			tread.remove_at(i)
			continue
		streak.set_instance_transform(i, strip[0])
		streak.set_instance_color(i, Color(.018, .033, .064, .35 * minf(1., strip[1])))
	streak.visible_instance_count = tread.size()
	active = not dust.is_empty() or not tread.is_empty()
