extends Node3D
const PLAYER = preload("res://assets/vehicles/Mistral.glb")
const TRAFFIC = [
	preload("res://assets/vehicles/MistralTraffic.glb"),
	preload("res://assets/vehicles/Volta.glb"),
	preload("res://assets/vehicles/Tide.glb")
]
const STREET_PAINT = [
	Color("8a99ab"),
	Color("2b6c86"),
	Color("c74233"),
	Color("edf3f6"),
	Color("514872"),
	Color("446359"),
	Color("e2bf75")
]
const COATS = [
	"Lacquer",
	"Carbon",
	"Alloy",
	"Glass",
	"Rubber",
	"Mesh",
	"Lens",
	"Ribbon",
	"Matrix",
	"Caliper",
	"Jet"
]
const PAINT = [Color("ffad09"), Color("00cee0"), Color("fb233d"), Color("e7effd"), Color("a068f7")]
var shell: Node3D
var wheels = []
var flames: MeshInstance3D
var body: MeshInstance3D
var wheel_angle = 0.0
var bodywork: ShaderMaterial
var lights: ShaderMaterial
var contact: ShaderMaterial
var simple = false


func create(stage, paint: int, npc: bool = false, role: String = "player", model: int = 0):
	simple = npc
	shell = (TRAFFIC[model] if simple else PLAYER).instantiate()
	add_child(shell)
	for part in shell.find_children("*", "MeshInstance3D", true, false):
		if part.name.begins_with("Wheel_"):
			part.reparent(self, false)
			wheels.append(part)
		elif part.name == &"Afterburner":
			flames = part
			flames.visible = false
		elif simple or part.name == &"Monocoque":
			body = part
		part.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if part == flames
			else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		)
		for index in part.mesh.get_surface_count():
			var label = part.mesh.surface_get_material(index).resource_name
			var key = label + (str(paint) if label == "Lacquer" else "") if simple else role + label
			if not stage.coats.has(key):
				var m = ShaderMaterial.new()
				m.shader = preload("res://src/gloss.gdshader")
				m.set_shader_parameter("finish", COATS.find(label))
				m.set_shader_parameter("panorama", preload("res://assets/art/peaks.png"))
				m.set_shader_parameter("city_shadows", stage.shadow_map)
				m.set_shader_parameter("traffic", simple)
				m.set_shader_parameter("realtime", stage.dynamic_shadows)
				m.set_shader_parameter("sunset", stage.sunset)
				stage.coats[key] = m
				stage.materials.append(m)
			var coat = stage.coats[key]
			part.set_surface_override_material(index, coat)
			if label == "Lacquer":
				bodywork = coat
			elif label == "Ribbon":
				lights = coat
	repaint(paint)
	if not simple:
		var plate = Label3D.new()
		plate.font = preload("res://assets/Hud.ttf")
		plate.pixel_size = .00171
		plate.font_size = 66
		plate.outline_size = 0
		plate.modulate = Color("fff4d8")
		plate.text = "R U S H" if role == "player" else "A P E X"
		plate.position = Vector3(0, .504, 2.338)
		shell.add_child(plate)
	var shadow = MeshInstance3D.new()
	shadow.mesh = PlaneMesh.new()
	shadow.mesh.size = Vector2(3.64, 6.44)
	shadow.position.y = .027
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact = ShaderMaterial.new()
	contact.shader = preload("res://src/contact.gdshader")
	shadow.material_override = contact
	add_child(shadow)


func repaint(index: int):
	bodywork.set_shader_parameter("tint", STREET_PAINT[index] if simple else PAINT[index])


func animate(dt: float, speed: float, steer: float, braking: bool, boosting: bool):
	wheel_angle = fposmod(wheel_angle - dt * speed / .37, TAU)
	for wheel in wheels:
		wheel.rotation = Vector3(wheel_angle, -steer * .38 if wheel.position.z < 0 else .0, 0)
	shell.rotation.z = lerpf(shell.rotation.z, steer * minf(absf(speed) / 32, 1.0) * .034, dt * 9.0)
	shell.rotation.x = lerpf(
		shell.rotation.x, -.021 if braking else (.011 if boosting else 0.0), dt * 8
	)
	flames.visible = boosting
	lights.set_shader_parameter("braking", braking)
	contact.set_shader_parameter("braking", braking)
	contact.set_shader_parameter("thrust", boosting)
	if boosting:
		flames.scale.z = 1.0 + .19 * sin(Time.get_ticks_msec() * .035)
