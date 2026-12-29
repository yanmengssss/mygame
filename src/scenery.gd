extends Node3D
const MeshBatch = preload("res://src/mesh_builder.gd")
const Island = preload("res://src/island.gd")
const Surface = preload("res://src/world.gdshader")
const SkyShader = preload("res://src/sky.gdshader")
const UP = Vector3.UP
const RIGHT = Vector3.RIGHT
const BACK = Vector3.BACK
const Detail = preload("res://src/detail.gdshader")
const PALMS = preload("res://assets/art/palms.png")
const PEAKS = preload("res://assets/art/peaks.png")
const LAYERS = {
	"homes": [preload("res://assets/art/villas.png"), 0, 516.],
	"port": [preload("res://assets/art/port.png"), 1, 677.],
	"roof": [preload("res://assets/materials/clay_roof_tiles.jpg"), 2, 544.],
	"paving": [preload("res://assets/materials/rectangular_paving.jpg"), 3, 404.],
	"trunk": [preload("res://assets/materials/palm_bark.jpg"), 5, 473.],
	"masonry": [preload("res://assets/materials/stone_wall_02.jpg"), 7, 487.],
	"tree": [preload("res://assets/art/trees.png"), 8, 649.],
	"palm": [PALMS, 9, 481.],
	"bush": [PALMS, 10, 225.]
}
var island
var mat: ShaderMaterial
var coats = {}
var sky_mat: ShaderMaterial
var materials = []
var blocks = Image.create_empty(1536, 1536, false, Image.FORMAT_R8)
var shadow_map: ImageTexture
var sunset = false
var sun = DirectionalLight3D.new()
var dynamic_shadows = true
var grain: ImageTexture
var batches = {}
var rng = RandomNumberGenerator.new()
var rotors = []
var shades = {}
var shade_material = StandardMaterial3D.new()
var layers = {}
var flora = RandomNumberGenerator.new()
var props = preload("res://src/props.gd").new()
var homes = preload("res://src/frontage.gd").new()


func layer(label: String, p: Vector2):
	if not layers.has(label):
		layers[label] = {}
	var cells = layers[label]
	var id = Vector2i((p / 169.).floor())
	if not cells.has(id):
		cells[id] = MeshBatch.new()
	return cells[id]


func _make_layers():
	for label in layers:
		var cfg = LAYERS[label]
		var m = ShaderMaterial.new()
		if cfg[1] >= 8:
			m.shader = preload("res://src/foliage.gdshader")
			m.set_shader_parameter("leaf", label == "palm")
		else:
			m.shader = Detail
			m.set_shader_parameter("style", cfg[1])
			m.set_shader_parameter("city_shadows", shadow_map)
		m.set_shader_parameter("albedo", cfg[0])
		materials.append(m)
		for cell in layers[label].values():
			if cell.verts.is_empty():
				continue
			var n = cell.build(self, m, label.capitalize())
			n.visibility_range_end = cfg[2]
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			if cfg[1] >= 8:
				n.extra_cull_margin = 13.
	layers.clear()


func _batch(p: Vector2):
	var k = Vector2i((p / 115.0).floor())
	if not batches.has(k):
		batches[k] = MeshBatch.new()
	return batches[k]


func make_material(kind: int) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = Surface
	m.set_shader_parameter("surface_type", kind)
	m.set_shader_parameter("grain", grain)
	if kind == 1:
		m.set_shader_parameter("panorama", PEAKS)
	if kind == 2:
		m.set_shader_parameter("ground_map", preload("res://assets/materials/clean_asphalt.jpg"))
		m.set_shader_parameter("variation", preload("res://assets/materials/asphalt_04.jpg"))
		m.set_shader_parameter("rough_map", preload("res://assets/materials/gravel_road.jpg"))
	if kind == 3:
		m.set_shader_parameter("ground_map", preload("res://assets/materials/leafy_grass.jpg"))
		m.set_shader_parameter("variation", preload("res://assets/materials/aerial_grass_rock.jpg"))
		m.set_shader_parameter("rough_map", preload("res://assets/materials/coast_sand_02.jpg"))
	materials.append(m)
	return m


func cast_block(rect: Rect2, high: float):
	if rect.position.x > 275:
		return
	var area = Rect2i((rect.position + Vector2(384, 384)) * 2., rect.size * 2.)
	var clip = Rect2i(0, 0, 1536, 1536)
	var steps = ceili(high * 1.3)
	for i in steps + 1:
		var section = Rect2i(area.position + Vector2i(i, i * .73), area.size).intersection(clip)
		if section.has_area():
			blocks.fill_rect(section, Color(.91, 0, 0))


func quality(enabled: bool):
	dynamic_shadows = enabled
	sun.shadow_enabled = enabled
	for m in materials:
		if (
			m.shader == Surface
			or m.shader == Detail
			or m.shader == preload("res://src/gloss.gdshader")
		):
			m.set_shader_parameter("realtime", enabled)


func lighting(warm: bool):
	sunset = warm
	sun.rotation_degrees = Vector3(-22. if warm else -35., -134., 0.)
	for m in materials:
		m.set_shader_parameter("sunset", warm)
	sky_mat.set_shader_parameter("sunset", warm)


func create(model):
	island = model
	rng.seed = 91425
	flora.seed = 384510
	homes.setup(self)
	var img = Image.create_empty(128, 128, false, Image.FORMAT_R8)
	for i in 128:
		for j in 128:
			img.set_pixel(i, j, Color(rng.randf(), 0, 0))
	img.generate_mipmaps()
	grain = ImageTexture.create_from_image(img)
	mat = make_material(0)
	var environment = Environment.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SkyShader
	sky_mat.set_shader_parameter("panorama", PEAKS)
	var sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var env = WorldEnvironment.new()
	env.environment = environment
	add_child(env)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 106.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = .251
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = .056
	sun.shadow_normal_bias = .985
	sun.shadow_blur = 1.1
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	preload("res://src/landscape.gd").new().create(self)
	preload("res://src/streets.gd").new().create(self)
	preload("res://src/city.gd").new().create(self)
	preload("res://src/nature.gd").new().create(self)
	blocks.generate_mipmaps()
	shadow_map = ImageTexture.create_from_image(blocks)
	blocks = null
	for m in materials:
		m.set_shader_parameter("city_shadows", shadow_map)
	_make_layers()
	props.build(self)
	for b in batches.values():
		if b.verts.size() > 0:
			var prop = b.build(self, mat, "Scenery")
			prop.visibility_range_end = 655.
			prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	batches.clear()
	shade_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shade_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade_material.albedo_color = Color(.036, .07, .155, .212)
	for b in shades.values():
		if b.verts.size() > 0:
			b.build(self, shade_material, "Shadows").visibility_range_end = 214
	shades.clear()


func shade(p: Vector2, r: float, stretch: float = 1.4):
	var k = Vector2i((p / 126.0).floor())
	if not shades.has(k):
		shades[k] = MeshBatch.new()
	var b = shades[k]
	var center = p + Vector2(.76, -.3) * r
	var prev = Island.ground(center + Vector2(r * stretch, 0), .082)
	var a = Island.ground(center, .082)
	for i in range(1, 9):
		var t = i * TAU / 8
		var q = Island.ground(center + Vector2(r * stretch * cos(t), r * sin(t)), .082)
		b.tri(a, prev, q, Color.BLACK)
		prev = q


func crag(pos: Vector3, size: Vector3, mountain: bool):
	var kind = "ridge" if mountain else ("ledge" if size.x > 7. else "rock")
	props.put(kind, pos, size, flora.randf_range(.0, TAU))


func _boat(p: Vector2):
	var scale_factor = rng.randf_range(.81, 1.52)
	props.put(
		"yacht", Vector3(p.x, .0, p.y), Vector3.ONE * scale_factor, flora.randf_range(-PI, PI)
	)


func _lighthouse(p: Vector2, h: float):
	var o = Vector3(p.x, h, p.y)
	crag(o - UP * (h + 4.), Vector3(25., h + 7., 20.), false)
	props.put("tower", o, Vector3.ONE)
	if Island.shore(p) > 0.:
		island.block(p, 9.)


func _strip(
	b,
	a: Vector2,
	c: Vector2,
	left_a: Vector2,
	left_c: Vector2,
	low: float,
	high: float,
	y: float,
	col: Color
):
	b.quad(
		Island.ground(a + left_a * low, y),
		Island.ground(a + left_a * high, y),
		Island.ground(c + left_c * high, y),
		Island.ground(c + left_c * low, y),
		col
	)


func _flag(p: Vector2, dr: Vector2, yellow: bool):
	var b = _batch(p)
	var o = Island.ground(p)
	var v = Vector3(dr.x, 0, dr.y)
	b.post(o, o + UP * 6, .084, .059, Color("344256"), 5)
	var col = Color("ffbd17") if yellow else Color("00eccf")
	b.quad(o + UP * 1.9, o + UP * 6, o + UP * 5.66 + v * 1.28, o + UP * 1.52 + v * 1.28, col)
	for k in range(3):
		var n = Vector3(-v.z, .0, v.x) * .026
		for side in [-1, 1]:
			var a = o + UP * (2.42 + k * .72) + n * side
			b.quad(
				a, a + UP * .28, a + UP * .64 + v * 1.28, a + UP * .36 + v * 1.28, Color("0d2845")
			)


func _lamp(p: Vector2, direction: Vector2):
	var b = _batch(p)
	var o = Island.ground(p)
	var v = Vector3(direction.x, 0, direction.y)
	b.post(o, o + UP * 7.0, .13, .09, Color("435870"), 6)
	b.post(o + UP * 7, o + UP * 8.5 + v * 2.4, .092, .088, Color("45576a"), 6)
	b.box(o + UP * 8.5 + v * 2.85, Vector3(1.47, .24, .54), Color("fff9e7"), -direction.angle())


func _gateway(p: Vector2, angle: float):
	var b = _batch(p)
	var r = Vector3(cos(angle), 0, -sin(angle))
	var z = Vector3(-r.z, 0, r.x)
	var o = Island.ground(p)
	for s in [-1, 1]:
		var v = o + r * s * 10
		b.box(v + UP * 3.4, Vector3(.49, 8.2, .53), Color("1f3b50"), angle)
		b.box(v + UP * 2, Vector3(.77, 4.4, .76), Color("11ccb8"), angle)
		b.box(v + UP * 1.1, Vector3(.91, 2.6, .94), Color("1c3244"), angle)
	b.box(o + UP * 7.64, Vector3(20.6, 1.98, .52), Color("13314a"), angle)
	b.box(o + UP * 6.62, Vector3(20.62, .15, .63), Color("18f7d3"), angle)
	for s in [-1, 1]:
		for i in 3:
			var a = o + UP * 7.7 + r * s * (8.3 - i * 1.41) + z * .29
			for k in [-1, 1]:
				b.quad(
					a,
					a + r * s * .77,
					a + r * s * 1.32 + UP * .74 * k,
					a + r * s * .55 + UP * .74 * k,
					Color("ffcb30") if i == 2 else Color("14ebd2")
				)
		for i in 4:
			for j in 3:
				if (i + j) % 2 == 0:
					b.box(
						o + UP * (7.12 + .51 * j) + r * s * (4.11 + i * .51) + z * .28,
						Vector3(.51, .51, .08),
						Color.WHITE,
						angle
					)
	var label = Label3D.new()
	label.font = preload("res://assets/Hud.ttf")
	label.text = "COAST  RUSH"
	label.font_size = 72
	label.outline_size = 0
	label.pixel_size = .014
	label.position = o + UP * 7.7 + z * .33
	label.rotation.y = angle
	add_child(label)


func _empty(p: Vector2, r: float) -> bool:
	for point in island.beacons:
		if p.distance_to(point) < r + 7:
			return false
	return island.hits(p, r) == Vector3.ZERO


func _villa(p: Vector2, floors: int):
	var variant = rng.randi() % 5
	var roof = rng.randi() % 3
	var box = Rect2(p - Vector2(6.5, 5.5), Vector2(13, 11))
	homes.create(box, floors, false, true, variant + roof, true)
	island.block_rect(box)
	cast_block(box, floors * 3.31)
	shade(p, 6.5)


func _turbine(p: Vector2):
	var b = _batch(p)
	var base = Island.ground(p)
	var v = base + UP * 33
	b.post(base, v, 1.4, .75, Color("fff9ef"), 8)
	b.box(v, Vector3(2.5, 2.5, 4.1), Color("f7faff"))
	var blades = MeshBatch.new()
	blades.post(Vector3.ZERO, BACK * 1.8, 1.45, .34, Color("eaf7ff"), 7)
	for j in 3:
		var angle = TAU * j / 3.
		var d = Vector3(cos(angle), sin(angle), 0)
		var u = Vector3(-d.y, d.x, 0)
		blades.quad(u * .4, -u * .4, d * 4 - u * 1.58, d * 4 + u * .3, Color("def5fa"))
		blades.tri(d * 4 + u * .3, d * 4 - u * 1.58, d * 15.5 + u * 1.2, Color("fcffff"))
	var rotor = blades.build(self, mat, "Rotor")
	rotor.position = v + BACK * 2.26
	rotor.rotation.z = rng.randf_range(0, TAU)
	rotors.append(rotor)
	island.block(p, 1.4)


func tree_at(p: Vector2, h: float, kind: int, lift: float = -.22, width_scale: float = 1.):
	var crop = [
		Rect2(.008, .005, .487, .489),
		Rect2(.572, .004, .366, .49),
		Rect2(.008, .514, .483, .48),
		Rect2(.505, .515, .487, .478)
	][kind]
	var half = h * (crop.size.x / crop.size.y) * .5 * width_scale
	var center = [.524, .505, .491, .47][kind]
	var flip = -1. if flora.randf() > .5 else 1.
	var strength = flora.randf_range(.82, 1.)
	var tint = Color(strength, strength, strength)
	if p.y > 360 and kind == 2 and flora.randf() < .53:
		tint = Color(1., .68, .45)
	layer("tree", p).sprite(
		Island.ground(p, lift),
		h,
		-2. * center * half * flip,
		2. * (1. - center) * half * flip,
		tint,
		crop
	)


func bush(p: Vector2, height: float, flower = false, lift = -.09):
	var rect = Rect2(.007 if flower else .517, .538, .486 if flower else .469, .405)
	var half = height * flora.randf_range(.87, 1.19)
	var flip = -1. if flora.randf() > .5 else 1.
	var color = Color(1., .89, .84) if flower else Color(.91, 1., .83)
	layer("bush", p).sprite(Island.ground(p, lift), height, -half * flip, half * flip, color, rect)


func _pine(p: Vector2, h: float):
	var broad = rng.randf()
	var tree = 0 if broad < .39 else 1
	if p.x < 1600 and p.y > 0 and int(p.x * 2) % 3 != 0:
		tree = 2 if broad > .3 else 3
	shade(p, h * (.183 if tree == 1 else .278))
	tree_at(p, h, tree)
	if h > 8 and flora.randf() < .61:
		bush(
			p + Vector2.from_angle(flora.randf() * TAU) * 1.26,
			flora.randf_range(.75, 1.61),
			flora.randf() > .79
		)
	island.block(p, .5)


func _palm(p: Vector2, h: float):
	var b = layer("trunk", p)
	var o = Island.ground(p, -.22)
	var bend = Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-1.4, 1.4))
	var head = o + UP * h + bend
	for i in 9:
		var t = i / 9.
		var u = (i + 1) / 9.
		var bottom = o + UP * h * t + bend * t * t
		var top = o + UP * h * u + bend * u * u
		var radius = .34 - .158 * t + .14 * exp(-17 * t) + .076 * pow(t, 8.)
		var tip = .34 - .158 * u + .14 * exp(-17 * u) + .076 * pow(u, 8.)
		for j in 8:
			var a = TAU * j / 8.
			var x = Vector3(cos(a), 0, sin(a))
			var y = Vector3(cos(a + PI * .25), 0, sin(a + PI * .25))
			var tint = Color.WHITE.darkened(clampf(.13 + x.x * .32 - x.z * .11, .0, .46))
			b.tex(
				top + x * tip,
				top + y * tip,
				bottom + y * radius,
				bottom + x * radius,
				tint,
				Rect2(j * .125, -u * h * .41, .125, h * .41 / 9.)
			)
	var leaves = layer("palm", p)
	var azimuth = flora.randf() * TAU
	for i in 19:
		var angle = azimuth + 2.4 * i + flora.randf_range(-.14, .14)
		var length = h * flora.randf_range(.35, .524)
		var value = flora.randf_range(.74, .99)
		if i < 10:
			angle += rng.randf_range(-.12, .12)
			length = h * rng.randf_range(.37, .541)
			value = rng.randf_range(.76, 1.)
		var dir = Vector3(cos(angle), 0, sin(angle))
		var across = Vector3(-dir.z, 0, dir.x)
		var a = dir * length
		var tile = .5 if i < 5 or (i % 4 == 0) else 0.
		var drop = lerpf(.85, -.12, i / 18.) + flora.randf_range(-.123, .132)
		var rise = lerpf(.29, .99, i / 18.)
		var tint = Color(value * .89, value, value * .87)
		if i > 14:
			a *= .74
		var width = length * flora.randf_range(.145, .226)
		for j in 5:
			var t = j * .2
			var u = t + .2
			var v = head + a * t + UP * length * (rise * t * (1. - t) - drop * t * t)
			var q = head + a * u + UP * length * (rise * u * (1. - u) - drop * u * u)
			for side in [-1., 1.]:
				var z = across * width * side - UP * width * .572
				leaves.tex(
					v,
					q,
					q + z,
					v + z,
					tint.darkened(.056 * j),
					Rect2(tile + .015 + t * .478, .244, .478 * .2, .209 * side)
				)
	shade(p + Vector2(bend.x, bend.z), h * .228, 1.43)
	if flora.randf() < .76:
		bush(p + Vector2(.2, .5), flora.randf_range(1.11, 1.77), flora.randf() > .36)
	island.block(p, .5)


func spin(delta: float):
	for rotor in rotors:
		rotor.rotate_z(delta * .61)
