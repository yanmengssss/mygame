extends SceneTree
const GAME = preload("res://game.tscn")
const Island = preload("res://src/island.gd")
const Traffic = preload("res://src/traffic.gd")
const DT = 1. / 60.
var checks = 0
var errors = 0
var g
var events
var horn


# 在根窗口初始化完成后创建独立游戏场景。
func _initialize():
	run.call_deferred()


# 记录检查总数和失败项。
func check(ok: bool, label: String):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ", label)


# 用独立存档运行完整的自由驾驶车流及比赛切换流程。
func run():
	g = GAME.instantiate()
	g.save_path = "user://horn-test-%d.cfg" % Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	g.set_process(false)
	events = g.events
	horn = events.horn
	var initial = []
	for data in events.traffic:
		initial.append(data.duplicate())
	_test_yield()
	_test_reply()
	_test_resets()
	_test_audio()
	for delay in [0., 1.8, 2.6, -1.]:
		_test_pass(initial, delay)
	_test_obstacles()
	print("Horn: ", checks, " checks, ", errors, " failed")
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	quit(1 if errors else 0)


# 获取车辆 XZ 平面的实际位置。
func _pos(npc: Node3D) -> Vector2:
	return Vector2(npc.position.x, npc.position.z)


# 验证起跑时即可鸣笛、延迟回应、平顺靠边、冷却和车道归位。
func _test_yield():
	var lead = events.traffic[0]
	var npc = lead[0]
	var road = lead[4]
	var previous = _pos(npc)
	check(horn.in_range and previous.distance_to(Island.START) < 40., "nearby starter")
	g.action("horn")
	check(horn.cooldown > 0. and horn.responder == null and not horn.in_range, "reply delay")
	check(not events.honk(), "cooldown blocks retries")
	var safe = true
	var smooth = true
	var peak = 0.
	for i in roundi(horn.COOLDOWN / DT):
		events._update_traffic(DT)
		var p = _pos(npc)
		var shift = p.distance_to(road.at(lead[1])) - road.width * Traffic.LANE
		peak = maxf(peak, shift)
		safe = safe and g.island.navigable(p) and g.island.hits(p, 1.32) == Vector3.ZERO
		smooth = smooth and p.distance_to(previous) < .31
		previous = p
		if i == 19:
			check(horn.responder == npc and horn.yielding, "same direction yields")
			var frozen = horn.cooldown
			events._update_traffic(0.)
			check(horn.cooldown == frozen and _pos(npc) == p, "stationary refresh")
	check(safe and smooth and peak > 1., "safe smooth shift")
	check(horn.cooldown == 0. and horn.responder == null and not horn.yielding, "reply expires")
	var lane = _pos(npc).distance_to(road.at(lead[1]))
	check(absf(lane - road.width * Traffic.LANE) < .01, "returns to lane")


# 隔离两辆测试车，验证最近目标、逆向问候、后方过滤和空路鸣笛。
func _test_reply():
	var road = g.island.roads[0]
	var saved = events.traffic
	var far = [saved[0][0], 62., 1, 12., road, true]
	var near = [saved[1][0], 44., -1, 12., road, true]
	events.traffic = [far, near]
	events._update_traffic(0.)
	check(horn.in_range and events.honk(), "nearest selected")
	events._update_traffic(.3)
	check(horn.responder == near[0] and not horn.yielding, "oncoming greeting")
	check(horn.displacement(near[0]) == Vector2.ZERO, "oncoming stays in lane")
	horn.reset()
	g.drive.teleport(Island.START, Vector2.DOWN)
	events._update_traffic(0.)
	check(not horn.in_range and events.honk(), "horn without a target")
	events._update_traffic(.35)
	check(horn.responder == null, "no response from behind")
	g.drive.teleport(Island.START, Vector2.UP)
	events.traffic = saved
	horn.reset()
	events._update_traffic(0.)


# 确认切换、复位和发车不会遗留应答或让比赛获得车流互动。
func _test_resets():
	check(horn.in_range and events.honk(), "prompt after refresh")
	events._update_traffic(.3)
	events.respawn()
	check(horn.cooldown == 0. and horn.responder == null, "respawn cancels response")
	g.switch_mode("atlas")
	check(not events.honk(), "blocked outside drive mode")
	g.switch_mode("drive")
	check(horn.in_range and events.honk(), "return from map")
	g.start_race(0)
	check(horn.cooldown == 0. and not horn.in_range and not events.honk(), "race isolation")
	g.action("free")
	check(horn.in_range and events.honk(), "can honk after quitting")


# 在无音频设备的测试环境中也合成两声部，并验证提示音和静音控制。
func _test_audio():
	var audio = preload("res://src/sound.gd").new()
	audio.silent = false
	root.add_child(audio)
	var player = audio.tones.horn
	var reply = audio.tones.reply
	check(player.get_length() > .18 and reply.get_length() > .28, "wave durations")
	check(player.data.decode_s16(846) != 0 and reply.data.decode_s16(846) != 0, "audible samples")
	audio.cue("horn")
	audio.cue("pass")
	check(audio.horn.stream == player and audio.effects.stream == audio.tones.pass, "voices")
	audio.enabled = false
	audio.cue("reply")
	check(audio.horn.stream == player, "mute")
	audio.enabled = true
	audio.cue("reply")
	check(audio.horn.stream == reply, "reply voice")
	audio.free()


# 在起点只按油门，验证有无鸣笛时均可以正常超越首辆车并得分。
func _test_pass(initial: Array, delay: float):
	g.drive.teleport(Island.START, Vector2.UP)
	g.skills.reset()
	horn.reset()
	events.traffic = []
	for data in initial:
		events.traffic.append(data.duplicate())
	events._update_traffic(0.)
	var passed = false
	var yielded = false
	var collided = false
	var t = 0.
	for i in 270:
		if i == roundi(delay / DT):
			check(events.honk(), "honk on approach")
		g.drive.step(DT, g.island, 0., true, false, false)
		events._update_traffic(DT)
		collided = collided or events.last_bump > 0. or g.drive.shock > 0.
		yielded = yielded or horn.yielding
		if g.skills.tick(DT, g) == "gain" and g.skills.label == "精准超车":
			passed = true
			t = i * DT
	var mode = "Honk at %.1fs" % delay if delay >= 0. else "No horn"
	print(mode, ": yielded=", yielded, ", pass at ", snappedf(t, .01), "s")
	check(yielded == (delay >= 0.), "yield on request")
	check(passed and not collided, "starter passed cleanly")


# 模拟车辆即将掉头和街区遮挡，避免强行礼让或隔墙回应。
func _test_obstacles():
	var road = g.island.roads[1]
	var data = [events.traffic[0][0], road.length - 14., 1, 12., road, false]
	events.traffic = [data]
	g.drive.teleport(road.at(road.length - 44.), Vector2.RIGHT)
	horn.reset()
	events._update_traffic(0.)
	check(horn.in_range and events.honk(), "car near road end")
	events._update_traffic(.3)
	check(horn.responder == data[0] and not horn.yielding, "no yield before U-turn")
	var middle = g.drive.pos.lerp(_pos(data[0]), .5)
	g.island.block_rect(Rect2(middle - Vector2.ONE * 4., Vector2.ONE * 8.))
	horn.reset()
	events._update_traffic(0.)
	check(not horn.in_range, "obstructed")
