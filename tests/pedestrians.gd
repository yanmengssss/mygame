extends SceneTree
## 核实市民路线和三个停车点的互动，不读取或修改正式存档。
const GAME = preload("res://game.tscn")
const Places = preload("res://src/city_places.gd")
const DT = 1. / 60.
var g
var crowd
var checks = 0
var failures = 0


# 等待主窗口可用再加载独立场景。
func _initialize():
	run.call_deferred()


# 输出首个不满足条件的路段或人物位置，便于在地图复核。
func check(ok: bool, detail: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", detail)


# 遍历全城路线、海边与市区，再检查传送到郊外后的实例回收情况。
func run():
	g = GAME.instantiate()
	g.save_path = "user://pedestrians-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	crowd = g.life.crowd
	_routes()
	_floor()
	for i in Places.PARK.size():
		_visit(i)
	_greet_on_foot()
	_step(Vector2(1754, 552), 2)
	check(crowd._active.is_empty(), "out of town")
	check(crowd._spare.size() == crowd.CAPACITY, "all actors recycled")
	check(crowd.get_children().all(func(node): return not node.visible), "out of town hidden")
	_step(Places.PARK[0], 1)
	check(crowd.get_child_count() == crowd.CAPACITY, "reuse actors")
	check(not crowd._active.is_empty(), "pedestrians after returning")
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	print("Pedestrians: ", checks, " checks, ", failures, " failed")
	quit(1 if failures else 0)


# 沿每条路线以不足半米的间隔检查障碍、剧情人物空间及车道边界。
func _routes():
	var room = INF
	var hosts = INF
	var n = 0
	var pair = false
	for r in crowd._routes:
		var count = maxi(1, ceili(r.span / .47))
		if r.span == 0.:
			pair = true
		for k in count + 1:
			var p = r.center + r.dir * (float(k) / count - .5) * r.span
			var road = g.island.nearest(p)
			room = minf(room, road.dist - road.width)
			for host in Places.POS:
				hosts = minf(hosts, p.distance_to(host))
			if g.island.hits(p, .46) != Vector3.ZERO:
				check(false, "obstacle on walk at " + str(p))
				return
			n += 1
	print("City routes ", crowd._routes.size(), " probes ", n, " minimum margin ", room)
	check(n > 0, "no routes")
	check(pair, "chatting pairs")
	check(room > .5, "away from road")
	check(hosts > 2.3, "room around stalls")


# 对照城镇网格的建筑高度检查鞋底所处铺装面。
func _floor():
	var center = Vector2(-95.55, 83.45)
	check(absf(crowd.floor_y(Places.POS[1]) - g.Island.height(center) - .395) < .015, "plaza")
	check(absf(crowd.floor_y(Places.POS[2]) - g.Island.land(Places.POS[2])) < .015, "coast")
	var alley = Vector2(-192., -80.)
	check(absf(crowd.floor_y(alley) - g.Island.height(alley) - .19) < .01, "alley")


# 按固定的帧间隔推进独立的市民时钟。
func _step(focus: Vector2, frames: int):
	for frame in frames:
		crowd.update(g, DT, focus, false)


# 确认到达后附近有人、步行节奏正常、会响应喇叭且不会与车手重叠。
func _visit(i: int):
	var p = Places.PARK[i]
	var where = Places.NAMES[i]
	g.drive.teleport(p, Places.DIRECTION[i])
	g.reset_view()
	_step(p, 30)
	var points = {}
	var close = 0
	for actor in crowd._active.values():
		var node = actor.node
		if not node.visible:
			continue
		points[node] = node.position
		if Vector2(node.position.x, node.position.z).distance_to(p) < 21.:
			close += 1
	check(close > 0, "populated " + where)
	check(points.size() <= crowd.CAPACITY, "bounded " + where)
	_step(p, 42)
	check(
		points.keys().any(func(node): return node.position.distance_to(points[node]) > .45),
		"walking " + where
	)
	crowd.update(g, DT, p, true)
	_step(p, 24)
	check(
		crowd._active.values().any(func(actor): return actor.node.visible and actor.wave > .9),
		"greeting " + where
	)
	_step(p, 150)
	check(crowd._active.values().all(func(actor): return actor.wave < .6), "wave settles " + where)
	var first = points.keys()[0]
	var focus = Vector2(first.position.x, first.position.z)
	_step(focus, 4)
	for actor in crowd._active.values():
		var pos = actor.node.position
		if actor.node.visible and focus.distance_to(Vector2(pos.x, pos.z)) < .76:
			check(false, "walk overlap " + where)
			return
	check(true, "pedestrian clearance " + where)


# 车手离开车辆以后，只有靠近人物的行人才应回应并转身朝向人物。
func _greet_on_foot():
	var at = Places.PARK[1]
	g.drive.teleport(Places.PARK[2], Places.DIRECTION[2])
	g.camera.position = Vector3(at.x, 5., at.y + 4.)
	_step(at, 10)
	crowd.update(g, DT, at, true)
	_step(at, 48)
	var waved = 0
	var facing = 0
	var too_far = 0
	for item in crowd._active.values():
		if not item.node.visible or item.wave < .9:
			continue
		var p = item.node.position
		var here = Vector2(p.x, p.z)
		var forward = Vector2.UP.rotated(-item.node.rotation.y)
		waved += 1
		facing += int(forward.dot(here.direction_to(at)) > .95)
		too_far += int(here.distance_to(at) > 22.)
	check(waved > 0, "on-foot greeting independent of parked car")
	check(facing == waved, "responders face the walking player")
	check(too_far == 0, "distant pedestrians ignore a greeting")
