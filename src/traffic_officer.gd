extends "res://src/person.gd"
## 交警面向本地负 Z 方向的来车，由所在路口统一提供灯色和交互状态。
const Uniform = preload("res://src/officer_uniform.gd")
static var _uniform: ArrayMesh
var _last_time := -1.
var _halt := 0.
var _salute := 0.
var _warning := 0.


# 沿用原有市民的骨骼和脚底阴影，仅为当前实例换上交警制服。
func setup(stage):
	create(stage, 3)
	if not _uniform:
		_uniform = Uniform.new().build_uniform()
	var officer := _rig.get_child(0) as MeshInstance3D
	officer.mesh = _uniform
	_rig.scale = Vector3.ONE * 1.035


# 停车时亮掌、放行时横扫指挥棒，收到鸣笛后敬礼，警示时优先举棒。
func direct(time: float, stop: bool, greeting: bool, warning: bool):
	var dt := .5 if _last_time < 0. or time < _last_time else time - _last_time
	_last_time = time
	_halt = move_toward(_halt, 1. if stop or warning else 0., dt * 3.)
	_salute = move_toward(_salute, 1. if greeting and not warning else 0., dt * 4.6)
	_warning = move_toward(_warning, 1. if warning else 0., dt * 5.)
	var halt := smoothstep(.0, 1., _halt)
	var salute := smoothstep(.0, 1., _salute)
	var alert := smoothstep(.0, 1., _warning)
	var sweep := .5 + .5 * sin(time * 3.2)
	var nod := .1 * salute + alert * .045 * sin(time * 9.)
	animate(time, 0., 0.)
	_turn(Shape.HEAD, -nod, (sweep - .5) * .46 * (1. - halt) * (1. - salute), 0.)
	_turn(Shape.BODY, -.065 * alert, -.2 * (1. - halt) * sweep, -.012 * sin(time * 1.8))
	_palm(halt, salute)
	_wand(halt, alert, sweep, time)


# 左掌直立示意停车，致意时屈肘把白手套抬至帽檐外侧。
func _palm(halt: float, salute: float):
	var shoulder := lerpf(lerpf(.15, 1.68, halt), 1.61, salute)
	var elbow := lerpf(lerpf(.32, 2.88, halt), 3.92, salute)
	var side := lerpf(lerpf(-.12, -.65, halt), -.52, salute)
	var reach := lerpf(lerpf(-.71, -.92, halt), .16, salute)
	_arm_pose(Shape.ARM, -shoulder, side, -elbow, reach, lerpf(.67, 1.55, salute))


# 按道路方向引导通行，红灯时收棒，越线时举起指挥棒左右短摆。
func _wand(halt: float, alert: float, sweep: float, time: float):
	var shoulder := lerpf(lerpf(1.27, .19, halt), 1.51, alert)
	var elbow := lerpf(lerpf(1.53, .43, halt), 2.89 + .22 * sin(time * 11.), alert)
	var side := lerpf(1.12 - .93 * sweep, .23, halt)
	var reach := lerpf(1.32 - 1.18 * sweep, .48, halt)
	_arm_pose(Shape.ARM + 3, shoulder, side, elbow, reach, 0.)


# 用胸骨空间里的两段方向反解肘部局部旋转，避免转肩时手腕偏离目标。
func _arm_pose(arm: int, lift: float, yaw: float, bend: float, reach: float, twist: float):
	var upper := Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.BACK, lift)
	var lower := Quaternion(Vector3.UP, reach) * Quaternion(Vector3.BACK, bend)
	_rig.set_bone_pose_rotation(arm, upper)
	_rig.set_bone_pose_rotation(arm + 1, upper.inverse() * lower)
	_turn(arm + 2, 0., twist, 0.)
