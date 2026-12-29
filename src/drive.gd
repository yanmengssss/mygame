extends RefCounted
const Island = preload("res://src/island.gd")
const TOP = 54.0
const NITRO_TOP = 68.0
var pos = Island.START
var yaw = 0.0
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


func forward() -> Vector2:
	return Vector2(sin(yaw), -cos(yaw))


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


func step(dt: float, island, axis: float, gas: bool, brake: bool, boost: bool):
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
	var dir = Vector2(sin(travel), -cos(travel))
	var previous = pos
	pos += dir * speed * dt
	for n in [1.14, -1.14, 0.]:
		var contact = pos + forward() * n
		var hit = island.hits(contact, 1.08)
		if hit == Vector3.ZERO:
			continue
		var normal = Vector2(hit.x, hit.z)
		pos += normal * hit.y
		var dot = dir.dot(normal) * signf(speed)
		if dot < -.07:
			if absf(speed) > 5.0:
				shock = maxf(shock, minf(1.0, absf(speed * dot) * .04))
			var tangent = dir - normal * dot * signf(speed)
			if tangent.length_squared() > .17:
				yaw = lerp_angle(yaw, atan2(tangent.x, -tangent.y), .36)
				travel = yaw
			speed *= clampf(1.0 + dot * .87, .07, .97)
			if absf(speed) < .85:
				speed = 0.
	if not island.navigable(pos):
		pos = previous
		speed *= -.20
		shock = .48
	odometer += pos.distance_to(previous)
