extends Node
## Small looped waveforms synthesized locally. Nothing is streamed over the network.
const RATE = 22050
var enabled = true
var silent = DisplayServer.get_name() == "headless"
var loops = {}
var tones = {}
var effects: AudioStreamPlayer
var rng = RandomNumberGenerator.new()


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
	for kind in ["tick", "start", "pass", "win", "coin", "bump", "tap"]:
		tones[kind] = _wave(kind, .81 if kind == "win" else (.36 if kind == "coin" else .2), false)
	effects = AudioStreamPlayer.new()
	effects.max_polyphony = 4
	effects.volume_db = -14
	add_child(effects)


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
			"bump":
				v = .81 * smooth + .38 * sin(a * 54.)
			"tap":
				v = sin(a * 990.) * exp(-t * 45.) * .47
		if not loop:
			v *= smoothstep(0., .007, t) * (1. - smoothstep(length * .37, length, t))
		bytes.encode_s16(2 * i, int(clampf(v, -1., 1.) * 31744.))
	out.data = bytes
	if loop:
		out.loop_mode = AudioStreamWAV.LOOP_FORWARD
		out.loop_end = count
	return out


func cue(kind: String):
	if enabled and not silent:
		effects.stream = tones[kind]
		effects.play()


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


func _exit_tree():
	for p in loops.values():
		p.stop()
	if effects:
		effects.stop()
