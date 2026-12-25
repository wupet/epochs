class_name DustCloud
extends RefCounted
## The dust in the air, with no nodes: soft round blobs that burst out along the ground, rise a
## little, and shrink away. They stay where they were made. There is room for a fixed number, and a
## new puff takes the place of the oldest.

const BLOBS_PER_PUFF: int = 7
const PUFFS: int = 8
const ROOM: int = BLOBS_PER_PUFF * PUFFS
## How wide a pushed puff fans out, in radians.
const FAN: float = 2.4
## How high a blob is for its width, so the dust lies low.
const FLATNESS: float = 0.7

## How many blobs are showing.
var showing: int = 0

var _tuning: FeelTuning
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _next: int = 0
var _from: PackedVector3Array = PackedVector3Array()
var _travel: PackedVector3Array = PackedVector3Array()
var _radius: PackedFloat32Array = PackedFloat32Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _life: PackedFloat32Array = PackedFloat32Array()


func _init(tuning: FeelTuning, random_seed: int = 0) -> void:
	_tuning = tuning
	_random.seed = random_seed
	_from.resize(ROOM)
	_travel.resize(ROOM)
	_radius.resize(ROOM)
	_age.resize(ROOM)
	_life.resize(ROOM)


## Makes a puff `size` metres wide on the ground at `at`, whose normal is `ground`. It goes toward
## `push`, or all round if that is zero.
func add(at: Vector3, push: Vector3, ground: Vector3, size: float) -> void:
	if size <= 0.0:
		return
	var flat: Vector3 = push.slide(ground)
	var all_round: bool = flat.length() < 0.001
	var ahead: Vector3 = (Vector3.RIGHT.slide(ground) if all_round else flat).normalized()
	for i: int in BLOBS_PER_PUFF:
		# Spread evenly, so no puff has a hole in it, and then shaken up a little.
		var place: float = (i + _random.randf_range(0.2, 0.8)) / BLOBS_PER_PUFF
		var angle: float = TAU * place if all_round else FAN * (place - 0.5)
		_radius[_next] = size * _random.randf_range(0.11, 0.18)
		_from[_next] = at + ground * _radius[_next] * 0.2
		_travel[_next] = (ahead.rotated(ground, angle) * (size * 0.5 * _random.randf_range(0.75, 1.0) - _radius[_next])
				+ ground * size * _tuning.dust_rise * _random.randf_range(0.3, 1.0))
		_age[_next] = 0.0
		_life[_next] = _tuning.dust_time * _random.randf_range(0.7, 1.0)
		_next = (_next + 1) % ROOM
	_count()


func advance(delta: float) -> void:
	for i: int in ROOM:
		_age[i] += delta
	_count()


## Where blob `i` is, and how big, for a ball 1 m wide. No size at all when unused.
func blob(i: int) -> Transform3D:
	var share: float = _share(i)
	if share >= 1.0:
		return Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var left: float = 1.0 - share
	# It bursts out and slows down; it swells at once and then shrinks.
	var way: float = 1.0 - left * left * left
	var swell: float = lerpf(0.5, 1.0, smoothstep(0.0, 0.2, share)) * (1.0 - smoothstep(0.35, 1.0, share))
	return Transform3D(Basis.from_scale(Vector3(1.0, FLATNESS, 1.0) * 2.0 * _radius[i] * swell), _from[i] + _travel[i] * way)


func clear() -> void:
	_life.fill(0.0)
	_count()


## How far blob `i` is through its life, 0 to 1. An unused one has no life.
func _share(i: int) -> float:
	return 1.0 if _age[i] >= _life[i] else _age[i] / _life[i]


func _count() -> void:
	showing = 0
	for i: int in ROOM:
		showing += int(_share(i) < 1.0)
