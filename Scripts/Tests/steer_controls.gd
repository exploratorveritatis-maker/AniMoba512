extends RefCounted
## steer_controls.gd
##
## The movement controls shared by the test scenes. The stick (or WASD) is
## read like this:
##   * Left / right turn him in place (no moving). The further the push, the
##     faster he turns.
##   * Forward runs the way he faces. The camera follows, swinging around
##     behind him.
##   * Back runs toward the camera (he turns around to face it, then runs at
##     it; not a backwards walk). The camera lets him come at it.
##   * In between, they blend: forward-right runs while curving right;
##     back-right runs toward the camera, off to the right of the screen.
##
## Each physics frame the test scene calls steer() and uses what it returns.

## How far off his target direction (degrees) still counts as "still
## turning" when running back toward the camera; the camera waits until he's
## within it.
const STILL_TURNING_DEGREES: float = 20.0

var yaw: float = 0.0            # the way he faces (the model faces +Z)
var move_amount: float = 0.0    # how much of the push becomes movement, 0 to 1
var camera_follows: bool = false
var turning: bool = false
var forward: bool = false       # pushed forward: the camera always follows


## direction: which way is pushed (x = right, y = forward; its length is
## ignored). push: how much of it becomes movement, 0 to 1 (the stick's push,
## or the mouse-wheel setting for keys). turn_push: how strongly left / right
## turn him, 0 to 1 (the stick's push; 1 for keys). camera_yaw: where the
## camera sits around him. turn_rate: how fast he turns, degrees per second.
## Updates yaw, move_amount, camera_follows and turning.
func steer(direction: Vector2, push: float, turn_push: float, camera_yaw: float, turn_rate: float, delta: float) -> void:
	move_amount = 0.0
	camera_follows = false
	turning = false
	forward = false
	if direction.length() < 0.05:
		return
	var u: Vector2 = direction.normalized()
	var length: float = clampf(push, 0.0, 1.0)
	var rate: float = deg_to_rad(turn_rate) * delta
	if u.y >= -0.1:
		# Forward (or straight sideways): steer. Turning right makes his yaw
		# smaller (the model faces +Z, his right is -X).
		yaw -= clampf(u.x * turn_push, -1.0, 1.0) * rate
		move_amount = maxf(u.y, 0.0) * length
		camera_follows = u.y > 0.1
		forward = camera_follows
	else:
		# Back: face toward the camera (the camera sits at camera_yaw around
		# him), offset toward the side pushed; on screen, back-right heads
		# to the right of the screen.
		var target: float = camera_yaw + atan2(u.x, -u.y)
		var diff: float = wrapf(target - yaw, -PI, PI)
		yaw += clampf(diff, -rate, rate)
		diff = wrapf(target - yaw, -PI, PI)
		# Run once he's roughly facing that way (none while facing away).
		move_amount = length * maxf(cos(diff), 0.0)
		camera_follows = true
		turning = absf(diff) > deg_to_rad(STILL_TURNING_DEGREES)
