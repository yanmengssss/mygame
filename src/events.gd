extends Node3D
const Island = preload("res://src/island.gd")
const Batch = preload("res://src/mesh_builder.gd")
const Coupe = preload("res://src/coupe.gd")
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
var game
var island
var medals = []
var gate: Node3D
var rival: Node3D
var line: Node3D
var traffic = []
var route_id = -1
var checkpoint = 0
var countdown = 0.0
var elapsed = 0.0
var clock = 0.0
var rival_distance = 0.0
var new_record = false
var route = null
var target = Vector2.ZERO
var target_direction = Vector2.UP
var finish_arch: Node3D
var found = 0
var best = [0., 0., 0., 0., 0.]
var timer_penalty = 0.0
var race_over = false
var result_won = false
var last_bump = 0.


func active() -> bool:
	return route_id >= 0


func create(g):
	game = g
	island = g.island
	_gate_mesh()
	_coins()
	rival = Coupe.new()
	add_child(rival)
	rival.create(game.stage, 2, false, "rival")
	rival.visible = false
	for region in [
		[island.roads[0], 6],
		[island.by_name("沿湖公路"), 5],
		[island.routes[0], 4],
		[island.by_name("南岸大桥"), 3],
		[island.by_name("红杉大道"), 3],
		[island.by_name("云脊公路"), 3],
		[island.roads[1], 2],
		[island.roads[2], 2]
	]:
		var road = region[0]
		# The closed outer and lakeside roads wrap. Other drivers make a U-turn at the end.
		for i in region[1]:
			var npc = Coupe.new()
			add_child(npc)
			npc.create(
				game.stage,
				[3, 1, 0, 2, 5, 6, 4][traffic.size() % 7],
				true,
				"traffic",
				[1, 2, 1, 0, 2, 1, 2][traffic.size() % 7]
			)
			npc.scale = Vector3.ONE * .94
			var start = (i + .57) * road.length / region[1]
			traffic.append(
				[
					npc,
					start,
					-1 if i % 2 == 0 else 1,
					12.0 + (i % 4) * 1.85,
					road,
					road.points[0].distance_to(road.points[-1]) < 3.
				]
			)
	_update_traffic(0)


func _gate_mesh():
	var b = Batch.new()
	for k in [-1, 1]:
		var base = X * 8.7 * k
		b.box(base + UP * 2.85, Vector3(.44, 6.46, .48), Color("09394e"))
		b.box(base + UP * 3.21 - X * .25 * k, Vector3(.17, 5.6, .56), Color("12ffdb"))
		b.box(base + UP * 5.3 + X * .88 * k, Vector3(1.42, 2.72, .18), Color("00efd4"))
		for i in 3:
			var m = base + UP * (4.47 + i * .75) + X * .84 * k + Z * .1
			b.quad(
				m - X * .68,
				m + X * .68 + UP * .36,
				m + X * .68 + UP * .68,
				m - X * .68 + UP * .32,
				Color("173450")
			)
		b.box(base + UP * 6.17 - X * 1.07 * k, Vector3(2.65, .34, .49), Color("19ffe1"))
	gate = b.build(self, game.stage.mat, "Checkpoint")
	gate.visible = false
	var finish = Batch.new()
	finish.box(UP * 6.72, Vector3(17.9, 1.39, .42), Color("0e2439"))
	for x in 32:
		for j in 2:
			if (x + j) % 2:
				continue
			finish.box(
				Vector3(-8.525 + x * .55, 6.46 + j * .55, .239), Vector3(.55, .55, .08), Color.WHITE
			)
	finish_arch = finish.build(gate, game.stage.mat, "Finish")
	line = Node3D.new()
	add_child(line)


func _coins():
	for i in island.beacons.size():
		var n = MeshInstance3D.new()
		n.mesh = game.stage.props.mesh("medal")
		n.material_override = game.stage.props.finish
		n.name = "Emblem"
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.scale = Vector3.ONE * .735
		n.rotation.y = atan2(
			game.camera.position.x - island.beacons[i].x,
			game.camera.position.z - island.beacons[i].y
		)
		add_child(n)
		n.position = Island.ground(island.beacons[i], 2.71)
		n.visible = (found & (1 << i)) == 0
		medals.append(n)


func found_count() -> int:
	var count = 0
	for i in medals.size():
		if found & (1 << i):
			count += 1
	return count


func _set_target():
	var dist = route.gates[checkpoint]
	target = route.at(dist)
	target_direction = route.direction(dist)
	gate.position = Island.ground(target)
	var side = Vector2(-target_direction.y, target_direction.x)
	var slope = (Island.height(target + side * 3.) - Island.height(target - side * 3.)) / 6.
	gate.rotation = Vector3(0, -atan2(target_direction.x, -target_direction.y), atan(slope))
	finish_arch.visible = checkpoint == route.gates.size() - 1
	gate.visible = true
	for old in line.get_children():
		old.queue_free()
	var b = Batch.new()
	var d = 0.0 if checkpoint == 0 else route.gates[checkpoint - 1]
	while d < dist:
		var m = route.at(d)
		var v = route.direction(d)
		var r = Vector2(-v.y, v.x)
		for s in [-1, 1]:
			b.quad(
				Island.ground(m + v * 1.36, .318),
				Island.ground(m + s * r * 1.63, .318),
				Island.ground(m + s * r * 1.63 - v * .66, .318),
				Island.ground(m + v * .7, .318),
				Color("1ae9c4")
			)
		d += 10.7
	b.build(line, game.stage.mat, "RouteMarks")
	line.visible = true


func start(id: int):
	route_id = id
	route = island.routes[id]
	checkpoint = 0
	elapsed = 0.0
	timer_penalty = 0.0
	countdown = 3.22
	race_over = false
	rival_distance = 0.0
	_set_target()
	var dir = route.direction(0)
	var right = Vector2(-dir.y, dir.x)
	game.drive.teleport(route.points[0] + right * 2.7, dir)
	game.drive.nitro = 1.0
	rival.visible = true
	_update_rival(0)
	for data in traffic:
		data[0].visible = false
	for n in medals:
		n.visible = false


func stop():
	route_id = -1
	route = null
	line.visible = false
	race_over = false
	countdown = 0
	gate.visible = false
	rival.visible = false
	_update_traffic(0.)
	for i in medals.size():
		medals[i].visible = (found & (1 << i)) == 0


func respawn():
	if active():
		var d = 0.0 if checkpoint == 0 else route.gates[checkpoint - 1]
		game.drive.teleport(route.at(d), route.direction(d))
		if countdown <= 0.0:
			elapsed += 3.0
			timer_penalty += 3.0
	else:
		var r = island.nearest(game.drive.pos, true)
		var dir = r.dir
		if dir.dot(game.drive.forward()) < 0:
			dir = -dir
		game.drive.teleport(r.p, dir)


func _update_traffic(dt: float):
	last_bump = maxf(0., last_bump - dt)
	for data in traffic:
		var road = data[4]
		var npc = data[0]
		data[1] += data[2] * dt * data[3]
		if data[5]:
			data[1] = fposmod(data[1], road.length)
		elif data[1] < 0.0 or data[1] > road.length:
			data[1] = clampf(data[1], 0., road.length)
			data[2] *= -1.
		var p = road.at(data[1])
		npc.visible = game.drive.pos.distance_squared_to(p) < 63000
		if not npc.visible:
			continue
		var d = road.direction(data[1]) * data[2]
		p += Vector2(-d.y, d.x) * road.width * .49
		game.place_car(npc, p, atan2(d.x, -d.y), true)
		if dt > 0.0 and last_bump <= 0.:
			_bump(p, d, data[3])


func _bump(p: Vector2, dir: Vector2, speed: float):
	var driver = game.drive
	if driver.pos.distance_squared_to(p) > 30:
		return
	var q = Geometry2D.get_closest_point_to_segment(driver.pos, p - dir * 1.27, p + dir * 1.27)
	var distance = q.distance_to(driver.pos)
	if distance < 2.22:
		var normal = (driver.pos - q).normalized()
		if normal == Vector2.ZERO:
			normal = Vector2(-dir.y, dir.x)
		var bumped = driver.pos + normal * (2.24 - distance)
		if island.navigable(bumped) and island.hits(bumped, 1.25) == Vector3.ZERO:
			driver.pos = bumped
		last_bump = .24
		if (driver.forward() * driver.speed - dir * speed).dot(normal) < -2.0:
			driver.speed *= .6
			driver.shock = .52


func _update_rival(dt: float):
	# The time-trial rival follows the racing line without blocking overtakes.
	var d = route.direction(rival_distance)
	var angle = d.angle_to(route.direction(rival_distance + 24.0))
	var turn = absf(angle)
	var pace = [26.5, 31.4, 25., 33., 31.5][route_id]
	var start = rival_distance
	rival_distance = minf(
		route.length,
		rival_distance + dt * minf(pace, elapsed * 9.0 + 3.0) * clampf(1.08 - turn * .49, .51, 1)
	)
	d = route.direction(rival_distance)
	var p = route.at(rival_distance) + Vector2(d.y, -d.x) * 2.75
	game.place_car(rival, p, atan2(d.x, -d.y), true)
	var speed = (rival_distance - start) / maxf(.001, dt)
	rival.animate(dt, speed, clampf(angle, -1., 1.), turn > .479, false)
	rival.visible = rival_distance < route.length - .01 and p.distance_to(game.drive.pos) > 2.6


func tick(dt: float):
	clock += dt
	if not active():
		_update_traffic(dt)
		for i in medals.size():
			var n = medals[i]
			if not n.visible:
				continue
			n.rotation.y = (
				atan2(game.camera.position.x - n.position.x, game.camera.position.z - n.position.z)
				+ sin(clock * 1.8 + i) * .385
			)
			n.position.y = Island.height(island.beacons[i]) + 2.78 + .29 * sin(clock * 2.8 + i)
			if game.drive.pos.distance_squared_to(island.beacons[i]) < 17:
				found |= 1 << i
				n.visible = false
				game.drive.nitro = 1.0
				game.banner(
					(
						"闪电徽章  %d / %d" % [found_count(), medals.size()]
						if found_count() < medals.size()
						else "收集完成 · 已解锁极光紫"
					)
				)
				game.audio.cue("coin")
				game.save_game()
		return
	if race_over:
		return
	if countdown > 0:
		var previous = ceili(countdown)
		countdown = maxf(0.0, countdown - dt)
		if ceili(countdown) < previous:
			game.audio.cue("start" if countdown <= 0 else "tick")
		return
	elapsed += dt
	_update_rival(dt)
	var to_gate = game.drive.pos - target
	if absf(to_gate.dot(target_direction)) < 4.5 and absf(to_gate.cross(target_direction)) < 9.4:
		checkpoint += 1
		if checkpoint == route.gates.size():
			new_record = best[route_id] <= 0.0 or elapsed < best[route_id]
			if new_record:
				best[route_id] = elapsed
			result_won = rival_distance < route.length - .01
			race_over = true
			game.save_game()
			game.finish()
		else:
			game.drive.nitro = minf(1.0, game.drive.nitro + .087)
			game.audio.cue("pass")
			_set_target()
