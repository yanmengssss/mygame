extends SceneTree
## 用真实路网和可复现的单独障碍测试车身碰撞，不读写存档。
const Drive = preload("res://src/drive.gd")
const Island = preload("res://src/island.gd")
const DT = 1.0 / 60.0
const START = Island.CROSS
var checks := 0
var errors := 0
var island = Island.new()
var car = Drive.new()


# 测试正撞、侧撞、墙角、静态护栏、圆形障碍与岸线。
func _initialize():
	car.assistance = false
	_front()
	_sides()
	_corners()
	_rails()
	_trees()
	_water()
	print("Collision: ", checks, " checks, ", errors, " failed")
	quit(1 if errors else 0)


# 汇总错误，不因一次检测失败跳过后续场景。
func check(ok: bool, label: String):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ", label)


# 将测试车放回开阔的十字路口，指定初速及朝向。
func _start(direction: Vector2, speed: float):
	car.teleport(START, direction)
	car.speed = speed


# 沿既有驾驶物理推进至出现冲击或达到最大帧数。
func _hit(frames: int = 20):
	for i in frames:
		car.step(DT, island, 0.0, false, false, false)
		if car.impact_speed > 0.0:
			return


# 验证高速正撞薄墙时不穿透、明显反弹且能倒车脱困。
func _front():
	var edge = START.x + 4.0
	island.block_rect(Rect2(edge, START.y - 12.0, .04, 24.0))
	_start(Vector2.RIGHT, Drive.NITRO_TOP)
	car.step(.125, island, 0.0, false, false, false)
	check(car.impact_kind == "wall" and car.impact_speed > 60.0, "high speed wall impact")
	check(car.impact_normal.is_equal_approx(Vector2.LEFT), "outward normal")
	check(absf(car.impact_point.x - edge) < .01, "impact on wall face")
	check(car.previous_pos == START and car.previous_yaw == car.yaw, "pre-impact pose")
	check(car.speed == 0.0 and car.shock > .9, "stops forward motion")
	var hit_pos = car.pos
	for i in 10:
		car.step(DT, island, 0.0, false, false, false)
	check(car.pos.x < hit_pos.x - .9, "moves away from wall on rebound")
	check(car.impact_speed == 0.0 and car.impact_kind.is_empty(), "no repeated impact signal")
	var closest = 0.0
	for i in 130:
		car.step(DT, island, 0.0, true, false, false)
		closest = maxf(closest, car.pos.x + Drive.HALF_AXIS + Drive.BODY_RADIUS)
	check(closest <= edge + .01, "sustained throttle cannot push through wall")
	check(absf(car.yaw - PI / 2.0) < .01, "no spin when pushing straight ahead")
	for i in 70:
		car.step(DT, island, 0.0, false, true, false)
	check(car.speed < -4.0 and car.pos.x < edge - 4.0, "reverse releases nose from wall")
	_start(Vector2.LEFT, -12.0)
	_hit()
	check(car.impact_normal.x < -.99 and car.speed >= -.1, "reverse collision stops rear")
	car.teleport(START, Vector2.UP)
	check(car.previous_pos == START and car.impact_speed == 0.0, "teleport clears impact")
	check(car.contact.recoil == Vector2.ZERO and car.contact.spin == 0.0, "teleport clears recoil")
	island.walls.clear()


# 对比轻擦和斜撞，检查法向弹离、切向减速和偏心转矩。
func _sides():
	island.block_rect(Rect2(START + Vector2(-5.0, 2.0), Vector2(100.0, 7.0)))
	_start(Vector2.RIGHT.rotated(.1), 48.0)
	_hit()
	check(car.impact_kind == "wall" and car.speed > 37.0, "glance retains most speed")
	var glance = car.speed
	_start(Vector2.RIGHT.rotated(.37), 48.0)
	var approach = car.yaw
	_hit()
	check(car.impact_speed > 15.0 and car.speed < glance - 10.0, "oblique impact slows more")
	check(car.speed > 12.0 and car.yaw == approach, "no instant wall alignment")
	var p = car.pos
	for i in 8:
		car.step(DT, island, 0.0, false, false, false)
	check(car.pos.y < p.y - .2 and car.pos.x > p.x + 1.0, "side impact throws vehicle away")
	check(car.yaw < approach - .05, "off-center impulse rotates vehicle")
	island.walls.clear()


# 检查贴车侧的窄墙角、墙内探针和双墙夹角。
func _corners():
	var box = Rect2(START + Vector2(.58, 1.04), Vector2(.13, 4.0))
	island.block_rect(box)
	_start(Vector2.RIGHT, 0.0)
	car.step(DT, island, 0.0, false, false, false)
	check(car.pos.y <= box.position.y - Drive.BODY_RADIUS, "corner meets middle of chassis")
	var h = island.hits(box.get_center(), 1.0)
	check(absf(h.x) > .99 and h.y > 1.0, "inside wall uses nearest face")
	island.walls.clear()
	island.block_rect(Rect2(START + Vector2(4, -5), Vector2(4, 12)))
	island.block_rect(Rect2(START + Vector2(-5, 4), Vector2(12, 4)))
	_start(Vector2.ONE.normalized(), 52.0)
	var clear = true
	for i in 90:
		car.step(DT, island, 0.0, true, false, false)
		var tip = car.pos + car.forward() * Drive.HALF_AXIS
		clear = clear and island.hits(tip, Drive.BODY_RADIUS - .01) == Vector3.ZERO
	check(clear, "corner remains separated from both walls")
	for i in 90:
		car.step(DT, island, 0.0, false, true, false)
	check(car.speed < -3.0 and car.pos.distance_to(START) > 2.0, "reverse out of corner")
	island.walls.clear()


# 测试长护栏跨网格、车流外推和沿接缝平行行驶。
func _rails():
	var point = START + Vector2(6.0, 0.0)
	island.block_rail(point + Vector2.UP * 45.0, point + Vector2.DOWN * 5.0)
	_start(Vector2.RIGHT, 68.0)
	car.step(.15, island, 0.0, false, false, false)
	check(car.impact_kind == "rail" and car.pos.x < point.x - 2.39, "solid rail at speed")
	check(island.hits(point, .1) != Vector3.ZERO, "continuous rail visible to probes")
	_start(Vector2.DOWN, 0.0)
	car.slide_external(island, Vector2.RIGHT * 15.0)
	check(car.pos.x <= point.x - Drive.BODY_RADIUS, "NPC cannot push player through guardrail")
	island.rails.clear()
	for i in 35:
		var a = START + Vector2(i * 3.0, 1.27)
		island.block_rail(a, a + Vector2.RIGHT * 3.0)
	_start(Vector2.RIGHT, 48.0)
	for i in 100:
		car.step(DT, island, 0.0, true, false, false)
	check(car.pos.x > START.x + 75.0 and car.shock == 0.0, "parallel path clears all seams")
	island.rails.clear()


# 细树干不会从车头穿入，也不会漏过旧式接触点之间的车侧。
func _trees():
	island.block(START + Vector2.RIGHT * 6.0, .18)
	_start(Vector2.RIGHT, 68.0)
	car.step(.15, island, 0.0, false, false, false)
	check(car.impact_kind == "tree" and car.speed == 0.0, "thin trunk stops boost")
	check(car.pos.x < START.x + 3.5, "no trunk penetration")
	island.obstacles.clear()
	island.block(START + Vector2(.65, 1.19), .15)
	_start(Vector2.RIGHT, 0.0)
	car.step(DT, island, 0.0, false, false, false)
	check(car.pos.y <= START.y - .045, "trunk between wheel centers")
	island.obstacles.clear()


# 从海滩与湖边冲向水面，检查车头约束，并确保桥面可通行。
func _water():
	for start in [Vector2(-351, 43), Vector2(627, -99)]:
		car.teleport(start, Vector2.LEFT if start.x < 0.0 else Vector2.RIGHT)
		car.speed = 42.0
		_hit(150)
		check(car.impact_kind == "shore", "bank impact at " + str(start))
		var tip = car.pos + car.forward() * Drive.HALF_AXIS
		check(island.navigable(tip) and island.navigable(car.pos), "chassis remains on land")
		check(car.forward().dot(car.impact_normal) < -.5, "bank pushes inland")
	car.teleport(Vector2(950, 473), Vector2.RIGHT)
	for i in 440:
		car.step(DT, island, 0.0, true, false, false)
	check(car.pos.x > 1170.0, "bridge deck crosses bank")
