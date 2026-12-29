extends RefCounted
const Batch = preload("res://src/mesh_builder.gd")
const Island = preload("res://src/island.gd")
const RIGHT = Vector3.RIGHT
const UP = Vector3.UP
const BACK = Vector3.BACK
const TILE = 144
const STEPS = 24
const SPACING = 6
const WIDTH = STEPS + 1
var world
var rng
var iso


func create(parent):
	world = parent
	rng = parent.rng
	iso = parent.island
	var terrain_mat = world.make_material(3)
	for x in range(-3, 16):
		for z in range(-8, 7):
			var origin = Vector2(x, z) * TILE
			if Island.shore(origin + Vector2.ONE * 72) < -120:
				continue
			var tile = _ground_tile(origin)
			if tile.verts.size() > 0:
				var n = tile.build(world, terrain_mat, "Land")
				n.visibility_range_end = 1320.
	_water()
	_mountain_range()
	for p in [
		Vector2(-488, -38),
		Vector2(-508, -72),
		Vector2(-524, -102),
		Vector2(74, 475),
		Vector2(-432, 326)
	]:
		world.crag(Vector3(p.x, -12, p.y), Vector3(54, 42, 44), false)
	world._lighthouse(Vector2(-456, 4), 10)
	world._lighthouse(Vector2(-240, 343), 3.4)
	for i in 14:
		world._boat(Vector2(rng.randf_range(-535, -391), rng.randf_range(-387, 415)))
	world._boat(Vector2(-401, 67))
	world._boat(Vector2(-422, 42))
	for i in 10:
		var p = Island.LAKE + Vector2.from_angle(i * TAU / 10) * rng.randf_range(115, 216)
		if Island.lake(p) < -20:
			world._boat(p)


func _ground_tile(origin: Vector2):
	var tile = Batch.new()
	var grid = PackedVector3Array()
	var coast = PackedFloat32Array()
	var banks = PackedFloat32Array()
	var cover = PackedColorArray()
	for i in WIDTH:
		for j in WIDTH:
			var p = origin + Vector2(i, j) * SPACING
			var b = Island.bank(p)
			var shore = Island.shore(p)
			var h = Island.height(p) * smoothstep(-1., 15., b) - minf(3., maxf(-b, 0.) * .23)
			grid.append(Vector3(p.x, h, p.y))
			coast.append(shore)
			banks.append(b)
			var sandy = maxf(
				1. - smoothstep(8., 30. + sin(p.y * .064) * 5., shore), 1. - smoothstep(2., 14., b)
			)
			var dry = smoothstep(380., 555., p.y) * (1. - smoothstep(760., 966., p.x))
			var stone = smoothstep(67., 107., h) * .378
			if p.x > 1513 and p.y < -501.:
				stone += (
					smoothstep(84., 128., h + sin(p.y * .082) * 5. + sin(p.x * .124) * 3.) * .61
				)
			var light = clampf(.941 + (Island.height(p + Vector2(3, -1)) - h) * .26, .53, 1.)
			cover.append(Color(sandy, stone, dry, light))
	for i in STEPS:
		for j in STEPS:
			var idx = i * WIDTH + j
			var shore = coast[idx]
			var bank = banks[idx]
			if shore < -13.0 or bank < -15:
				continue
			var a = grid[idx]
			var b = grid[idx + WIDTH]
			var c = grid[idx + WIDTH + 1]
			var d = grid[idx + 1]
			tile.gradient_tri(a, b, c, cover[idx], cover[idx + WIDTH], cover[idx + WIDTH + 1])
			tile.gradient_tri(a, d, c, cover[idx], cover[idx + 1], cover[idx + WIDTH + 1])
	return tile


func _water():
	var ocean = Batch.new()
	for i in range(-26, 47):
		for j in range(-33, 33):
			var a = Vector3(70 * i, 0, 70 * j)
			var p = Vector2(a.x + 35, a.z + 35)
			if Island.shore(p) > 66 and Island.bank(p) > 92:
				continue
			ocean.quad(a, a + RIGHT * 70., a + (RIGHT + BACK) * 70., a + BACK * 70., Color.WHITE)
	ocean.build(world, world.make_material(1), "Water")


func _mountain_range():
	# Close outcrops have true parallax. Distant peaks are on the cylindrical sky.
	for i in 24:
		var q = Vector2(1470. + i * 38., -1056. + sin(i * 1.35) * 40.)
		if i > 16:
			q = Vector2(2285. + sin(i * .937) * 41., -880. + (i - 17) * 105.)
		var span = world.flora.randf_range(152., 253.)
		var height = world.flora.randf_range(76., 165.)
		world.crag(Vector3(q.x, -18, q.y), Vector3(span, height + 27., span * .78), true)
	for p in [
		Vector2(1677, -688),
		Vector2(1762, -647),
		Vector2(1940, -185),
		Vector2(1492, -539),
		Vector2(1338, -841),
		Vector2(732, -395),
		Vector2(521, -558)
	]:
		var r = clampf(iso.nearest(p, true).dist - 18, 10, 99)
		if r < 25:
			continue
		world.crag(Island.ground(p, -r * .37), Vector3(r, r * .989, r), true)
		iso.block(p, r * .89)
