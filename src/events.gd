extends Node3D
const Island = preload("res://src/island.gd")
const Batch = preload("res://src/mesh_builder.gd")
const Coupe = preload("res://src/coupe.gd")
const Traffic = preload("res://src/traffic.gd")
const Gate = preload("res://src/checkpoint_gate.gd")
var arena = preload("res://src/arena.gd").new()
var competitive = false
var game
var island
var medals = []
var gate: Node3D
var rival: Node3D
var line: Node3D
var traffic = []
var horn = preload("res://src/traffic_reaction.gd").new()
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


# 判断玩家是否处于计时赛或竞技赛中。
func active() -> bool:
	return route_id >= 0


# 生成比赛设施、徽章和自由驾驶车流。
func create(g):
	game = g
	island = g.island
	Gate.build(self)
	_coins()
	rival = Coupe.new()
	add_child(rival)
	rival.create(game.stage, 2, false, "rival")
	rival.visible = false
	Traffic.spawn(self)
	_update_traffic(0)


# 按存档中的收集状态摆放闪电徽章。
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


# 统计已收集的闪电徽章数量。
func found_count() -> int:
	var count = 0
	for i in medals.size():
		if found & (1 << i):
			count += 1
	return count


# 按当前检查点定位拱门并重绘地面标记。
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


# 切换至指定赛段并初始化倒计时和参考车。
func start(id: int, battle: bool = false):
	if competitive:
		arena.stop()
	competitive = battle
	new_record = false
	result_won = false
	horn.reset()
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
	rival.visible = not competitive
	if competitive:
		arena.start(self)
	else:
		_update_rival(0)
	for data in traffic:
		data[0].visible = false
	for n in medals:
		n.visible = false


# 移除比赛标记并恢复自由驾驶车流和徽章。
func stop():
	if competitive:
		arena.stop()
	competitive = false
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


# 将玩家放回公路或带罚时的上一检查点。
func respawn():
	horn.reset()
	if active():
		var d = 0.0 if checkpoint == 0 else route.gates[checkpoint - 1]
		game.drive.teleport(route.at(d), route.direction(d))
		if countdown <= 0.0:
			if competitive:
				arena.respawn(self)
			else:
				elapsed += 3.0
			timer_penalty += 3.0
	else:
		var r = island.nearest(game.drive.pos, true)
		var dir = r.dir
		if dir.dot(game.drive.forward()) < 0:
			dir = -dir
		game.drive.teleport(r.p, dir)
		_update_traffic(0.)


# 仅在自由驾驶时播放喇叭并通知最近的前车。
func honk() -> bool:
	if active() or game.mode != "drive":
		return false
	return horn.honk(game, traffic)


# 保留驾驶和菜单切换时统一刷新车流的入口。
func _update_traffic(dt: float):
	Traffic.update(self, dt, game.patrol.cycle)


# 检测玩家与车流的碰撞并修正车辆位置和速度。
func _bump(p: Vector2, dir: Vector2, speed: float):
	Traffic.bump(self, p, dir, speed)


# 沿赛段按弯道曲率调整参考车速度和姿态。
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


# 推进自由驾驶、计时赛或竞技赛并处理阶段结算。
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
	if competitive:
		arena.tick(self, dt)
	else:
		_update_rival(dt)
	var to_gate = game.drive.pos - target
	var along = to_gate.dot(target_direction)
	var through = absf(along) < 4.5
	if competitive and checkpoint == route.gates.size() - 1:
		through = along >= 0. and along < 4.5
	if through and absf(to_gate.cross(target_direction)) < 9.4:
		checkpoint += 1
		if checkpoint == route.gates.size():
			if competitive:
				arena.finish(self)
			else:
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
