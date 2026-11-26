extends RefCounted
## steer_controls.gd
##
## The movement controls shared by the test scenes: one 360-degree pad (the
## touch pad on a phone, the stick on a gamepad, WASD + mouse wheel on a
## computer).
##   * Direction: where the finger is around the pad's center (or the stick
##     points), relative to the camera: up = away from the camera, down =
##     toward it, left / right = across the screen.
##   * Throttle: how far the finger is from the center (the stick's push, or
##     the mouse wheel for WASD).
##       - Inside the turn zone (near the center) he only turns to face that
##         way, without moving. A quick tap turns him all the way, even after
##         the finger lifts.
##       - Holding inside the turn zone swings the camera around behind him.
##       - Past the turn zone he moves that way, faster the further out
##         (the edge = his full run). He turns toward the direction while he
##         moves, slowing only for sharp turns.
##   * While he moves, the camera follows his turns: it swings around behind
##     him when he moves away from it, around in front of him (leading) when
##     he moves toward it, and keeps him in profile when he moves across the
##     screen; angles in between blend (see follow_camera.gd).
##
## Each physics frame the test scene calls steer() and uses what it set.

## How far out (share of a full push) the turn-only zone reaches.
var turn_zone: float = 0.25
## How long a hold in the turn zone (seconds) before the camera swings
## behind him; shorter touches are taps.
var hold_seconds: float = 0.25

var yaw: float = 0.0             # the way he faces (the model faces +Z)
var move_amount: float = 0.0     # throttle past the turn zone, 0 to 1
var camera_swing: bool = false   # the camera should swing behind him now
## Where the pad points, as an angle from straight up (0 = away from the
## camera, PI = toward it, +-PI/2 = across). The camera uses it while he moves.
var pad_angle: float = 0.0
var _target_yaw: float = 0.0     # where a tap or push wants him to face
var _turning_to_target: bool = false
var _hold: float = 0.0


## direction: which way is pushed (x = right, y = away from the camera; its
## length is ignored). push: how far from the center, 0 to 1. camera_yaw:
## where the camera sits around him. turn_rate: how fast he turns, degrees
## per second.
func steer(direction: Vector2, push: float, camera_yaw: float, turn_rate: float, delta: float) -> void:
	move_amount = 0.0
	camera_swing = false
	var rate: float = deg_to_rad(turn_rate) * delta
	if direction.length() >= 0.05 and push > 0.02:
		# The direction on the ground, relative to the camera.
		var u: Vector2 = direction.normalized()
		pad_angle = atan2(u.x, u.y)
		var look := Vector3(-sin(camera_yaw), 0, -cos(camera_yaw))
		var right := Vector3(-look.z, 0, look.x)
		var world: Vector3 = look * u.y + right * u.x
		_target_yaw = atan2(world.x, world.z)
		_turning_to_target = true
		if push < turn_zone:
			# Turn only; held long enough, the camera swings behind him.
			_hold += delta
			camera_swing = _hold >= hold_seconds
		else:
			_hold = 0.0
			var throttle: float = clampf(inverse_lerp(turn_zone, 1.0, push), 0.0, 1.0)
			var off: float = absf(wrapf(_target_yaw - yaw, -PI, PI))
			# Moves while turning; slows for sharp turns (none past 90 degrees).
			move_amount = throttle * maxf(cos(off), 0.0)
	else:
		_hold = 0.0
	# Turn toward the target (also after a tap, until he gets there).
	if _turning_to_target:
		var diff: float = wrapf(_target_yaw - yaw, -PI, PI)
		yaw += clampf(diff, -rate, rate)
		if absf(diff) <= rate:
			_turning_to_target = false
