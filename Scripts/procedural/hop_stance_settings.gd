class_name HopStanceSettings
extends Resource
## hop_stance_settings.gd
##
## All the tuning numbers for a hopping animal's movement (the Kangaroo's is
## Characters/Kangaroo/kangaroo_hop_stance.tres). Change them in the
## Inspector, or live in the test scene with the sliders (press Tab), then
## press Save there to keep them.
##
## How a hopper moves:
##   * Slowly, the "five-legged" walk: front paws and tail plant on the
##     ground and both back feet swing forward together, then the back feet
##     plant and the paws and tail move forward.
##   * Faster, hopping: both feet together. The player sets how far each hop
##     goes; each distance has its own height and hang time, and his speed
##     comes from the distance and how soon he hops again.
##
## Speeds are in miles per hour; distances in real feet and inches at the
## animal's game size. "Start" is the number it began with. The starting
## speeds are real red kangaroo numbers: the five-legged walk up to about
## 3.7 mph, cruising around 16 mph, top speed (his sprint) about 37 mph
## with hops of nearly 20 ft.

@export_group("Speed")
## Top speed of the five-legged walk, in miles per hour (the stick pushed to
## the edge of the walk zone). Start: 3.7.
@export_range(0.5, 15.0, 0.1) var walk_mph: float = 3.7
## His normal hopping run, in miles per hour: hopping again and again at
## the run hop distance (the stick pushed all the way, or the mouse wheel at
## the top). About what red kangaroos cruise at when travelling. Start: 16.
@export_range(2.0, 60.0, 0.5) var run_mph: float = 16.0
## His sprint, in miles per hour: hopping again and again at the sprint hop
## distance (sprint button held: Shift, or clicking the stick / pulling the
## right trigger). His real top speed. Start: 37.
@export_range(5.0, 80.0, 0.5) var sprint_mph: float = 37.0
## How far the stick has to be pushed before he hops, as a share of a full
## push. Below it he does the five-legged walk. Start: 0.3.
@export_range(0.05, 0.9, 0.01) var walk_zone: float = 0.3
## How quickly the five-legged walk speeds up, in mph gained each second.
## Start: 10.
@export_range(1.0, 100.0, 1.0) var walk_acceleration_mph_per_second: float = 10.0

@export_group("Five-legged walk")
## How far one full cycle of the walk carries him, in feet (both feet
## forward, then paws and tail forward). Start: 2.
@export_range(0.3, 8.0, 0.05) var walk_stride_feet: float = 2.0
## How high his feet and paws lift as they swing forward, in inches.
## Start: 3.
@export_range(0.0, 24.0, 0.25) var walk_lift_inches: float = 3.0
## How straight his legs are in the walk, as a share of their full length
## (lower = more crouched, hips lower). Start: 0.75.
@export_range(0.4, 1.0, 0.01) var walk_leg_straightness: float = 0.75
## How far his body tips forward from upright in the walk, in degrees, before
## the automatic adjustment that lets his paws reach the ground. Start: 70.
@export_range(0.0, 120.0, 0.5) var walk_body_pitch_degrees: float = 70.0
## How much of his arm length his paws reach down with (the body tips
## forward until they can). Lower = bent elbows, chest lower. Start: 0.9.
@export_range(0.4, 1.0, 0.01) var arm_reach: float = 0.9
## Where his front paws plant, forward (+) or back (-) of his shoulders, in
## inches. Start: 4.
@export_range(-24.0, 24.0, 0.25) var paw_forward_inches: float = 4.0
## How far apart his front paws are, as a share of his shoulder width.
## Start: 1.
@export_range(0.3, 2.0, 0.01) var paw_spacing: float = 1.0

@export_group("Hop distance and height")
## The player picks how FAR each hop goes; height, hang time and speed follow
## from the distance. The push past the walk zone goes from the shortest hop
## to the run hop; the sprint button gives the sprint hop. In between, the
## hang time blends between these hops, so a farther hop is a longer,
## higher one (up to the run hop; a sprint hop is long and low, like a real
## kangaroo going flat out).
## The shortest hop (the stick just past the walk zone, or a tiny flick), in
## feet. Start: 2.
@export_range(0.5, 10.0, 0.1) var shortest_hop_feet: float = 2.0
## How high the shortest hop goes, in inches (this sets its hang time).
## Start: 6.
@export_range(0.5, 36.0, 0.25) var shortest_hop_height_inches: float = 6.0
## How long his feet are on the ground between short hops, in seconds.
## Start: 0.15.
@export_range(0.03, 0.6, 0.01) var short_hop_ground_seconds: float = 0.15
## The run hop distance (a full push), in feet. Its hang time is whatever
## makes repeated run hops go at his run speed. Start: 12.
@export_range(1.0, 40.0, 0.25) var run_hop_feet: float = 12.0
## How long his feet are on the ground between run hops, in seconds.
## Start: 0.1.
@export_range(0.03, 0.6, 0.01) var run_hop_ground_seconds: float = 0.1
## The sprint hop distance, in feet. Start: 20 (real red kangaroos at full
## speed: nearly 20 ft).
@export_range(1.0, 60.0, 0.25) var sprint_hop_feet: float = 20.0
## How long his feet are on the ground between sprint hops, in seconds.
## Start: 0.08.
@export_range(0.03, 0.6, 0.01) var sprint_hop_ground_seconds: float = 0.08

@export_group("Hop")
## How far his body tips forward from upright while hopping, in degrees.
## Start: 50.
@export_range(0.0, 100.0, 0.5) var hop_body_pitch_degrees: float = 50.0
## How straight his legs get as his feet land and push off, as a share of
## their full length. Start: 0.95.
@export_range(0.5, 1.0, 0.005) var hop_leg_straightness: float = 0.95
## The farthest his feet can travel under him while they are on the
## ground, in leg lengths (hip joint to ankle). Fast hops get a shorter time
## on the ground when needed, so the feet never have to reach farther.
## Start: 1.3.
@export_range(0.3, 3.0, 0.05) var ground_reach_legs: float = 1.3
## How much his knees give as he lands (his hips dip), in inches.
## Start: 3.
@export_range(0.0, 18.0, 0.25) var landing_give_inches: float = 3.0
## How high each hop goes, as a multiple of a real jump with its hang time.
## 1 = real; more = bouncier (looks only: it doesn't change the hang time).
## Start: 1.
@export_range(0.0, 6.0, 0.05) var hop_height_scale: float = 1.0
## How high his feet tuck up under him in the air, in inches. Start: 8.
@export_range(0.0, 36.0, 0.25) var foot_tuck_inches: float = 8.0
## When in the air his feet are tucked highest, as a share of the time in
## the air. Smaller = they tuck right after push-off. Start: 0.4.
@export_range(0.1, 0.9, 0.01) var foot_tuck_peak: float = 0.4
## How far his toes tip down as he pushes off, and up before he lands, in
## degrees. Start: 30.
@export_range(0.0, 80.0, 1.0) var toe_tip_degrees: float = 30.0
## How far apart his feet are, as a share of how far apart they are standing
## still. Start: 1.
@export_range(0.3, 2.0, 0.01) var foot_spacing: float = 1.0
## Which way his upper arms point while hopping: (forward, out to the side,
## up). Start: (0.45, 0.3, -0.84): tucked in front of his chest.
@export var hop_upper_arm_direction: Vector3 = Vector3(0.45, 0.3, -0.84)
## Which way his forearms point while hopping. Start: (0.9, 0.05, -0.4).
@export var hop_forearm_direction: Vector3 = Vector3(0.9, 0.05, -0.4)
## Which way his hands point while hopping. Start: (0.8, 0.0, -0.6).
@export var hop_hand_direction: Vector3 = Vector3(0.8, 0.0, -0.6)

@export_group("Head and tail")
## How much of the body's forward tip his neck takes back out, so his head
## stays more level. 1 = all of it. Start: 0.85.
@export_range(0.0, 1.2, 0.05) var head_level: float = 0.85
## While hopping, his tail keeps its relaxed standing curve and is held
## out stiff behind him in that shape. This is how far the line from the base
## of his tail to its tip slopes down, in degrees (0 = level; minus = the tip
## higher than the base). Start: 10.
@export_range(-45.0, 60.0, 0.5) var hop_tail_slope_degrees: float = 10.0
## While hopping, how far the whole stiff tail tips down and up with each
## hop, in degrees (down as his legs push back). 0 = held still. Start: 4.
@export_range(0.0, 30.0, 0.5) var hop_tail_swing_degrees: float = 4.0
## In the walk and the crouched idle, the tail rests along the floor this
## high (its bones' line), in inches. Start: 3.
@export_range(0.0, 24.0, 0.1) var tail_ground_height_inches: float = 3.0
## The steepest his tail slopes down from his rump to reach the floor, in
## degrees. Start: 50.
@export_range(0.0, 85.0, 1.0) var tail_drag_slope_degrees: float = 50.0

@export_group("Blending")
## How long the procedural movement takes to fade in when he starts moving,
## and out to his idle when he stops, in seconds. Start: 0.25.
@export_range(0.05, 2.0, 0.05) var fade_seconds: float = 0.25
## How long he takes to change between the walk and hopping postures, in
## seconds. Start: 0.25.
@export_range(0.05, 2.0, 0.05) var posture_change_seconds: float = 0.25
