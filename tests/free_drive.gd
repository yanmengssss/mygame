extends SceneTree
## 完整场景中的自由驾驶回归，只使用本次进程创建的临时存档。
const GAME = preload("res://game.tscn")
const DT = 1.0 / 60.0
var temp = "user://free-drive-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
var checks := 0
var failures := 0
var g


# 在窗口初始化后启动测试。
func _initialize():
	run.call_deferred()


# 加载主场景并通过固定步长手动推进物理。
func _open():
	g = GAME.instantiate()
	g.save_path = temp
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	g.hud.regions = g.hud.control_rects(Vector2(1280, 720))


# 在两个独立的主场景之间重载存档，再验证各类中断操作。
func run():
	_open()
	_unlock()
	g.free()
	_open()
	check(g.skills.best == 500 and g.paint == g.Coupe.MINT, "reload best score and mint paint")
	check(g.skills.combo == 0 and g.skills.notice_time == 0.0, "no temporary progress saved")
	_transitions()
	g.free()
	if FileAccess.file_exists(temp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	print("Free drive: ", checks, " checks, ", failures, " failed")
	quit(1 if failures else 0)


# 记录每项检查的结果并继续后续流程。
func check(ok: bool, note: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", note)


# 让键盘输入经过 HUD 分发及指令校验。
func _press(code: Key):
	var event = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	g.hud._input(event)


# 用真实触控热区按住一组驾驶按钮。
func _hold(keys: Array):
	g.hud.release_all()
	for i in keys.size():
		var touch = InputEventScreenTouch.new()
		touch.position = g.hud.regions[keys[i]].get_center()
		touch.pressed = true
		touch.index = i
		g.hud._input(touch)


# 让正在运行的游戏推进指定物理帧数。
func _steps(count: int):
	for i in count:
		g._physics_process(DT)


# 使用起点实际车流先触发高速再完成超车，验证正好五百分的解锁边界。
func _unlock():
	var mint = "paint%d" % g.Coupe.MINT
	_press(KEY_P)
	g.action(mint)
	check(g.paint != g.Coupe.MINT and g.hud.garage.paint_focus == g.Coupe.MINT, "mint locked")
	_press(KEY_H)
	check(g.events.horn.cooldown == 0.0, "horn blocked in garage")
	_press(KEY_P)
	# 给前车留出距离，确保达到高速后才超车。
	_steps(108)
	_hold(["gas"])
	_steps(108)
	_press(KEY_H)
	check(g.events.horn.cooldown > 0.0 and g.hud.held("gas"), "H while accelerating")
	_steps(20)
	check(g.events.horn.yielding and g.events.horn.responder != null, "traffic responds")
	# 在海岸第一个右弯轻点方向，沿中线从礼让车辆左侧超过。
	_steps(82)
	_hold(["gas", "right"])
	_steps(7)
	_hold(["gas"])
	for i in 100:
		_steps(1)
		if g.skills.combo >= 2:
			break
	check(g.skills.label == "精准超车" and g.skills.points == 500, "speed then pass for 500")
	check(g.skills.best == 0 and g.skills.remaining > 0.0, "score is provisional")
	var window = g.skills.remaining
	_press(KEY_P)
	g.action(mint)
	check(g.paint != g.Coupe.MINT, "unbanked points do not unlock paint")
	_steps(300)
	check(g.skills.remaining == window and g.hud.touches.is_empty(), "pause freezes chain")
	g.action("guide")
	_press(KEY_ESCAPE)
	check(g.mode == "pause", "guide returns to garage")
	_press(KEY_ESCAPE)
	_press(KEY_M)
	_steps(300)
	check(g.mode == "atlas" and g.skills.remaining == window, "map freezes chain")
	_press(KEY_M)
	_hold(["brake"])
	_steps(100)
	_hold([])
	_steps(140)
	check(g.skills.best == 500 and g.skills.new_record, "500 banked without impact")
	check(g.message.contains("薄荷绿"), "unlock banner")
	var cfg = ConfigFile.new()
	check(
		cfg.load(temp) == OK and cfg.get_value("progress", "skill_best", 0) == 500,
		"new best saved immediately"
	)
	_press(KEY_P)
	g.action(mint)
	check(g.paint == g.Coupe.MINT, "mint selectable after banking")


# 从出生点做一段刹车漂移，为每种中断操作建立真实的待结算连击。
func _start_chain():
	_press(KEY_M)
	g.hud.atlas.select(g.Island.START + Vector2.UP * 12.0, "珊瑚湾")
	g.action("travel")
	_hold(["gas"])
	_steps(120)
	_hold(["brake", "right"])
	_steps(21)
	check(g.skills.remaining > 0.0 and g.skills.label == "弯道漂移", "active drift chain")
	_press(KEY_H)


# 验证复位、地图传送及比赛不会带入连击和车流互动。
func _transitions():
	_start_chain()
	_press(KEY_R)
	check(g.skills.combo == 0 and g.events.horn.cooldown == 0.0, "reset clears interaction")
	_start_chain()
	_press(KEY_M)
	g.hud.atlas.command("poi8", Vector2.ZERO)
	g.action("travel")
	check(g.drive.pos.distance_to(g.Island.LANDMARKS[8][1]) < 25.0, "travel to bridge")
	check(g.skills.remaining == 0.0 and g.events.horn.cooldown == 0.0, "travel clears chain")
	_start_chain()
	_press(KEY_T)
	g.action("race0")
	check(g.events.active() and g.skills.combo == 0, "race cancels unbanked points")
	_press(KEY_H)
	check(g.events.horn.cooldown == 0.0, "no horn in race")
	_hold(["gas"])
	_steps(455)
	check(g.drive.speed > 33.0 and g.skills.combo == 0, "race speed earns no points")
	g.action("free")
	check(g.skills.best == 500 and g.paint == g.Coupe.MINT, "race preserves free drive awards")
