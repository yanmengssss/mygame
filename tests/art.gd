extends SceneTree
## Guard against a GLB re-export breaking mesh bindings or shared materials.
const GAME = preload("res://game.tscn")
const Coupe = preload("res://src/coupe.gd")
const Props = preload("res://src/props.gd")
var checks = 0
var failures = 0


func _initialize():
	run.call_deferred()


func check(ok: bool, message: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("ART: ", message)


func vehicle(c):
	check(c.body != null and c.body.mesh != null, "body missing")
	check(c.lights != null and c.bodywork != null, "unbound material")
	for part in c.find_children("*", "MeshInstance3D", true, false):
		if part.mesh is PlaneMesh:
			continue
		for i in part.mesh.get_surface_count():
			var label = part.mesh.surface_get_material(i).resource_name
			var material = part.get_surface_override_material(i)
			check(Coupe.COATS.has(label) and material != null, "unexpected GLB slot " + label)
			check(
				material.get_shader_parameter("finish") == Coupe.COATS.find(label),
				"finish " + label
			)
	if c.simple:
		return
	check(c.wheels.size() == 4, "separate axles")
	check(c.body.get_aabb().size.z > 4.1 and c.body.get_aabb().size.z < 5.0, "metre scale")
	for part in c.wheels:
		check(absf(part.position.y + part.get_aabb().position.y) < .005, "tyre contact")
		check(
			(
				absf(part.position.z) > 1.2
				and (part.name.begins_with("Wheel_F") == (part.position.z < 0))
			),
			"wheelbase"
		)
	c.animate(.05, 18., .5, true, false)
	check(c.lights.get_shader_parameter("braking"), "brakes not connected")
	for wheel in c.wheels:
		check(absf(wheel.rotation.x) > .01, "wheel rolling")
		check((absf(wheel.rotation.y) > .01) == (wheel.position.z < 0.), "steering axle")
	c.animate(.05, 25., .0, false, true)
	check(c.flames.visible and not c.lights.get_shader_parameter("braking"), "boost")
	c.animate(.05, 0., .0, false, false)
	check(not c.flames.visible, "boost still visible")


func run():
	var g = GAME.instantiate()
	g.save_path = "user://art-test-%d.cfg" % Time.get_ticks_usec()
	root.add_child(g)
	g.set_physics_process(false)
	vehicle(g.car)
	vehicle(g.events.rival)
	var tested = {}
	for data in g.events.traffic:
		var c = data[0]
		if not tested.has(c.body.mesh):
			vehicle(c)
			tested[c.body.mesh] = true
	check(tested.size() == Coupe.TRAFFIC.size(), "some traffic models are missing")
	var rival_color = g.events.rival.bodywork.get_shader_parameter("tint")
	g.car.repaint(4)
	check(
		g.events.rival.bodywork.get_shader_parameter("tint") == rival_color, "paint leaked to rival"
	)
	check(g.car.bodywork.get_shader_parameter("tint") == Coupe.PAINT[4], "player paint")
	for label in Props.MODELS:
		var mesh = g.stage.props.mesh(label)
		check(mesh.get_surface_count() == 1, "batch prop " + label)
		var data = mesh.surface_get_arrays(0)
		check(
			data[Mesh.ARRAY_VERTEX].size() == data[Mesh.ARRAY_COLOR].size(), "prop colours " + label
		)
	for setting in [false, true]:
		g.stage.lighting(setting)
		g.stage.quality(setting)
		check(g.stage.sun.shadow_enabled == setting, "shadow mode")
		check(g.car.bodywork.get_shader_parameter("sunset") == setting, "vehicle sky")
		check(g.stage.sky_mat.get_shader_parameter("sunset") == setting, "sky panorama")
		check(g.events.rival.bodywork.get_shader_parameter("realtime") == setting, "rival shadow")
	if FileAccess.file_exists(g.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(g.save_path))
	g.free()
	print("Art: ", checks, " checks, ", failures, " failed")
	quit(1 if failures else 0)
