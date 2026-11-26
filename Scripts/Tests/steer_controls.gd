extends RefCounted
## steer_controls.gd
##
## The movement controls shared by the test scenes. The stick (or WASD) is
## read like this:
##   * Forward always runs the way he faces, and the camera swings around
##     behind him to follow. Forward with some left / right curves him that
##     way as he runs.
##   * Left, right and back (and the angles between them) are directions on
##     the screen: he turns to face that way, then moves that way once he's
##     facing it. The camera does NOT follow these: left / right run him
##     across the screen, back runs him toward the camera (not a backwards
##     walk).
##
## Each physics frame the test scene calls steer() and uses what it set.

## How much of the push is "forward" before it counts as a forward push
## (otherwise it's a screen direction: left, right, back, or between).
const FORWARD_THRESHOLD: float = 0.1
## Within this many degrees of the way he's turning to, he moves at full
## speed; beyond it he slows, and past 90 degrees he only turns.
const FACING_DEGREES: float = 15.0

var yaw: float = 0.0            # the way he faces (the model faces +Z)
var move_amount: float = 0.0    # how much of the push becomes movement, 0 to 1
var camera_follows: bool = false  # true only on a forward push
var forward: bool = false       # same as camera_follows (kept for the camera)
var turning: bool = false       # still turning to face a screen direction
var screen_direction: bool = false  # pushed left / right / back (camera stays put)


## direction: which way is pushed (x = right, y = forward; its length is
## ignored). push: how much becomes movement, 0 to 1 (the stick's push, or
## the mouse-wheel setting for keys). turn_push: how strongly a forward
## push's left / right curves him, 0 to 1 (the stick's push; 1 for keys).
## camera_yaw: where the camera sits around him. turn_rate: how fast he
## turns, degrees per second.
func steer(direction: Vector2, push: float, turn_push: float, camera_yaw: float, turn_rate: float, delta: float) -> void:
	move_amount = 0.0
	camera_follows = false
	forward = false
	turning = false
	screen_direction = false
	if direction.length() < 0.05:
		return
	var u: Vector2 = direction.normalized()
	var length: float = clampf(push, 0.0, 1.0)
	var rate: float = deg_to_rad(turn_rate) * delta
	if u.y > FORWARD_THRESHOLD:
		# Forward: run the way he faces, curving with the left / right part.
		# Turning right makes his yaw smaller (his right is -X).
		yaw -= clampf(u.x * turn_push, -1.0, 1.0) * rate
		move_amount = u.y * length
		camera_follows = true
		forward = true
		return
	# A screen direction: turn to face it, then move once facing it.
	var look := Vector3(-sin(camera_yaw), 0, -cos(camera_yaw))
	var right := Vector3(-look.z, 0, look.x)
	var world: Vector3 = look * u.y + right * u.x
	var target: float = atan2(world.x, world.z)
	var diff: float = wrapf(target - yaw, -PI, PI)
	yaw += clampf(diff, -rate, rate)
	diff = absf(wrapf(target - yaw, -PI, PI))
	var facing: float = 1.0 if diff <= deg_to_rad(FACING_DEGREES) else maxf(cos(diff), 0.0)
	move_amount = length * facing
	turning = diff > deg_to_rad(FACING_DEGREES)
	screen_direction = true
