extends RefCounted
## 只读取横屏坐标系的重力横向分量，屏幕右侧朝下时传入正 X。
const DEAD_ZONE = 2.5
const FULL_LOCK = 25.0
const START_TIME = 1.0 / 15.0
const LOST_TIME = .35
const HOLD_TIME = .20
const EPSILON = .00001

var available := false
var axis := 0.
var _center := 0.
var _valid_time := 0.
var _lost_time := 0.
var _angle := 0.
var _candidate := 0.
var _jump_time := 0.
var _hold_time := 0.
var _anchor := 0.
var _mean := 0.


# 清除上次驾驶残留的转向和信号状态，保留本次运行中玩家手动设定的中位。
func reset():
	available = false
	axis = 0.
	_valid_time = 0.
	_lost_time = 0.
	_angle = 0.
	_jump_time = 0.
	_hold_time = 0.


# 仅在手机稳定且握姿留有双向转弯空间时采用近期平均倾角。
func calibrate() -> bool:
	if not available or _hold_time + EPSILON < HOLD_TIME or absf(_mean) > 30.:
		return false
	_center = _mean
	axis = 0.
	return true


# 采样加速度计并返回归一化转向量，持续过弯时保持固定中位。
func sample(dt: float, accelerometer: Vector3) -> float:
	if dt <= 0. or not is_finite(dt):
		return axis
	var magnitude = accelerometer.length()
	if not is_finite(magnitude) or magnitude < 7.5 or magnitude > 12.1:
		_jump_time = 0.
		return _missing(dt)
	var degrees = rad_to_deg(asin(clampf(accelerometer.x / magnitude, -1., 1.)))
	if not _accept_angle(degrees, dt):
		return _missing(dt)
	_lost_time = 0.
	_jump_time = 0.
	_angle = degrees
	_track_hold(dt)
	_valid_time = minf(START_TIME, _valid_time + dt)
	available = _valid_time + EPSILON >= START_TIME
	if available:
		_steer(dt)
	return axis


# 突然的大幅偏转须由同方向的后续样本确认，防止左右交替的猛晃累积成转弯。
func _accept_angle(degrees: float, dt: float) -> bool:
	if _valid_time == 0. or absf(degrees - _angle) <= 14.:
		return true
	if absf(degrees - _candidate) > 12.:
		_jump_time = 0.
	_candidate = degrees
	if _jump_time + EPSILON >= .032:
		return true
	_jump_time += dt
	return false


# 短暂丢帧时先维持方向再逐渐回正，持续无读数才切换为不可用。
func _missing(dt: float) -> float:
	_hold_time = 0.
	if not available:
		_valid_time = 0.
	_lost_time += dt
	if _lost_time + EPSILON >= LOST_TIME:
		reset()
	elif _lost_time > .05:
		axis = move_toward(axis, 0., dt * 6.)
	return axis


# 限制校准窗口内的总偏移，避免把缓慢转动误判为稳定握持。
func _track_hold(dt: float):
	if _hold_time <= 0. or absf(_angle - _anchor) > 1.5:
		_anchor = _angle
		_mean = _angle
		_hold_time = 0.
	_hold_time = minf(HOLD_TIME, _hold_time + dt)
	_mean = lerpf(_mean, _angle, minf(1., dt / _hold_time))


# 死区外线性增大转向并按秒平滑，回正稍快以减少连续弯的拖尾。
func _steer(dt: float):
	var delta = _angle - _center
	var scale = clampf((absf(delta) - DEAD_ZONE) / (FULL_LOCK - DEAD_ZONE), 0., 1.)
	var target = signf(delta) * scale
	var response = .037 if target == 0. else .060
	axis = lerpf(axis, target, 1. - exp(-dt / response))
	if absf(axis - target) < .008:
		axis = target
