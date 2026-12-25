class_name FeelTuning
extends Resource
## Every number that changes how the game feels. Nothing that affects feel is hard-coded elsewhere.
##
## There is one shared instance: FeelTuning.load_shared(). The game and the F1 debug panel both use
## it, so a change made in the panel is what the game reads on its next frame.
## The values live in res://tuning/feel.tres. That file stores every value explicitly (Godot would
## otherwise leave out any value equal to the script default).

const TUNING_PATH: String = "res://tuning/feel.tres"

static var _shared: FeelTuning = null

@export_group("Movement")
## Base running speed in metres per second. The speed the player actually moves at is this times
## the speed modifier (MovementRules.effective_speed), never this alone.
@export_range(1.0, 12.0, 0.1, "suffix:m/s") var move_speed: float = 5.5
## How fast the player speeds up, in m/s per second, at modifier 1.0. Scaled by the modifier, so
## reaching full speed takes the same time at any modifier. About 0.1 s to full speed at 5.5 m/s.
@export_range(2.0, 200.0, 0.5, "suffix:m/s²") var acceleration: float = 55.0
## How fast the player slows down when there is no input (or the top speed drops), at modifier
## 1.0. Faster than acceleration, so stopping feels crisp: about 0.08 s from 5.5 m/s.
@export_range(2.0, 200.0, 0.5, "suffix:m/s²") var deceleration: float = 70.0
## How fast the player changes direction, in m/s per second, at modifier 1.0. It takes over from
## the acceleration the more the held direction differs from the way the player is moving: not at
## all for a slight turn, fully for a turn right round. At 140, turning right round takes about 0.08 s.
@export_range(2.0, 400.0, 1.0, "suffix:m/s²") var turn_acceleration: float = 140.0
## How fast the character turns to face its movement, in degrees per second.
@export_range(90.0, 3600.0, 10.0, "suffix:°/s") var turn_speed_deg: float = 1800.0
## The ground speed (m/s) at which the walk animation has fully become the run animation.
@export_range(0.5, 8.0, 0.1, "suffix:m/s") var walk_run_blend_speed: float = 5.0
## Seconds for the pose to change fully between standing and moving, so a sudden stop or a sidestep
## doesn't snap the character from one pose to another. Longer than the start (about 0.1 s) and the
## pose trails behind the movement.
@export_range(0.0, 0.5, 0.01, "suffix:s") var anim_blend_time: float = 0.06
## How much faster the run plays while both feet are off the ground. The clip hangs in the air for
## most of each stride. Higher means quicker, shorter strides; the feet on the ground always match
## the ground speed. 1 is the clip as it was made.
@export_range(1.0, 3.0, 0.05) var run_air_speedup: float = 2.2
## How much of the run clip's bounce is kept. Lower keeps the feet closer to the floor and on it for
## longer. 1 is the clip as it was made, with both feet up to 25 cm off the floor; 0 never leaves it.
@export_range(0.0, 1.0, 0.05) var run_bounce: float = 0.25
## How high the hips stay while a foot carries the body in the run, in metres. The clip sinks to
## 0.74. Lower is a deeper bend at every step. It counts less the more of the bounce is kept.
@export_range(0.7, 0.95, 0.01, "suffix:m") var run_hip_height: float = 0.82

@export_group("Feet")
## How long a foot takes to step back into place after it has been left behind, in seconds.
@export_range(0.02, 0.5, 0.01, "suffix:s") var foot_step_time: float = 0.12
## How high the foot lifts in that step, in metres.
@export_range(0.0, 0.3, 0.01, "suffix:m") var foot_step_height: float = 0.06
## How far a foot on the ground may be left behind (or ahead) before it has to step, in metres.
@export_range(0.05, 0.6, 0.01, "suffix:m") var foot_reach: float = 0.35
## How far the hips may come down to keep a foot that is left behind on the ground, in metres. Past
## that, the foot steps. It gives a small knee-bend on a hard stop.
@export_range(0.0, 0.2, 0.01, "suffix:m") var foot_hip_drop: float = 0.04
## How far above or below the player's own level a foot finds ground to stand on, in metres. With
## nothing that near, it hangs. The hips come down as far as the lower foot needs.
@export_range(0.0, 0.6, 0.01, "suffix:m") var foot_ground_reach: float = 0.45
## After stopping, a foot further than this from its standing place steps back to it, in metres.
@export_range(0.0, 0.5, 0.01, "suffix:m") var foot_settle_distance: float = 0.05

@export_group("Jump")
## How high a jump lifts the feet, in metres. 1.2 clears a 1 m wall and never reaches the 2 m ledge.
@export_range(0.2, 3.0, 0.05, "suffix:m") var jump_height: float = 1.2
## Seconds from leaving the ground to the top of the jump. Shorter is snappier.
@export_range(0.05, 1.0, 0.01, "suffix:s") var jump_rise_time: float = 0.28
## Seconds from the top back down to where the jump began. Shorter than the rise feels heavier. Any
## other fall, like running off an edge, speeds up at the same rate.
@export_range(0.05, 1.0, 0.01, "suffix:s") var jump_fall_time: float = 0.24
## The fastest a fall gets, in metres per second.
@export_range(5.0, 60.0, 0.5, "suffix:m/s") var max_fall_speed: float = 25.0
## How long a jump pressed before landing still counts, in seconds. One pressed during a sidestep always
## waits for its end.
@export_range(0.0, 0.5, 0.01, "suffix:s") var jump_buffer_time: float = 0.1
## How long after running off an edge a jump still counts, in seconds.
@export_range(0.0, 0.5, 0.01, "suffix:s") var jump_coyote_time: float = 0.1
## How fast the player speeds up, stops and changes direction in the air, in m/s per second, at
## modifier 1.0. The top speed in the air is the running speed.
@export_range(0.0, 200.0, 1.0, "suffix:m/s²") var air_acceleration: float = 40.0
## A jump that comes this close to getting over an edge, in metres, slides over it.
@export_range(0.0, 0.3, 0.01, "suffix:m") var jump_edge_help: float = 0.15

@export_group("Stepping up")
## The highest step the player runs up without jumping, in metres, and the highest drop they run
## down without falling.
@export_range(0.0, 0.6, 0.01, "suffix:m") var step_height: float = 0.4
## The shallowest step the player climbs when the next one is right behind it, in metres. Stairs with
## shallower steps than this are a wall.
@export_range(0.05, 0.4, 0.01) var step_least_depth: float = 0.2
## How fast a player who stops on the very edge of a step slides off it, as a share of running speed.
@export_range(0.1, 1.0, 0.05) var edge_slide_speed: float = 0.5
## Seconds for the drawn character and the camera to catch up when the body goes up or down a step.
## 0 jumps with it.
@export_range(0.0, 0.5, 0.01, "suffix:s") var step_smooth_time: float = 0.12

@export_group("Sidestep")
## How far a sidestep travels, in metres. A slow shortens it in proportion; a speed boost does not
## lengthen it. The time it takes stays the same.
@export_range(0.5, 6.0, 0.1, "suffix:m") var sidestep_distance: float = 2.2
## How long the step itself lasts, in seconds. It moves at a constant speed of distance / duration.
@export_range(0.05, 1.0, 0.01, "suffix:s") var sidestep_duration: float = 0.22
## How long after the step ends before another sidestep is allowed, in seconds. The player moves
## slower meanwhile (the next value).
@export_range(0.0, 2.0, 0.01, "suffix:s") var sidestep_recovery: float = 0.45
## How fast the player can move during the recovery, as a share of running speed. It is what keeps
## one sidestep after another from being faster than running. 1 is no slowdown.
@export_range(0.0, 1.0, 0.01) var sidestep_recovery_speed: float = 0.45
## How far the character leans into the step direction at full lean, in degrees.
@export_range(0.0, 45.0, 0.5, "suffix:°") var sidestep_lean_deg: float = 16.0
## Seconds from the start of the step to full lean.
@export_range(0.0, 0.5, 0.005, "suffix:s") var sidestep_lean_in_time: float = 0.07
## Seconds to come back upright once the step ends (overlaps the recovery).
@export_range(0.0, 1.0, 0.01, "suffix:s") var sidestep_lean_out_time: float = 0.18
## How far the legs turn to run in the step direction while the chest and head keep facing the way
## they were. 0 is not at all, 1 is all the way.
@export_range(0.0, 1.0, 0.05) var sidestep_leg_turn: float = 1.0

@export_group("Weight")
## How loud all of the character's sounds are together. 0 is silent, 1 is as made.
@export_range(0.0, 2.0, 0.05) var sound_volume: float = 1.0
## The camera distance at which the sounds are as loud as set here, in metres. Closer is a little
## louder and further is quieter.
@export_range(1.0, 20.0, 0.5, "suffix:m") var sound_distance: float = 4.5
## The most a close camera can add to a sound that is at full volume, in decibels. 6 is twice as loud
## and can crackle.
@export_range(0.0, 6.0, 0.5, "suffix:dB") var sound_most_boost: float = 3.0
## How far each sound's pitch may be off at random, up or down, as a share. Keeps steps from sounding
## alike.
@export_range(0.0, 0.5, 0.01) var sound_pitch_spread: float = 0.07
## How much quieter a sound may be at random, as a share.
@export_range(0.0, 0.8, 0.01) var sound_volume_spread: float = 0.2
## How loud a footstep is at running speed.
@export_range(0.0, 1.0, 0.01) var footstep_volume: float = 0.5
## How loud the slowest footstep is, as a share of one at running speed.
@export_range(0.0, 1.0, 0.05) var footstep_slow_volume: float = 0.35
## Slower than this a foot makes no sound, so standing still and shuffling into place are silent.
@export_range(0.1, 5.0, 0.1, "suffix:m/s") var footstep_least_speed: float = 0.8
## The least time between two sounds of the same foot, in seconds. After a landing it counts for both feet.
@export_range(0.0, 0.5, 0.01, "suffix:s") var footstep_least_gap: float = 0.2
## How loud a hard landing is. Softer ones come down to the next value.
@export_range(0.0, 1.0, 0.01) var landing_volume: float = 0.9
## How loud the softest landing is, as a share of a hard one.
@export_range(0.0, 1.0, 0.05) var landing_soft_volume: float = 0.5
## How loud the push-off of a jump is.
@export_range(0.0, 1.0, 0.01) var jump_volume: float = 0.35
## How loud the scuff of a stop or a sharp turn is.
@export_range(0.0, 1.0, 0.01) var scuff_volume: float = 0.3
## A landing no faster than this has no weight: no knee-bend and no dust, and without a jump it
## sounds like a footstep. Dropping off a step of
## step_height lands at 5.8 m/s, a jump on the flat at 10.
@export_range(0.0, 20.0, 0.1, "suffix:m/s") var landing_least_speed: float = 5.6
## A landing this fast has full weight: the deepest knee-bend, the most dust, the loudest thud.
## Coming off the 2 m ledge is about 13.
@export_range(1.0, 30.0, 0.1, "suffix:m/s") var landing_full_speed: float = 13.0
## How far the knees bend on a landing with full weight, in metres. It only shows; it never slows the
## player down.
@export_range(0.0, 0.4, 0.01, "suffix:m") var landing_bend_depth: float = 0.18
## Seconds from landing to the lowest point. Coming back up takes about four times as long.
@export_range(0.0, 0.3, 0.005, "suffix:s") var landing_bend_time: float = 0.06
## Seconds for the legs to change into the jump pose. The jump itself never waits for it.
@export_range(0.0, 0.5, 0.01, "suffix:s") var air_blend_time: float = 0.07
## The same for going off an edge without a jump. Slower, so the legs don't snap out of the stride.
@export_range(0.0, 0.5, 0.01, "suffix:s") var fall_blend_time: float = 0.15
## How long a fall off an edge goes on before the legs leave the stride, so running over a low rock
## doesn't fling the arms out. Jumps don't wait.
@export_range(0.0, 0.5, 0.01, "suffix:s") var fall_pose_delay: float = 0.1
## Seconds for the legs to change from the air pose back to running or standing after a landing.
@export_range(0.0, 0.5, 0.01, "suffix:s") var landing_blend_time: float = 0.12
## The fall speed at which the legs have reached out for the ground after a jump.
@export_range(0.5, 20.0, 0.5, "suffix:m/s") var air_reach_speed: float = 7.0
## How wide the dust puff of a start is, in metres. 0 is no dust, as for all of these.
@export_range(0.0, 2.0, 0.05, "suffix:m") var dust_start_size: float = 0.7
## How wide the puff of a stop is, in metres.
@export_range(0.0, 2.0, 0.05, "suffix:m") var dust_stop_size: float = 0.75
## How wide the puff of a sharp turn is, in metres.
@export_range(0.0, 2.0, 0.05, "suffix:m") var dust_turn_size: float = 0.85
## How wide the puff of a sidestep's push-off is, in metres.
@export_range(0.0, 2.0, 0.05, "suffix:m") var dust_sidestep_size: float = 0.8
## How wide the puff of a jump's take-off is, in metres.
@export_range(0.0, 2.0, 0.05, "suffix:m") var dust_jump_size: float = 0.8
## How wide the puff of a landing with full weight is, in metres. Softer ones are smaller.
@export_range(0.0, 2.0, 0.05, "suffix:m") var dust_land_size: float = 1.4
## How long a puff lasts, in seconds.
@export_range(0.05, 2.0, 0.05, "suffix:s") var dust_time: float = 0.45
## How high the dust rises, as a share of the puff's width.
@export_range(0.0, 1.0, 0.05) var dust_rise: float = 0.15
## A turn at least this sharp makes dust, in degrees. 180 is right round.
@export_range(10.0, 180.0, 1.0, "suffix:°") var dust_turn_deg: float = 80.0
## Starts, stops and turns count once the player really moves this fast, as a share of running speed.
## Pushing against a wall doesn't.
@export_range(0.1, 1.0, 0.05) var dust_least_speed: float = 0.3
## The least time from any puff to the next start, stop or turn that makes one, in seconds.
@export_range(0.1, 2.0, 0.05, "suffix:s") var dust_least_gap: float = 0.3

@export_group("Camera")
## Degrees of camera rotation per pixel of mouse movement.
@export_range(0.02, 0.5, 0.005, "suffix:°/px") var mouse_sensitivity: float = 0.12
## Lowest camera pitch, in degrees. Negative looks DOWN on the player from above, so -60 is high
## above the player. Must be below pitch_max_deg.
@export_range(-89.0, 0.0, 1.0, "suffix:°") var pitch_min_deg: float = -60.0
## Highest camera pitch, in degrees. Positive looks UP at the player from below, so 35 is the
## camera low down, looking up.
@export_range(0.0, 89.0, 1.0, "suffix:°") var pitch_max_deg: float = 35.0
## How tightly the camera follows the player sideways, forwards and back, per second. Higher is
## tighter. It trails by the player's speed divided by this, at any frame rate: 9 cm at 5.5 m/s.
@export_range(1.0, 120.0, 0.5, "suffix:/s") var camera_follow_speed: float = 60.0
## The same for height. Lower than the sideways follow, so bumps don't shake the view.
@export_range(1.0, 120.0, 0.5, "suffix:/s") var camera_height_follow_speed: float = 15.0
## Height of the point the camera orbits, in metres above the player's feet. About shoulder height.
@export_range(0.5, 2.5, 0.05, "suffix:m") var camera_height: float = 1.5
## The camera's vertical field of view, in degrees.
@export_range(40.0, 100.0, 1.0, "suffix:°") var camera_fov: float = 60.0
## The camera's pitch at the start and after F5, in degrees. Negative looks down on the player.
@export_range(-60.0, 30.0, 1.0, "suffix:°") var camera_start_pitch_deg: float = -14.0
## The camera's default distance from the player, in metres. The slider goes to 12, but the camera
## never goes beyond the Camera distance min and max rows below: they clamp this.
@export_range(1.0, 12.0, 0.1, "suffix:m") var camera_distance: float = 4.5
## Closest the mouse wheel can bring the camera, in metres.
@export_range(0.5, 6.0, 0.1, "suffix:m") var camera_distance_min: float = 2.0
## Furthest the mouse wheel can take the camera, in metres.
@export_range(3.0, 20.0, 0.1, "suffix:m") var camera_distance_max: float = 8.0
## How far one mouse wheel click moves the camera, in metres.
@export_range(0.1, 2.0, 0.05, "suffix:m") var camera_zoom_step: float = 0.5
## How quickly the camera glides to a new mouse wheel distance, per second. Higher is snappier.
@export_range(1.0, 40.0, 0.5, "suffix:/s") var camera_zoom_speed: float = 12.0
## How far in front of a wall the camera stops, in metres.
## (No more than 0.3: the camera must fit beside a player who is hugging a wall.)
@export_range(0.1, 0.3, 0.01, "suffix:m") var camera_collision_margin: float = 0.2
## How quickly the camera eases back out after a wall stops pushing it in, per second.
## Lower is a slower, softer return.
@export_range(0.5, 20.0, 0.5, "suffix:/s") var camera_return_speed: float = 3.0
## When a wall pushes the camera this close to the character (metres), the character starts to fade.
@export_range(0.3, 3.0, 0.05, "suffix:m") var camera_fade_start: float = 1.1
## At this distance or closer the character is hidden, so the camera never shows its inside.
@export_range(0.1, 2.0, 0.05, "suffix:m") var camera_fade_end: float = 0.6


## The one shared tuning object. The first call loads feel.tres into a private copy; every later
## call returns that same object. (Not the resource cache's copy, so editing it never changes
## what a plain load() of feel.tres returns.)
static func load_shared() -> FeelTuning:
	if _shared == null:
		_shared = FeelTuning.new()
		_shared.copy_values_from(load_file())
	return _shared


## Puts the values saved in the tuning file back into the shared instance, in place. Anyone holding
## the shared object sees the restored values.
static func restore_shared_from_disk(path: String = TUNING_PATH) -> void:
	load_shared().copy_values_from(load_file(path))


## Copies every tuning value from `other` into this object.
func copy_values_from(other: FeelTuning) -> void:
	for p: Dictionary in get_property_list():
		var usage: int = p["usage"] as int
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_STORAGE) != 0:
			var n: String = p["name"] as String
			set(n, other.get(n))


## Writes the shared instance to `path` (default feel.tres) as text, with every value explicit.
## (ResourceSaver leaves out values equal to the script default; this does not.) The header line
## (type, script class, uid), the script reference and everything before [resource] are kept from
## feel.tres. It writes a temporary file first and then moves it into place, so a failed save
## never leaves a half-written file. Returns OK or an Error.
static func save_shared(path: String = TUNING_PATH) -> Error:
	var template: PackedStringArray = FileAccess.get_file_as_string(TUNING_PATH).split("\n")
	var lines: PackedStringArray = PackedStringArray()
	var found_script: bool = false
	for line: String in template:
		var clean: String = line.trim_suffix("\r")
		lines.append(clean)
		if clean.begins_with("script = "):
			found_script = true
			break
	if not found_script:
		push_error("feel.tres has no 'script = ' line to keep; cannot save")
		return ERR_FILE_CORRUPT
	var tuning: FeelTuning = load_shared()
	for p: Dictionary in tuning.get_property_list():
		var usage: int = p["usage"] as int
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and (usage & PROPERTY_USAGE_STORAGE) != 0:
			var n: String = p["name"] as String
			lines.append("%s = %s" % [n, var_to_str(tuning.get(n))])
	var tmp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("\n".join(lines) + "\n")
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
		return write_error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(path))


## A new FeelTuning holding what the tuning file at `path` says (feel.tres by default). It is not
## the shared instance. The F1 panel uses it to see which values differ from the file.
static func load_file(path: String = TUNING_PATH) -> FeelTuning:
	# Ignore the resource cache so a reload really re-reads the file.
	var t: FeelTuning = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as FeelTuning
	if t == null:
		push_error("%s did not load as a FeelTuning; using the script defaults instead" % path)
		return FeelTuning.new()
	return t
