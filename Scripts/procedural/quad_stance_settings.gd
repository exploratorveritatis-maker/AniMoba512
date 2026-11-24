class_name QuadStanceSettings
extends Resource
## quad_stance_settings.gd
##
## Every number that shapes an animal's four-legged stance and crawl. One file
## of these is saved per animal (the Croc's is
## Characters/Croc/croc_quad_stance.tres). The QuadStance script reads it
## every frame, so changing a value, in the Inspector or with the in-game
## sliders, shows up right away.
##
## HOW TO TUNE (a short guide)
## - Change one number at a time and watch him crawl toward and away from the
##   camera, then from the side.
## - Lengths are in inches or feet, measured on the model at its normal size.
##   If the animal is scaled up or down in the game, they scale with him.
## - Angles are in degrees.
## - The six "direction" settings aim each part of a limb. Each is three
##   numbers: (forward, toward his left, up). Only the mix matters, not the
##   size: (0, 0, -1) points straight down, (1, 0, 0) straight ahead,
##   (0, 1, 0) straight out to his left side, (-1, 0, -1) down and back at a
##   45 degree slant. Every setting is for his LEFT limb; the right limb is
##   the mirror image.
## - If something looks wrong after a change, compare against the starting
##   values written in each setting's description.


@export_group("Body")
## How far his whole body tips forward, nose down, when he drops to all fours,
## in degrees. 0 = still standing upright, 90 = lying flat. Start: 83.
@export_range(0.0, 120.0, 0.5) var body_pitch_degrees: float = 83.0
## How far his head and neck turn back up so he looks ahead instead of at the
## ground, in degrees. More than the body pitch tips his nose up. Start: 94.5.
@export_range(0.0, 150.0, 0.5) var head_lift_degrees: float = 94.5
## How much of the head lift the neck does. 0 = the head turns alone (a sharp
## bend at the base of the skull), 1 = the neck does it all. Start: 0.4.
@export_range(0.0, 1.0, 0.05) var neck_share: float = 0.4
## Gap left between his lowest hand or foot and the ground, in inches. Raise it
## if his hands or feet sink into the floor, lower it if they float. Start: 0.
@export_range(-2.0, 4.0, 0.1) var ground_gap_inches: float = 0.0
## Tilts his body front-to-back on its own, every frame, so his hands and his
## feet both reach the floor even though his arms and legs differ in length.
## Turn it off to see the plain body pitch. Start: on.
@export var auto_level: bool = true
## The most the automatic tilt may lift his front (or his back), in degrees.
## Keep it small: the tilt is for evening out small differences, and big
## tilts prop him up like a sitting dog. Start: 10.
@export_range(0.0, 45.0, 0.5) var auto_level_max_degrees: float = 10.0
## How long it takes to drop to all fours or stand back up, in seconds.
## Start: 0.35.
@export_range(0.05, 1.5, 0.05) var stance_change_seconds: float = 0.35


@export_group("Legs")
## Which way the thigh points (forward, left, up). The croc's thighs sprawl out
## to the side, nearly flat. Start: (-0.3, 0.94, -0.15).
@export var thigh_direction: Vector3 = Vector3(-0.3, 0.94, -0.15)
## Which way the shin points (forward, left, up). Start: (-0.1, 0.12, -0.985),
## nearly straight down.
@export var shin_direction: Vector3 = Vector3(-0.1, 0.12, -0.985)
## Which way the foot and toes point (forward, left, up). Start:
## (0.85, 0.4, -0.12), forward, a little out, flat on the floor.
@export var foot_direction: Vector3 = Vector3(0.85, 0.4, -0.12)


@export_group("Arms")
## Which way the upper arm points (forward, left, up). The croc's upper arms
## sprawl out to the side like his thighs, so his chest sits low. Start:
## (-0.2, 0.95, -0.2).
@export var upper_arm_direction: Vector3 = Vector3(-0.2, 0.95, -0.2)
## Which way the forearm points (forward, left, up). Start: (0.1, 0.05, -0.99),
## straight down under the shoulder.
@export var forearm_direction: Vector3 = Vector3(0.1, 0.05, -0.99)
## Which way the hand and fingers point (forward, left, up). Start:
## (0.9, 0.25, -0.25), forward with the palm down.
@export var hand_direction: Vector3 = Vector3(0.9, 0.25, -0.25)


@export_group("Gait")
## How far he travels during one full step cycle, in feet. In one cycle every
## limb takes one step. The cycle is driven by distance, not time, so he never
## runs faster than his steps allow. Too short and his feet scrabble and slide
## backward; too long and they slide forward. Start: 0.9.
@export_range(0.2, 6.0, 0.05) var stride_feet: float = 0.9
## The speed at which his limbs reach their full swing and lift, in feet per
## second. Slower than this, his steps are smaller. Start: 3.
@export_range(0.5, 20.0, 0.1) var full_step_speed: float = 3.0
## How far the thighs and upper arms swing forward and back while stepping
## (in the same units as the directions). Start: 0.4.
@export_range(0.0, 1.5, 0.01) var swing: float = 0.4
## How much the lower segments (shins and forearms) swing, as a share of the
## upper ones. Start: 0.5.
@export_range(0.0, 1.5, 0.05) var lower_swing_share: float = 0.5
## How high the thigh lifts as the leg steps forward. Start: 0.35.
@export_range(0.0, 1.5, 0.01) var thigh_lift: float = 0.35
## How high the shin lifts as the leg steps forward. Start: 0.5.
@export_range(0.0, 1.5, 0.01) var shin_lift: float = 0.5
## How far the shin trails back while the foot is off the ground, so the foot
## leaves the ground heel first. Start: 0.6.
@export_range(0.0, 1.5, 0.01) var shin_trail: float = 0.6
## How high the upper arm lifts as the arm steps forward. Start: 0.6.
@export_range(0.0, 1.5, 0.01) var upper_arm_lift: float = 0.6
## How high the forearm lifts as the arm steps forward. Start: 0.7.
@export_range(0.0, 1.5, 0.01) var forearm_lift: float = 0.7
## How far the forearm trails back while the hand is off the ground.
## Start: 0.3.
@export_range(0.0, 1.5, 0.01) var forearm_trail: float = 0.3


@export_group("Tail")
## How far the tip of the tail swings to each side at full crawling speed, in
## degrees per tail bone near the tip. Start: 10.
@export_range(0.0, 40.0, 0.5) var tail_sway_degrees: float = 10.0
## How much the thick base of the tail moves compared with the tip. 0 = the
## base stays still, 1 = it swings as much as the tip. Start: 0.15.
@export_range(0.0, 1.0, 0.05) var tail_base_share: float = 0.15
## How many tail bones one full S-curve takes up. Small numbers make a wiggly,
## snake-like tail; big numbers make one lazy sweep. Start: 7.
@export_range(2.0, 20.0, 0.5) var tail_wave_bones: float = 7.0
## How many side-to-side tail sways he makes per step cycle. 1 = the tail
## swings once each way per cycle. Start: 1.
@export_range(0.0, 3.0, 0.05) var tail_sways_per_step: float = 1.0
## A slow sway the tail keeps even when he stands still, in degrees per bone
## near the tip. Start: 2.
@export_range(0.0, 20.0, 0.5) var tail_idle_sway_degrees: float = 2.0
## How many slow idle sways the tail makes per second. Start: 0.3.
@export_range(0.05, 3.0, 0.05) var tail_idle_sways_per_second: float = 0.3
## How much the tail swings out behind him when he turns, in degrees per tail
## bone during a quick turn (half a circle per second). Start: 6.
@export_range(0.0, 30.0, 0.5) var tail_turn_lag_degrees: float = 6.0
## How quickly the tail catches up after a turn. Bigger = it catches up
## faster. Start: 4.
@export_range(0.5, 20.0, 0.5) var tail_catch_up: float = 4.0
## Height of the middle of the tail above the ground where it lies on the
## floor, in inches. Raise it if the tail sinks into the floor. Start: 2.5.
@export_range(0.0, 8.0, 0.1) var tail_ground_height_inches: float = 2.5
## The steepest the tail may slope down from the hips to reach the floor, in
## degrees. Start: 40.
@export_range(0.0, 80.0, 1.0) var tail_max_slope_degrees: float = 40.0
