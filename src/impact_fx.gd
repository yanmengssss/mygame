extends MultiMeshInstance3D
## 撞击只读取本步的接触结果，不介入行驶计时和车辆解算。
const CAPACITY = 56
const DECAY = .38
const HAPTICS_MIN = .28
var strength := 0.
var age := DECAY
var side := 0.
var front := 0.
var fragments := []
var rng := RandomNumberGenerator.new()


# 使用有上限的单次实例绘制批次，空闲时不提交粒子。
func _ready():
	rng.seed = 2015
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	var shard = BoxMesh.new()
	shard.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	multimesh.mesh = shard
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# 复位、开赛与传送后清除上一地点的瞬态反馈。
func reset():
	strength = 0.
	age = DECAY
	fragments.clear()
	multimesh.visible_instance_count = 0


# 以法向接近速度决定反馈幅度，连续顶住障碍时不会每帧重播。
func update(dt: float, game):
	age = minf(DECAY, age + dt)
	var d = game.drive
	if d.impact_speed > 1.6:
		var power = clampf((d.impact_speed - 1.) / 28., .06, 1.)
		if age >= .16 or power > strength + .2:
			strength = power
			age = 0.
			side = d.forward().cross(d.impact_normal)
			front = -d.forward().dot(d.impact_normal)
			game.audio.impact(d.impact_kind, power)
			if game.haptics and OS.get_name() == "Android" and power >= HAPTICS_MIN:
				Input.vibrate_handheld(roundi(20. + power * 55.))
			_burst(d, game.car.position.y)
	if not fragments.is_empty():
		_fly(dt)


# 从碰撞点沿障碍切面抛出火星，树木和岸边仅扬起土屑。
func _burst(d, ground: float):
	var hard = d.impact_kind in ["car", "rail", "wall"]
	var metal = d.impact_kind in ["car", "rail"]
	var normal = Vector3(d.impact_normal.x, 0., d.impact_normal.y)
	var tangent = normal.cross(Vector3.UP)
	var origin = Vector3(d.impact_point.x, ground + .54, d.impact_point.y) + normal * .1
	var count = roundi((7. + 32. * strength) * (1. if hard else .65))
	for i in count:
		if fragments.size() >= CAPACITY:
			fragments.pop_front()
		var glow = hard and (metal or i % 3 != 0)
		var spread = rng.randf_range(-1., 1.)
		var velocity = tangent * spread * (6. + 12. * strength)
		velocity += normal * rng.randf_range(.35, 4.4)
		velocity.y = rng.randf_range(.9, 4.5) * (1. + 1.35 * strength)
		if not glow:
			velocity *= .65
		var life = rng.randf_range(.16, .37) + .09 * strength
		var p = origin + tangent * spread * .27
		fragments.append([p, velocity, life, life, glow, ground, rng.randf_range(.018, .039)])


# 按重力和空气阻力推进飞散轨迹，缩短并淡出残留火星。
func _fly(dt: float):
	for i in range(fragments.size() - 1, -1, -1):
		var f = fragments[i]
		f[2] -= dt
		if f[2] <= 0. or f[0].y < f[5]:
			fragments.remove_at(i)
			continue
		f[0] += f[1] * dt
		f[1] *= exp(-2.9 * dt)
		f[1].y -= 19. * dt
	for i in fragments.size():
		var f = fragments[i]
		var t = f[2] / f[3]
		var radius = f[6] * (.42 + .58 * t)
		var length = maxf(radius, f[1].length() * (.027 if f[4] else .009))
		var axes = Basis.looking_at(f[1], Vector3.RIGHT)
		var color = Color("ff8222").lerp(Color("ffffbc"), t) if f[4] else Color("d1b59b")
		color.a = minf(1., t * 2.)
		multimesh.set_instance_color(i, color)
		multimesh.set_instance_transform(
			i, Transform3D(axes.scaled_local(Vector3(radius, radius, length)), f[0])
		)
	multimesh.visible_instance_count = fragments.size()


# 车壳沿撞击方向压缩悬挂，再回摆至正常姿态。
func tilt() -> Vector2:
	if age >= DECAY:
		return Vector2.ZERO
	var spring = sin((age + .013) * 29.) * exp(-age * 9.) * strength
	return Vector2(-front * .075, -side * .105) * spring


# 将短促的前冲、横摆和衰减振动叠加在本帧的新镜头上。
func kick(camera: Camera3D, cockpit: bool):
	if age >= DECAY:
		return
	var pulse = exp(-age * 11.) * strength
	var shove = cos(age * 28.) * pulse
	var shift = Vector3(-side * .31 * shove, .12 * pulse * cos(age * 77.), -front * .38 * shove)
	camera.translate_object_local(shift * (.32 if cockpit else 1.))
	camera.rotate_object_local(Vector3.RIGHT, -.035 * front * shove + .009 * pulse * sin(age * 92.))
	camera.rotate_object_local(Vector3.BACK, .043 * side * shove + .011 * pulse * sin(age * 74.))
