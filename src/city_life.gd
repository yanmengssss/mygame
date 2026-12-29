extends Node3D
## 星港市民、步行、对话和明信片共享同一套休闲进度。
const Places = preload("res://src/city_places.gd")
const Stalls = preload("res://src/city_stalls.gd")
const Person = preload("res://src/person.gd")
const PAGES = ["city", "walk", "talk"]
const REACH = 5.4
var game
var crowd = preload("res://src/pedestrians.gd").new()
var walk = preload("res://src/city_walk.gd").new()
var stands = []
var hosts = []
var cards = 0
var alternate = [false, false, false]
var place = 0
var option = -1
var new_card = false
var from_page = "drive"
var honked = false
var clock_time = 0.
var wave_left = 0.
var nearby = -1
var exit_pos = Vector2.INF


# 将摊位局部占地转到世界XZ坐标，并预留人物所站的迎宾区。
func setup(g):
	game = g
	for i in Places.POS.size():
		var stand = Node3D.new()
		add_child(stand)
		stand.rotation.y = -Vector2.UP.angle_to(Places.FRONT[i])
		var p = Places.POS[i]
		stand.position = Vector3(p.x, 0., p.y)
		stands.append(stand)
		var footprint = Stalls.FOOTPRINTS[i]
		var a = stand.transform * Vector3(footprint.position.x, 0, footprint.position.y)
		var b = stand.transform * Vector3(footprint.end.x, 0, footprint.end.y)
		var corner = Vector2(a.x, a.z)
		g.island.block_rect(Rect2(corner, Vector2(b.x, b.z) - corner).abs())
		var planter = stand.transform * Stalls.PLANTER
		g.island.block(Vector2(planter.x, planter.z), .32)
	add_child(crowd)
	crowd.setup(g, Places.POS + g.patrol.street.reserved())
	for i in stands.size():
		var stand = stands[i]
		stand.position.y = crowd.floor_y(Places.POS[i])
		# 摊位和花盆是实物，比赛期间关闭人物时仍保留可见的碰撞边界。
		var fixture = Node3D.new()
		g.stage.add_child(fixture)
		fixture.transform = stand.transform
		Stalls.create(fixture, g.stage, i)
		var host = Person.new()
		stand.add_child(host)
		host.create(g.stage, i)
		hosts.append(host)
	walk.setup(self)
	_people(.0, g.drive.pos)


# 驾驶时保持街道有人活动，步行与聊天时只推进休闲场景时钟。
func update(dt: float):
	match game.mode:
		"drive":
			_people(dt, game.drive.pos)
		"walk":
			walk.update(self, dt)
			_people(dt, walk.pos)
		"talk":
			_people(dt, Places.POS[place])
	if game.mode in ["walk", "talk"]:
		game.stage.spin(dt)


# 按距离裁剪固定人物，向鸣笛、打招呼和走近的玩家挥手。
func _people(dt: float, focus: Vector2):
	clock_time += dt
	wave_left = maxf(0., wave_left - dt)
	var i = Places.nearest(focus)
	var old = nearby
	nearby = i if Places.POS[i].distance_to(focus) <= REACH else -1
	if honked or (nearby >= 0 and old != nearby):
		wave_left = 1.65
	crowd.update(game, dt, focus, honked)
	honked = false
	for j in stands.size():
		var offset = focus - Places.POS[j]
		stands[j].visible = offset.length_squared() < 175. * 175.
		hosts[j].visible = offset.length_squared() < 82. * 82.
		if not hosts[j].visible:
			continue
		var turn = 0.
		if offset.length_squared() < 12. * 12. and game.mode != "talk":
			turn = -clampf(Places.FRONT[j].angle_to(offset), -.87, .87)
		hosts[j].rotation.y = lerp_angle(hosts[j].rotation.y, turn, 1. - exp(-dt * 6.))
		var greeting = smoothstep(0., .35, wave_left) if offset.length() < 26. else 0.
		hosts[j].animate(clock_time + j, 0., greeting)


# 进入休闲页面时收起动态车流和行车提示，回到驾驶时恢复原有视角。
func switched(next: String):
	game.audio.strolling = next in ["talk", "walk"]
	visible = not game.events.active() and next in ["drive", "photo", "walk", "talk"]
	walk.driver.visible = next == "walk"
	if next == "walk":
		game.car.visible = true
		walk.follow(game)
		_people(0., walk.pos)
	elif next == "talk":
		game.car.visible = false
		walk.portrait(game, stands[place])
	elif next == "drive" and visible:
		_people(0., game.drive.pos)
	if next in PAGES:
		for data in game.events.traffic:
			data[0].visible = false


# 计算收藏数量，重复访问同一张卡不会再累计。
func collected() -> int:
	var total = 0
	for index in Places.TITLES.size():
		total += int(has_card(index))
	return total


# 按明信片的稳定序号读取收藏状态。
func has_card(index: int) -> bool:
	return (cards & (1 << index)) != 0


# 玩家可从地图或路边打开漫游手册，并在原地点安全下车。
func open():
	if game.events.active() or game.mode not in ["drive", "atlas", "walk", "talk"]:
		return
	from_page = "walk" if game.mode == "talk" else game.mode
	exit_pos = Vector2.INF
	if from_page != "walk" and absf(game.drive.speed) < .6:
		exit_pos = walk.beside_car(game)
	game.switch_mode("city")


# 从手册快速到访时把跑车停在路边并让车手站到店前。
func visit(id: int):
	if game.mode != "city" or not _valid(id):
		return
	game.drive.teleport(Places.PARK[id], Places.DIRECTION[id])
	var at = Places.POS[id] + Places.FRONT[id] * 4.65
	if not walk.can_walk(game, at):
		at = walk.beside_car(game)
	_enter(at, id)


# 从当前车门或预设会面点进入步行，清除驾驶中的暂态效果。
func _enter(at: Vector2, id: int):
	if not at.is_finite() or game.events.active():
		return
	place = id
	game.nav.stop()
	game.skills.reset()
	game.impact_fx.reset()
	game.events.horn.reset()
	game.drive.teleport(game.drive.pos, game.drive.forward())
	game.place_car(game.car, game.drive.pos, game.drive.yaw)
	game.car.animate(.1, 0., 0., false, false)
	game.intro = false
	game.message_timer = 0.
	walk.begin(self, at)
	game.switch_mode("walk")


# 只有走到摊主身旁且中间没有建筑时才能展开对话。
func can_talk() -> bool:
	if game.mode != "walk" or nearby < 0:
		return false
	var goal = Places.POS[nearby]
	if walk.pos.distance_to(goal) > REACH:
		return false
	for i in range(1, 10):
		var p = walk.pos.lerp(goal, i * .1)
		if p.distance_to(goal) > .7 and game.island.hits(p, .08) != Vector3.ZERO:
			return false
	return true


# 选择回答后保留对应的图案并立刻写入本机存档。
func answer(id: int):
	if game.mode != "talk" or option >= 0 or id not in [0, 1]:
		return
	option = id
	var index = Places.card(place, id)
	new_card = not has_card(index)
	cards |= 1 << index
	alternate[place] = id == 1
	wave_left = 1.15
	game.audio.cue("coin" if new_card else "tap")
	game.save_game()
	game.hud.queue_redraw()


# 在漫游菜单、步行和交谈之间逐层返回，离开步行时回到停放的车辆。
func back():
	match game.mode:
		"city":
			game.switch_mode(from_page)
		"talk":
			game.switch_mode("walk")
		"walk":
			game.switch_mode("drive")


# 限制地点索引，避免无效快捷动作读取越界数据。
func _valid(id: int) -> bool:
	return id >= 0 and id < Places.POS.size()


# 处理城市专属动作，比赛期间不开放步行和快速到访。
func command(key: String):
	if game.events.active():
		return
	match key:
		"city":
			open()
		"city_post":
			game.patrol.visit(game)
		"city_exit":
			if game.mode == "city" and exit_pos.is_finite():
				_enter(exit_pos, Places.nearest(exit_pos))
		"city_wave":
			if game.mode == "walk":
				walk.wave = 1.5
				game.audio.cue("hello")
				honked = true
		"city_talk", "city_name":
			if can_talk():
				place = nearby
				option = -1
				wave_left = 1.
				game.switch_mode("talk")
		"city_reply0", "city_reply1":
			answer(int(key.right(1)))
		"city_car":
			if game.mode in ["walk", "talk"]:
				game.switch_mode("drive")
		_:
			var id = int(key.right(1))
			if game.mode == "city" and key.begins_with("city_card") and id < Places.TITLES.size():
				if has_card(id):
					alternate[id / 2] = id % 2 == 1
					game.hud.queue_redraw()
				return
			if game.mode != "city" or not _valid(id):
				return
			if key.begins_with("city_visit"):
				visit(id)
			elif key.begins_with("city_route"):
				game.nav.begin(game.drive.pos, Places.PARK[id], Places.NAMES[id])
				game.switch_mode("drive")
				game.banner("正在导航 · " + Places.NAMES[id])
