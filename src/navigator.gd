extends RefCounted
## Re-route on deviation and maintain a short forward sample for the HUD.
const Batch = preload("res://src/mesh_builder.gd")
const Island = preload("res://src/island.gd")
var iso
var destination = Vector2.ZERO
var caption = ""
var path = PackedVector2Array()
var lengths = PackedFloat32Array()
var aim = Vector2.ZERO
var remaining = 0.
var index = 0
var wait = 0.
var ribbon: Node3D
var material: Material


func setup(game):
	iso = game.island
	material = game.stage.mat
	ribbon = Node3D.new()
	game.add_child(ribbon)


func stop():
	path.clear()
	lengths.clear()
	caption = ""
	for child in ribbon.get_children():
		child.queue_free()


func begin(p: Vector2, selected: Vector2, label: String):
	stop()
	caption = label
	destination = iso.nearest(selected, true).p
	path = iso.navigate(p, destination)
	if path.size() < 2:
		path = PackedVector2Array([p, destination])
	lengths.resize(path.size())
	lengths[-1] = 0.
	for i in range(path.size() - 2, -1, -1):
		lengths[i] = lengths[i + 1] + path[i].distance_to(path[i + 1])
	index = 0
	wait = 1.
	aim = path[1]
	remaining = lengths[0]
	_arrows()


func _arrows():
	var batch = Batch.new()
	for i in range(2, path.size() - 1, 4):
		var m = path[i]
		var v = (path[i + 1] - path[i - 1]).normalized()
		var r = Vector2(-v.y, v.x)
		for s in [-1, 1]:
			batch.quad(
				Island.ground(m + v * 1.29, .354),
				Island.ground(m + s * r * 1.26, .354),
				Island.ground(m + s * r * 1.26 - v * .52, .354),
				Island.ground(m + v * .77, .354),
				Color("19f5d3")
			)
	if batch.verts.size() > 0:
		batch.build(ribbon, material, "Navigation")


func update(p: Vector2, dt: float) -> bool:
	if path.is_empty():
		return false
	if p.distance_squared_to(destination) < 80:
		stop()
		return true
	wait -= dt
	var best = INF
	for i in range(maxi(0, index - 6), mini(index + 25, path.size())):
		var d = p.distance_squared_to(path[i])
		if d < best:
			index = i
			best = d
	if best > 196. and wait < 0.:
		begin(p, destination, caption)
		return false
	aim = path[mini(index + 6, path.size() - 1)] if best < 225. else path[index]
	remaining = lengths[index] + sqrt(best)
	return false
