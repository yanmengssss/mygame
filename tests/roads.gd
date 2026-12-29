extends SceneTree
const Island = preload("res://src/island.gd")
const Scenery = preload("res://src/scenery.gd")


func _initialize():
	var s = Island.new()
	var stage = Scenery.new()
	stage.create(s)
	var errors = 0
	var cuts = 0
	var obstacles = 0
	for road in s.roads:
		var idx = 0
		for p in road.points:
			if not s.navigable(p):
				printerr("inaccessible ", road.label, ": ", p)
				errors += 1
			var hit = s.hits(p, 1.32)
			if hit != Vector3.ZERO:
				if obstacles < 20:
					printerr("blocked ", road.label, ": ", p, " / ", hit)
				obstacles += 1
			var d = road.direction(road.lengths[idx])
			var right = Vector2(-d.y, d.x)
			for k in [-1., 1.]:
				var shoulder = p + right * k * (road.width - 1.5)
				if s.hits(shoulder, 1.0) != Vector3.ZERO:
					if cuts < 15:
						print("side obstacle ", road.label, "  ", shoulder)
					cuts += 1
			idx += 1
	for p in s.beacons:
		if (
			s.hits(p, 2.7) != Vector3.ZERO
			or not s.navigable(p)
			or s.navigate(s.START, p).size() < 1
		):
			printerr("inaccessible emblem ", p)
			errors += 1
	for r in s.routes:
		for d in r.gates:
			var p = r.at(d)
			if s.hits(p, 1.) != Vector3.ZERO or not s.navigable(p):
				printerr("gate issue ", p)
				errors += 1
	print(
		"road center collisions ",
		obstacles,
		"; outer lane collisions ",
		cuts,
		"; other errors ",
		errors
	)
	stage.free()
	quit(1 if errors + obstacles + cuts > 0 else 0)
