extends SceneTree
## Makes the character's placeholder sounds: bare feet on stone. Nothing is recorded or downloaded.
## Every sound is a low thump that drops in pitch, a dull slap of filtered noise, and a little grit,
## all from fixed random seeds, so running it again gives the same files. From the repo root:
##
##     "$GODOT" --headless --path game -s res://tools/make_sounds.gd
##     "$GODOT" --headless --path game --import
##
## A folder after `--` is written to instead of assets/sounds.

const RATE: int = 44100
const FOLDER: String = "res://assets/sounds"
const PEAK: float = 0.8

var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var folder: String = arguments[0] if arguments.size() > 0 else FOLDER
	for i: int in 5:
		_save(folder, "step_%d" % (i + 1), _step(i))
	_save(folder, "land", _landing())
	_save(folder, "jump", _push_off())
	_save(folder, "scuff", _scuff())
	quit()


## One footstep: the heel, and the ball of the foot a moment later. Each `variation` differs a little.
func _step(variation: int) -> PackedFloat32Array:
	_random.seed = 100 + variation
	var out: PackedFloat32Array = _silence(0.2)
	var pitch: float = _random.randf_range(0.88, 1.12)
	var ball_at: float = _random.randf_range(0.018, 0.032)
	_thump(out, 0.0, 135.0 * pitch, 78.0 * pitch, 0.02, 1.0)
	_thump(out, 0.0, 240.0 * pitch, 165.0 * pitch, 0.014, 0.5)
	_noise(out, 0.0, 0.003, 0.016, 180.0, 900.0 * pitch, 1.5)
	_noise(out, ball_at, 0.005, 0.02, 250.0, 1300.0 * pitch, _random.randf_range(0.7, 1.0))
	_grit(out, 0.004, 0.09, _random.randi_range(9, 15), 0.16)
	return _finished(out)


## Both feet and the weight of the body: lower, longer and heavier.
func _landing() -> PackedFloat32Array:
	_random.seed = 200
	var out: PackedFloat32Array = _silence(0.42)
	_thump(out, 0.0, 120.0, 60.0, 0.05, 1.0)
	_thump(out, 0.014, 200.0, 120.0, 0.03, 0.6)
	_noise(out, 0.0, 0.003, 0.035, 120.0, 750.0, 1.8)
	_noise(out, 0.016, 0.004, 0.04, 200.0, 1200.0, 1.2)
	_grit(out, 0.01, 0.2, 26, 0.16)
	return _finished(out)


## The feet pushing off: soft, without the hard beginning of a step.
func _push_off() -> PackedFloat32Array:
	_random.seed = 300
	var out: PackedFloat32Array = _silence(0.24)
	_thump(out, 0.0, 95.0, 125.0, 0.025, 0.5, 0.014)
	_noise(out, 0.0, 0.02, 0.035, 200.0, 1100.0, 1.0)
	_grit(out, 0.01, 0.1, 10, 0.12)
	return _finished(out)


## A foot sliding on dusty stone.
func _scuff() -> PackedFloat32Array:
	_random.seed = 400
	var out: PackedFloat32Array = _silence(0.3)
	_noise(out, 0.0, 0.03, 0.055, 350.0, 2000.0, 1.0)
	_noise(out, 0.05, 0.02, 0.04, 250.0, 1200.0, 0.6)
	_grit(out, 0.01, 0.18, 34, 0.22)
	return _finished(out)


func _silence(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(roundi(seconds * RATE))
	return out


## How loud a sound is `t` seconds after it begins: up over `attack`, then dying away with `fade`.
func _shape(t: float, attack: float, fade: float) -> float:
	return smoothstep(0.0, attack, t) * exp(-maxf(t - attack, 0.0) / fade)


## A body tone from `from_hz` to `to_hz`.
func _thump(out: PackedFloat32Array, at: float, from_hz: float, to_hz: float, fade: float, level: float,
		attack: float = 0.004) -> void:
	var turn: float = 0.0
	for i: int in range(roundi(at * RATE), out.size()):
		var t: float = i / float(RATE) - at
		turn += lerpf(to_hz, from_hz, exp(-t / 0.02)) / RATE
		out[i] += sin(TAU * turn) * _shape(t, attack, fade) * level


## Noise between `low_hz` and `high_hz`.
func _noise(out: PackedFloat32Array, at: float, attack: float, fade: float, low_hz: float, high_hz: float, level: float) -> void:
	var noise: PackedFloat32Array = PackedFloat32Array()
	noise.resize(out.size())
	for i: int in noise.size():
		noise[i] = _random.randf_range(-1.0, 1.0)
	for pass_number: int in 2:
		_low_pass(noise, high_hz)
	_high_pass(noise, low_hz)
	_level(noise, 1.0)
	for i: int in range(roundi(at * RATE), out.size()):
		out[i] += noise[i] * _shape(i / float(RATE) - at, attack, fade) * level


## `count` tiny grains rolling under the foot, fewer and quieter as time goes on.
func _grit(out: PackedFloat32Array, from: float, to: float, count: int, level: float) -> void:
	var grains: PackedFloat32Array = _silence(out.size() / float(RATE))
	for grain: int in count:
		var share: float = pow(_random.randf(), 1.6)
		var at: int = roundi(lerpf(from, to, share) * RATE)
		var loud: float = _random.randf_range(0.3, 1.0) * (1.0 - 0.8 * share)
		var length: float = _random.randf_range(0.0008, 0.002)
		for i: int in range(at, mini(at + roundi(length * 5.0 * RATE), grains.size())):
			grains[i] += _random.randf_range(-1.0, 1.0) * _shape((i - at) / float(RATE), 0.0004, length) * loud
	_low_pass(grains, 3500.0)
	_high_pass(grains, 700.0)
	_level(grains, level)
	for i: int in out.size():
		out[i] += grains[i]


func _low_pass(sound: PackedFloat32Array, hz: float) -> void:
	var share: float = 1.0 - exp(-TAU * hz / RATE)
	var held: float = 0.0
	for i: int in sound.size():
		held += (sound[i] - held) * share
		sound[i] = held


func _high_pass(sound: PackedFloat32Array, hz: float) -> void:
	var share: float = 1.0 - exp(-TAU * hz / RATE)
	var held: float = 0.0
	for i: int in sound.size():
		held += (sound[i] - held) * share
		sound[i] -= held


## Makes the loudest moment exactly `peak`.
func _level(sound: PackedFloat32Array, peak: float) -> void:
	var loudest: float = 0.0
	for sample: float in sound:
		loudest = maxf(loudest, absf(sample))
	for i: int in sound.size():
		sound[i] *= peak / maxf(loudest, 0.000001)


## No rumble, no offset, silent at both ends, and as loud as PEAK.
func _finished(sound: PackedFloat32Array) -> PackedFloat32Array:
	_high_pass(sound, 30.0)
	var ending: int = sound.size() / 4
	var total: float = 0.0
	var weight: float = 0.0
	for i: int in sound.size():
		sound[i] *= smoothstep(0.0, 1.0, (sound.size() - 1 - i) / float(ending))
		total += sound[i]
		weight += _window(i, sound.size())
	# What offset is left goes under a window, so the ends stay silent.
	for i: int in sound.size():
		sound[i] -= total / weight * _window(i, sound.size())
	_level(sound, PEAK)
	return sound


func _window(i: int, size: int) -> float:
	return sin(PI * i / (size - 1.0))


func _save(folder: String, sound_name: String, sound: PackedFloat32Array) -> void:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(sound.size() * 2)
	for i: int in sound.size():
		bytes.encode_s16(i * 2, roundi(clampf(sound[i], -1.0, 1.0) * 32767.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	var path: String = folder.path_join(sound_name + ".wav")
	var error: Error = wav.save_to_wav(path)
	if error != OK:
		push_error("could not write %s: %s" % [path, error_string(error)])
	else:
		print("%s: %.2f s" % [path, sound.size() / float(RATE)])
