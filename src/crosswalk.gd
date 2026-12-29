extends Node3D
## 交警在来车一侧指挥，两条窄街各有一位按横向绿灯通行的行人。
const Officer = preload("res://src/traffic_officer.gd")
const Person = preload("res://src/person.gd")
const POSTS = [Vector2.UP, Vector2.RIGHT, Vector2.RIGHT, Vector2.UP]
const WALKS = [0, 3]
var posts: Array = []
var walkers: Array = []
var greeting := -1
var salute := 0.
var alert := -1
var warning := 0.


# 在来车右侧留出交警的站位，并使普通市民不会与之重叠。
func setup(game, clock):
	for i in POSTS.size():
		var j = clock.junctions[i]
		var dir = POSTS[i]
		var right = Vector2(-dir.y, dir.x)
		var side = absf(right.dot(j.half)) + 1.38
		var ahead = absf(dir.dot(j.half)) + 3.97
		var point = j.center - dir * ahead + right * side
		var cop = Officer.new()
		add_child(cop)
		cop.setup(game.stage)
		cop.rotation.y = -Vector2.UP.angle_to((-dir - right * .32).normalized())
		posts.append({"node": cop, "pos": point})
	for i in WALKS:
		var actor = Person.new()
		add_child(actor)
		actor.create(game.stage, 6 if i == 0 else 11)
		var j = clock.junctions[i]
		var pos = j.center + Vector2(0, j.half.y + 1.93)
		walkers.append(
			{
				"person": actor,
				"index": i,
				"center": pos,
				"axis": -1.,
				"travel": 0.,
				"stride": 0.,
				"rush": false
			}
		)


# 给行人调度器追加执勤位置，避免在同一处生成闲聊人群。
func reserved() -> Array:
	var points := []
	for post in posts:
		points.append(post.pos)
	return points


# 就近找一名能看到驾驶员或步行者的交警。
func nearest(p: Vector2) -> int:
	for i in posts.size():
		if posts[i].pos.distance_squared_to(p) < 21. * 21.:
			return i
	return -1


# 交警只在当前信号允许时放行，警示的优先级高于致意。
func refresh(game, clock, focus: Vector2, dt: float):
	salute = maxf(0., salute - dt)
	warning = maxf(0., warning - dt)
	for i in posts.size():
		var post = posts[i]
		var cop = post.node
		cop.visible = focus.distance_squared_to(post.pos) < 93. * 93.
		if not cop.visible:
			continue
		cop.position = Vector3(post.pos.x, game.life.crowd.floor_y(post.pos), post.pos.y)
		var halt = clock.color_at(i, POSTS[i].x != 0.) != clock.GREEN
		cop.direct(clock.elapsed, halt, salute > 0. and greeting == i, warning > 0. and alert == i)
	for w in walkers:
		_walk(game, clock, w, focus, dt)


# 确认斑马线畅通再从路缘迈步，遇到逼近的车先等下一轮绿灯。
func _walk(game, clock, w, focus: Vector2, dt: float):
	var person = w.person
	var j = clock.junctions[w.index]
	var radius: float = j.half.x + .93
	var t = clock.phase(w.index, true)
	var across = w.travel > .0
	var car = game.drive
	var delta = car.pos - w.center
	var velocity = car.forward() * car.speed
	var closing = maxf(0., -signf(delta.y) * velocity.y)
	var oncoming = absf(delta.x) < j.half.x + .8 and absf(delta.y) < 4. + closing * 1.45
	if not across and t > .43 and t < 1.4 and not oncoming:
		w.travel = .001
		across = true
	if across:
		# 来车没有减速时折返近侧路缘，越过中心后则加快脚步走完余程。
		if oncoming and not w.rush:
			w.rush = true
			if w.travel < radius:
				w.axis *= -1.
				w.travel = radius * 2. - w.travel
		w.travel += dt * (3.74 if w.rush else 1.53)
		if w.travel >= radius * 2.:
			w.axis *= -1.
			w.travel = 0.
			w.rush = false
			across = false
	var p = w.center + Vector2((radius - w.travel) * w.axis, 0)
	person.visible = focus.distance_squared_to(p) < 72. * 72.
	if not person.visible:
		return
	var span = car.forward() * car.HALF_AXIS
	var close = Geometry2D.get_closest_point_to_segment(p, car.pos - span, car.pos + span)
	if (
		p.distance_to(close) < car.BODY_RADIUS + .4
		or (game.mode == "walk" and p.distance_to(focus) < .87)
	):
		person.visible = false
		return
	person.position = Vector3(
		p.x, maxf(game.life.crowd.floor_y(p), game.Island.height(p) + .305), p.y
	)
	person.rotation.y = rotate_toward(person.rotation.y, w.axis * PI * .5, dt * 5.)
	w.stride = move_toward(w.stride, 1. if across else 0., dt * 6.)
	var wave = float(salute > 0. and greeting == w.index and not across)
	person.animate(clock.elapsed * 1.19, w.stride, wave)
