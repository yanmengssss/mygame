extends RefCounted
## 步行镜头和脚步独立更新，停下的车仍留在原来的路边。
const Places = preload("res://src/city_places.gd")
const RADIUS = .33
var driver = preload("res://src/person.gd").new()
var pos = Vector2.ZERO
var yaw = 0.
var pitch = .22
var facing = 0.
var stride = 0.
var wave = 0.
var time = 0.
var steps = 0.
var blocked = false


# 初始化便装车手，驾驶时不显示车外角色。
func setup(life):
	life.add_child(driver)
	driver.create(life.game.stage, 3)
	driver.visible = false


# 避开车身、房屋、路边物体和水面，同时限定步行活动在星港城区。
func can_walk(g, p: Vector2) -> bool:
	if not Places.WALK_AREA.has_point(p) or not g.island.navigable(p):
		return false
	if g.island.hits(p, RADIUS) != Vector3.ZERO:
		return false
	for host in Places.POS:
		if p.distance_squared_to(host) < .82 * .82:
			return false
	for post in g.patrol.street.posts:
		if p.distance_squared_to(post.pos) < .78 * .78:
			return false
	var axis = g.drive.forward() * g.drive.HALF_AXIS
	var delta = p - g.drive.pos
	var point = Geometry2D.get_closest_point_to_segment(delta, -axis, axis)
	return delta.distance_to(point) > g.drive.BODY_RADIUS + RADIUS


# 在车门两侧和前后依次检查可落脚的位置。
func beside_car(g) -> Vector2:
	var f = g.drive.forward()
	var r = Vector2(-f.y, f.x)
	for side in [-1., 1.]:
		for offset in [0., 1.3, -1.3]:
			var p = g.drive.pos + r * 1.92 * side + f * offset
			if can_walk(g, p):
				return p
	for axis in [f, -f]:
		var point = g.drive.pos + axis * 3.3
		if can_walk(g, point):
			return point
	return Vector2.INF


# 下车后将初始视角对准本街区的会面地点。
func begin(life, at: Vector2):
	pos = at
	var target = Places.POS[life.place]
	yaw = Vector2.UP.angle_to(target - pos)
	facing = yaw
	pitch = .20
	stride = 0.
	wave = 0.
	blocked = false
	steps = 0.
	driver.position = Vector3(pos.x, life.crowd.floor_y(pos), pos.y)
	update(life, 0.)


# 合并左侧跟手摇杆和桌面方向键，斜向走路也有相同的最高速度。
func input(ui) -> Vector2:
	for t in ui.touches.values():
		if t.key == "stride":
			var offset = t.point - t.start
			return offset.normalized() * clampf((offset.length() - 8.) / 56., 0., 1.)
	var x = int(Input.is_key_pressed(KEY_D))
	var y = int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
	x -= int(Input.is_key_pressed(KEY_A))
	y -= int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	return Vector2(x, y).limit_length()


# 拖动右半屏控制水平和竖直视角，俯仰限位避免镜头钻地。
func rotate(delta: Vector2):
	yaw -= delta.x * .0058
	pitch = clampf(pitch + delta.y * .003, .04, .62)


# 按世界坐标逐轴滑动，脚步和摆臂强度由实际移动距离决定。
func update(life, dt: float):
	var g = life.game
	var turn = int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT))
	yaw += turn * dt * 2.
	var motion = input(g.hud).rotated(yaw) * 2.55 * dt
	var start = pos
	for offset in [Vector2(motion.x, 0.), Vector2(0., motion.y)]:
		if not offset.is_zero_approx() and can_walk(g, pos + offset):
			pos += offset
	var delta = pos - start
	var speed = delta.length() / maxf(.001, dt)
	blocked = motion.length() > .005 and speed < .1
	if speed > .1:
		facing = lerp_angle(facing, Vector2.UP.angle_to(delta), 1. - exp(-dt * 14.))
	stride = move_toward(stride, minf(speed / 1.8, 1.), dt * 7.)
	var before = steps
	steps += delta.length()
	if int(steps / .75) != int(before / .75):
		g.audio.footstep()
	time += dt * (1. + speed * .30)
	wave = maxf(0., wave - dt)
	var floor_height = life.crowd.floor_y(pos)
	var height = move_toward(driver.position.y, floor_height, dt * 3.5)
	driver.position = Vector3(pos.x, height, pos.y)
	driver.rotation.y = -facing
	driver.animate(time, stride, smoothstep(0., .27, wave))
	follow(g)


# 贴近建筑时向前收镜，保持人物与镜头之间没有墙面。
func follow(g):
	var forward = Vector2.UP.rotated(yaw)
	var side = Vector2(-forward.y, forward.x)
	var trail = -forward + side * .40
	var dist = 4.3
	for step in range(1, 19):
		var probe = pos + trail * step * .24
		if g.island.hits(probe, .17) != Vector3.ZERO:
			dist = maxf(.58, (step - 1) * .24)
			break
	var focus = driver.position + Vector3.UP * 1.04
	var offset = Vector3(trail.x, tan(pitch), trail.y)
	g.camera.position = focus + offset * dist + Vector3.UP * (.40 + (4.3 - dist) * .22)
	g.camera.fov = 54.
	var aim = forward * .54 + side * (.24 * dist)
	g.camera.look_at(focus + Vector3(aim.x, .05, aim.y))


# 对话镜头将人物与摊位同框，并避开下方的选择区。
func portrait(g, stand: Node3D):
	g.camera.position = stand.to_global(Vector3(-.38, 1.60, -3.87))
	g.camera.fov = 38.
	g.camera.look_at(stand.to_global(Vector3(.92, .83, 0.)))
