extends RefCounted
const Island = preload("res://src/island.gd")
const Coupe = preload("res://src/coupe.gd")


# 兼容载入旧存档里的驾驶位置、设置和成绩。
static func read(g):
	var cfg = ConfigFile.new()
	if cfg.load(g.save_path) != OK:
		return
	g.life.cards = int(cfg.get_value("progress", "postcards", 0)) & 63
	g.patrol.courtesy = maxi(0, int(cfg.get_value("progress", "courtesy", 0)))
	g.skills.best = maxi(0, int(cfg.get_value("progress", "skill_best", 0)))
	g.events.found = int(cfg.get_value("progress", "emblems", 0))
	for i in g.events.best.size():
		g.events.best[i] = float(cfg.get_value("race", str(i), .0))
		var rank = int(cfg.get_value("competition", str(i), 0))
		g.events.arena.best[i] = rank if rank in range(1, g.events.arena.FIELD_SIZE + 1) else 0
	g.events.arena.wins = maxi(0, int(cfg.get_value("competition", "wins", 0)))
	g.drive.assistance = cfg.get_value("options", "assist", true)
	g.paint = clampi(int(cfg.get_value("options", "color", 0)), 0, Coupe.PAINT.size() - 1)
	if not paint_available(g, g.paint):
		g.paint = 0
	g.camera_mode = clampi(int(cfg.get_value("options", "cam", 0)), 0, 2)
	g.haptics = cfg.get_value("options", "haptics", true)
	g.audio.enabled = cfg.get_value("options", "audio", true)
	g.warm = cfg.get_value("options", "sunset", false)
	g.high_quality = cfg.get_value("options", "quality", false)
	g.split_steering = cfg.get_value("options", "split_steering", true)
	g.steering.prefer_tilt = cfg.get_value("options", "tilt_steering", true)
	g.drive.odometer = cfg.get_value("trip", "meters", .0)
	g.intro = g.drive.odometer < 5. or not cfg.has_section_key("options", "split_steering")
	if g.steering.mobile and not cfg.has_section_key("options", "tilt_steering"):
		g.intro = true
	var q = cfg.get_value("trip", "position", Island.START)
	if q is Vector2 and Island.BOUNDS.has_point(q) and g.island.navigable(q):
		var angle = cfg.get_value("trip", "yaw", .0)
		g.drive.teleport(q, Vector2(sin(angle), -cos(angle)))


# 保存最高分和偏好，比赛期间保留上一次自由驾驶位置。
static func write(g):
	if not g.live:
		return
	var cfg = ConfigFile.new()
	cfg.load(g.save_path)
	cfg.set_value("progress", "postcards", g.life.cards)
	cfg.set_value("progress", "courtesy", g.patrol.courtesy)
	cfg.set_value("progress", "emblems", g.events.found)
	cfg.set_value("progress", "skill_best", g.skills.best)
	cfg.set_value("options", "assist", g.drive.assistance)
	cfg.set_value("options", "color", g.paint)
	cfg.set_value("options", "sunset", g.warm)
	cfg.set_value("options", "quality", g.high_quality)
	cfg.set_value("options", "split_steering", g.split_steering)
	if g.steering.mobile:
		cfg.set_value("options", "tilt_steering", g.steering.prefer_tilt)
	cfg.set_value("options", "cam", g.camera_mode)
	cfg.set_value("options", "audio", g.audio.enabled)
	cfg.set_value("options", "haptics", g.haptics)
	cfg.set_value("trip", "meters", g.drive.odometer)
	if not g.events.active():
		cfg.set_value("trip", "position", g.drive.pos)
		cfg.set_value("trip", "yaw", g.drive.yaw)
	for i in g.events.best.size():
		cfg.set_value("race", str(i), g.events.best[i])
		cfg.set_value("competition", str(i), g.events.arena.best[i])
	cfg.set_value("competition", "wins", g.events.arena.wins)
	cfg.save(g.save_path)


# 保留原有车漆序号，按徽章、技巧和竞技胜场解锁奖励。
static func paint_available(g, index: int) -> bool:
	if index == Coupe.PURPLE:
		var all_found = (1 << Island.BEACON_ORDER.size()) - 1
		return (g.events.found & all_found) == all_found
	if index == Coupe.MINT:
		return g.skills.best >= Coupe.MINT_SCORE
	if index == Coupe.OBSIDIAN:
		return g.events.arena.wins > 0
	return index >= 0 and index < Coupe.PAINT.size()
