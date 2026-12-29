extends SceneTree
const Island = preload("res://src/island.gd")


func _initialize():
	var t = Time.get_ticks_msec()
	var s = Island.new()
	print(
		"network ",
		s.roads.size(),
		" roads / ",
		s.nav_count,
		" nodes in ",
		Time.get_ticks_msec() - t,
		" ms"
	)
	var total = 0.0
	var errors = 0
	for road in s.roads:
		total += road.length
		var route = s.navigate(s.START, road.at(road.length * .5))
		var shore = 5000.
		var crossings = 0
		var was_water = false
		var steep = 0.0
		var prev = s.height(road.points[0])
		var idx = 0
		for p in road.points:
			shore = minf(shore, s.shore(p))
			var water = s.bank(p) < 0
			if water and not was_water:
				crossings += 1
			was_water = water
			if idx > 0:
				steep = maxf(steep, absf(prev - s.height(p)) / p.distance_to(road.points[idx - 1]))
			prev = s.height(p)
			idx += 1
		if route.is_empty() or shore < 17 or steep > .45 or crossings:
			print(
				road.label,
				"  connected ",
				route.size(),
				" shore ",
				snappedf(shore, .1),
				" crossings ",
				crossings,
				"  max grade ",
				snappedf(steep, .01)
			)
		if route.is_empty():
			errors += 1
	print("length ", total)
	for l in s.LANDMARKS:
		print(
			l[0],
			" ",
			l[1],
			"   ground ",
			s.height(l[1]),
			"  bank ",
			s.bank(l[1]),
			"  road ",
			s.nearest(l[1]).dist
		)
	for i in s.routes.size():
		print("race ", s.routes[i].length, " ", s.routes[i].gates.size())
	quit(errors)
