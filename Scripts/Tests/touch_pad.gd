extends Control
## touch_pad.gd
##
## The on-screen 360-degree pad for phones and tablets. Put a finger down
## anywhere on the left half of the screen and the pad appears centered under
## it. Then:
##   * The finger's direction from the center is the direction (up the screen
##     = away from the camera).
##   * The finger's distance from the center is the throttle: inside the inner
##     ring (the turn zone) he only turns to face that way; past it he moves,
##     faster the further out, up to full at the outer ring.
##   * A quick tap inside the inner ring turns him; holding there swings the
##     camera behind him.
## The test scene reads "direction" and "push" each frame (see
## steer_controls.gd for what they do).
##
## Tuning:
##   radius_share  the outer ring's size, as a share of the screen's height.
##   turn_zone     set by the test scene, so the inner ring matches the
##                 controls.

## The pad's outer ring radius, as a share of the screen's height. Start: 0.12.
@export_range(0.05, 0.3, 0.01) var radius_share: float = 0.12
## The turn-only zone (share of the radius); the test scene sets this.
var turn_zone: float = 0.25

var direction: Vector2 = Vector2.ZERO   # x = right, y = up the screen
var push: float = 0.0                   # 0 at the center, 1 at the outer ring
var active: bool = false
var _finger: int = -1
var _center: Vector2 = Vector2.ZERO
var _point: Vector2 = Vector2.ZERO


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _radius() -> float:
	return maxf(get_viewport_rect().size.y * radius_share, 1.0)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and touch.position.x < get_viewport_rect().size.x * 0.5:
			# A new finger on the left half: the pad centers under it.
			_finger = touch.index
			_center = touch.position
			_point = touch.position
			active = true
			_update()
		elif not touch.pressed and touch.index == _finger:
			_finger = -1
			active = false
			direction = Vector2.ZERO
			push = 0.0
			queue_redraw()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _finger:
			_point = drag.position
			_update()


func _update() -> void:
	var offset: Vector2 = _point - _center
	var r: float = _radius()
	push = clampf(offset.length() / r, 0.0, 1.0)
	# A finger that hasn't moved yet still counts as touching (a tap with no
	# direction does nothing).
	direction = Vector2(offset.x, -offset.y).normalized() if offset.length() > 2.0 else Vector2.ZERO
	push = maxf(push, 0.03) if direction != Vector2.ZERO else 0.0
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var r: float = _radius()
	draw_arc(_center, r, 0.0, TAU, 64, Color(1, 1, 1, 0.5), 3.0)
	draw_arc(_center, r * turn_zone, 0.0, TAU, 48, Color(1, 1, 1, 0.35), 2.0)
	var dot: Vector2 = _center + (_point - _center).limit_length(r)
	draw_circle(dot, r * 0.18, Color(1, 1, 1, 0.6))
