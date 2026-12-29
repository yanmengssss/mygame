extends RefCounted
## Blender props are grouped by mesh and cell for frustum culling and instanced drawing.
const MODELS = {
	"ledge": preload("res://assets/world/Gneiss.glb"),
	"rock": preload("res://assets/world/Schist.glb"),
	"ridge": preload("res://assets/world/Ridge.glb"),
	"yacht": preload("res://assets/world/Sirocco.glb"),
	"tower": preload("res://assets/world/Belvedere.glb"),
	"medal": preload("res://assets/world/Voltage.glb"),
	"cafe": preload("res://assets/world/Bistro.glb"),
	"bench": preload("res://assets/world/BelvedereBench.glb"),
	"planter": preload("res://assets/world/Vaso.glb"),
	"parasol": preload("res://assets/world/Parasol.glb"),
	"light": preload("res://assets/world/Promenade.glb")
}
var meshes = {}
var positions = {}
var finish: ShaderMaterial


func mesh(label: String) -> Mesh:
	if not meshes.has(label):
		var s = MODELS[label].instantiate()
		var children = s.find_children("*", "MeshInstance3D", true, false)
		assert(children.size() == 1)
		meshes[label] = children[0].mesh
		s.free()
	return meshes[label]


func put(label: String, pos: Vector3, dims: Vector3, yaw: float = 0.):
	if not positions.has(label):
		positions[label] = {}
	var cell_size = 114. if label in ["cafe", "planter", "bench", "light"] else 266.
	var section = Vector2i((Vector2(pos.x, pos.z) / cell_size).floor())
	if not positions[label].has(section):
		positions[label][section] = []
	var basis = Basis(Vector3.UP, yaw) * Basis.from_scale(dims)
	positions[label][section].append(Transform3D(basis, pos))


func build(world):
	finish = world.make_material(7)
	var rock = ShaderMaterial.new()
	rock.shader = preload("res://src/detail.gdshader")
	rock.set_shader_parameter("style", 4)
	rock.set_shader_parameter("albedo", preload("res://assets/materials/rock_face_03.jpg"))
	rock.set_shader_parameter("city_shadows", world.shadow_map)
	var alpine = rock.duplicate()
	alpine.set_shader_parameter("style", 6)
	world.materials.append_array([rock, alpine])
	for label in positions:
		for cell in positions[label].values():
			var multi = MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = mesh(label)
			multi.instance_count = cell.size()
			for index in cell.size():
				multi.set_instance_transform(index, cell[index])
			var node = MultiMeshInstance3D.new()
			node.multimesh = multi
			node.name = label.capitalize()
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			if label == "rock" or label == "ledge":
				node.material_override = rock
				node.visibility_range_end = 537.
			elif label == "ridge":
				node.material_override = alpine
				node.visibility_range_end = 1380.
			else:
				node.material_override = finish
				node.visibility_range_end = 820. if label in ["tower", "yacht"] else 152.
			world.add_child(node)
	positions.clear()
