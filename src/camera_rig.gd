extends Camera3D
const Island = preload("res://src/island.gd")
var view_yaw = 0.0
var view_pitch = 0.0
var cam_clearance = 10.


# 根据观景手势设置相机方位与距离。
func photo(g):
	var pivot = g.car.position + Vector3.UP * .77
	var dir = Vector3(
		sin(g.orbit) * cos(g.photo_height),
		-sin(g.photo_height),
		-cos(g.orbit) * cos(g.photo_height)
	)
	var v = pivot - dir * g.photo_distance
	v.y = maxf(v.y, Island.land(Vector2(v.x, v.z)) + .43)
	self.position = v
	self.look_at(pivot)
	self.fov = 53.
	g.car.visible = true


# 跟随车辆并根据车速、坡度与遮挡调整镜头。
func follow(g, dt: float, snap: bool = false):
	g.orbit_time = maxf(0., g.orbit_time - dt)
	if g.orbit_time <= 0.:
		g.orbit = lerp_angle(g.orbit, 0., 1. - exp(-dt * 4.))
	var target_yaw = g.drive.yaw + g.orbit
	view_yaw = target_yaw if snap else lerp_angle(view_yaw, target_yaw, 1. - exp(-dt * 10.3))
	var f = Vector2(sin(view_yaw), -cos(view_yaw))
	var dist = [6.76, 9.54, .08][g.camera_mode] + absf(g.drive.speed) * .012
	var height = [3.06, 5.42, 1.79][g.camera_mode]
	var pitch = [-.218, -.339, -.091][g.camera_mode]
	# 发车前从两列车阵正上方平滑降到玩家车后，车头视角保持原有机位。
	var grid = 0.
	if g.events.competitive and g.camera_mode != 2:
		grid = smoothstep(.02, 2.68, g.events.countdown)
		dist = lerpf(dist + .48, 11.7, grid)
		height = lerpf(height + .34, 10.7, grid)
		pitch = lerpf(pitch - .013, -.55, grid)
	if g.camera_mode == 2:
		dist = -.95
	else:
		var separation = dist
		# If backing into a building, bring the camera in front of the wall.
		var step = 1.5
		while step < dist + .63:
			var p = g.drive.pos - f * step
			var blocked = false
			for obstacle in g.island.walls.get(Island._cell(p), []):
				if obstacle.grow(.46).has_point(p):
					blocked = true
					break
			if blocked:
				separation = maxf(.95, step - .68)
				break
			step += .66
		cam_clearance = (
			separation
			if snap or separation < cam_clearance
			else move_toward(cam_clearance, separation, dt * 7.)
		)
		if cam_clearance < dist - .012:
			var t = 1. - cam_clearance / dist
			dist = cam_clearance
			height += t * 3.
			pitch = -atan2(height - .87, dist) + .106
			snap = true
	var at = g.drive.pos - f * dist - Vector2(-f.y, f.x) * 2.66 * grid
	var incline = atan(
		(Island.height(g.drive.pos + f * 3.5) - Island.height(g.drive.pos - f * 2.5)) / 6.
	)
	var cam_y = g.car.position.y + height - .22 - dist * tan(incline)
	var floor_height = Island.height(at) + 1.2
	var diff = maxf(0., floor_height - cam_y)
	pitch += incline * .92 - atan(diff / maxf(4., dist))
	view_pitch = pitch if snap else lerpf(view_pitch, pitch, 1. - exp(-dt * 12.))
	self.position = Vector3(at.x, cam_y + diff, at.y)
	var target_fov = 56.5 + minf(5., absf(g.drive.speed) * .091) + (5.1 if g.drive.boosting else 0.)
	if g.events.competitive and g.camera_mode != 2:
		target_fov += 3.8
	self.fov = target_fov if snap else lerpf(self.fov, target_fov, 1. - exp(-dt * 5.))
	self.rotation = Vector3(view_pitch, -view_yaw, 0.)
	g.car.visible = g.camera_mode != 2


# 在当前停车位置试选无遮挡的三分之四视角。
func preview_angle(g) -> float:
	for angle in [-.89, .89, -2.25, 2.25, .0, PI]:
		var ray = Vector2(sin(g.drive.yaw + angle), -cos(g.drive.yaw + angle))
		if _clear_distance(g, ray, 8.) >= 8.:
			return angle
	return 0.


# 从车身到镜头逐段检查遮挡，限制预览距离。
func _clear_distance(g, ray: Vector2, limit: float) -> float:
	var step = 1.6
	while step < limit:
		if g.island.hits(g.drive.pos + ray * step, .36) != Vector3.ZERO:
			return step
		step += .43
	return limit


# 使真实车身落在暂停页的预览中心，保持追尾与观景相机参数不变。
func preview(g, angle: float, area: Rect2):
	var pivot = g.car.global_transform * Vector3(0., .66, 0.)
	var ray = Vector2(sin(g.drive.yaw + angle), -cos(g.drive.yaw + angle))
	var span = _clear_distance(g, ray, 8.)
	var arm = Vector3(ray.x, 0., ray.y) * span
	arm.y = 1.95 + (8. - span) * .85
	var eye = pivot + arm
	eye.y = maxf(eye.y, Island.land(Vector2(eye.x, eye.z)) + .75)
	var view = g.hud.size
	var width = minf(area.size.x * .81, area.size.y * 1.48)
	var focus = width * pivot.distance_to(eye) / 5.
	fov = rad_to_deg(2. * atan(view.y * .5 / focus))
	var delta = (area.get_center() - view * .5) / focus
	var aim = Vector3(delta.x, -delta.y, -1.).normalized()
	var frame = Basis.looking_at(pivot - eye) * Basis.looking_at(aim).inverse()
	global_transform = Transform3D(frame, eye)
	g.car.visible = true
