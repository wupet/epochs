class_name FootEffects
extends Node3D
## The sounds and dust that the player's feet make. The rules are in StepSounds, DustTriggers and
## DustCloud; this listens to the player and plays what they say. The sounds are made by
## tools/make_sounds.gd.

const STEPS: Array[AudioStream] = [
	preload("res://assets/sounds/step_1.wav"), preload("res://assets/sounds/step_2.wav"),
	preload("res://assets/sounds/step_3.wav"), preload("res://assets/sounds/step_4.wav"),
	preload("res://assets/sounds/step_5.wav")]
const LAND: AudioStream = preload("res://assets/sounds/land.wav")
const JUMP: AudioStream = preload("res://assets/sounds/jump.wav")
const SCUFF: AudioStream = preload("res://assets/sounds/scuff.wav")
## How many sounds can overlap. One more cuts off the oldest.
const VOICES: int = 6
## How far from the player's middle a start or stop kicks up its dust, in metres: where the feet are.
const FOOT_AWAY: float = 0.2

@onready var _player: Player = get_parent() as Player
@onready var _model: CharacterModel = $"../Model"
@onready var _dust: Dust = $Dust

var _tuning: FeelTuning = FeelTuning.load_shared()
var _sounds: StepSounds = StepSounds.new(_tuning, 1)
var _triggers: DustTriggers = DustTriggers.new(_tuning)
var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice: int = 0
var _ground: Vector3 = Vector3.UP  # the normal of the floor
var _velocity: Vector3 = Vector3.ZERO  # over the ground, in the last tick
var _was_stepping: bool = false
var _jumped: bool = false  # whether the last take-off was a jump


func _ready() -> void:
	for i: int in VOICES:
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		voice.attenuation_filter_cutoff_hz = 20500.0  # off: at these distances air takes no treble away
		add_child(voice)
		_voices.append(voice)
	_model.foot_landed.connect(_on_foot_landed)
	_player.took_off.connect(_on_took_off)
	_player.landed.connect(_on_landed)


## Takes in one physics tick of the player. `velocity` is how it really moved over the ground, `held`
## the direction asked for, `running_speed` how fast it would run, `ground` the normal of the floor,
## and `stepping` whether it was in a sidestep.
func follow(delta: float, velocity: Vector3, held: Vector3, running_speed: float, ground: Vector3, grounded: bool,
		stepping: bool) -> void:
	var before: Vector3 = _velocity
	_velocity = velocity
	_ground = ground if grounded else Vector3.UP
	_sounds.advance(delta)
	if stepping and not _was_stepping:
		_puff(-velocity, _tuning.dust_sidestep_size)
		_sounds.sidestep(velocity.length())
	_was_stepping = stepping
	match _triggers.advance(delta, velocity, held, running_speed, grounded and not stepping):
		DustTriggers.Puff.START:
			_puff(-velocity, _tuning.dust_start_size)
		DustTriggers.Puff.STOP:
			_puff(before, _tuning.dust_stop_size)
			_play(SCUFF, _tuning.scuff_volume)
		DustTriggers.Puff.TURN:
			_puff(before, _tuning.dust_turn_size)
			_play(SCUFF, _tuning.scuff_volume)


## Silence and no dust, for a player who has been moved.
func clear() -> void:
	_sounds.reset()
	_triggers.reset()
	_velocity = Vector3.ZERO
	_was_stepping = false
	_jumped = false
	for voice: AudioStreamPlayer3D in _voices:
		voice.stop()
	_dust.clear()


func _on_foot_landed(foot: int) -> void:
	_play_step(_sounds.step(foot, _velocity.length()))


func _on_took_off(by_jump: bool) -> void:
	_jumped = by_jump
	if by_jump:
		_puff(Vector3.ZERO, _tuning.dust_jump_size)
		_play(JUMP, _tuning.jump_volume)


func _on_landed(fall_speed: float) -> void:
	var weight: float = LandingBend.weight(fall_speed, _tuning)
	if weight == 0.0 and not _jumped:  # off something low: a footstep, no thud and no dust
		_play_step(_sounds.land_softly(_velocity.length()))
		return
	_puff(Vector3.ZERO, _tuning.dust_land_size * weight)
	_play(LAND, _tuning.landing_volume * _sounds.land(weight))


func _play_step(loudness: float) -> void:
	if loudness > 0.0:
		_play(STEPS[_sounds.pick(STEPS.size())], _tuning.footstep_volume * loudness)


## Makes dust at the feet, thrown toward `push` (all round if that is zero).
func _puff(push: Vector3, size: float) -> void:
	_triggers.made()
	_dust.cloud.add(_player.global_position + push.normalized() * FOOT_AWAY, push, _ground, size)


func _play(sound: AudioStream, loudness: float) -> void:
	var loud: float = loudness * _sounds.volume() * _tuning.sound_volume
	if loud <= 0.0:
		return
	var voice: AudioStreamPlayer3D = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = sound
	voice.unit_size = _tuning.sound_distance
	voice.max_db = _tuning.sound_most_boost
	voice.volume_db = linear_to_db(loud)
	voice.pitch_scale = _sounds.pitch()
	voice.play()
