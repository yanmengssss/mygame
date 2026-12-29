extends RefCounted


# 分发触控按钮与键盘共用的游戏指令。
static func run(g, key: String):
	if key == "":
		return
	if key == "city" or key.begins_with("city_"):
		g.audio.cue("tap")
		g.life.command(key)
		return
	if g.mode in g.life.PAGES and key != "back":
		return
	if key == "strike":
		g.events.arena.strike(g.events)
		return
	if key == "horn":
		if g.mode == "drive" and not g.events.active():
			if g.events.honk():
				g.life.honked = true
		return
	_general(g, key)


# 处理行车工具、地图、设置和比赛菜单的通用动作。
static func _general(g, key: String):
	g.audio.cue("tap")
	match key:
		"back":
			g.back()
		"camera":
			g.camera_mode = (g.camera_mode + 1) % 3
			g.reset_view()
			g.banner(["追尾视角", "广角视角", "车头视角"][g.camera_mode])
		"reset":
			if (
				g.events.countdown > 0.
				or (g.events.competitive and g.events.arena.respawn_left > 0.)
			):
				return
			g.skills.reset()
			g.impact_fx.reset()
			g.events.respawn()
			g.reset_view()
			if not g.events.competitive:
				g.banner("返回检查点  +3 秒" if g.events.active() else "已返回公路")
		"competition", "trial":
			if g.mode == "choose":
				g.hud.competition = key == "competition"
		"choose", "pause", "guide", "credits", "drive", "atlas", "photo":
			g.switch_mode(key)
		"sky":
			g.warm = not g.warm
			g.stage.lighting(g.warm)
			g.save_game()
		"quality":
			g.high_quality = not g.high_quality
			g._quality()
			g.save_game()
		"shutter":
			g.show_camera_bar = not g.show_camera_bar
		"haptics":
			g.haptics = not g.haptics
			g.save_game()
		"audio":
			g.audio.enabled = not g.audio.enabled
			g.save_game()
		"assist":
			g.drive.assistance = not g.drive.assistance
			g.save_game()
		"calibrate":
			g.steering.calibrate(g)
		"steering":
			g.steering.select_next(g)
			g.save_game()
		"free":
			g.drive.teleport(g.drive.pos, g.drive.forward())
			g.impact_fx.reset()
			g.events.stop()
			g.switch_mode("drive")
			g.banner("自由驾驶")
		"quit":
			g.save_game()
			g.get_tree().quit()
		"retry":
			g.start_race(g.events.route_id, g.events.competitive)
		"cancel_nav":
			g.nav.stop()
			g.switch_mode("drive")
			g.banner("已结束导航")
		"go_nav":
			g.nav.begin(g.drive.pos, g.hud.atlas.pin, g.hud.atlas.title)
			g.switch_mode("drive")
			g.banner("正在导航 · " + g.nav.caption)
		"travel":
			if g.events.active():
				return
			g.skills.reset()
			g.impact_fx.reset()
			g.events.horn.reset()
			var target = g.island.nearest(g.hud.atlas.pin, true)
			g.nav.stop()
			var q = target.p - target.dir * 12.
			if not g.island.navigable(q) or g.island.hits(q, 1.85) != Vector3.ZERO:
				q = target.p
			var anchor = g.island.nearest(q, true)
			g.drive.teleport(anchor.p, target.dir)
			g.switch_mode("drive")
			g.intro = false
			if g.hud.atlas.title == "溪涧瀑布":
				g.orbit = -.48 - g.drive.yaw
				g.orbit_time = 3.6
				g.camera_update(.016, true)
			g.banner("已抵达 · " + g.hud.atlas.title)
		_:
			if key.begins_with("race"):
				g.start_race(int(key.right(1)), g.hud.competition)
			if key.begins_with("paint"):
				var i = int(key.substr(5))
				if i < 0 or i >= g.Coupe.PAINT.size():
					return
				g.hud.garage.paint_focus = i
				if g.Profile.paint_available(g, i):
					g.paint = i
					g.car.repaint(g.paint)
					g.save_game()
	g.hud.queue_redraw()


# 汇合体感、触控与键盘驾驶指令，破甲时仍允许转向和制动。
static func drive_step(g, dt: float):
	if g.events.competitive and g.events.arena.respawn_left > 0.:
		g.drive.step(dt, g.island, 0., false, false, false)
		return
	var axis = g.steering.axis(g.hud)
	var gas = g.hud.held("gas") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake = (
		g.hud.held("brake")
		or Input.is_key_pressed(KEY_S)
		or Input.is_key_pressed(KEY_DOWN)
		or Input.is_key_pressed(KEY_SPACE)
	)
	var boost = g.hud.held("boost") or Input.is_key_pressed(KEY_SHIFT)
	if g.events.competitive and g.events.arena.stun > 0.:
		gas = false
		boost = false
	g.drive.step(dt, g.island, axis, gas, brake, boost)


# 将桌面快捷键映射到当前可用的游戏动作。
static func keyboard(g, key):
	if g.mode in g.life.PAGES:
		match key:
			KEY_ESCAPE, KEY_P:
				g.back()
			KEY_E:
				g.action("city_talk")
			KEY_F:
				g.action("city_car")
			KEY_H:
				g.action("city_wave")
			KEY_M:
				g.action("city")
			KEY_1, KEY_2:
				g.action("city_reply0" if key == KEY_1 else "city_reply1")
		return
	match key:
		KEY_F:
			if g.mode == "drive" and absf(g.drive.speed) < .6:
				g.action("city")
		KEY_ESCAPE, KEY_P:
			g.back()
		KEY_H:
			g.action("strike" if g.events.competitive else "horn")
		KEY_R:
			if g.mode == "drive":
				g.action("reset")
		KEY_C:
			if g.mode == "drive":
				g.action("camera")
		KEY_M:
			if g.mode == "atlas":
				g.action("drive")
			elif g.mode == "drive":
				g.action("atlas")
		KEY_T:
			if g.mode == "drive" and not g.events.active():
				g.action("choose")
