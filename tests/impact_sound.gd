extends SceneTree
const Sound = preload("res://src/sound.gd")
var checks := 0
var errors := 0


# 等待场景树就绪后再验证按平台切换的音频分支。
func _initialize():
	run.call_deferred()


# 收集所有音频断言，便于一次定位多项回归。
func check(ok: bool, message: String):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ", message)


# 先验证无声模式不分配波形，再用测试播放器检查实际合成和播放逻辑。
func run():
	var quiet = Sound.new()
	quiet.silent = true
	root.add_child(quiet)
	quiet.impact("car", 1.)
	check(quiet.collisions == null and quiet.loops.is_empty(), "headless startup")
	quiet.free()
	var audio = Sound.new()
	audio.silent = false
	root.add_child(audio)
	_test_layers(audio)
	_test_playback(audio)
	audio.free()
	# 让混音线程回收已停止的播放实例后再退出进程。
	await create_timer(.4).timeout
	print("Impact sound: ", checks, " checks, ", errors, " failed")
	quit(1 if errors else 0)


# 检查采样长度、短起音、渐弱余响和各材质的独立波形。
func _test_layers(audio):
	var tracks = audio.collisions.materials.duplicate()
	tracks.body = audio.collisions.body.stream
	var hashes = []
	var bytes = 0
	for key in ["body", "wall", "tree", "rail", "shore", "car"]:
		var clip = tracks[key]
		var data = clip.data
		bytes += data.size()
		check(clip.mix_rate == audio.RATE and not clip.stereo, key + " format")
		check(clip.get_length() > .20 and clip.get_length() < .50, key + " duration")
		check(not hashes.has(hash(data)), key + " distinct sound")
		hashes.append(hash(data))
		check(data.decode_s16(0) == 0 and data.decode_s16(data.size() - 2) == 0, key + " fade")
		var attack = _rms(data, .0, .05)
		var tail = _rms(data, .12, .17)
		check(attack > .09 and tail > .005 and tail < attack, key + " dynamics")
	check(bytes < 100 * 1024, "cached PCM budget")
	print("Cached impact PCM: ", bytes, " bytes")


# 在指定时间段按单声道十六位 PCM 求归一化均方根。
func _rms(data: PackedByteArray, start: float, end: float) -> float:
	var first = roundi(start * Sound.RATE)
	var count = roundi((end - start) * Sound.RATE)
	var energy = 0.
	for i in range(first, first + count):
		var v = data.decode_s16(i * 2) / 32768.
		energy += v * v
	return sqrt(energy / count)


# 验证力度、材质和静音不干扰独立提示音，以及异常参数的边界行为。
func _test_playback(audio):
	var impact = audio.collisions
	audio.impact("tree", 0.)
	check(impact.contact.stream == null and not impact.body.playing, "zero force")
	audio.cue("horn")
	audio.cue("pass")
	audio.impact("wall", .1)
	var light = impact.body.volume_db
	var pitch = impact.contact.pitch_scale
	check(impact.body.playing and impact.contact.playing, "two layers")
	check(impact.contact.stream == impact.materials.wall, "wall scrape")
	audio.impact("rail", 1.5)
	check(impact.contact.stream == impact.materials.rail, "rail sound")
	check(impact.body.volume_db > light and impact.contact.pitch_scale < pitch, "force")
	check(impact.body.volume_db <= -8. and impact.contact.volume_db <= -7., "headroom")
	check(audio.horn.playing and audio.effects.playing, "independent voices")
	audio.enabled = false
	audio.impact("car", 1.)
	check(impact.contact.stream == impact.materials.rail, "mute suppresses new sound")
	check(not impact.body.playing and not impact.contact.playing, "mute clears tail")
	audio.enabled = true
	audio.impact("car", .95)
	check(impact.contact.stream == impact.materials.car, "unmute")
