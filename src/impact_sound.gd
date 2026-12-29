extends Node
## 预制一条车身低频和五条材质短音，碰撞时只调节播放速度与混合音量。
const LENGTHS = {"wall": .33, "tree": .24, "rail": .48, "shore": .42, "car": .36}
var body = AudioStreamPlayer.new()
var contact = AudioStreamPlayer.new()
var materials = {}
var rate: int


# 按引擎声和环境声使用的采样率一次性合成单声道波形。
func _init(sample_rate: int):
	rate = sample_rate
	body.stream = _wave("body", .23)
	for kind in LENGTHS:
		materials[kind] = _wave(kind, LENGTHS[kind])
	add_child(body)
	add_child(contact)


# 轻蹭以表面摩擦为主，重撞则加强车身震动并压低音调。
func play(kind: String, force: float):
	body.volume_db = lerpf(-29., -8., sqrt(force))
	body.pitch_scale = lerpf(1.28, .82, force)
	contact.stream = materials.get(kind, materials.wall)
	contact.volume_db = lerpf(-20., -7., force)
	contact.pitch_scale = lerpf(1.16, .93, force)
	body.play()
	contact.play()


# 同步结束两个声部。
func stop():
	body.stop()
	contact.stop()


# 以两个一阶低通提取中频摩擦和高频脆响，并为各材质加入独立余音。
func _wave(kind: String, duration: float) -> AudioStreamWAV:
	var rng = RandomNumberGenerator.new()
	rng.seed = 7254 + kind.hash()
	var count = roundi(rate * duration)
	var bytes = PackedByteArray()
	bytes.resize(count * 2)
	var low = 0.
	var mid = 0.
	for i in count:
		var t = float(i) / rate
		var noise = rng.randf_range(-1., 1.)
		low = lerpf(low, noise, .085)
		mid = lerpf(mid, noise, .53)
		var v = _tone(kind, t, low, mid - low, noise - mid)
		var fade = smoothstep(0., .0009, t) * (1. - smoothstep(duration * .62, duration, t))
		bytes.encode_s16(i * 2, roundi(tanh(v) * fade * 31200.))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream


# 车身使用下滑的低音，墙面、木头、护栏、水岸和钣金分别模拟不同的共振和回弹。
static func _tone(kind: String, t: float, low: float, grit: float, high: float) -> float:
	var a = TAU * t
	if kind == "body":
		var phase = 52. * a + TAU * 4. * (1. - exp(-40. * t))
		var thump = sin(phase) + .32 * sin(2.06 * phase) + .91 * low
		return thump * exp(-19. * t) * 1.65
	var snap = (1.75 * high + 1.34 * grit) * exp(-85. * t)
	match kind:
		"tree":
			var wood = sin(191. * a) + .51 * sin(448. * a) + .76 * low
			return snap * .65 + wood * exp(-27. * t) + grit * _echo(t, .046, 49.)
		"rail":
			var ring = .27 * sin(487. * a) + .16 * sin(1332. * a) + .09 * sin(2081. * a)
			var scrape = (grit + .52 * high) * (.73 + .31 * sin(37. * a))
			return snap + ring * exp(-7.4 * t) + scrape * exp(-10. * t)
		"shore":
			var wash = (1.98 * low + grit) * smoothstep(0., .017, t)
			return snap * .34 + wash * (1.5 * exp(-6. * t) + .31 * _echo(t, .13, 10.))
		"car":
			var crunch = .83 * grit + low + .29 * sin(293. * a) + .14 * sin(793. * a)
			var rebounds = .87 * _echo(t, .034, 31.) + .53 * _echo(t, .092, 26.)
			return snap + crunch * (exp(-13. * t) + rebounds)
		_:
			var rubble = 2.1 * low + 1.03 * grit
			return snap + rubble * (exp(-14. * t) + .66 * _echo(t, .071, 24.))


# 在首次撞击之后给余响加入一次起音平滑的回弹。
static func _echo(t: float, delay: float, decay: float) -> float:
	return smoothstep(delay, delay + .004, t) * exp(-decay * (t - delay))
