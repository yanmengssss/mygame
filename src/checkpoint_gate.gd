extends RefCounted
const Batch = preload("res://src/mesh_builder.gd")
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK


# 搭建检查门、终点拱门和路线节点。
static func build(e):
	var b = Batch.new()
	for k in [-1, 1]:
		var base = X * 8.7 * k
		b.box(base + UP * 2.85, Vector3(.44, 6.46, .48), Color("09394e"))
		b.box(base + UP * 3.21 - X * .25 * k, Vector3(.17, 5.6, .56), Color("12ffdb"))
		b.box(base + UP * 5.3 + X * .88 * k, Vector3(1.42, 2.72, .18), Color("00efd4"))
		for i in 3:
			var m = base + UP * (4.47 + i * .75) + X * .84 * k + Z * .1
			b.quad(
				m - X * .68,
				m + X * .68 + UP * .36,
				m + X * .68 + UP * .68,
				m - X * .68 + UP * .32,
				Color("173450")
			)
		b.box(base + UP * 6.17 - X * 1.07 * k, Vector3(2.65, .34, .49), Color("19ffe1"))
	e.gate = b.build(e, e.game.stage.mat, "Checkpoint")
	e.gate.visible = false
	var finish = Batch.new()
	finish.box(UP * 6.72, Vector3(17.9, 1.39, .42), Color("0e2439"))
	for x in 32:
		for j in 2:
			if (x + j) % 2:
				continue
			finish.box(
				Vector3(-8.525 + x * .55, 6.46 + j * .55, .239), Vector3(.55, .55, .08), Color.WHITE
			)
	e.finish_arch = finish.build(e.gate, e.game.stage.mat, "Finish")
	e.line = Node3D.new()
	e.add_child(e.line)
