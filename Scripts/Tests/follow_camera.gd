extends RefCounted
## follow_camera.gd
##
## The test scenes' camera.
##   * While he moves, the camera keeps its angle and goes along with him:
##     it follows when he moves away from it, leads when he moves toward it,
##     and travels beside him in profile when he moves across the screen.
##   * It trails his position a little, and follows his height even more
##     slowly, so hops and bobs don't bounce the view.
##   * When asked to swing (holding the pad in its turn-only zone), it swings
##     around behind him, and once started it finishes getting there even if
##     the finger lifts.
##   * Turning the camera by hand (right-drag) stops a swing.
##
## Tuning (set from the test scene's exports):
##   turn_speed     how fast it swings behind him, in turns per second.
##   follow_rate    how tightly it trails his position (higher = tighter).
##   height_rate    how tightly it follows his height (lower = smoother hops).

var turn_speed: float = 1.0
var follow_rate: float = 8.0
var height_rate: float = 2.5

var focus: Vector3 = Vector3.ZERO
var _started: bool = false
var _swinging: bool = false


## Call when the player turns the camera by hand.
func dragged() -> void:
	_swinging = false


## Moves the follow point toward "target", and, when swing is true (or a
## swing is still finishing), turns camera_yaw toward behind him.
## heading_yaw is the way he faces (the model faces +Z). Returns the new
## camera_yaw.
func update(delta: float, target: Vector3, camera_yaw: float, heading_yaw: float, swing: bool) -> float:
	if not _started:
		focus = target
		_started = true
	var k_flat: float = 1.0 - exp(-follow_rate * delta)
	var k_up: float = 1.0 - exp(-height_rate * delta)
	focus.x = lerpf(focus.x, target.x, k_flat)
	focus.z = lerpf(focus.z, target.z, k_flat)
	focus.y = lerpf(focus.y, target.y, k_up)
	if swing:
		_swinging = true
	if not _swinging:
		return camera_yaw
	# Behind him: the camera sits opposite the way he faces.
	var diff: float = wrapf(heading_yaw + PI - camera_yaw, -PI, PI)
	var step: float = signf(diff) * minf(absf(diff), turn_speed * TAU * delta)
	if absf(diff - step) < deg_to_rad(0.5):
		_swinging = false
	return camera_yaw + step
