class_name FollowCamera
extends RefCounted
## follow_camera.gd
##
## A Spyro-style chase camera, shared by the test scenes. It follows the
## animal smoothly instead of being locked to him:
##   * While he moves, the camera swings around behind him on its own, faster
##     the faster he goes. It swings lazily, so a quick turn doesn't whip the
##     view around.
##   * Running toward the camera is allowed, like in Spyro: the camera backs
##     up in front of him instead of swinging around. It only swings for the
##     sideways part of his movement, and not at all while he runs within
##     toward_zone_degrees of straight at the camera.
##   * It trails his position a little, and follows his height even more
##     slowly, so hops and bobs don't bounce the view.
##   * Turning the camera by hand (right-drag) pauses the swing for a moment.
##   * Once it starts swinging behind him on a forward push, it finishes
##     getting all the way behind him, even if he stops moving.
##
## The test scene keeps its own camera_yaw, camera_pitch and camera_distance;
## each physics frame it calls update(), which nudges camera_yaw and returns
## the point to look at.
##
## Tuning (set from the test scene's exports):
##   turn_speed     how quickly it swings behind him, in turns per second at
##                  his run speed (it scales with his speed). 0 = no swing.
##   pause_seconds  how long after you drag the camera by hand before it
##                  starts swinging again.
##   follow_rate    how tightly it trails his position (higher = tighter).
##   height_rate    how tightly it follows his height (lower = smoother hops).
##   toward_zone_degrees  how far off straight-at-the-camera he can run with
##                  the camera not swinging at all.

var turn_speed: float = 1.0
var pause_seconds: float = 1.5
var follow_rate: float = 8.0
var height_rate: float = 2.5
var toward_zone_degrees: float = 50.0
var wait_while_turning: bool = true

var focus: Vector3 = Vector3.ZERO
var _started: bool = false
var _manual_timer: float = 0.0
# Once the camera starts following a forward push, it keeps swinging until
# it's all the way behind him, even if he stops.
var _finishing: bool = false


## Call when the player turns the camera by hand.
func dragged() -> void:
	_manual_timer = pause_seconds
	_finishing = false


## Moves the follow point toward "target" and swings camera_yaw toward
## behind the animal. heading_yaw is the way he faces (the model faces +Z);
## speed_share is his speed as a share of his run speed (0 to 1 or more).
## turning: true while he is still turning to face where the player pushes;
## with wait_while_turning on, the camera holds still until he's done.
## Returns the new camera_yaw.
## forward: true while he's pushed forward. Then the camera always swings
## around behind him (no "running at the camera" zone, no waiting), starting
## right away rather than waiting for him to build up speed.
## elsewhere: true while he's pushed left / right / back (a screen
## direction). The camera then stays put, and stops any unfinished swing.
func update(delta: float, target: Vector3, camera_yaw: float, heading_yaw: float, speed_share: float, turning: bool = false, forward: bool = false, elsewhere: bool = false) -> float:
	if not _started:
		focus = target
		_started = true
	var k_flat: float = 1.0 - exp(-follow_rate * delta)
	var k_up: float = 1.0 - exp(-height_rate * delta)
	focus.x = lerpf(focus.x, target.x, k_flat)
	focus.z = lerpf(focus.z, target.z, k_flat)
	focus.y = lerpf(focus.y, target.y, k_up)
	_manual_timer = maxf(_manual_timer - delta, 0.0)
	if elsewhere:
		_finishing = false
		return camera_yaw
	if forward:
		_finishing = true
	elif speed_share >= 0.02:
		# Pushed back (running at the camera): that takes over.
		_finishing = false
	elif _finishing:
		# Stopped, but the camera hasn't finished getting behind him: carry on.
		forward = true
	if forward:
		speed_share = maxf(speed_share, 0.5)
		turning = false
	if _manual_timer > 0.0 or speed_share < 0.02 or (wait_while_turning and turning):
		return camera_yaw
	# Behind him: the camera sits opposite the way he faces.
	var behind: float = heading_yaw + PI
	var diff: float = wrapf(behind - camera_yaw, -PI, PI)
	# How far he is from running straight at the camera (0 = straight at it).
	var off_toward: float = PI - absf(diff)
	var zone: float = deg_to_rad(toward_zone_degrees)
	if forward:
		zone = 0.0
	elif off_toward < zone:
		return camera_yaw
	var rate: float = turn_speed * TAU * clampf(speed_share, 0.0, 1.5)
	# Swing only for the sideways part of his movement (sin is biggest when
	# he runs across the view, zero when he runs away from or at the camera),
	# easing in from the edge of the toward zone.
	var ease_in: float = clampf((off_toward - zone) / deg_to_rad(30.0), 0.0, 1.0)
	var push: float = sin(absf(diff)) if absf(diff) > PI * 0.5 else absf(diff) / (PI * 0.5)
	if forward:
		# Forward: swing around behind him at full rate, even if he's facing
		# the camera (then it goes the way it's already leaning).
		ease_in = 1.0
		push = 1.0 if absf(diff) > PI * 0.5 else absf(diff) / (PI * 0.5) + 0.2
	var step: float = signf(diff) * minf(absf(diff), rate * push * ease_in * delta)
	if absf(diff - step) < deg_to_rad(1.0):
		_finishing = false   # all the way behind him
	return camera_yaw + step
