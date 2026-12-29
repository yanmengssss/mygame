extends RefCounted

const SIGNAL_GRACE = .55
var mobile := OS.get_name() in ["Android", "iOS"]
var prefer_tilt := true
var tilt = preload("res://src/tilt_steering.gd").new()
var calibration_note := ""
var _missing_time := 0.


# 在开机等待首个读数时也采用踏板布局，避免方向键短暂闪现。
func active() -> bool:
	return mobile and prefer_tilt and _missing_time < SIGNAL_GRACE


# 暂停时继续检测握姿，信号持续失效或恢复时同步切换输入和画面。
func update(g, dt: float):
	if not mobile or not prefer_tilt:
		return
	var was_active = active()
	tilt.sample(dt, Input.get_accelerometer())
	_missing_time = 0. if tilt.available else minf(SIGNAL_GRACE, _missing_time + dt)
	if active() != was_active:
		_refresh(g)
		if g.mode == "drive":
			g.banner("已恢复体感转向" if active() else "未检测到体感，已启用方向键")


# 优先响应明确的按键输入，其余时间按手机横向倾角转弯。
func axis(hud) -> float:
	var right = Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)
	var left = Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A)
	if active() and not (left or right):
		return tilt.axis
	return float(right or hud.held("right")) - float(left or hud.held("left"))


# 显示用户选择的转向方式及传感器失效时的回退状态。
func label(g) -> String:
	if mobile and prefer_tilt:
		return "体感转向" if active() else "体感不可用"
	return "左右分开" if g.split_steering else "左侧并排"


# 手机依次切换体感和两套按键布局，桌面仍在两套按键布局间切换。
func select_next(g):
	if mobile and prefer_tilt:
		prefer_tilt = false
		g.split_steering = true
	elif mobile and not g.split_steering:
		prefer_tilt = true
		tilt.reset()
		_missing_time = 0.
	else:
		g.split_steering = not g.split_steering
	_refresh(g)


# 清空旧布局中的手势并立刻替换驾驶热区。
func _refresh(g):
	calibration_note = ""
	g.hud.release_all()
	if g.mode == "drive":
		g.hud.regions = g.hud.control_rects(g.hud.size)
	g.hud.queue_redraw()


# 暂停时用玩家握稳的角度设定本次游戏的直行中位。
func calibrate(g):
	if g.mode == "pause" and active():
		calibration_note = "已设为直行角度" if tilt.calibrate() else "请放平并握稳后重试"
