class_name HopStance
extends SkeletonModifier3D
## hop_stance.gd
##
## Makes a Tripo-rigged hopper (the Kangaroo) move procedurally: the slow
## "five-legged" walk (front paws and tail on the ground while both back feet
## swing forward together, then the other way round), and hopping with both
## feet together, the faster the longer each hop. This node must be a child
## of the model's Skeleton3D. When he stands still (and isn't crouched), it
## fades out and his idle animation shows.
##
## The controller tells it, every frame, through the variables below:
##   move_amount   how far the stick is pushed (0 to 1). Up to the walk zone
##                 he walks; past it he hops, and the push sets how FAR each
##                 hop goes (just past the zone = a little hop of about 2 ft,
##                 a full push = his run hop). Each distance has its own
##                 height and hang time; his speed comes from the distance
##                 and how soon he hops again.
##   sprinting     the sprint button: sprint-distance hops.
##   crouched      true = locked into the five-legged walk (no hopping), and
##                 he stays in that pose when still, tail relaxed.
## It tells the controller back:
##   travel_speed  how fast to move his body forward right now (m/s).
##   landing_distance_for(push)  how far ahead his feet will land, for the
##                 landing marker.
##
## A hop, once started, finishes: its distance is set by the furthest push
## while his feet are on the ground before take-off, so a quick flick of the
## stick gives one hop as far as the flick. The hang time gives the player a
## moment to let go before landing, so he lands and stops instead of hopping
## again.
##
## Directions inside the skeleton: the model faces +Z, his left is +X and up
## is +Y.

const INCH: float = 0.0254
const FOOT: float = 0.3048
const MPH: float = 0.44704
const GRAVITY: float = 9.8
const SettingsScript = preload("res://Scripts/procedural/hop_stance_settings.gd")

## The tuning numbers.
@export var settings: SettingsScript

## Set by the controller: how far the stick is pushed, 0 to 1.
var move_amount: float = 0.0
## Set by the controller: locked into the five-legged walk.
var crouched: bool = false
## Set by the controller: the sprint button is held. While hopping, his hops
## are then sprint length (his top speed) instead of following the push.
var sprinting: bool = false

## Read-only: how fast the controller should move him forward, in m/s.
var travel_speed: float = 0.0
## Read-only: true while a hop is under way (from the crouch before take-off
## to landing).
var hopping: bool = false
## Read-only: how far through the current hop, 0 (feet touch down) to 1.
var hop_phase: float = 0.0
## Read-only: the current hop's length, in meters.
var hop_length: float = 0.0
## Read-only: how much of the current hop his feet spend on the ground.
var ground_share: float = 0.3
## Read-only: the current hop's time in the air and on the ground, seconds.
var hop_air_time: float = 0.4
var hop_ground_time: float = 0.15
## Read-only: where he is in the walk cycle, 0 to 1.
var walk_phase: float = 0.0
## Read-only: how much of the movement is the procedural pose (0 = idle
## animation only).
var weight: float = 0.0
## Read-only: 0 = walk posture, 1 = hopping posture.
var hop_amount: float = 0.0
## Read-only: whether the feet / the front paws are on the ground right now.
var feet_planted: bool = true
var paws_planted: bool = true
## Read-only: how many hops he has finished (the test counts them).
var hops_done: int = 0

const FORWARD: Vector3 = Vector3(0, 0, 1)
const LEFT: Vector3 = Vector3(1, 0, 0)
const UP: Vector3 = Vector3(0, 1, 0)
const LEG_BONES: Array = [["L_Thigh", "L_Calf", "L_Foot", "L_ToeBase"], ["R_Thigh", "R_Calf", "R_Foot", "R_ToeBase"]]
const ARM_BONES: Array = [["L_Upperarm", "L_Forearm", "L_Hand", "L_Mid1"], ["R_Upperarm", "R_Forearm", "R_Hand", "R_Mid1"]]
const TAIL_BONES: Array[String] = ["Tail01", "Tail02", "Tail03", "Tail04", "Tail05", "Tail06"]

var _hip: int = -1
var _neck: int = -1
var _head: int = -1
var _legs: Array = []
var _arms: Array = []
var _tail: Array[int] = []
var _tail_lengths: Array[float] = []
# The tail's shape as built (standing): each bone's direction, and how far
# the line from its base to its tip slopes down (radians).
var _rest_tail_dirs: Array[Vector3] = []
var _rest_tail_slope: float = 0.0
var _pointing: Dictionary = {}
var _ready_ok: bool = false
var _rest_ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _thigh_length: Array[float] = [0.0, 0.0]
var _shin_length: Array[float] = [0.0, 0.0]
var _upper_length: Array[float] = [0.0, 0.0]
var _fore_length: Array[float] = [0.0, 0.0]
var _rest_foot_direction: Array[Vector3] = [FORWARD, FORWARD]
var _walk_speed: float = 0.0     # m/s, eased
var _hop_push: float = 0.0       # the push the current hop was planned with
var _landing: bool = false
var _paw_base_z: float = INF     # the shoulders' average forward position (see step 5)
var _delta_now: float = 0.0       # the last hop is landing: finish the ground part, then stop


func _ready() -> void:
	_find_bones()


## How far ahead (in meters, along the way he faces) his feet will land if
## he hops with this stick push from where he is now. Used for the landing
## marker. Returns 0 for pushes in the walk zone.
func landing_distance_for(push: float) -> float:
	if settings == null or push <= settings.walk_zone or crouched:
		return 0.0
	if hopping and not _landing:
		# The hop under way lands first: the rest of its flight.
		var air_share: float = 1.0 - ground_share
		var flown: float = clampf((hop_phase - ground_share) / maxf(air_share, 0.001), 0.0, 1.0)
		var flight: float = hop_length * air_share
		return flight * (1.0 - flown) + hop_length * ground_share * 0.5
	return hop_plan_for(push)[0]


## Plans a hop for a stick push past the walk zone: returns
## [distance (m), time in the air (s), time on the ground (s)].
## The push sets the DISTANCE: from the shortest hop just past the walk zone
## up to the run hop at a full push (the sprint hop while sprint is held).
## Each distance has its own hang time (so its own height): the time in the
## air is blended between the shortest, run and sprint hops, which are set so
## that hopping again and again at those distances gives his run and sprint
## speeds. His speed is simply distance / (air time + ground time).
func hop_plan_for(push: float) -> Array:
	var s: SettingsScript = settings
	var d_short: float = s.shortest_hop_feet * FOOT
	var d_run: float = maxf(s.run_hop_feet * FOOT, d_short + 0.01)
	var d_sprint: float = maxf(s.sprint_hop_feet * FOOT, d_run + 0.01)
	var distance: float
	if sprinting:
		distance = d_sprint
	else:
		distance = lerpf(d_short, d_run, clampf(inverse_lerp(s.walk_zone, 1.0, push), 0.0, 1.0))
	# The three anchor hops: (distance, air time, ground time).
	var g_short: float = s.short_hop_ground_seconds
	var g_run: float = _ground_time_for(d_run, s.run_mph * MPH, s.run_hop_ground_seconds)
	var g_sprint: float = _ground_time_for(d_sprint, s.sprint_mph * MPH, s.sprint_hop_ground_seconds)
	var air_short: float = 2.0 * sqrt(2.0 * s.shortest_hop_height_inches * INCH / GRAVITY)
	var air_run: float = maxf(d_run / (s.run_mph * MPH) - g_run, 0.05)
	var air_sprint: float = maxf(d_sprint / (s.sprint_mph * MPH) - g_sprint, 0.05)
	var air: float
	var ground: float
	if distance <= d_run:
		var t: float = inverse_lerp(d_short, d_run, distance)
		air = lerpf(air_short, air_run, t)
		ground = lerpf(g_short, g_run, t)
	else:
		var t2: float = clampf(inverse_lerp(d_run, d_sprint, distance), 0.0, 1.0)
		air = lerpf(air_run, air_sprint, t2)
		ground = lerpf(g_run, g_sprint, t2)
	return [distance, air, ground]


## The time on the ground for a hop of this distance at this speed: the
## setting, but never so long that the planted feet would have to travel
## farther under him than his legs can reach (ground_reach_legs).
func _ground_time_for(distance: float, speed: float, wanted: float) -> float:
	return minf(wanted, _ground_reach_meters() / maxf(speed, 0.01))


func _ground_reach_meters() -> float:
	if not _ready_ok:
		return 0.5
	return settings.ground_reach_legs * (_thigh_length[0] + _shin_length[0]) * _world_scale()


## Starts the next hop with the plan for this push.
func _begin_hop(push: float) -> void:
	var plan: Array = hop_plan_for(push)
	hop_length = plan[0]
	hop_air_time = plan[1]
	hop_ground_time = plan[2]
	ground_share = hop_ground_time / (hop_air_time + hop_ground_time)
	_hop_push = push


func _process(delta: float) -> void:
	if settings == null:
		return
	var s: SettingsScript = settings
	_delta_now = delta
	var push: float = clampf(move_amount, 0.0, 1.0)
	var wants_hop: bool = push > s.walk_zone and not crouched
	# --- Hopping -------------------------------------------------------------
	# A hop: feet on the ground (crouch and push off), then the flight. The
	# push while the feet are down sets the next hop's distance (the furthest
	# push counts, so a quick flick still counts). Once in the air the hop
	# finishes; letting go of the stick before landing means he lands and
	# stops instead of hopping again.
	if hopping:
		if hop_phase < ground_share and not _landing and wants_hop and push > _hop_push:
			_begin_hop(push)
		hop_phase += delta / maxf(hop_air_time + hop_ground_time, 0.01)
		if _landing and hop_phase >= ground_share * 0.5:
			# Landed, body over the feet: stop.
			hopping = false
			_landing = false
			hop_phase = 0.0
			hop_length = 0.0
		elif hop_phase >= 1.0:
			# Touch down. Hop again if the stick is still pushed, otherwise land.
			hops_done += 1
			hop_phase -= 1.0
			if wants_hop:
				_begin_hop(push)
			else:
				_landing = true
	elif wants_hop:
		# Start from standing: from the middle of a ground contact (feet under
		# him), crouch and push off.
		hopping = true
		_landing = false
		_begin_hop(push)
		hop_phase = ground_share * 0.5
		_walk_speed = 0.0
	if hopping:
		# (While landing he keeps moving until his body is over his feet.)
		travel_speed = hop_length / maxf(hop_air_time + hop_ground_time, 0.01)
	# --- Five-legged walk ----------------------------------------------------
	else:
		var target: float = s.walk_mph * MPH * clampf(push / s.walk_zone, 0.0, 1.0)
		_walk_speed = move_toward(_walk_speed, target, s.walk_acceleration_mph_per_second * MPH * delta)
		travel_speed = _walk_speed
		walk_phase = fposmod(walk_phase + _walk_speed * delta / maxf(s.walk_stride_feet * FOOT, 0.01), 1.0)
	# --- Blending ------------------------------------------------------------
	var active: bool = hopping or crouched or push > 0.02 or _walk_speed > 0.05
	weight = move_toward(weight, 1.0 if active else 0.0, delta / s.fade_seconds)
	hop_amount = move_toward(hop_amount, 1.0 if hopping else 0.0, delta / s.posture_change_seconds)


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
	var s: SettingsScript = settings
	var unit: float = 1.0 / _world_scale()   # skeleton units per meter
	var inch: float = INCH * unit
	var h: float = clampf(hop_amount, 0.0, 1.0)

	# 1. Tip the body forward (a positive turn tips it nose down).
	var pitch: float = deg_to_rad(lerpf(s.walk_body_pitch_degrees, s.hop_body_pitch_degrees, h))
	_turn_bone(skeleton, _hip, LEFT, pitch * w)

	# 2. Where the feet (and, in the walk, the front paws) should be.
	var foot_targets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var toe_tip: float = 0.0
	# Hop: both feet together.
	var length: float = hop_length * unit
	var share: float = ground_share
	var hop_forward: float = 0.0
	var hop_up: float = 0.0
	var hop_air: float = -1.0     # how far through the time in the air (-1 = feet down)
	var hop_ground: float = -1.0  # how far through the time on the ground
	if hopping:
		var p: float = hop_phase
		if p < share:
			hop_ground = p / share
			hop_forward = length * share * (0.5 - hop_ground)
		else:
			hop_air = (p - share) / (1.0 - share)
			var eased: float = hop_air * hop_air * (3.0 - 2.0 * hop_air)
			hop_forward = length * share * (eased - 0.5)
			var bend: float = log(0.5) / log(clampf(s.foot_tuck_peak, 0.05, 0.95))
			hop_up = s.foot_tuck_inches * inch * sin(PI * pow(hop_air, bend))
			toe_tip = deg_to_rad(s.toe_tip_degrees) * sin(TAU * hop_air)
	# Walk: feet planted in the second half of the cycle, paws in the first.
	var stride: float = s.walk_stride_feet * FOOT * unit * clampf(_walk_speed / maxf(s.walk_mph * MPH * 0.3, 0.01), 0.0, 1.0)
	var walk_feet: Vector2 = _walk_offset(fposmod(walk_phase - 0.5, 1.0), stride, s.walk_lift_inches * inch)
	var walk_paws: Vector2 = _walk_offset(walk_phase, stride, s.walk_lift_inches * inch)
	feet_planted = (hop_ground >= 0.0 or not hopping) if h > 0.5 else walk_feet.y <= 0.0
	paws_planted = walk_paws.y <= 0.0
	for i in 2:
		var rest: Vector3 = _rest_ankle[i]
		var forward: float = lerpf(walk_feet.x, hop_forward, h)
		var up: float = lerpf(walk_feet.y, hop_up, h)
		foot_targets[i] = Vector3(rest.x * s.foot_spacing, rest.y + up, rest.z + forward)

	# 3. Hip height: high enough that a planted leg is as straight as the
	#    posture allows; in a hop's air time, riding an arc from push-off to
	#    landing; dipping as the knees give on landing.
	var straight: float = lerpf(s.walk_leg_straightness, s.hop_leg_straightness, h)
	var lift: float = INF
	for i in 2:
		var ground_spot: Vector3 = foot_targets[i]
		if hop_air >= 0.0:
			ground_spot.z = _rest_ankle[i].z + length * share * 0.5 * h + walk_feet.x * (1.0 - h)
		ground_spot.y = _rest_ankle[i].y
		lift = minf(lift, _hip_lift_for(skeleton, i, ground_spot, straight))
	if hop_ground >= 0.0:
		lift -= s.landing_give_inches * inch * sin(PI * hop_ground) * h
	if hop_air >= 0.0:
		# A real jump with this hang time rises g * t^2 / 8.
		var height: float = GRAVITY * hop_air_time * hop_air_time / 8.0 * s.hop_height_scale * unit
		lift += height * 4.0 * hop_air * (1.0 - hop_air) * h
	_move_bone(skeleton, _hip, UP * lift * w)

	# 3b. In the walk, tip the body further (or less) so the planted front
	#     paw spots are exactly within arm's reach (arm_reach of the arm's
	#     length): the shoulders swing around the hips, and the angle where
	#     the distance from shoulder to paw spot is right is found by halving.
	var paw_spots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var shoulders_now: float = (skeleton.get_bone_global_pose(_arms[0][0]).origin.z + skeleton.get_bone_global_pose(_arms[1][0]).origin.z) * 0.5
	if _paw_base_z == INF:
		_paw_base_z = shoulders_now
	# (The paws plant relative to where the shoulders sit on average, not
	# this instant, so a planted paw stays put on the ground.)
	_paw_base_z = lerpf(_paw_base_z, shoulders_now, clampf(_delta_now * 2.0, 0.0, 1.0))
	for i in 2:
		var sh: Vector3 = skeleton.get_bone_global_pose(_arms[i][0]).origin
		paw_spots[i] = Vector3(sh.x * s.paw_spacing, _rest_ankle[i].y * 0.5 + walk_paws.y, _paw_base_z + s.paw_forward_inches * inch + walk_paws.x)
	if h < 0.999:
		var hip_at: Vector3 = skeleton.get_bone_global_pose(_hip).origin
		var shoulder: Vector3 = (skeleton.get_bone_global_pose(_arms[0][0]).origin + skeleton.get_bone_global_pose(_arms[1][0]).origin) * 0.5
		var paw_mid: Vector3 = (paw_spots[0] + paw_spots[1]) * 0.5
		paw_mid.x = shoulder.x
		var want: float = (_upper_length[0] + _fore_length[0]) * s.arm_reach
		var low: float = -0.8
		var high: float = 0.8
		for round_ in 14:
			var mid: float = (low + high) * 0.5
			var turned: Vector3 = hip_at + Basis(LEFT, mid) * (shoulder - hip_at)
			# Tipping forward (a bigger angle) brings the shoulders down toward the paws.
			if turned.distance_to(paw_mid) > want:
				low = mid
			else:
				high = mid
		var extra: float = (low + high) * 0.5
		_turn_bone(skeleton, _hip, LEFT, extra * (1.0 - h) * w)
		pitch += extra * (1.0 - h)
	# Level the head back up.
	_turn_bone(skeleton, _neck, LEFT, -pitch * s.head_level * 0.6 * w)
	_turn_bone(skeleton, _head, LEFT, -pitch * s.head_level * 0.4 * w)

	# 4. Legs reach their spots (knees forward); toes tip in the air.
	for i in 2:
		_reach(skeleton, _legs[i], _thigh_length[i], _shin_length[i], foot_targets[i], FORWARD, w)
		_aim(skeleton, _legs[i][2], Basis(LEFT, toe_tip * h) * _rest_foot_direction[i], w)

	# 5. Arms: tucked in front while hopping; in the walk, the paws plant on
	#    the ground ahead of the shoulders (elbows pointing back).
	for i in 2:
		var side: float = 1.0 if i == 0 else -1.0
		var arm_bones: Array = _arms[i]
		_aim(skeleton, arm_bones[0], _mirror(s.hop_upper_arm_direction, side), h * w)
		_aim(skeleton, arm_bones[1], _mirror(s.hop_forearm_direction, side), h * w)
		_aim(skeleton, arm_bones[2], _mirror(s.hop_hand_direction, side), h * w)
		if h < 0.999:
			var paw: Vector3 = paw_spots[i]
			var elbow_way: Vector3 = (-FORWARD + LEFT * side * 0.5).normalized()
			_reach(skeleton, arm_bones, _upper_length[i], _fore_length[i], paw, elbow_way, (1.0 - h) * w)
			_aim(skeleton, arm_bones[2], (FORWARD * 0.6 - UP * 0.8).normalized(), (1.0 - h) * w)

	# 6. Tail: resting on the floor in the walk; held out behind while
	#    hopping, swinging down as the legs push back.
	_pose_tail(skeleton, w, h, inch)


## One limb's forward offset and lift in the walk, for a cycle position c
## (0 to 1): on the ground for the first half (moving back under him), then
## swinging forward in an arc. x = forward, y = lift.
func _walk_offset(c: float, stride: float, lift: float) -> Vector2:
	if c < 0.5:
		var q: float = c / 0.5
		return Vector2(stride * 0.5 * (0.5 - q), 0.0)
	var q2: float = (c - 0.5) / 0.5
	var eased: float = q2 * q2 * (3.0 - 2.0 * q2)
	return Vector2(stride * 0.5 * (eased - 0.5), lift * sin(PI * q2) * clampf(stride * 50.0, 0.0, 1.0))


## How far (skeleton units) the hips must move up (or down, if negative) for
## leg "side" to reach the ground spot with the leg stretched to
## "straightness" of its full length.
func _hip_lift_for(skeleton: Skeleton3D, side: int, spot: Vector3, straightness: float) -> float:
	var thigh: Vector3 = skeleton.get_bone_global_pose(_legs[side][0]).origin
	var flat: float = Vector2(spot.x - thigh.x, spot.z - thigh.z).length()
	var longest: float = (_thigh_length[side] + _shin_length[side]) * straightness
	if flat >= longest:
		return spot.y - thigh.y
	return spot.y + sqrt(longest * longest - flat * flat) - thigh.y


func _pose_tail(skeleton: Skeleton3D, w: float, h: float, inch: float) -> void:
	if _tail.size() < 2:
		return
	var s: SettingsScript = settings
	var floor_height: float = s.tail_ground_height_inches * inch
	var count: int = _tail.size()
	# Hopping: the tail keeps the relaxed curve it has standing (its shape as
	# built) and is held out stiff behind him in that shape. The whole tail
	# turns as one piece around its base: tilted so the line from base to tip
	# slopes down by hop_tail_slope_degrees, plus a small swing with each hop.
	var held: Array[Vector3] = []
	if h > 0.001:
		var swing: float = 0.0
		if hopping:
			swing = deg_to_rad(s.hop_tail_swing_degrees) * cos(TAU * (hop_phase - ground_share * 0.5))
		# (A positive turn around "left" tips the tail's tip up.)
		var turn: float = _rest_tail_slope - deg_to_rad(s.hop_tail_slope_degrees) - swing
		# Never into the floor: if the lowest joint would dip below the
		# tail's floor height, tip the whole tail up just enough.
		var base: Vector3 = skeleton.get_bone_global_pose(_tail[0]).origin
		for tries in 8:
			var lowest: float = INF
			var at: Vector3 = base
			for i in count:
				at += Basis(LEFT, turn) * _rest_tail_dirs[i] * _tail_lengths[i]
				lowest = minf(lowest, at.y)
			if lowest >= floor_height:
				break
			turn += 0.06
		for i in count:
			held.append(Basis(LEFT, turn) * _rest_tail_dirs[i])
	for i in count:
		# Walking and crouched: resting along the floor.
		var head: Vector3 = skeleton.get_bone_global_pose(_tail[i]).origin
		var to_floor: float = asin(clampf((head.y - floor_height) / _tail_lengths[i], -1.0, 1.0))
		var rest_slope: float = clampf(to_floor, 0.0, deg_to_rad(s.tail_drag_slope_degrees))
		var resting: Vector3 = -FORWARD * cos(rest_slope) - UP * sin(rest_slope)
		var direction: Vector3 = resting.slerp(held[i], h) if h > 0.001 else resting
		_aim(skeleton, _tail[i], direction, w)


## Bends a two-joint limb (bones[0] to bones[1] to bones[2]) so its end
## joint reaches "target", the middle joint bending toward "bend_way".
func _reach(skeleton: Skeleton3D, bones: Array, l1: float, l2: float, target: Vector3, bend_way: Vector3, w: float) -> void:
	if w <= 0.001:
		return
	var root: Vector3 = skeleton.get_bone_global_pose(bones[0]).origin
	var to_target: Vector3 = target - root
	var distance: float = clampf(to_target.length(), absf(l1 - l2) + 0.0001, (l1 + l2) * 0.9999)
	var along: Vector3 = to_target.normalized()
	var a: float = (l1 * l1 - l2 * l2 + distance * distance) / (2.0 * distance)
	var off: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
	var way: Vector3 = bend_way - along * along.dot(bend_way)
	if way.length() < 0.001:
		way = UP - along * along.dot(UP)
	var middle: Vector3 = root + along * a + way.normalized() * off
	_aim(skeleton, bones[0], middle - root, w)
	var middle_now: Vector3 = skeleton.get_bone_global_pose(bones[1]).origin
	_aim(skeleton, bones[1], target - middle_now, w)


func _mirror(v: Vector3, side: float) -> Vector3:
	return (FORWARD * v.x + LEFT * (v.y * side) + UP * v.z).normalized()


func _aim(skeleton: Skeleton3D, bone: int, direction: Vector3, amount: float) -> void:
	if bone < 0 or not _pointing.has(bone) or direction.length() < 0.00001 or amount <= 0.0001:
		return
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var now: Vector3 = (pose.basis * _pointing[bone]).normalized()
	var goal: Vector3 = now.slerp(direction.normalized(), clampf(amount, 0.0, 1.0))
	if now.dot(goal) > 0.99999:
		return
	pose.basis = Basis(Quaternion(now, goal.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func _turn_bone(skeleton: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if bone < 0 or absf(angle) < 0.00001:
		return
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(axis, angle) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)


func _move_bone(skeleton: Skeleton3D, bone: int, offset: Vector3) -> void:
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	pose.origin += offset
	skeleton.set_bone_global_pose(bone, pose)


func _world_scale() -> float:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return 1.0
	return skeleton.global_transform.basis.get_scale().y


## Looks up the bones and measures the rest pose (limb lengths, where the
## ankles are, which way each bone points).
func _find_bones() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	_hip = skeleton.find_bone("Hip")
	_neck = skeleton.find_bone("NeckTwist01")
	_head = skeleton.find_bone("Head")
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
			var before: Vector3 = skeleton.get_bone_global_rest(_tail[i - 1]).origin
			_tail_lengths.append(_tail_lengths[i - 1] * 0.8)
			_measure_pointing(skeleton, _tail[i], here - before)
	_rest_tail_dirs.clear()
	if _tail.size() >= 2:
		var tip: Vector3 = skeleton.get_bone_global_rest(_tail[0]).origin
		for i in _tail.size():
			var here: Vector3 = skeleton.get_bone_global_rest(_tail[i]).origin
			var next: Vector3
			if i + 1 < _tail.size():
				next = skeleton.get_bone_global_rest(_tail[i + 1]).origin
			else:
				next = here + (here - skeleton.get_bone_global_rest(_tail[i - 1]).origin).normalized() * _tail_lengths[i]
			_rest_tail_dirs.append((next - here).normalized())
			tip = next
		var chord: Vector3 = tip - skeleton.get_bone_global_rest(_tail[0]).origin
		_rest_tail_slope = atan2(-chord.y, Vector2(chord.x, chord.z).length())
	_ready_ok = _hip >= 0 and _legs.size() == 2 and _arms.size() == 2
	for limb in _legs + _arms:
		for bone in limb:
			if bone < 0:
				_ready_ok = false
	if not _ready_ok:
		push_warning("HopStance: this skeleton is missing some Tripo bones.")
		return
	for i in 2:
		var leg: Array = _legs[i]
		var thigh: Vector3 = skeleton.get_bone_global_rest(leg[0]).origin
		var knee: Vector3 = skeleton.get_bone_global_rest(leg[1]).origin
		var ankle: Vector3 = skeleton.get_bone_global_rest(leg[2]).origin
		var toe: Vector3 = skeleton.get_bone_global_rest(leg[3]).origin
		_rest_ankle[i] = ankle
		_thigh_length[i] = thigh.distance_to(knee)
		_shin_length[i] = knee.distance_to(ankle)
		_rest_foot_direction[i] = (toe - ankle).normalized()
		var arm: Array = _arms[i]
		var shoulder: Vector3 = skeleton.get_bone_global_rest(arm[0]).origin
		var elbow: Vector3 = skeleton.get_bone_global_rest(arm[1]).origin
		var wrist: Vector3 = skeleton.get_bone_global_rest(arm[2]).origin
		_upper_length[i] = shoulder.distance_to(elbow)
		_fore_length[i] = elbow.distance_to(wrist)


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
