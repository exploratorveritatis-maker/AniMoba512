class_name QuadStance
extends SkeletonModifier3D
## quad_stance.gd
##
## Puts a Tripo-rigged animal on all fours and makes him crawl, procedurally
## (by code, every frame, instead of with a baked animation). This node must
## be a child of the model's Skeleton3D. It works on top of whatever animation
## is playing (the idle), so the idle's breathing still shows through.
##
## What it does each frame, in order:
##   1. Tips the whole body forward around the hips (body pitch).
##   2. Turns the neck and head back up so he looks ahead.
##   0. Stretches his torso and neck a little, so his body is long and low
##      instead of bunched up (the models are built short for standing).
##   3. Aims every limb segment in a fixed direction relative to where he
##      faces, so leaning never tips his limbs. While he moves, the limbs
##      step in a gait that changes with speed: a diagonal walk (left arm with
##      right leg) that turns into a gallop (front legs together, then back
##      legs together) as he speeds up. The gait is driven by the distance he
##      travels, and his stride grows with his speed.
##   4. Lays the tail along the floor behind him and runs an S-wave down it.
##   5. Lowers (or raises) the whole body so the lowest hand or foot touches
##      the ground.
##
## Dropping to all fours plays a short move first (see the "Dropping to all
## fours" settings): he stretches up into a backward-arching Y, his body
## lengthening, then lowers himself onto all four.
##
## The controller tells it three things every frame, through the variables
## want_all_fours, ground_speed and turn_speed below. All the tuning numbers
## live in a QuadStanceSettings file (see quad_stance_settings.gd).
##
## Directions inside the skeleton: the model faces +Z, his left is +X and up
## is +Y. The Tripo export keeps this for every animal.

const INCH: float = 0.0254
const FOOT: float = 0.3048

## The tuning numbers for this animal.
@export var settings: QuadStanceSettings

## Set by the controller: true = he should be on all fours, false = standing.
## This script then plays the change (the stretch, then lowering) by itself.
var want_all_fours: bool = false
## How far into the stance he is: 0 = standing, 1 = fully on all fours.
## Read-only for other scripts (this script moves it while he changes
## stance); the standing stance uses 1 minus this.
var stance_weight: float = 0.0
## How far into the stretch he is: 0 = none, 1 = the full Y. Read-only.
var stretch_amount: float = 0.0
## Which part of the stance change he is in: "standing", "stretching",
## "holding", "lowering", "all fours" or "standing up". Read-only.
var change_stage: String = "standing"
var _stage_time: float = 0.0
## How fast he moves over the ground this frame, in meters per second.
var ground_speed: float = 0.0
## How fast he is turning, in radians per second (+ = turning to his left).
var turn_speed: float = 0.0
## Where he is in the step cycle, in radians (one cycle = TAU). Read-only for
## other scripts; the test scene prints it.
var gait_phase: float = 0.0
## Each limb's place in the step cycle this frame, in radians:
## [left leg, right leg, left arm, right arm]. When cos(phase) is above zero
## the limb is off the ground. Read-only; the test scene measures with it.
var limb_phases: Array[float] = [0.0, 0.0, 0.0, 0.0]
## How much of a gallop his gait is right now (0 = walk, 1 = full gallop).
var gallop_amount: float = 0.0
## How high the gallop's airborne moment has lifted him right now, in the
## skeleton's own units (0 when he isn't in the air).
var air_lift: float = 0.0
## How much his back is arched right now, in radians (+ = middle up).
var back_arch: float = 0.0
## How much of each stride a hand or foot is on the ground right now
## (0.5 = half). Read-only.
var ground_time: float = 0.5
## His stride right now (feet per step cycle at his normal size).
var stride_now: float = 0.0

# --- Bone names (Tripo's) -----------------------------------------------------
const LEG_BONES: Array = [["L_Thigh", "L_Calf", "L_Foot", "L_ToeBase"],
		["R_Thigh", "R_Calf", "R_Foot", "R_ToeBase"]]
const ARM_BONES: Array = [["L_Upperarm", "L_Forearm", "L_Hand", "L_Mid1"],
		["R_Upperarm", "R_Forearm", "R_Hand", "R_Mid1"]]
const TAIL_BONES: Array[String] = ["Tail01", "Tail02", "Tail03", "Tail04", "Tail05", "Tail06"]

const FORWARD: Vector3 = Vector3(0, 0, 1)
const LEFT: Vector3 = Vector3(1, 0, 0)
const UP: Vector3 = Vector3(0, 1, 0)

# Bone numbers, looked up once.
var _hip: int = -1
var _necks: Array[int] = []
var _head: int = -1
var _legs: Array = []    # [side][thigh, calf, foot, toe]
var _arms: Array = []    # [side][upper, fore, hand, finger]
var _tail: Array[int] = []
# For each bone we aim: the direction, in the bone's own frame, from the bone
# to the next joint along the limb. Measured once from the rest pose.
var _pointing: Dictionary = {}
var _tail_lengths: Array[float] = []
var _ready_ok: bool = false

var _delta: float = 0.0
var _time: float = 0.0
var _tail_turn: float = 0.0   # the tail's lagging bend from turning, in radians per bone
const MPH: float = 0.44704    # meters per second in one mile per hour
const TORSO_BONES: Array[String] = ["Spine01", "Spine02", "NeckTwist01"]
const NECK_BONES: Array[String] = ["NeckTwist02", "Head"]
## The back half of the torso: hips to waist. Stretching it pushes the front
## of the body forward, the same way the torso stretch does; the hips, legs
## and tail stay where they are.
const HIND_BONES: Array[String] = ["Waist"]
var _hind: Array[int] = []
var _torso: Array[int] = []
var _neck_reach: Array[int] = []
var _waist: int = -1
var _spine01: int = -1
var _pelvis: int = -1
var _spine02: int = -1
## Foot lock: extra swing the legs [0] and arms [1] need so their planted
## hands and feet stand still on the ground. Worked out by measuring, every
## frame. Read-only; the test scene prints it.
var swing_gain: Array[float] = [1.0, 1.0]
var _last_ends: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _have_last_ends: bool = false
var _last_body: Vector3 = Vector3.ZERO
# Belly tuck: a shape key built into the model ("BellyTuck"), found on every
# mesh this skeleton moves.
var _tuck_meshes: Array[MeshInstance3D] = []
## The automatic front-to-back tilt (radians, + = front lifted). Read-only for
## other scripts; the test scene prints it.
var level_tilt: float = 0.0


func _ready() -> void:
	_find_bones()


func _process(delta: float) -> void:
	_delta = delta
	_time += delta
	if settings == null:
		return
	_update_stance_change(delta)
	# The step cycle moves forward with the distance travelled. A full cycle
	# covers the stride for his current speed, scaled with his size.
	var mph: float = ground_speed / MPH
	stride_now = _stride_for(mph)
	var stride: float = stride_now * FOOT * _world_scale()
	gait_phase = fmod(gait_phase + ground_speed * delta * TAU / maxf(stride, 0.01), TAU * 1000.0)
	# The gallop eases in and out instead of snapping.
	var want: float = smoothstep(settings.gallop_starts_mph, settings.gallop_full_mph, mph)
	gallop_amount = lerpf(gallop_amount, want, clampf(delta * 6.0, 0.0, 1.0))
	# Each limb's phase: the walk's pattern blended toward the gallop's.
	var walk_offsets: Array[float] = [PI, 0.0, 0.0, PI]
	var lead: float = settings.gallop_lead * TAU
	var gallop_offsets: Array[float] = [0.0, lead, PI, PI + lead]
	# How much of each stride a hand or foot is on the ground: half at a walk,
	# run_ground_time at his run, gallop_ground_time in a full gallop
	# (less = longer leaps).
	var trot_ground_time: float = lerpf(0.5, settings.run_ground_time, clampf(inverse_lerp(settings.walk_mph, settings.run_mph, mph), 0.0, 1.0))
	ground_time = lerpf(trot_ground_time, settings.gallop_ground_time, gallop_amount)
	for i in 4:
		var from: float = walk_offsets[i]
		limb_phases[i] = _squeeze_ground_time(gait_phase + from + angle_difference(from, gallop_offsets[i]) * gallop_amount, ground_time)
	_update_tucks()
	# The tail's turning bend eases toward its target, so it lags behind turns.
	var target_turn: float = -turn_speed / PI * deg_to_rad(settings.tail_turn_lag_degrees)
	_tail_turn = lerpf(_tail_turn, target_turn, clampf(delta * settings.tail_catch_up, 0.0, 1.0))


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or settings == null:
		return
	if not _ready_ok:
		_find_bones()
		if not _ready_ok:
			return
	var w: float = clampf(stance_weight, 0.0, 1.0)
	var a: float = clampf(stretch_amount, 0.0, 1.0)
	if w <= 0.001 and a <= 0.001:
		return
	var s: QuadStanceSettings = settings
	# How far his body has lengthened: all the way on all fours, and part or
	# all of the way at the top of the stretch.
	var long: float = maxf(w, a * s.stretch_lengthen)
	var mph: float = ground_speed / MPH
	# step: how big his steps are, 0 standing still to 1 at walking speed.
	var step: float = clampf(mph / maxf(s.walk_mph, 0.1), 0.0, 1.0)
	# The limbs swing farther as the stride grows, so the planted feet keep
	# pace with the ground; capped so the limbs stay believable.
	# (A shorter time on the ground means the planted limb covers less ground,
	# so it swings less.)
	var swing: float = s.swing * stride_now / maxf(s.stride_feet, 0.05) * ground_time / 0.5
	var leg_swing: float = minf(swing * (swing_gain[0] if s.foot_lock else 1.0), s.max_swing)
	var arm_swing: float = minf(swing * (swing_gain[1] if s.foot_lock else 1.0), s.max_swing)

	# 0. Stretch the torso and neck (from the rest pose, so it never builds up).
	for bone in _torso:
		skeleton.set_bone_pose_position(bone, skeleton.get_bone_rest(bone).origin * lerpf(1.0, s.torso_stretch, long))
	for bone in _neck_reach:
		skeleton.set_bone_pose_position(bone, skeleton.get_bone_rest(bone).origin * lerpf(1.0, s.neck_stretch, long))
	for bone in _hind:
		skeleton.set_bone_pose_position(bone, skeleton.get_bone_rest(bone).origin * lerpf(1.0, s.rear_torso_stretch, long))
	# The tail: every tail bone after the first sits farther from the one before.
	for i in range(1, _tail.size()):
		skeleton.set_bone_pose_position(_tail[i], skeleton.get_bone_rest(_tail[i]).origin * lerpf(1.0, s.tail_stretch, long))

	# 1. Tip the whole body forward around the hips (nose down = positive).
	#    The automatic level tilt (worked out at the end of last frame) lifts
	#    the front back up a little if the hands reach lower than the feet.
	var tilt: float = level_tilt if s.auto_level else 0.0
	_turn_bone(skeleton, _hip, LEFT, (deg_to_rad(s.body_pitch_degrees) - tilt) * w)
	# In a gallop the middle of the back arches up once every stride.
	#    The back legs are farthest forward (gathered under him) when the
	#    gait phase is a quarter turn, so the arch is timed from there.
	back_arch = 0.0
	if gallop_amount > 0.001:
		var rise: float = 0.5 + 0.5 * sin(gait_phase - s.gallop_arch_timing * TAU)   # 1 at the top of the arch, 0 stretched out
		back_arch = (deg_to_rad(s.gallop_back_arch_degrees) * rise
				- deg_to_rad(s.gallop_back_stretch_degrees) * (1.0 - rise)) * gallop_amount * w
		_arch_back(skeleton, back_arch)

	# 2. Neck and head turn back up so he looks ahead.
	var lift: float = -deg_to_rad(s.head_lift_degrees) * w
	for neck in _necks:
		_turn_bone(skeleton, neck, LEFT, lift * s.neck_share / _necks.size())
	_turn_bone(skeleton, _head, LEFT, lift * (1.0 - s.neck_share))

	# 2b. The stretch (while dropping to all fours): back arched, arms in a Y.
	if a > 0.001:
		_stretch_pose(skeleton, a, w)

	# 3. Limbs. Leg 0 is his left leg. Each limb's phase comes from
	#    limb_phases (walk pattern blended toward the gallop pattern).
	for i in 2:
		var side: float = 1.0 if i == 0 else -1.0
		var leg: Array = _legs[i]
		var phase: float = limb_phases[i]
		_aim(skeleton, leg[0], _limb(s.thigh_direction, side, phase, step, leg_swing, s.thigh_lift, 0.0), w)
		_aim(skeleton, leg[1], _limb(s.shin_direction, side, phase, step,
				leg_swing * s.lower_swing_share, s.shin_lift, s.shin_trail), w)
		_aim(skeleton, leg[2], _mirror(s.foot_direction, side), w)
	for i in 2:
		var side: float = 1.0 if i == 0 else -1.0
		var arm: Array = _arms[i]
		var phase: float = limb_phases[2 + i]
		_aim(skeleton, arm[0], _limb(s.upper_arm_direction, side, phase, step, arm_swing, s.upper_arm_lift, 0.0), w)
		_aim(skeleton, arm[1], _limb(s.forearm_direction, side, phase, step,
				arm_swing * s.lower_swing_share, s.forearm_lift, s.forearm_trail), w)
		_aim(skeleton, arm[2], _mirror(s.hand_direction, side), w)
	_update_foot_lock(skeleton, w, step)

	# 5 (done before the tail, so the tail can find the floor). Lower the body
	#    until the lowest hand or foot is on the ground.
	var hands_low: float = INF
	var feet_low: float = INF
	var hands_ahead: float = 0.0
	var feet_ahead: float = 0.0
	for side in 2:
		for k in [2, 3]:
			var hand: Vector3 = skeleton.get_bone_global_pose(_arms[side][k]).origin
			var foot: Vector3 = skeleton.get_bone_global_pose(_legs[side][k]).origin
			hands_low = minf(hands_low, hand.y)
			feet_low = minf(feet_low, foot.y)
			hands_ahead += hand.dot(FORWARD) / 4.0
			feet_ahead += foot.dot(FORWARD) / 4.0
	var lowest: float = minf(hands_low, feet_low)
	# Next frame's level tilt: if the feet are higher than the hands, lift the
	# front so they even out (and the other way round). It moves a little each
	# frame, so it settles smoothly instead of jumping.
	if s.auto_level and w > 0.99 and step < 0.3:
		var span: float = maxf(hands_ahead - feet_ahead, 0.05)
		var miss: float = atan2(feet_low - hands_low, span)
		var limit: float = deg_to_rad(s.auto_level_max_degrees)
		level_tilt = clampf(level_tilt + miss * clampf(_delta * 8.0, 0.0, 1.0), -limit, limit)
	# (Inches in the world, turned into the skeleton's own units, which are
	# scaled up or down with the model.)
	var drop: float = (s.ground_gap_inches * INCH / _world_scale()) - lowest
	_move_bone(skeleton, _hip, UP * drop * w)
	# 5b. The gallop's airborne moment: after the body is set down on its
	#     lowest hand or foot, lift the whole body (feet and hands with it) in
	#     a jump arc once every stride.
	air_lift = 0.0
	if gallop_amount > 0.001 and s.gallop_air_height_inches > 0.0:
		var center: float = PI * 0.5 + s.gallop_air_timing * TAU
		# -1 at take-off, 0 at the top of the jump, 1 at landing.
		var x: float = angle_difference(center, fmod(gait_phase, TAU)) / (PI * s.gallop_air_time)
		if absf(x) < 1.0:
			# (Inches in the world, turned into the skeleton's own units, which
			# are scaled up or down with the model.)
			air_lift = s.gallop_air_height_inches * INCH / _world_scale() * (1.0 - x * x) * gallop_amount * w
			_move_bone(skeleton, _hip, UP * air_lift)

	# 4. Tail: lie along the floor behind him, with an S-wave running down it.
	_pose_tail(skeleton, w, step)


## Re-times one limb's step so it spends only share_on_ground of the cycle on
## the ground (and the rest in the air), keeping the step's middle where it
## was. In a limb's phase, cos(phase) below zero means on the ground: that is
## the middle half of the cycle (0.25 to 0.75 turns). With share_on_ground 0.5
## nothing changes.
func _squeeze_ground_time(phase: float, share_on_ground: float) -> float:
	var u: float = fposmod(phase / TAU, 1.0)
	var half: float = clampf(share_on_ground, 0.05, 0.95) * 0.5
	var out: float
	if absf(u - 0.5) <= half:
		out = 0.5 + (u - 0.5) * (0.25 / half)
	else:
		var through_air: float = fposmod(u - (0.5 + half), 1.0)
		out = 0.75 + through_air * (0.5 / (1.0 - 2.0 * half))
	return out * TAU


## Plays the change between standing and all fours. Going down: stretch up
## into the Y, hold it, then lower onto all fours (the stretch stays while he
## lowers; the all-fours pose takes over from it). Standing back up: rise
## straight up, no stretch. Changing his mind halfway goes straight back.
func _update_stance_change(delta: float) -> void:
	var s: QuadStanceSettings = settings
	_stage_time += delta
	if want_all_fours:
		match change_stage:
			"standing", "standing up":
				# From fully standing, stretch first; from partway up, go
				# straight back down.
				_stage_time = 0.0
				change_stage = "stretching" if stance_weight <= 0.01 and s.stretch_before_dropping else "lowering"
				if change_stage == "lowering":
					stretch_amount = 0.0
			"stretching":
				var t: float = clampf(_stage_time / s.stretch_seconds, 0.0, 1.0)
				stretch_amount = t * t * (3.0 - 2.0 * t)
				if t >= 1.0:
					change_stage = "holding"
					_stage_time = 0.0
			"holding":
				stretch_amount = 1.0
				if _stage_time >= s.stretch_hold_seconds:
					change_stage = "lowering"
					_stage_time = 0.0
			"lowering":
				# (Straight down without the stretch takes stance_change_seconds.)
				var seconds: float = s.lower_seconds if stretch_amount > 0.0 else s.stance_change_seconds
				stance_weight = move_toward(stance_weight, 1.0, delta / seconds)
				if stance_weight >= 1.0:
					change_stage = "all fours"
					stretch_amount = 0.0
			"all fours":
				stance_weight = 1.0
				stretch_amount = 0.0
	else:
		stretch_amount = move_toward(stretch_amount, 0.0, delta / 0.2)
		stance_weight = move_toward(stance_weight, 0.0, delta / s.stance_change_seconds)
		change_stage = "standing" if stance_weight <= 0.0 and stretch_amount <= 0.0 else "standing up"


## The stretch pose (on top of the standing pose, before the all-fours pose):
## the back arches backward along the spine and the head tips back (both
## fading as he lowers, w going to 1), and the arms reach up and out into a
## Y (the all-fours arms then take over as w grows).
func _stretch_pose(skeleton: Skeleton3D, a: float, w: float) -> void:
	var s: QuadStanceSettings = settings
	var arch: float = deg_to_rad(s.stretch_arch_degrees) * a * (1.0 - w)
	# (A minus turn tips nose up, so these bend him backward.)
	for bone in [_waist, _spine01, _spine02]:
		_turn_bone(skeleton, bone, LEFT, -arch / 3.0)
	if not _necks.is_empty():
		_turn_bone(skeleton, _necks[0], LEFT, -deg_to_rad(s.stretch_head_back_degrees) * a * (1.0 - w))
	for i in 2:
		var side: float = 1.0 if i == 0 else -1.0
		var arm: Array = _arms[i]
		_aim(skeleton, arm[0], _mirror(s.stretch_upper_arm_direction, side), a)
		_aim(skeleton, arm[1], _mirror(s.stretch_forearm_direction, side), a)
		_aim(skeleton, arm[2], _mirror(s.stretch_hand_direction, side), a)


## Sets the belly tuck shape key: full on all fours, none standing.
func _update_tucks() -> void:
	if _tuck_meshes.is_empty():
		var skeleton: Skeleton3D = get_skeleton()
		if skeleton == null:
			return
		for node in skeleton.get_parent().find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh.find_blend_shape_by_name("BellyTuck") >= 0:
				_tuck_meshes.append(mesh)
	var w: float = clampf(stance_weight, 0.0, 1.0)
	for mesh in _tuck_meshes:
		var belly: int = mesh.find_blend_shape_by_name("BellyTuck")
		if belly >= 0:
			mesh.set_blend_shape_value(belly, settings.belly_tuck * w)


## Foot lock. While a hand or foot is planted, it should move backward under
## his body at exactly his ground speed, so it stands still on the ground.
## This measures how fast the planted hands and feet really move and nudges
## the legs' and arms' swing up or down until they match. It settles within
## a second or so at a steady speed.
func _update_foot_lock(skeleton: Skeleton3D, w: float, step: float) -> void:
	# Where the hands and feet are in the world, and how far the body moved
	# forward since the last measurement.
	var place: Transform3D = skeleton.global_transform
	var ahead: Vector3 = place.basis * FORWARD
	ahead.y = 0.0
	ahead = ahead.normalized()
	var ends: Array = [_legs[0][3], _legs[1][3], _arms[0][3], _arms[1][3]]
	var now: Array[Vector3] = []
	for bone in ends:
		now.append(place * skeleton.get_bone_global_pose(bone).origin)
	var body_moved: float = (place.origin - _last_body).dot(ahead)
	var measuring: bool = settings.foot_lock and _have_last_ends and w > 0.99 and step > 0.5 and body_moved > 0.0001
	if measuring:
		var sums: Array[float] = [0.0, 0.0]
		var counts: Array[int] = [0, 0]
		for i in 4:
			if cos(limb_phases[i]) < -0.5:   # firmly planted
				# How far the planted hand or foot slid over the ground, as a
				# share of how far the body moved (+ = slid forward).
				var slide: float = (now[i] - _last_ends[i]).dot(ahead) / body_moved
				var limb_kind: int = 0 if i < 2 else 1   # 0 = legs, 1 = arms
				sums[limb_kind] += slide
				counts[limb_kind] += 1
		var rate: float = clampf(_delta * settings.foot_lock_speed, 0.0, 1.0)
		for kind in 2:
			if counts[kind] > 0:
				# Sliding forward means the limbs swing too little: swing more.
				var slide_average: float = clampf(sums[kind] / float(counts[kind]), -0.5, 0.5)
				swing_gain[kind] = clampf(swing_gain[kind] * pow(1.0 + slide_average, rate), 0.5, 3.0)
	if body_moved != 0.0 or not _have_last_ends:
		_last_ends = now
		_last_body = place.origin
	_have_last_ends = true


## The stride (feet per step cycle, at his normal size) for a speed in mph:
## the walk stride up to walking speed, growing to the run stride at run
## speed and the sprint stride at sprint speed.
func _stride_for(mph: float) -> float:
	var s: QuadStanceSettings = settings
	if mph <= s.walk_mph:
		return s.stride_feet
	if mph <= s.run_mph:
		return lerpf(s.stride_feet, s.run_stride_feet, inverse_lerp(s.walk_mph, s.run_mph, mph))
	return lerpf(s.run_stride_feet, s.sprint_stride_feet, clampf(inverse_lerp(s.run_mph, s.sprint_mph, mph), 0.0, 1.0))


## Aims the tail bone by bone. Each bone points straight back, sloping down
## until it reaches the floor height, then turns side to side by its share of
## the S-wave, the idle sway and the turning lag.
func _pose_tail(skeleton: Skeleton3D, w: float, step: float) -> void:
	if _tail.size() < 2:
		return
	var s: QuadStanceSettings = settings
	var floor_height: float = s.tail_ground_height_inches * INCH / _world_scale()   # world inches, in skeleton units
	var max_slope: float = deg_to_rad(s.tail_max_slope_degrees)
	var count: int = _tail.size()
	var walk_phase: float = gait_phase * s.tail_sways_per_step
	var idle_phase: float = _time * TAU * s.tail_idle_sways_per_second
	var wave_step: float = TAU / s.tail_wave_bones
	# The line of his back, from the waist back to the hips: the tail's base
	# carries on along it (plus the base slope setting).
	var back_line: Vector3 = skeleton.get_bone_global_pose(_hip).origin - skeleton.get_bone_global_pose(_waist).origin
	var back_slope: float = asin(clampf(-back_line.normalized().y, -1.0, 1.0)) if back_line.length() > 0.0001 else 0.0
	# (If his back rises toward his rump, the base stays level instead of
	# pointing up.)
	var base_slope: float = maxf(back_slope, 0.0) + deg_to_rad(s.tail_base_slope_degrees)
	var yaw: float = 0.0
	for i in count:
		# This bone's share of the swing: small at the stiff base, full at the tip.
		var share: float = lerpf(s.tail_base_share, 1.0, float(i) / float(count - 1))
		var bend: float = share * (deg_to_rad(s.tail_sway_degrees) * step * sin(walk_phase - i * wave_step)
				+ deg_to_rad(s.tail_idle_sway_degrees) * sin(idle_phase - i * wave_step))
		bend += _tail_turn * share
		yaw += bend
		var head: Vector3 = skeleton.get_bone_global_pose(_tail[i]).origin
		var length: float = _tail_lengths[i] * lerpf(1.0, s.tail_stretch, w)
		# The base of the tail carries on the line of his back; each bone after
		# it may slope down more, so the tail curves down to the floor
		# gradually instead of bending sharply at his rump.
		var along: float = clampf(float(i) / maxf(s.tail_curve_bones, 0.5), 0.0, 1.0)
		var bone_max: float = lerpf(base_slope, max_slope, along)
		var slope: float = clampf(asin(clampf((head.y - floor_height) / length, -1.0, 1.0)),
				minf(0.0, bone_max), bone_max)
		var back: Vector3 = Basis(UP, yaw) * -FORWARD
		var direction: Vector3 = back * cos(slope) - UP * sin(slope)
		_aim(skeleton, _tail[i], direction, w)


## The direction for one limb segment this frame: its base direction, plus
## the gait. "lift" raises it while it steps forward; "trail" drags it back
## while it is off the ground; "swing" sways it forward and back.
func _limb(base: Vector3, side: float, phase: float, step: float,
		swing: float, lift: float, trail: float) -> Vector3:
	var up_part: float = maxf(0.0, cos(phase))   # above zero only while the limb is off the ground
	var sway: float = sin(phase)
	var v: Vector3 = Vector3(base.x + step * (swing * sway - trail * up_part), base.y,
			base.z + step * lift * up_part)
	return _mirror(v, side)


## Turns a (forward, left, up) setting into a direction inside the skeleton,
## mirroring the left/right part for the right side (side = -1).
func _mirror(v: Vector3, side: float) -> Vector3:
	return (FORWARD * v.x + LEFT * (v.y * side) + UP * v.z).normalized()


## Turns a bone so it points along the given direction (inside the skeleton).
## amount 0 leaves it alone, 1 aims it all the way.
func _aim(skeleton: Skeleton3D, bone: int, direction: Vector3, amount: float) -> void:
	if bone < 0 or not _pointing.has(bone):
		return
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var now: Vector3 = (pose.basis * _pointing[bone]).normalized()
	var goal: Vector3 = now.slerp(direction.normalized(), amount)
	if now.dot(goal) > 0.99999:
		return
	var turn := Quaternion(now, goal.normalized())
	pose.basis = Basis(turn) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


## Folds his body in the middle like a galloping animal: the back bows up in
## a smooth hump from his hips to his shoulders (angle +), or sags down
## (angle -). angle is in radians: how steeply the back rises just in front
## of his hips. The slope eases off toward the middle and turns into a
## matching slope down through his chest to his shoulders, like an arch, so
## the chest tips down with it. The hips (with the legs and tail) and the
## shoulders stay at the same height, the hips keep their angle, and the neck
## turns back up so the head keeps its angle. Folding the back up pulls the
## hips and shoulders closer together, which draws the feet and hands in
## under him.
func _arch_back(skeleton: Skeleton3D, angle: float) -> void:
	if _pelvis < 0 or _waist < 0 or _spine01 < 0 or _spine02 < 0 or absf(angle) < 0.00001:
		return
	# The four pieces of the back, hips to shoulders, measured side-on (the
	# shoulder joint sits out to the side, so the sideways part is ignored).
	var points: Array[Vector3] = []
	for bone in [_hip, _waist, _spine01, _spine02, _arms[0][0]]:
		var p: Vector3 = skeleton.get_bone_global_pose(bone).origin
		points.append(Vector3(0.0, p.y, p.z))
	var lengths: Array[float] = []
	var total: float = 0.0
	for i in 4:
		lengths.append(maxf(points[i].distance_to(points[i + 1]), 0.001))
		total += lengths[i]
	# Along an arch the slope changes evenly from +angle at the hips to -angle
	# at the shoulders; each piece takes the slope at its own middle.
	var slopes: Array[float] = []
	var start: float = 0.0
	for i in 4:
		slopes.append(angle * (1.0 - 2.0 * (start + lengths[i] * 0.5) / total))
		start += lengths[i]
	# The two front pieces (middle to chest, chest to shoulders) then slope
	# down a little more or less, together, until the shoulders are back at
	# their old height. (A few rounds of Newton's method.)
	var shift: float = 0.0
	for round_ in 6:
		var height: float = 0.0
		var change: float = 0.0
		for i in 4:
			var extra: float = shift if i >= 2 else 0.0
			height += lengths[i] * sin(slopes[i] + extra)
			if i >= 2:
				change += lengths[i] * cos(slopes[i] + extra)
		if absf(change) < 0.0001:
			break
		shift -= height / change
	slopes[2] += shift
	slopes[3] += shift
	# Turn each bone by how much its piece slopes compared with the piece
	# before it. (Turning a bone by a positive angle tips it nose down.)
	_turn_bone(skeleton, _hip, LEFT, -slopes[0])
	_turn_bone(skeleton, _pelvis, LEFT, slopes[0])          # hips, legs and tail keep their angle
	_turn_bone(skeleton, _waist, LEFT, slopes[0] - slopes[1])
	_turn_bone(skeleton, _spine01, LEFT, slopes[1] - slopes[2])
	_turn_bone(skeleton, _spine02, LEFT, slopes[2] - slopes[3])
	if not _necks.is_empty():
		_turn_bone(skeleton, _necks[0], LEFT, slopes[3])    # the neck turns back up; the head keeps its angle


## Turns a bone around an axis (inside the skeleton) by an angle in radians.
func _turn_bone(skeleton: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if bone < 0 or absf(angle) < 0.00001:
		return
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(axis, angle) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


## Moves a bone (and everything attached to it) by an offset.
func _move_bone(skeleton: Skeleton3D, bone: int, offset: Vector3) -> void:
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.origin += offset
	skeleton.set_bone_global_pose(bone, pose)


## The model's size in the world (1 = its normal size).
func _world_scale() -> float:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return 1.0
	return skeleton.global_transform.basis.get_scale().y


## Looks up every bone this script uses and measures which way each one
## points along its limb in the rest pose.
func _find_bones() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	_hip = skeleton.find_bone("Hip")
	_head = skeleton.find_bone("Head")
	_waist = skeleton.find_bone("Waist")
	_spine01 = skeleton.find_bone("Spine01")
	_pelvis = skeleton.find_bone("Pelvis")
	_spine02 = skeleton.find_bone("Spine02")
	_torso.clear()
	_neck_reach.clear()
	for bone_name in TORSO_BONES:
		var t: int = skeleton.find_bone(bone_name)
		if t >= 0:
			_torso.append(t)
	_hind.clear()
	for bone_name in HIND_BONES:
		var t: int = skeleton.find_bone(bone_name)
		if t >= 0:
			_hind.append(t)
	for bone_name in NECK_BONES:
		var t: int = skeleton.find_bone(bone_name)
		if t >= 0:
			_neck_reach.append(t)
	_necks.clear()
	for bone_name in ["NeckTwist01", "NeckTwist02"]:
		var n: int = skeleton.find_bone(bone_name)
		if n >= 0:
			_necks.append(n)
	_legs.clear()
	_arms.clear()
	_pointing.clear()
	for names in LEG_BONES:
		_legs.append(_chain(skeleton, names))
	for names in ARM_BONES:
		_arms.append(_chain(skeleton, names))
	_tail.clear()
	_tail_lengths.clear()
	for bone_name in TAIL_BONES:
		var n: int = skeleton.find_bone(bone_name)
		if n >= 0:
			_tail.append(n)
	for i in _tail.size():
		var here: Vector3 = skeleton.get_bone_global_rest(_tail[i]).origin
		if i + 1 < _tail.size():
			var next: Vector3 = skeleton.get_bone_global_rest(_tail[i + 1]).origin
			_tail_lengths.append(here.distance_to(next))
			_measure_pointing(skeleton, _tail[i], next - here)
		else:
			# The last bone has nothing after it: it points the same way as the
			# line from the bone before it, and is 80% as long.
			var before: Vector3 = skeleton.get_bone_global_rest(_tail[i - 1]).origin
			_tail_lengths.append(_tail_lengths[i - 1] * 0.8)
			_measure_pointing(skeleton, _tail[i], here - before)
	_ready_ok = _hip >= 0 and _head >= 0 and _legs.size() == 2 and _arms.size() == 2
	if not _ready_ok:
		push_warning("QuadStance: this skeleton is missing some Tripo bones (Hip, Head, limbs).")


## Looks up one limb's four bones and measures the first three.
func _chain(skeleton: Skeleton3D, names: Array) -> Array:
	var bones: Array = []
	for bone_name in names:
		bones.append(skeleton.find_bone(bone_name))
	for k in 3:
		if bones[k] >= 0 and bones[k + 1] >= 0:
			var a: Vector3 = skeleton.get_bone_global_rest(bones[k]).origin
			var b: Vector3 = skeleton.get_bone_global_rest(bones[k + 1]).origin
			_measure_pointing(skeleton, bones[k], b - a)
	return bones


func _measure_pointing(skeleton: Skeleton3D, bone: int, along: Vector3) -> void:
	var rest: Transform3D = skeleton.get_bone_global_rest(bone)
	_pointing[bone] = (rest.basis.inverse() * along.normalized()).normalized()
