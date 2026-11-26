class_name FollowCamera
extends RefCounted
## follow_camera.gd
##
## A Spyro-style chase camera, shared by the test scenes. It follows the
## animal smoothly instead of being locked to him:
##   * While he moves, the camera swings around behind him on its own, faster
##     the faster he goes. It swings lazily, so a quick turn doesn't whip the
##     view around, and running toward the camera turns it slowly.
##   * It trails his position a little, and follows his height even more
##     slowly, so hops and bobs don't bounce the view.
##   * Turning the camera by hand (right-drag) pauses the swing for a moment.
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

var turn_speed: float = 0.35
var pause_seconds: float = 1.5
var follow_rate: float = 8.0
var height_rate: float = 2.5

var focus: Vector3 = Vector3.ZERO
var _started: bool = false
var _manual_timer: float = 0.0


## Call when the player turns the camera by hand.
func dragged() -> void:
	_manual_timer = pause_seconds


## Moves the follow point toward "target" and swings camera_yaw toward
## behind the animal. heading_yaw is the way he faces (the model faces +Z);
## speed_share is his speed as a share of his run speed (0 to 1 or more).
## Returns the new camera_yaw.
func update(delta: float, target: Vector3, camera_yaw: float, heading_yaw: float, speed_share: float) -> float:
	if not _started:
		focus = target
		_started = true
	var k_flat: float = 1.0 - exp(-follow_rate * delta)
	var k_up: float = 1.0 - exp(-height_rate * delta)
	focus.x = lerpf(focus.x, target.x, k_flat)
	focus.z = lerpf(focus.z, target.z, k_flat)
	focus.y = lerpf(focus.y, target.y, k_up)
	_manual_timer = maxf(_manual_timer - delta, 0.0)
	if _manual_timer > 0.0 or speed_share < 0.02:
		return camera_yaw
	# Behind him: the camera sits opposite the way he faces.
	var behind: float = heading_yaw + PI
	var diff: float = wrapf(behind - camera_yaw, -PI, PI)
	var rate: float = turn_speed * TAU * clampf(speed_share, 0.0, 1.5)
	# Ease: swing quickly when far off, gently as it lines up.
	var step: float = diff * (1.0 - exp(-rate * delta / PI * 3.0))
	return camera_yaw + step
