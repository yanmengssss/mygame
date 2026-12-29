extends Node
## Small looped waveforms synthesized locally. Nothing is streamed over the network.
const ImpactSound = preload("res://src/impact_sound.gd")
const RATE = 22050
var enabled = true:
	set(value):
		enabled = value
		if not enabled:
			_stop_cues()
var strolling = false
var footsteps: AudioStreamPlayer
var silent = DisplayServer.get_name() == "headless"
var loops = {}
var tones = {}
var effects: AudioStreamPlayer
var horn: AudioStreamPlayer
var collisions: ImpactSound
var rng = RandomNumberGenerator.new()


# 预生成引擎循环和短音效，让鸣笛有独立声道以免被其他提示音打断。
func _ready():
	if silent:
		return
	rng.seed = 4213
	for kind in ["engine", "wind", "skid", "boost"]:
		var player = AudioStreamPlayer.new()
		player.stream = _wave(kind, 1., true)
		player.volume_db = -55
		add_child(player)
		loops[kind] = player
		player.play()
	for kind in ["tick", "start", "pass", "win", "coin", "tap"]:
		tones[kind] = _wave(kind, .81 if kind == "win" else (.36 if kind == "coin" else .2), false)
	footsteps = AudioStreamPlayer.new()
	footsteps.stream = _wave("shoe", .145, false)
	footsteps.volume_db = -24.
	add_child(footsteps)
	for kind in ["threat", "pulse", "fracture", "hello", "whistle"]:
		tones[kind] = _wave(kind, .38, false)
	effects = AudioStreamPlayer.new()
	effects.max_polyphony = 4
	effects.volume_db = -14
	add_child(effects)
	tones.horn = _wave("horn", .19, false)
	tones.reply = _wave("reply", .29, false)
	horn = AudioStreamPlayer.new()
	horn.volume_db = -12
	add_child(horn)
	collisions = ImpactSound.new(RATE)
	add_child(collisions)


# 根据音效种类合成带包络的单声道 PCM 音频。
func _wave(kind: String, length: float, loop: bool):
	var out = AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = RATE
	var count = int(length * RATE)
	var bytes = PackedByteArray()
	bytes.resize(count * 2)
	var smooth = 0.
	for i in count:
		var t = i / float(RATE)
		var a = t * TAU
		var n = rng.randf_range(-1, 1)
		smooth = lerpf(smooth, n, .22)
		var v = 0.
		match kind:
			"engine":
				var crank = a * 37. + .12 * sin(3. * a)
				v = (
					sin(crank) * .39
					+ sin(crank * 2. + .4) * .20
					+ sin(crank * 3.) * .13
					+ sin(crank * 5.) * .086
					+ sin(crank * 8.) * .041
					+ smooth * .24
				)
				v *= .88 + .12 * sin(a * 7)
			"wind":
				v = smooth * .73 + sin(a * 54.) * .05
			"skid":
				v = .37 * smooth + .21 * sin(a * 681 + sin(a * 19) * 3. + n * 1.28)
			"boost":
				v = smooth * .63 + .116 * sin(a * 390 + sin(a * 13) * 3.6)
			"tick":
				v = sin(a * 588) * .53
			"start":
				v = sin(a * 1176) * .62
			"pass":
				v = sin(a * 880) * .39 + sin(a * 1320) * .27
			"coin":
				v = sin(a * (880 if t < .105 else 1318)) * .68
			"win":
				v = sin(a * [523, 659, 784, 1046, 1318][mini(4, int(t / .139))]) * .58
			"tap":
				v = sin(a * 990.) * exp(-t * 45.) * .47
			"shoe":
				v = (smooth * 1.7 + sin(a * 98.) * .35) * exp(-t * 31.)
			"hello":
				v = sin(a * (658. if t < .11 else 988.)) * .35 + sin(a * 1316.) * .11
			"whistle":
				var gap = smoothstep(.095, .113, t) - smoothstep(.156, .168, t)
				var note = a * 1760. + 3.2 * sin(a * 18.) + .04 * n
				v = .25 * (sin(note) + .32 * sin(note * 1.035)) * (1. - gap)
			"threat":
				var envelope = 1. - smoothstep(.07, .12, fmod(t, .16))
				v = sin(a * (668. if t < .16 else 858.)) * .57 * envelope
			"pulse", "fracture":
				var sweep = TAU * (79. * t + 7. * (1. - exp(-t * 53.)))
				v = sin(sweep) * .65 + smooth * .42
				if kind == "fracture":
					v += sin(a * 1560. + n * .51) * .18 + n * .29
			"horn", "reply":
				var phase = a * (392. if kind == "horn" else 493.)
				v = .35 * sin(phase) + .31 * sin(1.25 * phase) + .17 * sin(2. * phase)
				if kind == "reply":
					var gap = smoothstep(.074, .096, t) - smoothstep(.136, .156, t)
					v *= .72 * (1. - gap)
		if not loop:
			v *= smoothstep(0., .007, t) * (1. - smoothstep(length * .37, length, t))
		bytes.encode_s16(2 * i, int(clampf(v, -1., 1.) * 31744.))
	out.data = bytes
	if loop:
		out.loop_mode = AudioStreamWAV.LOOP_FORWARD
		out.loop_end = count
	return out


# 随着角色迈步轻微改变落脚声的音高，并使用独立声道避免打断其他提示。
func footstep():
	if enabled and not silent and strolling:
		footsteps.pitch_scale = rng.randf_range(.91, 1.09)
		footsteps.play()


# 在相应声道上播放一次性提示，静音和无窗口测试时跳过。
func cue(kind: String):
	if enabled and not silent:
		var player = horn if kind in ["horn", "reply"] else effects
		player.stream = tones[kind]
		player.play()


# 在独立声道播放车身冲击和接触材质，保留鸣笛和提示音。
func impact(kind: String, strength: float):
	if enabled and not silent and collisions and strength > 0.:
		collisions.play(kind, clampf(strength, 0., 1.))


# 根据车速、路况和操作更新循环音效的音调与音量。
func update(drive, playing: bool, dt: float):
	if silent:
		return
	var s = absf(drive.speed)
	var gear = mini(5, int(s / 10.5))
	var pitch = .83 + minf(s, 11.) * .087 + fmod(s, 10.5) * .078 + .142 * gear
	loops.engine.pitch_scale = lerpf(loops.engine.pitch_scale, pitch, 1. - exp(-dt * 7.5))
	loops.wind.pitch_scale = 1. + s * .012
	var db = {
		"engine": -26. + minf(9.3, s * .43),
		"wind": -48. + minf(s * .53, 23.),
		"skid": -14. if drive.drifting else (-34. if drive.dirt and s > 5 else -70.),
		"boost": -17. if drive.boosting else -70.
	}
	for key in loops:
		var p = loops[key]
		p.volume_db = move_toward(p.volume_db, db[key] if enabled and playing else -70., dt * 199.)


# 关闭音效时立即清除所有一次性声音，避免重新开启时听到残留尾音。
func _stop_cues():
	if footsteps:
		footsteps.stop()
	if effects:
		effects.stop()
	if horn:
		horn.stop()
	if collisions:
		collisions.stop()


# 退出场景时停止全部本地音频。
func _exit_tree():
	_stop_cues()
	for p in loops.values():
		p.stop()
