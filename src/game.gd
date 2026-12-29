extends Node3D
const Island = preload("res://src/island.gd")
const Scenery = preload("res://src/scenery.gd")
const Coupe = preload("res://src/coupe.gd")
const Drive = preload("res://src/drive.gd")
const Events = preload("res://src/events.gd")
const Sound = preload("res://src/sound.gd")
const Navigator = preload("res://src/navigator.gd")
const Hud = preload("res://src/hud.gd")
const Profile = preload("res://src/profile.gd")
const Commands = preload("res://src/game_commands.gd")
var save_path = "user://coast.cfg"
var island = Island.new()
var stage = Scenery.new()
var life = preload("res://src/city_life.gd").new()
var patrol = preload("res://src/road_patrol.gd").new()
var car = Coupe.new()
var camera = preload("res://src/camera_rig.gd").new()
var drive = Drive.new()
var events = Events.new()
var audio = Sound.new()
var trails = preload("res://src/trails.gd").new()
var nav = Navigator.new()
var hud = Hud.new()
var skills = preload("res://src/driving_skills.gd").new()
var orbit = 0.0
var orbit_time = 0.0
var camera_mode = 0
var warm = false
var high_quality = false
var steering = preload("res://src/steering.gd").new()
var split_steering = true
var show_camera_bar = true
var photo_height = .21
var photo_distance = 7.52
var paint = 0
var mode = "drive"
var message = ""
var message_timer = .0
var district = -1
var save_timer = .0
var impact_fx = preload("res://src/impact_fx.gd").new()
var haptics = true
var intro = true
var live = false


# 载入本地进度并组装场景、车辆和界面。
func _ready():
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	_load_game()
	add_child(stage)
	stage.create(island)
	add_child(patrol)
	patrol.setup(self)
	add_child(life)
	life.setup(self)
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
	trails.add_child(impact_fx)
	nav.setup(self)
	add_child(hud)
	hud.setup(self)
	reset_view()
	district = Island.district(drive.pos)
	live = true
	print("COAST_READY ", Time.get_ticks_msec())


# 将车身匹配到当前位置的路面高度与坡度。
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


# 清除环视并将跟随镜头对准车辆。
func reset_view():
	orbit = 0.
	orbit_time = 0.
	place_car(car, drive.pos, drive.yaw)
	camera_update(.016, true)


# 根据平台与画质偏好调整场景和抗锯齿。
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


# 刷新观景模式的镜头。
func photo_update():
	camera.photo(self)


# 更新驾驶视角并支持瞬间复位。
func camera_update(dt: float, snap: bool = false):
	camera.follow(self, dt, snap)


# 驱动车辆、赛事、导航和地图中的物体。
func _physics_process(dt):
	if not live:
		return
	steering.update(self, dt)
	if mode != "drive":
		if mode in ["walk", "talk"]:
			patrol.update(self, dt)
		life.update(dt)
		return
	message_timer = maxf(0., message_timer - dt)
	if events.countdown <= 0.:
		Commands.drive_step(self, dt)
		if absf(drive.speed) > 2.:
			intro = false
			if orbit_time > 1.35:
				orbit_time = 0.
	if not events.active():
		patrol.update(self, dt)
	events.tick(dt)
	if not events.active():
		life.update(dt)
		skills.update_rewards(self, dt)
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
	place_car(car, drive.pos, drive.yaw)
	impact_fx.update(dt, self)
	car.animate(dt, drive.speed, drive.steer, drive.braking, drive.boosting, impact_fx.tilt())
	trails.update(dt, drive, car)
	stage.spin(dt)
	camera_update(dt)
	impact_fx.kick(camera, camera_mode == 2)


# 刷新画面、声场与界面。
func _process(dt):
	if live:
		if mode == "photo":
			photo_update()
		audio.update(drive, mode == "drive", dt)
		hud.refresh(dt)


# 显示一条限时驾驶提示。
func banner(text: String):
	message = text
	message_timer = 2.42


# 播放完赛提示并打开结算页。
func finish():
	audio.cue("win")
	switch_mode("result")


# 切换游戏模式并同步触控、场景可见性和进度。
func switch_mode(next: String):
	hud.release_all()
	if mode != next:
		hud.regions = hud.control_rects(hud.size) if next == "drive" else {}
	mode = next
	life.switched(next)
	patrol.switched(self)
	if events.competitive:
		events.arena.show_cars(events, next == "drive")
	if next == "pause":
		hud.garage.open(self)
	if next == "atlas":
		hud.atlas.open()
	if next == "drive":
		if not events.active():
			events._update_traffic(0.)
		reset_view()
		district = Island.district(drive.pos)
	var show_markers = next not in ["photo", "pause", "guide", "credits", "city", "walk", "talk"]
	for i in events.medals.size():
		events.medals[i].visible = (
			show_markers and not events.active() and (events.found & (1 << i)) == 0
		)
	nav.ribbon.visible = show_markers
	trails.visible = show_markers
	if next in ["photo", "pause"]:
		for data in events.traffic:
			data[0].visible = false
	if next == "photo":
		orbit = drive.yaw
		photo_height = .21
		photo_distance = 7.52
		show_camera_bar = true
		photo_update()
	if next != "drive":
		save_game()
	hud.queue_redraw()


# 根据当前页面处理返回操作。
func back():
	if mode in life.PAGES:
		life.back()
		return
	match mode:
		"drive":
			switch_mode("pause")
		"result":
			action("free")
		"credits", "guide":
			switch_mode("pause")
		_:
			switch_mode("drive")


# 将界面动作交给共享指令处理器。
func action(key: String):
	Commands.run(self, key)


# 结束自由驾驶的临时状态并开始指定赛段。
func start_race(id: int, battle: bool = false):
	if not events.active():
		save_game()
	intro = false
	nav.stop()
	skills.reset()
	impact_fx.reset()
	events.start(id, battle)
	switch_mode("drive")
	message_timer = 0.


# 在失焦、关闭或系统返回时保护驾驶状态。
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
		steering.tilt.reset()


# 恢复本地驾驶进度。
func _load_game():
	Profile.read(self)


# 保存本地驾驶进度。
func save_game():
	Profile.write(self)
