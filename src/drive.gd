extends RefCounted
const Island = preload("res://src/island.gd")
const TOP = 54.0
const NITRO_TOP = 68.0
const HALF_AXIS = 1.30
const BODY_RADIUS = 1.09
var contact = preload("res://src/road_contact.gd").new()
var pos = Island.START
var yaw = 0.0
var previous_pos = Island.START
var previous_yaw = 0.0
var impact_point = Vector2.ZERO
var impact_normal = Vector2.ZERO
var impact_speed = 0.0
var impact_kind = ""
var travel = 0.0
var speed = 0.0
var steer = 0.0
var nitro = 1.0
var boosting = false
var braking = false
var drifting = false
var dirt = false
var reverse_held = 0.0
var shock = 0.0
var drained = false
var assistance = true
var odometer = 0.0


# 返回当前车头在水平面上的朝向。
func forward() -> Vector2:
	return Vector2(sin(yaw), -cos(yaw))


# 移车时抹去旧位置、悬挂冲击、回弹和旋转惯性。
func teleport(p: Vector2, heading: Vector2):
	pos = p
	yaw = atan2(heading.x, -heading.y)
	travel = yaw
	speed = 0.0
	steer = 0.0
	boosting = false
	braking = false
	drifting = false
	drained = false
	reverse_held = 0.0
	shock = 0.0
	dirt = false
	contact.reset()
	_begin_step()


# 保留本步起点用于车流连续检测，并清空单帧反馈。
func _begin_step():
	previous_pos = pos
	previous_yaw = yaw
	impact_speed = 0.0
	impact_point = Vector2.ZERO
	impact_normal = Vector2.ZERO
	impact_kind = ""


# 记录当前物理帧冲击最强的接触位置、外法线和相对法向速度。
func impact(point: Vector2, normal: Vector2, strength: float, kind: String):
	if strength < 1.0 or strength <= impact_speed:
		return
	impact_point = point
	impact_normal = normal
	impact_speed = strength
	impact_kind = kind
	shock = maxf(shock, minf(1.0, strength * .04))


# 车流施加的位移也必须经过护栏、建筑和水边的约束。
func slide_external(island, offset: Vector2):
	contact.displace(self, island, offset)


# 处理油门、制动与辅助转向，再用实际车身轮廓推进和响应碰撞。
func step(dt: float, island, axis: float, gas: bool, brake: bool, boost: bool):
	_begin_step()
	var near = island.nearest(pos)
	dirt = near.dist > near.width + .45 or (near.road != null and near.road.style == "trail")
	shock = maxf(shock - dt * 3, 0.0)
	if nitro <= 0.0:
		drained = true
	if not boost or nitro > .37:
		drained = false
	boosting = boost and not brake and not drained and speed >= -1.0 and not dirt
	braking = brake and speed > 0.5
	gas = gas or boosting
	steer = move_toward(steer, axis, dt * (6.2 if axis == 0 else 4.0))
	drifting = braking and absf(steer) > .48 and speed > 12.0 and not dirt
	if brake and not gas and speed <= .01:
		reverse_held += dt
	else:
		reverse_held = 0.0
	if boosting:
		nitro = maxf(0.0, nitro - dt * .235)
	elif absf(speed) > 3.0:
		nitro = minf(1.0, nitro + dt * (.18 if drifting else .047))
	if brake:
		if speed > 0.0:
			speed = move_toward(speed, 0.0, dt * (13.0 if drifting else 27.0))
		elif reverse_held > .29:
			speed = move_toward(speed, -12.0, dt * 10.4)
	elif gas:
		var limit = (
			(31.0 if near.dist < near.width else 21.0) if dirt else (NITRO_TOP if boosting else TOP)
		)
		var accel = 30.0 if speed < 0 else (23.0 if boosting else 13.2)
		if speed > limit:
			accel = 21.0 if dirt else 10.0
		elif speed > 20 and not boosting:
			accel *= 1.0 - (speed - 20.0) / 65.0
		speed = move_toward(speed, limit, dt * accel)
	else:
		speed = move_toward(speed, 0.0, (9.4 if dirt else 4.5) * dt)
	var spin = lerpf(2.25, .98, clampf((absf(speed) - 9.0) / 51.0, 0, 1))
	if drifting:
		spin *= 1.39
	yaw += steer * dt * spin * clampf(speed / 7.0, -1, 1)
	if (
		assistance
		and not dirt
		and absf(speed) > 6.0
		and not drifting
		and not island.near_junction(pos, 13.0)
	):
		var tangent = near.dir
		var facing = forward()
		if tangent.dot(facing) < 0:
			tangent = -tangent
		var diff = facing.angle_to(tangent)
		if absf(diff) < .61:
			var offset = (near.p - pos).dot(Vector2(tangent.y * -1, tangent.x))
			var align = diff + offset * .024 * signf(speed)
			var force = clampf(1.0 - absf(steer) * 1.4, 0, 1)
			yaw += clampf(align * 3.2 * force, -.83, .83) * dt
	travel = lerp_angle(
		travel, yaw, 1.0 - exp(-dt * (3.15 if drifting else (6.8 if dirt else 14.2)))
	)
	contact.move(self, island, dt)
	odometer += pos.distance_to(previous_pos)
