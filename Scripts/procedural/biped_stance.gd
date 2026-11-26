class_name BipedStance
extends SkeletonModifier3D
## biped_stance.gd
##
## Makes a Tripo-rigged animal walk and run upright on two legs,
## procedurally (by code, every frame, instead of with a baked animation).
## This node must be a child of the model's Skeleton3D, placed BEFORE the
## QuadStance node, so the two can share the skeleton: this one works while
## he stands, the QuadStance while he is on all fours, and they blend while
## he changes stance.
##
## What it does each frame, in order:
##   1. Works out where each foot should be. A foot on the ground moves
##      backward under him at exactly his ground speed, so it stands still on
##      the ground (no sliding). A foot in the air swings forward to its next
##      landing spot in an arc. The step cycle is driven by the distance he
##      travels, so faster = quicker steps; the stride grows with speed.
##   2. Sets his hips: at the height where his legs are nearly straight when
##      a foot lands and pushes off (so a longer stride lowers his hips), the
##      knee giving a little in between at a run, rising while both feet are
##      up, swaying over the planted foot, and twisting with the legs. His
##      shoulders twist back the other way.
##   3. Leans his upper body forward more as he speeds up, and turns his neck
##      back so his head stays level.
##   4. Bends each leg to reach its foot spot (two-joint reach: hip to knee
##      to ankle, knee pointing forward) and tips the toes as the foot pushes
##      off and lands.
##   5. Hangs his arms down and swings each one with the opposite leg.
##   6. Lays the tail along the floor behind him (dragging) at a walk, and
##      lifts it up behind him as he speeds up; an S-wave runs down it.
##
## Speeds: the settings hold the humanoid base speeds, for human-length
## legs; his real speeds are those times speed_factor() (shorter legs =
## slower). The controller asks real_mph() for his walk, run and sprint.
##
## The controller tells it three things every frame, through the variables
## weight, ground_speed and turn_speed below. All the tuning numbers live in a
## BipedStanceSettings file (see biped_stance_settings.gd).
##
## Directions inside the skeleton: the model faces +Z, his left is +X and up
## is +Y. The Tripo export keeps this for every animal.

const INCH: float = 0.0254
const FOOT: float = 0.3048
const MPH: float = 0.44704    # meters per second in one mile per hour
# The settings script, loaded by its file path (works even before Godot has
# indexed the class name).
const BipedSettings = preload("res://Scripts/procedural/biped_stance_settings.gd")

## The tuning numbers for this animal.
@export var settings: BipedSettings

## How much of this stance to use: 1 = standing fully, 0 = not at all (he is
## on all fours). The controller sets it to 1 minus the QuadStance's
## stance_weight, so the two blend while he changes stance.
var weight: float = 1.0
## How fast he moves over the ground this frame, in meters per second.
var ground_speed: float = 0.0
## How fast he is turning, in radians per second (+ = turning to his left).
var turn_speed: float = 0.0
## Where he is in the step cycle, in radians (one cycle = TAU = a left and a
## right step). Read-only for other scripts; the test scene prints it.
var gait_phase: float = 0.0
## The stride right now, in real feet per step cycle. Read-only.
var stride_now: float = 0.0
## How much of each step cycle a foot spends on the ground right now.
## Read-only.
var ground_time_now: float = 0.6
## Whether each foot is on the ground right now: [left, right]. Read-only;
## the test scene measures sliding with it.
var foot_planted: Array[bool] = [true, true]
## How much of a run (rather than a walk) his movement is: 0 walk, 1 run.
## Read-only.
var run_amount: float = 0.0

const FORWARD: Vector3 = Vector3(0, 0, 1)
const LEFT: Vector3 = Vector3(1, 0, 0)
const UP: Vector3 = Vector3(0, 1, 0)

# --- Bone names (Tripo's) -----------------------------------------------------
const LEG_BONES: Array = [["L_Thigh", "L_Calf", "L_Foot", "L_ToeBase"],
		["R_Thigh", "R_Calf", "R_Foot", "R_ToeBase"]]
const ARM_BONES: Array = [["L_Upperarm", "L_Forearm", "L_Hand", "L_Mid1"],
		["R_Upperarm", "R_Forearm", "R_Hand", "R_Mid1"]]
const TAIL_BONES: Array[String] = ["Tail01", "Tail02", "Tail03", "Tail04", "Tail05", "Tail06"]

# Bone numbers, looked up once.
var _hip: int = -1
var _pelvis: int = -1
var _waist: int = -1
var _neck: int = -1
var _legs: Array = []    # [side][thigh, calf, foot, toe]
var _arms: Array = []    # [side][upper, fore, hand, finger]
var _tail: Array[int] = []
var _ready_ok: bool = false
# For each bone we aim: the direction, in the bone's own frame, from the bone
# to the next joint along the limb. Measured once from the rest pose.
var _pointing: Dictionary = {}
# Measured once from the rest pose (standing straight), in skeleton units.
var _rest_hip: Vector3 = Vector3.ZERO
var _rest_ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _rest_thigh_from_hip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _thigh_length: Array[float] = [0.0, 0.0]
var _shin_length: Array[float] = [0.0, 0.0]
var _rest_foot_direction: Array[Vector3] = [FORWARD, FORWARD]
var _tail_lengths: Array[float] = []


func _ready() -> void:
	_find_bones()


func _process(delta: float) -> void:
	if settings == null:
		return
	var s: BipedSettings = settings
	var mph: float = ground_speed / MPH / speed_factor()   # as if on human-length legs (see speed_factor)
	# How much of a run, and of a sprint, his speed is.
	run_amount = smoothstep(s.walk_mph, s.run_mph, mph)
	var sprint_amount: float = clampf(inverse_lerp(s.run_mph, s.sprint_mph, mph), 0.0, 1.0)
	ground_time_now = lerpf(lerpf(s.walk_ground_time, s.run_ground_time, run_amount), s.sprint_ground_time, sprint_amount)
	# The step cycle moves forward with the distance travelled: one full cycle
	# per stride.
	stride_now = _stride_for(mph) * size_factor()
	gait_phase = fmod(gait_phase + ground_speed * delta * TAU / maxf(stride_now * FOOT, 0.01), TAU * 1000.0)


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or settings == null:
		return
	if not _ready_ok:
		_find_bones()
		if not _ready_ok:
			return
	var w: float = clampf(weight, 0.0, 1.0)
	if w <= 0.001:
		return
	var s: BipedSettings = settings
	var mph: float = ground_speed / MPH / speed_factor()   # as if on human-length legs (see speed_factor)
	var unit: float = 1.0 / _world_scale()   # skeleton units in one real meter
	var inch: float = INCH * unit
	# Inches for the step, body and tail distances: scaled with the length of
	# his legs (see size_reference_leg_feet), so smaller animals take smaller
	# steps.
	var sized_inch: float = inch * size_factor()
	# step: how big his steps are, from 0 standing still to 1 at half his
	# walking speed and above (so he doesn't take full strides while barely
	# moving).
	var step: float = clampf(mph / maxf(s.walk_mph * 0.5, 0.1), 0.0, 1.0)
	var r: float = run_amount
	var sprint_amount: float = clampf(inverse_lerp(s.run_mph, s.sprint_mph, mph), 0.0, 1.0)
	var duty: float = ground_time_now
	# How far a planted foot travels under him during its time on the ground.
	var reach: float = stride_now * FOOT * unit * duty * step
	var cycle: float = fposmod(gait_phase / TAU, 1.0)

	# 1. Where each foot should be (skeleton space), and its toe tip.
	var targets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var toe_tip: Array[float] = [0.0, 0.0]
	var ahead: Array[float] = [0.0, 0.0]   # each foot's forward offset, -1 (back) to +1 (forward)
	var lift: float = lerpf(s.walk_foot_lift_inches, s.run_foot_lift_inches, r) * sized_inch * step
	# Bends the swing's time so the foot is highest at foot_lift_peak.
	var lift_bend: float = log(0.5) / log(clampf(s.foot_lift_peak, 0.05, 0.95))
	var ground_q: Array[float] = [-1.0, -1.0]   # how far through its time on the ground each foot is (-1 = in the air)
	var air_q: float = -1.0                      # how far through a moment with both feet up (-1 = not now)
	for i in 2:
		var p: float = fposmod(cycle + 0.5 * i, 1.0)   # 0 = this foot lands
		var forward: float = 0.0
		var up: float = 0.0
		if p < duty:
			# On the ground: moves back under him at his ground speed.
			var q: float = p / duty
			forward = reach * (0.5 - q)
			ground_q[i] = q
			foot_planted[i] = true
		else:
			# In the air: swings forward to the next landing spot in an arc.
			var q: float = (p - duty) / (1.0 - duty)
			var eased: float = q * q * (3.0 - 2.0 * q)
			forward = reach * (eased - 0.5)
			up = lift * sin(PI * pow(q, lift_bend))
			toe_tip[i] = deg_to_rad(s.toe_tip_degrees) * sin(TAU * q) * step   # toes down at push-off, up before landing
			foot_planted[i] = false
			# Both feet up (a run): the other foot lands half a cycle after this
			# one, so this is the gap between this foot's push-off and the other's landing.
			var gap: float = 0.5 - duty
			if gap > 0.0 and p - duty < gap:
				air_q = (p - duty) / gap
		ahead[i] = forward / maxf(reach * 0.5, 0.00001) if reach > 0.00001 else 0.0
		var rest: Vector3 = _rest_ankle[i]
		targets[i] = Vector3(rest.x * s.foot_spacing, rest.y + up, rest.z + forward + s.foot_forward_inches * sized_inch)

	# 2. The hips. Their height comes from the legs: high enough that a planted
	#    leg is as straight as leg_straightness allows where it is, minus the
	#    knee's give in the middle of the step. With both feet down, the lower
	#    one wins; with both up, the hips ride an arc between push-off and
	#    landing (both with straight legs).
	var from_left_mid: float = TAU * (cycle - duty * 0.5)
	var sway: float = s.side_sway_inches * (1.0 - 0.7 * r) * sized_inch * cos(from_left_mid) * step   # + = toward his left
	var give: float = lerpf(s.walk_knee_give_inches, s.run_knee_give_inches, r) * sized_inch * step
	var hip_y: float = _rest_hip.y
	var any_down: bool = false
	for i in 2:
		if ground_q[i] >= 0.0:
			# (Never higher than he stands at rest.)
			hip_y = minf(hip_y, _hip_height_for(i, targets[i], s.leg_straightness) - give * sin(PI * ground_q[i]))
			any_down = true
	if not any_down:
		# Both feet up: the height at push-off and landing (straight leg, foot
		# half a stance behind or ahead), plus a rise in the middle.
		var edge := Vector3(_rest_ankle[0].x * s.foot_spacing, _rest_ankle[0].y, _rest_ankle[0].z + reach * 0.5 + s.foot_forward_inches * sized_inch)
		hip_y = minf(_rest_hip.y, _hip_height_for(0, edge, s.leg_straightness)) + s.run_air_rise_inches * sized_inch * sin(PI * clampf(air_q, 0.0, 1.0)) * step
	var hip_target: Vector3 = Vector3(_rest_hip.x + sway, hip_y, _rest_hip.z)
	# Never so high that a planted foot can't reach the ground: if it would
	# be, the hips come down instead.
	for i in 2:
		if foot_planted[i]:
			hip_target.y = minf(hip_target.y, _hip_height_for(i, targets[i], 0.995))
	var hip_now: Vector3 = skeleton.get_bone_global_pose(_hip).origin
	_move_bone(skeleton, _hip, (hip_target - hip_now) * w)
	# Hip twist: the hip of the forward leg turns forward. (Turning around
	# "up" by a minus angle swings his left side forward.)
	var twist: float = -deg_to_rad(s.hip_twist_degrees) * 0.5 * (ahead[0] - ahead[1]) * step
	_turn_bone(skeleton, _pelvis, UP, twist * w)
	_turn_bone(skeleton, _waist, UP, -twist * s.shoulder_counter_twist * w)

	# 3. Lean the upper body forward (a positive turn tips it nose down) and
	#    level the head back up.
	var lean: float = deg_to_rad(lerpf(lerpf(s.walk_lean_degrees, s.run_lean_degrees, r), s.sprint_lean_degrees, sprint_amount)) * step
	_turn_bone(skeleton, _waist, LEFT, lean * w)
	_turn_bone(skeleton, _neck, LEFT, -lean * s.head_level * w)

	# 4. Legs: reach each foot spot, knee forward.
	for i in 2:
		_reach_leg(skeleton, i, targets[i], toe_tip[i], w)

	# 5. Arms: hang down, each swinging with the opposite leg.
	var arm_swing: float = deg_to_rad(lerpf(s.walk_arm_swing_degrees, s.run_arm_swing_degrees, r)) * step
	for i in 2:
		var side: float = 1.0 if i == 0 else -1.0
		var forward_amount: float = ahead[1 - i]   # the opposite leg's forward offset
		var swing := Basis(LEFT, -arm_swing * forward_amount)   # (a minus turn swings the hand forward)
		var arm: Array = _arms[i]
		var forearm: Vector3 = s.forearm_direction.lerp(s.run_forearm_direction, r)
		_aim(skeleton, arm[0], swing * _mirror(s.upper_arm_direction, side), w)
		_aim(skeleton, arm[1], swing * _mirror(forearm, side), w)
		_aim(skeleton, arm[2], swing * _mirror(s.hand_direction, side), w)

	# 6. Tail.
	_pose_tail(skeleton, w, step, mph, sized_inch)


## How high the hips (the Hip bone) can be for leg "side" to reach the ankle
## spot with the leg stretched to "straightness" (share of its full length),
## in skeleton units. The hip joint's sideways sway is ignored (it is small).
func _hip_height_for(side: int, ankle: Vector3, straightness: float) -> float:
	var thigh_at: Vector3 = _rest_hip + _rest_thigh_from_hip[side]
	var flat: float = Vector2(ankle.x - thigh_at.x, ankle.z - thigh_at.z).length()
	var longest: float = (_thigh_length[side] + _shin_length[side]) * straightness
	if flat >= longest:
		return ankle.y - _rest_thigh_from_hip[side].y
	return ankle.y + sqrt(longest * longest - flat * flat) - _rest_thigh_from_hip[side].y


## Bends one leg so its ankle reaches the target spot (skeleton space): works
## out where the knee must be for the thigh and shin lengths, with the knee
## pointing forward, then aims the thigh at the knee and the shin at the
## ankle. If the spot is out of reach, the leg straightens toward it. Last,
## the foot points forward, its toes tipped by toe_tip (radians, + = down).
func _reach_leg(skeleton: Skeleton3D, side: int, target: Vector3, toe_tip: float, w: float) -> void:
	var leg: Array = _legs[side]
	var l1: float = _thigh_length[side]
	var l2: float = _shin_length[side]
	var hip_joint: Vector3 = skeleton.get_bone_global_pose(leg[0]).origin
	var to_target: Vector3 = target - hip_joint
	var distance: float = clampf(to_target.length(), absf(l1 - l2) + 0.0001, (l1 + l2) * 0.9999)
	var along: Vector3 = to_target.normalized()
	# How far along the hip-to-ankle line the knee sits, and how far off it.
	var a: float = (l1 * l1 - l2 * l2 + distance * distance) / (2.0 * distance)
	var off: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
	var knee_way: Vector3 = FORWARD - along * along.dot(FORWARD)
	if knee_way.length() < 0.001:
		knee_way = UP - along * along.dot(UP)
	var knee: Vector3 = hip_joint + along * a + knee_way.normalized() * off
	_aim(skeleton, leg[0], knee - hip_joint, w)
	var knee_now: Vector3 = skeleton.get_bone_global_pose(leg[1]).origin
	_aim(skeleton, leg[1], target - knee_now, w)
	_aim(skeleton, leg[2], Basis(LEFT, toe_tip) * _rest_foot_direction[side], w)


## Points the tail bone by bone. Dragging (at a walk): each bone slopes down
## from his rump until the tail reaches the floor height, then lies along
## it. Lifted (as he speeds up): the tail slopes gently down from his rump
## and levels out toward the tip, held off the floor (it never goes below
## the floor). An S-wave runs down it, once per step cycle.
func _pose_tail(skeleton: Skeleton3D, w: float, step: float, mph: float, inch: float) -> void:
	if _tail.size() < 2:
		return
	var s: BipedSettings = settings
	var floor_height: float = s.tail_ground_height_inches * inch
	var lifted: float = smoothstep(s.tail_lift_starts_mph, maxf(s.tail_lift_full_mph, s.tail_lift_starts_mph + 0.1), mph)
	var count: int = _tail.size()
	var wave_step: float = TAU / s.tail_wave_bones
	var yaw: float = 0.0
	for i in count:
		var share: float = lerpf(s.tail_base_share, 1.0, float(i) / float(count - 1))
		yaw += share * deg_to_rad(s.tail_sway_degrees) * step * sin(gait_phase - i * wave_step)
		var head: Vector3 = skeleton.get_bone_global_pose(_tail[i]).origin
		var length: float = _tail_lengths[i]
		# The slope (down = +) that would take this bone straight to the floor.
		var to_floor: float = asin(clampf((head.y - floor_height) / length, -1.0, 1.0))
		var drag: float = clampf(to_floor, minf(0.0, deg_to_rad(s.tail_drag_slope_degrees)), deg_to_rad(s.tail_drag_slope_degrees))
		var held: float = deg_to_rad(s.tail_lifted_slope_degrees) * (1.0 - float(i) / float(count - 1))
		var slope: float = minf(lerpf(drag, held, lifted), maxf(to_floor, drag))
		var back: Vector3 = Basis(UP, yaw) * -FORWARD
		_aim(skeleton, _tail[i], back * cos(slope) - UP * sin(slope), w)


## How much his real speeds differ from the humanoid base speeds in the
## settings (walk, run, sprint, and the tail-lift speeds), because of his leg
## length: the square root of his leg length (hip joint to ankle, at game
## size) divided by human_leg_feet. Half a human's leg length gives about 70%
## of the speed, the way real animals of different sizes move alike. Inside
## this script every speed is compared as if he had human-length legs.
func speed_factor() -> float:
	if not _ready_ok or settings == null:
		return 1.0
	var leg_feet: float = (_thigh_length[0] + _shin_length[0]) * _world_scale() / FOOT
	return sqrt(leg_feet / maxf(settings.human_leg_feet, 0.01))


## A humanoid base speed (mph, from the settings) turned into his real speed
## for his leg length. The controller uses this for his walk, run and sprint.
func real_mph(base_mph: float) -> float:
	return base_mph * speed_factor()


## How much his step, body and tail distances are scaled: the length of
## his legs (hip joint to ankle, at his game size) divided by
## size_reference_leg_feet. 1 for an animal with legs that long.
func size_factor() -> float:
	if not _ready_ok or settings == null:
		return 1.0
	var leg_feet: float = (_thigh_length[0] + _shin_length[0]) * _world_scale() / FOOT
	return leg_feet / maxf(settings.size_reference_leg_feet, 0.01)


## The stride (feet per step cycle, before size_factor) for a speed in mph: the walk stride
## up to walking speed, growing to the run stride at run speed and the sprint
## stride at sprint speed.
func _stride_for(mph: float) -> float:
	var s: BipedSettings = settings
	if mph <= s.walk_mph:
		return s.walk_stride_feet
	if mph <= s.run_mph:
		return lerpf(s.walk_stride_feet, s.run_stride_feet, inverse_lerp(s.walk_mph, s.run_mph, mph))
	return lerpf(s.run_stride_feet, s.sprint_stride_feet, clampf(inverse_lerp(s.run_mph, s.sprint_mph, mph), 0.0, 1.0))


## Turns a (forward, left, up) setting into a direction inside the skeleton,
## mirroring the left/right part for the right side (side = -1).
func _mirror(v: Vector3, side: float) -> Vector3:
	return (FORWARD * v.x + LEFT * (v.y * side) + UP * v.z).normalized()


## Turns a bone so it points along the given direction (inside the skeleton).
## amount 0 leaves it alone, 1 aims it all the way.
func _aim(skeleton: Skeleton3D, bone: int, direction: Vector3, amount: float) -> void:
	if bone < 0 or not _pointing.has(bone) or direction.length() < 0.00001:
		return
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var now: Vector3 = (pose.basis * _pointing[bone]).normalized()
	var goal: Vector3 = now.slerp(direction.normalized(), amount)
	if now.dot(goal) > 0.99999:
		return
	var turn := Quaternion(now, goal.normalized())
	pose.basis = Basis(turn) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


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


## How much the model is scaled up in the world (skeleton units to meters).
func _world_scale() -> float:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return 1.0
	return skeleton.global_transform.basis.get_scale().y


## Looks up every bone this script uses and measures the rest pose: limb
## directions, leg lengths, where the hips and ankles are standing straight.
func _find_bones() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	_hip = skeleton.find_bone("Hip")
	_pelvis = skeleton.find_bone("Pelvis")
	_waist = skeleton.find_bone("Waist")
	_neck = skeleton.find_bone("NeckTwist01")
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
	_ready_ok = _hip >= 0 and _pelvis >= 0 and _legs.size() == 2 and _arms.size() == 2
	for leg in _legs:
		for bone in leg:
			if bone < 0:
				_ready_ok = false
	if not _ready_ok:
		push_warning("BipedStance: this skeleton is missing some Tripo bones (Hip, Pelvis, legs, arms).")
		return
	_rest_hip = skeleton.get_bone_global_rest(_hip).origin
	for i in 2:
		var leg: Array = _legs[i]
		var thigh: Vector3 = skeleton.get_bone_global_rest(leg[0]).origin
		var knee: Vector3 = skeleton.get_bone_global_rest(leg[1]).origin
		var ankle: Vector3 = skeleton.get_bone_global_rest(leg[2]).origin
		var toe: Vector3 = skeleton.get_bone_global_rest(leg[3]).origin
		_rest_ankle[i] = ankle
		_rest_thigh_from_hip[i] = thigh - _rest_hip
		_thigh_length[i] = thigh.distance_to(knee)
		_shin_length[i] = knee.distance_to(ankle)
		_rest_foot_direction[i] = (toe - ankle).normalized()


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
