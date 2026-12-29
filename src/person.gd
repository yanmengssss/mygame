extends Node3D
## 每个行人独立控制骨骼姿态，同款人物共享一份网格。
const Shape = preload("res://src/person_mesh.gd")
const Costume = preload("res://src/person_costume.gd")
const Portrait = preload("res://src/person_face.gd")
static var _models := {}
static var _shade: ArrayMesh
static var _shade_ink: StandardMaterial3D
var _rig := Skeleton3D.new()
var _offset := 0.


# 绑定身体和接触阴影，以脚底为局部原点并朝向本地负 Z 轴。
func create(stage, style: int):
	var id = posmod(style, 16)
	if not _models.has(id):
		var b = Shape.new()
		var clothes = Costume.new()
		clothes.draw(b, id)
		Portrait.new().draw(b, id, clothes.skin, clothes.accent)
		_models[id] = b.bake()
	_offset = id * 1.932
	add_child(_rig)
	for i in Shape.JOINTS.size():
		_rig.add_bone("Joint%d" % i)
		var rest = Shape.JOINTS[i]
		var parent = Shape.PARENTS[i]
		if parent >= 0:
			rest -= Shape.JOINTS[parent]
			_rig.set_bone_parent(i, parent)
		_rig.set_bone_rest(i, Transform3D(Basis.IDENTITY, rest))
	_rig.reset_bone_poses()
	var model = MeshInstance3D.new()
	model.mesh = _models[id]
	model.skin = _rig.create_skin_from_rest_transforms()
	model.skeleton = NodePath("..")
	model.material_override = stage.props.finish
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	_rig.add_child(model)
	var height = [0.962, 1.013, 1.033, 1.][id] if id < 4 else .936 + (id * 7 % 11) * .011
	var width = 1. if id < 4 else .921 + (id * 5 % 7) * .038
	_rig.scale = Vector3(width, height, width)
	_contact_shadow()
	animate(0., 0., 0.)


# 用内深外浅的顶点透明度在低画质下保留人物与地面的接触感。
func _contact_shadow():
	var shadow = MeshInstance3D.new()
	if not _shade:
		var b = Shape.new()
		var center = Vector3(0, .015, 0)
		var u = Vector3(.39, 0, 0)
		var ink = Color(.04, .054, .085, .53)
		for i in 14:
			var t = TAU * (i + 1) / 14.
			var v = Vector3(.39 * cos(t), 0, .295 * sin(t))
			b.gradient_tri(center, center + u, center + v, ink, Color(ink, 0.), Color(ink, 0.))
			u = v
		_shade_ink = StandardMaterial3D.new()
		_shade_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shade_ink.vertex_color_use_as_albedo = true
		_shade_ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shade_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shade = b.bake()
	shadow.mesh = _shade
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.material_override = _shade_ink
	add_child(shadow)


# 用自然摆臂、屈膝、踝部回摆和呼吸表现步行、驻足及挥手。
func animate(time: float, stride: float, wave: float):
	var walk = clampf(stride, 0., 1.)
	var hello = clampf(wave, 0., 1.)
	var phase = time * 5.82 + _offset
	var breath = sin(time * 2.1 + _offset)
	var sway = sin(phase)
	var hips = Shape.JOINTS[Shape.HIP]
	hips.y -= .004 + .049 * sway * sway * walk * walk
	hips.x += (.014 * sway * walk) + .007 * breath * (1. - walk)
	_rig.set_bone_pose_position(Shape.HIP, hips)
	_turn(Shape.BODY, -.047 * walk, .105 * sway * walk, -.019 * breath)
	_turn(Shape.HEAD, .043 * walk + .021 * breath, .115 * sin(time * .86 + _offset), -.078 * hello)
	for side in 2:
		var sign_dir = 1. if side else -1.
		var swing = sign_dir * sway * walk
		var thigh = Shape.LEG + 3 * side
		var knee = .077 + walk * .62 * pow(maxf(0., sign_dir * cos(phase)), 2.)
		var angle = swing * .415 + .51 * knee
		_turn(thigh, angle, 0., .014 * sign_dir)
		_turn(thigh + 1, -knee, 0., 0.)
		_turn(thigh + 2, knee - angle + swing * .145, -.05 * sign_dir, 0.)
		var arm = Shape.ARM + 3 * side
		var raised = hello if side else 0.
		var lift = .084 + .016 * breath + raised * 1.805
		_turn(arm, -.072 - swing * .38, 0., lift * sign_dir)
		_turn(arm + 1, .182 + walk * .15, 0., raised * (1.03 + .38 * sin(time * 10.4)))
		_turn(arm + 2, .05, raised * 1.46, raised * .21 * sin(time * 10.4 + .7))


# 按照父骨骼局部坐标更新旋转，保持身体各段的长度与连接关系。
func _turn(bone: int, x: float, y: float, z: float):
	_rig.set_bone_pose_rotation(bone, Quaternion.from_euler(Vector3(x, y, z)))
