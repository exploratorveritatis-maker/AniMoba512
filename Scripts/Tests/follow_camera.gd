extends RefCounted
## follow_camera.gd
##
## The test scenes' camera.
##   * While he moves, the camera follows his turns, depending on where the
##     pad points:
##       - up (away from the camera): it swings around behind him, following;
##       - down (toward the camera): it swings around in front of him,
##         leading, so he keeps running at it;
##       - across: it doesn't swing, so it rides beside him in profile;
##       - in between: a blend (the swing gets weaker toward the sides).
##     The swing is faster the faster he goes. Holding the pad up-and-left
##     makes him curve around, with the camera following, like in Spyro.
##   * It trails his position a little, and follows his height even more
##     slowly, so hops and bobs don't bounce the view.
##   * When asked to swing (holding the pad in its turn-only zone), it swings
##     around behind him, and once started it finishes getting there even if
##     the finger lifts.
##   * Turning the camera by hand (right-drag) stops a swing.
##
## Tuning (set from the test scene's exports):
##   turn_speed     how fast it swings, in turns per second (for a hold in
##                  the turn zone, and while moving at his run speed).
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


## Moves the follow point toward "target", and turns camera_yaw: toward
## behind him when swing is true (or a swing is still finishing), otherwise
## by how he moves. heading_yaw is the way he faces (the model faces +Z).
## speed_share is his speed as a share of his run speed (0 = standing).
## pad_angle is where the pad points (0 = up, PI = down). Returns the new
## camera_yaw.
func update(delta: float, target: Vector3, camera_yaw: float, heading_yaw: float, swing: bool, speed_share: float = 0.0, pad_angle: float = 0.0) -> float:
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
		if speed_share <= 0.01:
			return camera_yaw
		# Moving: up swings it behind him, down swings it in front of him,
		# across doesn't swing (profile). cos() blends the in-between angles.
		var lean: float = cos(pad_angle)
		var goal: float = heading_yaw + PI if lean > 0.0 else heading_yaw
		var gap: float = wrapf(goal - camera_yaw, -PI, PI)
		# Eases in close to the goal so it settles without overshooting.
		var rate: float = turn_speed * TAU * absf(lean) * minf(speed_share, 1.5) * minf(absf(gap) / 0.6, 1.0)
		return camera_yaw + clampf(gap, -rate * delta, rate * delta)
	# Behind him: the camera sits opposite the way he faces.
	var diff: float = wrapf(heading_yaw + PI - camera_yaw, -PI, PI)
	var step: float = signf(diff) * minf(absf(diff), turn_speed * TAU * delta)
	if absf(diff - step) < deg_to_rad(0.5):
		_swinging = false
	return camera_yaw + step
