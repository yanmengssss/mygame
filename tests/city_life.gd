extends SceneTree
## 仅在临时存档内重放驾驶、下车、三站到访、聊天、收藏及赛事隔离。
const GAME = preload("res://game.tscn")
const Places = preload("res://src/city_places.gd")
const DT = 1. / 60.
const STICK = Vector2(210, 514)
const PAN = Vector2(966, 346)
var temp = "user://city-life-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var failures := 0
var g
var life
var walk


# 等待根视口完成初始化再创建带临时进度的主场景。
func _initialize():
	run.call_deferred()


# 通过独立配置文件实例化完整游戏，并以固定步长手动推进时钟。
func _open():
	g = GAME.instantiate()
	g.save_path = temp
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	life = g.life
	walk = life.walk


# 汇总断言并在失败时标出当前界面与场景位置。
func check(ok: bool, note: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", note, " mode=", g.mode, " place=", life.place, " pos=", walk.pos)


# 让游戏的真实物理入口按六十赫兹处理手势和状态切换。
func _step(frames: int):
	for frame in frames:
		g._physics_process(DT)


# 从缺少明信片的旧存档进入城市并检查重启后保留的进度。
func run():
	var old = ConfigFile.new()
	old.set_value("trip", "meters", 4321.)
	old.set_value("progress", "skill_best", 763)
	old.set_value("competition", "wins", 2)
	old.save(temp)
	_open()
	check(life.collected() == 0 and life.cards == 0, "legacy game starts without postcards")
	_entry()
	_stroll()
	for i in Places.POS.size():
		_visit(i)
	check(life.collected() == 6 and life.cards == 63, "six unique postcards")
	g.free()
	_open()
	check(g.mode == "drive" and g.drive.pos.is_equal_approx(Places.PARK[-1]), "reload last stop")
	check(life.cards == 63 and life.collected() == 6, "reload all six postcards")
	check(g.skills.best == 763 and g.events.arena.wins == 2, "preserve career records")
	g.action("city")
	g.action("city_visit0")
	_answer(0, 1, false)
	g.action("city_car")
	check(g.mode == "drive" and g.car.visible, "return to vehicle directly from chat")
	_races()
	g.free()
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	print("City life: ", checks, " checks, ", failures, " failed")
	quit(int(failures > 0))


# 由真实键盘事件触发当前界面的快捷操作。
func _key(code):
	var e = InputEventKey.new()
	e.keycode = code
	e.pressed = true
	g.hud._input(e)


# 分别从驾驶和地图进入手册，验证移动中下车与异地越界限制。
func _entry():
	var start = g.drive.pos
	g.drive.speed = 12.
	_key(KEY_F)
	check(g.mode == "drive", "cannot exit moving vehicle by key")
	g.action("atlas")
	g.action("city")
	g.action("city_exit")
	check(g.mode == "city" and not life.exit_pos.is_finite(), "no exit while moving")
	g.back()
	check(g.mode == "atlas", "return to map")
	g.back()
	g.drive.teleport(Vector2(410, 225), Vector2.RIGHT)
	_key(KEY_F)
	g.action("city_exit")
	check(g.mode == "city" and not life.exit_pos.is_finite(), "no walking outside city")
	g.back()
	g.drive.teleport(start, Vector2.UP)
	_key(KEY_F)
	check(g.mode == "city" and life.exit_pos.is_finite(), "handbook from parked car")
	g.action("city_visit9")
	check(g.mode == "city" and g.drive.pos == start, "reject invalid location")
	g.action("city_card1")
	check(not life.alternate[0] and life.cards == 0, "cannot preview uncollected variant")
	g.action("city_exit")
	check(g.mode == "walk" and g.drive.pos == start, "exit beside parked vehicle")
	check(walk.pos.distance_to(start) < 4. and walk.can_walk(g, walk.pos), "safe exit position")
	check(not walk.can_walk(g, start), "vehicle blocks walking")
	check(not walk.can_walk(g, Vector2(410, 225)), "walking area bounded")
	_key(KEY_E)
	check(g.mode == "walk" and not life.can_talk(), "no remote conversations")


# 在无窗口测试中注册与步行界面相同的左右手势区域。
func _zones():
	g.hud.hit("stride", Rect2(0, 0, 640, 720))
	g.hud.hit("pan_walk", Rect2(640, 0, 640, 720))


# 按触点编号分别发送按下、抬起或系统取消。
func _touch(index: int, p: Vector2, down: bool, canceled := false):
	var e = InputEventScreenTouch.new()
	e.index = index
	e.position = p
	e.pressed = down
	e.canceled = canceled
	g.hud._input(e)


# 从指定手指的起点拖动固定距离。
func _drag(index: int, p: Vector2, delta: Vector2):
	var e = InputEventScreenDrag.new()
	e.index = index
	e.position = p + delta
	e.relative = delta
	g.hud._input(e)


# 同时行走和转动镜头，确认单指取消、失焦及返回均不残留输入。
func _stroll():
	_zones()
	var start = walk.pos
	var car = g.drive.pos
	var yaw = walk.yaw
	_touch(0, STICK, true)
	_drag(0, STICK, Vector2.UP * 5.)
	_step(2)
	check(walk.pos == start, "ignore tiny movement")
	_drag(0, STICK, Vector2.UP * 85.)
	_touch(1, PAN, true)
	_drag(1, PAN, Vector2(65., 18.))
	_step(19)
	check(walk.pos.distance_to(start) > .72 and walk.stride > .8, "drag to walk")
	check(walk.yaw != yaw and walk.pitch > .2, "move camera while walking")
	check(g.drive.pos == car and g.drive.speed == 0., "car stays parked")
	_touch(0, STICK, false, true)
	var stopped = walk.pos
	_step(18)
	check(walk.pos == stopped and walk.stride == 0., "cancel stops walking")
	check(g.hud.held("pan_walk") and not g.hud.held("stride"), "cancel only one finger")
	g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(g.hud.touches.is_empty(), "focus loss releases all fingers")
	_key(KEY_H)
	_step(2)
	check(walk.wave > 1. and life.wave_left > 1., "wave and receive greeting")
	_key(KEY_M)
	g.back()
	check(g.mode == "walk" and walk.pos == stopped, "handbook returns to same spot")
	_key(KEY_F)
	check(g.mode == "drive" and not walk.driver.visible and g.drive.pos == car, "reenter car")


# 先导航再快速到访，每站核对停车位、人物、步行阻挡和两种回答。
func _visit(id: int):
	var start = g.drive.pos
	g.action("atlas")
	g.action("city")
	g.action("city_route%d" % id)
	check(g.mode == "drive" and g.drive.pos == start, "navigation does not teleport")
	check(not g.nav.path.is_empty() and g.nav.caption == Places.NAMES[id], "route to stop")
	check(g.nav.destination.distance_to(Places.PARK[id]) < 6., "navigate near parking")
	g.action("city")
	g.action("city_visit%d" % id)
	_step(3)
	check(g.mode == "walk" and life.place == id, "arrive on foot")
	check(g.drive.pos == Places.PARK[id] and g.drive.speed == 0., "park at destination")
	check(g.drive.forward().is_equal_approx(Places.DIRECTION[id]), "park facing along road")
	check(g.island.hits(g.drive.pos, g.drive.BODY_RADIUS) == Vector3.ZERO, "clear parking")
	check(g.nav.path.is_empty() and not g.nav.ribbon.visible, "clear prior navigation")
	check(walk.driver.is_visible_in_tree() and g.car.visible, "vehicle and player visible")
	check(life.hosts[id].is_visible_in_tree(), "host visible")
	check(g.events.traffic.all(func(data): return not data[0].visible), "traffic hidden")
	check(walk.can_walk(g, walk.pos) and life.can_talk(), "safe chat position")
	check(not walk.can_walk(g, Places.POS[id]), "cannot walk through host")
	var stand = life.stands[id]
	var midpoint = life.Stalls.FOOTPRINTS[id].get_center()
	var spot = stand.to_global(Vector3(midpoint.x, 0., midpoint.y))
	check(not walk.can_walk(g, Vector2(spot.x, spot.z)), "cannot walk through stall")
	_zones()
	_touch(0, STICK, true)
	_drag(0, STICK, Vector2.UP * 82.)
	_step(102)
	check(walk.blocked and walk.pos.distance_to(Places.POS[id]) > .73, "stop before host")
	check(life.can_talk(), "chat at close range")
	_answer(id, 0, true)
	g.back()
	check(g.mode == "walk" and g.car.visible and walk.driver.visible, "back from chat")
	_answer(id, 0, false)
	g.back()
	_answer(id, 1, true)
	g.action("city")
	g.action("city_card%d" % (id * 2))
	check(not life.alternate[id], "display first collected card")
	g.action("city_card%d" % (id * 2 + 1))
	check(life.alternate[id], "display second collected card")
	g.back()
	check(g.mode == "walk", "close collection into walk")
	g.action("city_car")
	check(g.mode == "drive" and g.drive.pos == Places.PARK[id], "resume driving at stop")
	check(g.trails.visible and g.nav.ribbon.visible and not walk.driver.visible, "restore scene")


# 通过对话选择一张卡片并立即回读配置，同时阻止重复回答刷收藏数。
func _answer(id: int, answer: int, fresh: bool):
	var previous = life.collected()
	_key(KEY_E)
	check(g.mode == "talk" and life.place == id and life.option == -1, "select local host")
	check(g.hud.touches.is_empty() and not walk.driver.visible, "clear walking touches")
	_key(KEY_1 if answer == 0 else KEY_2)
	var card = Places.card(id, answer)
	check(life.has_card(card) and life.new_card == fresh, "correct postcard variant")
	check(life.collected() == previous + int(fresh), "deduplicate cards")
	var cfg = ConfigFile.new()
	check(
		cfg.load(temp) == OK and cfg.get_value("progress", "postcards", -1) == life.cards,
		"persist answer"
	)
	g.action("city_reply%d" % (1 - answer))
	check(
		life.option == answer and life.collected() == previous + int(fresh), "one answer per visit"
	)


# 两种赛事中均不允许打开手册、切换步行或通过休闲点传送。
func _races():
	for battle in [false, true]:
		g.start_race(0, battle)
		var start = g.drive.pos
		for mode in ["drive", "atlas"]:
			g.switch_mode(mode)
			for key in ["city", "city_exit", "city_visit0", "city_route1", "city_talk", "city_car"]:
				g.action(key)
			check(g.mode == mode and not life.visible, "city disabled in race")
			check(g.drive.pos == start and g.nav.path.is_empty(), "race cannot warp or route")
		g.action("free")
		check(g.mode == "drive" and life.visible and life.cards == 63, "restore city after race")
