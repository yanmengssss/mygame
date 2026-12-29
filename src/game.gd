extends Node3D
const Island = preload("res://src/island.gd")
const Scenery = preload("res://src/scenery.gd")
const Coupe = preload("res://src/coupe.gd")
const Drive = preload("res://src/drive.gd")
const Events = preload("res://src/events.gd")
const Sound = preload("res://src/sound.gd")
const Navigator = preload("res://src/navigator.gd")
const Hud = preload("res://src/hud.gd")
var save_path = "user://coast.cfg"
var island = Island.new()
var stage = Scenery.new()
var car = Coupe.new()
var camera = Camera3D.new()
var drive = Drive.new()
var events = Events.new()
var audio = Sound.new()
var trails = preload("res://src/trails.gd").new()
var nav = Navigator.new()
var hud = Hud.new()
var view_yaw = 0.0
var view_pitch = 0.0
var orbit = 0.0
var orbit_time = 0.0
var camera_mode = 0
var warm = false
var high_quality = false
var split_steering = true
var show_camera_bar = true
var photo_height = .21
var photo_distance = 7.52
var cam_clearance = 10.
var paint = 0
var mode = "drive"
var message = ""
var message_timer = .0
var district = -1
var save_timer = .0
var hit_lock = .0
var intro = true
var live = false


func _ready():
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	_load_game()
	add_child(stage)
	stage.create(island)
	if island.hits(drive.pos, 1.02) != Vector3.ZERO:
		var fixed = island.nearest(drive.pos, true)
		drive.teleport(fixed.p, fixed.dir)
	add_child(car)
	car.create(stage, paint)
	stage.lighting(warm)
	_quality()
	add_child(camera)
	camera.near = .24
	camera.far = 1690
	camera.current = true
	add_child(events)
	events.create(self)
	add_child(audio)
	add_child(trails)
	nav.setup(self)
	add_child(hud)
	hud.setup(self)
	reset_view()
	district = Island.district(drive.pos)
	live = true
	print("COAST_READY ", Time.get_ticks_msec())


func place_car(model: Node3D, at: Vector2, angle: float, on_road: bool = false):
	var f = Vector2(sin(angle), -cos(angle))
	var r = Vector2(-f.y, f.x)
	var lift = .282
	var ground = Island.height(at)
	if not on_road:
		var road = island.nearest(at)
		lift = .093 + .195 * (1. - smoothstep(road.width - .34, road.width + 1.1, road.dist))
		if road.dist > road.width + 1 and Island.bank(at) < 15:
			ground = Island.land(at)
	model.position = Vector3(at.x, ground + lift, at.y)
	model.rotation = Vector3(
		atan((Island.height(at + f * 1.5) - Island.height(at - f * 1.5)) / 3.0),
		-angle,
		atan((Island.height(at + r) - Island.height(at - r)) * .5)
	)


func reset_view():
	orbit = 0.
	orbit_time = 0.
	place_car(car, drive.pos, drive.yaw)
	camera_update(.016, true)


func _quality():
	stage.quality(high_quality or OS.get_name() != "Android")
	if OS.get_name() != "Android":
		return
	var res = DisplayServer.screen_get_size()
	var scale_ratio = clampf(
		(2060. if high_quality else 1580.) / float(maxi(res.x, res.y)), .54, 1.
	)
	get_viewport().scaling_3d_scale = scale_ratio
	get_viewport().msaa_3d = Viewport.MSAA_2X if high_quality else Viewport.MSAA_DISABLED


func photo_update():
	var pivot = car.position + Vector3.UP * .77
	var dir = Vector3(
		sin(orbit) * cos(photo_height), -sin(photo_height), -cos(orbit) * cos(photo_height)
	)
	var v = pivot - dir * photo_distance
	v.y = maxf(v.y, Island.land(Vector2(v.x, v.z)) + .43)
	camera.position = v
	camera.look_at(pivot)
	camera.fov = 53.
	car.visible = true


func camera_update(dt: float, snap: bool = false):
	orbit_time = maxf(0., orbit_time - dt)
	if orbit_time <= 0.:
		orbit = lerp_angle(orbit, 0., 1. - exp(-dt * 4.))
	var target_yaw = drive.yaw + orbit
	view_yaw = target_yaw if snap else lerp_angle(view_yaw, target_yaw, 1. - exp(-dt * 10.3))
	var f = Vector2(sin(view_yaw), -cos(view_yaw))
	var dist = [6.76, 9.54, .08][camera_mode] + absf(drive.speed) * .012
	var height = [3.06, 5.42, 1.79][camera_mode]
	var pitch = [-.218, -.339, -.091][camera_mode]
	if camera_mode == 2:
		dist = -.95
	else:
		var separation = dist
		# If backing into a building, bring the camera in front of the wall.
		var step = 1.5
		while step < dist + .63:
			var p = drive.pos - f * step
			var blocked = false
			for obstacle in island.walls.get(Island._cell(p), []):
				if obstacle.grow(.46).has_point(p):
					blocked = true
					break
			if blocked:
				separation = maxf(.95, step - .68)
				break
			step += .66
		cam_clearance = (
			separation
			if snap or separation < cam_clearance
			else move_toward(cam_clearance, separation, dt * 7.)
		)
		if cam_clearance < dist - .012:
			var t = 1. - cam_clearance / dist
			dist = cam_clearance
			height += t * 3.
			pitch = -atan2(height - .87, dist) + .106
			snap = true
	var at = drive.pos - f * dist
	var incline = atan(
		(Island.height(drive.pos + f * 3.5) - Island.height(drive.pos - f * 2.5)) / 6.
	)
	var cam_y = car.position.y + height - .22 - dist * tan(incline)
	var floor_height = Island.height(at) + 1.2
	var diff = maxf(0., floor_height - cam_y)
	pitch += incline * .92 - atan(diff / maxf(4., dist))
	view_pitch = pitch if snap else lerpf(view_pitch, pitch, 1. - exp(-dt * 12.))
	var vibration = drive.shock * sin(Time.get_ticks_msec() * .166) * .081
	camera.position = Vector3(at.x, cam_y + diff + vibration, at.y)
	var fov = 56.5 + minf(5., absf(drive.speed) * .091) + (5.1 if drive.boosting else 0.)
	camera.fov = fov if snap else lerpf(camera.fov, fov, 1. - exp(-dt * 5.))
	camera.rotation = Vector3(view_pitch, -view_yaw, vibration * .074)
	car.visible = camera_mode != 2


func _physics_process(dt):
	if mode != "drive" or not live:
		return
	message_timer = maxf(0., message_timer - dt)
	hit_lock = maxf(0., hit_lock - dt)
	var axis = (
		float(hud.held("right") or Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D))
		- float(hud.held("left") or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A))
	)
	var gas = hud.held("gas") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake = (
		hud.held("brake")
		or Input.is_key_pressed(KEY_S)
		or Input.is_key_pressed(KEY_DOWN)
		or Input.is_key_pressed(KEY_SPACE)
	)
	var boost = hud.held("boost") or Input.is_key_pressed(KEY_SHIFT)
	if events.countdown <= .0:
		drive.step(dt, island, axis, gas, brake, boost)
		if absf(drive.speed) > 2.:
			intro = false
			if orbit_time > 1.35:
				orbit_time = 0.
	events.tick(dt)
	if not events.active():
		if nav.update(drive.pos, dt):
			banner("已到达目的地")
		save_timer += dt
		if save_timer > 18.0:
			save_timer = 0.
			save_game()
	var current = Island.district(drive.pos)
	if current != district:
		district = current
		if message_timer <= 0 and not events.active():
			banner("驶入  " + Island.DISTRICT_NAMES[district])
	if drive.shock > .35 and hit_lock <= 0:
		audio.cue("bump")
		hit_lock = .54
	place_car(car, drive.pos, drive.yaw)
	car.animate(dt, drive.speed, drive.steer, drive.braking, drive.boosting)
	trails.update(dt, drive, car)
	stage.spin(dt)
	camera_update(dt)


func _process(dt):
	if live:
		if mode == "photo":
			photo_update()
		audio.update(drive, mode == "drive", dt)
		hud.refresh(dt)


func banner(text: String):
	message = text
	message_timer = 2.42


func finish():
	audio.cue("win")
	switch_mode("result")


func switch_mode(next: String):
	hud.release_all()
	mode = next
	if next == "atlas":
		hud.atlas.open()
	if next == "drive":
		if not events.active():
			events._update_traffic(0.)
		reset_view()
		district = Island.district(drive.pos)
	for i in events.medals.size():
		events.medals[i].visible = (
			next != "photo" and not events.active() and (events.found & (1 << i)) == 0
		)
	nav.ribbon.visible = next != "photo"
	trails.visible = next != "photo"
	if next == "photo":
		for data in events.traffic:
			data[0].visible = false
		orbit = drive.yaw
		photo_height = .21
		photo_distance = 7.52
		show_camera_bar = true
		photo_update()
	if next != "drive":
		save_game()
	hud.queue_redraw()


func back():
	match mode:
		"drive":
			switch_mode("pause")
		"result":
			action("free")
		"credits":
			switch_mode("pause")
		_:
			switch_mode("drive")


func action(key: String):
	if key == "":
		return
	audio.cue("tap")
	match key:
		"back":
			back()
		"camera":
			camera_mode = (camera_mode + 1) % 3
			reset_view()
			banner(["追尾视角", "广角视角", "车头视角"][camera_mode])
		"reset":
			if events.countdown > 0.:
				return
			events.respawn()
			reset_view()
			banner("返回检查点  +3 秒" if events.active() else "已返回公路")
		"choose", "pause", "credits", "drive", "atlas", "photo":
			switch_mode(key)
		"sky":
			warm = not warm
			stage.lighting(warm)
			save_game()
		"quality":
			high_quality = not high_quality
			_quality()
			save_game()
		"shutter":
			show_camera_bar = not show_camera_bar
		"audio":
			audio.enabled = not audio.enabled
			save_game()
		"assist":
			drive.assistance = not drive.assistance
			save_game()
		"steering":
			hud.release_all()
			split_steering = not split_steering
			save_game()
		"free":
			events.stop()
			drive.speed = 0.
			switch_mode("drive")
			banner("自由驾驶")
		"quit":
			save_game()
			get_tree().quit()
		"retry":
			start_race(events.route_id)
		"cancel_nav":
			nav.stop()
			switch_mode("drive")
			banner("已结束导航")
		"go_nav":
			nav.begin(drive.pos, hud.atlas.pin, hud.atlas.title)
			switch_mode("drive")
			banner("正在导航 · " + nav.caption)
		"travel":
			var target = island.nearest(hud.atlas.pin, true)
			nav.stop()
			var q = target.p - target.dir * 12.
			if not island.navigable(q) or island.hits(q, 1.85) != Vector3.ZERO:
				q = target.p
			var anchor = island.nearest(q, true)
			drive.teleport(anchor.p, target.dir)
			switch_mode("drive")
			intro = false
			if hud.atlas.title == "溪涧瀑布":
				orbit = -.48 - drive.yaw
				orbit_time = 3.6
				camera_update(.016, true)
			banner("已抵达 · " + hud.atlas.title)
		_:
			if key.begins_with("race"):
				start_race(int(key.right(1)))
			if key.begins_with("paint"):
				var i = int(key.right(1))
				if i != 4 or events.found_count() == events.medals.size():
					paint = i
					car.repaint(paint)
					save_game()
	hud.queue_redraw()


func start_race(id: int):
	if not events.active():
		save_game()
	intro = false
	nav.stop()
	events.start(id)
	reset_view()
	switch_mode("drive")
	message_timer = 0.


func _notification(what):
	if not live:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
		get_tree().quit()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if mode == "drive":
			switch_mode("pause")
		hud.release_all()


func _load_game():
	var cfg = ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	events.found = int(cfg.get_value("progress", "emblems", 0))
	for i in events.best.size():
		events.best[i] = float(cfg.get_value("race", str(i), .0))
	drive.assistance = cfg.get_value("options", "assist", true)
	paint = clampi(int(cfg.get_value("options", "color", 0)), 0, 4)
	camera_mode = clampi(int(cfg.get_value("options", "cam", 0)), 0, 2)
	audio.enabled = cfg.get_value("options", "audio", true)
	warm = cfg.get_value("options", "sunset", false)
	high_quality = cfg.get_value("options", "quality", false)
	split_steering = cfg.get_value("options", "split_steering", true)
	drive.odometer = cfg.get_value("trip", "meters", .0)
	intro = drive.odometer < 5. or not cfg.has_section_key("options", "split_steering")
	var q = cfg.get_value("trip", "position", Island.START)
	if q is Vector2 and Island.BOUNDS.has_point(q) and island.navigable(q):
		var angle = cfg.get_value("trip", "yaw", .0)
		drive.teleport(q, Vector2(sin(angle), -cos(angle)))


func save_game():
	if not live:
		return
	var cfg = ConfigFile.new()
	cfg.load(save_path)
	cfg.set_value("progress", "emblems", events.found)
	cfg.set_value("options", "assist", drive.assistance)
	cfg.set_value("options", "color", paint)
	cfg.set_value("options", "sunset", warm)
	cfg.set_value("options", "quality", high_quality)
	cfg.set_value("options", "split_steering", split_steering)
	cfg.set_value("options", "cam", camera_mode)
	cfg.set_value("options", "audio", audio.enabled)
	cfg.set_value("trip", "meters", drive.odometer)
	if not events.active():
		cfg.set_value("trip", "position", drive.pos)
		cfg.set_value("trip", "yaw", drive.yaw)
	for i in events.best.size():
		cfg.set_value("race", str(i), events.best[i])
	cfg.save(save_path)
