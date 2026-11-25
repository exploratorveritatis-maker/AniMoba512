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


@export_group("Speed")
## His normal running speed on all fours, in miles per hour. This is a real
## croc's top measured speed, used as his everyday run. The joystick goes
## anywhere from 0 up to this; the keyboard always uses it. Start: 11.
@export_range(1.0, 80.0, 0.5) var run_mph: float = 11.0
## His sprint speed on all fours, in miles per hour. Start: 18.
@export_range(1.0, 100.0, 0.5) var sprint_mph: float = 18.0
## A slow walking pace, in miles per hour. Below it his steps get smaller;
## it is also where the walk stride (Gait) applies. Start: 2.
@export_range(0.5, 20.0, 0.1) var walk_mph: float = 2.0
## How fast he picks up speed, in miles per hour gained each second.
## Start: 25.
@export_range(1.0, 200.0, 1.0) var acceleration_mph_per_second: float = 25.0
## How fast he slows down when you let go, in miles per hour lost each second.
## Start: 35.
@export_range(1.0, 200.0, 1.0) var braking_mph_per_second: float = 35.0


@export_group("Body")
## How much longer his torso gets on all fours (1 = no change). The models
## are built short for standing; a croc on all fours is long and low.
## Start: 1.5.
@export_range(1.0, 4.0, 0.05) var torso_stretch: float = 1.5
## How much longer his neck gets on all fours, so his head reaches forward
## instead of sitting on his chest (1 = no change). Start: 1.3.
@export_range(1.0, 4.0, 0.05) var neck_stretch: float = 1.3
## Works like the torso stretch, on the back half of his torso (hips to
## waist). The torso stretch covers the front half (waist to shoulders).
## 1 = no change. Start: 1.
@export_range(1.0, 4.0, 0.05) var rear_torso_stretch: float = 1.0
## How much longer his tail gets on all fours (1 = no change). The tail still
## lies on the floor. Start: 1 (try 1.2 to 1.5).
@export_range(1.0, 4.0, 0.05) var tail_stretch: float = 1.0
## Tucks his belly in on all fours, so the gut he has standing (from carrying
## his weight upright) doesn't hang under him while he crawls. The tuck only
## moves the belly patch picked by hand in Blender (vertex group
## "BellyTuck_Area"). 0 = no tuck, 1 = the belly pulled in flat with the edges
## of that patch, more than 1 = pulled in past flat (a hollow), up to 2.
## Only used on all fours. Start: 1.
@export_range(0.0, 2.0, 0.05) var belly_tuck: float = 1.0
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
@export_range(-6.0, 12.0, 0.1) var ground_gap_inches: float = 0.0
## Tilts his body front-to-back on its own, every frame, so his hands and his
## feet both reach the floor even though his arms and legs differ in length.
## Turn it off to see the plain body pitch. Start: on.
@export var auto_level: bool = true
## The most the automatic tilt may lift his front (or his back), in degrees.
## Keep it small: the tilt is for evening out small differences, and big
## tilts prop him up like a sitting dog. Start: 10.
@export_range(0.0, 45.0, 0.5) var auto_level_max_degrees: float = 10.0
## How long it takes to stand back up from all fours (and to drop to all
## fours when the stretch is off), in seconds.
## Start: 0.35.
@export_range(0.05, 1.5, 0.05) var stance_change_seconds: float = 0.35

@export_group("Dropping to all fours")
## Going down to all fours plays a short move: he first stretches up into a
## deep, backward-arching Y (arms spread up, body lengthening), holds it for a
## moment, then lowers himself onto all four. (Standing back up skips the
## stretch.)
## Whether he plays the stretch at all. Off = he drops straight to all
## fours (taking stance_change_seconds, like standing back up). Start: on.
@export var stretch_before_dropping: bool = true
## How long he takes to rise into the stretch, in seconds. Start: 0.6.
@export_range(0.05, 3.0, 0.05) var stretch_seconds: float = 0.6
## How long he holds the top of the stretch, in seconds. Start: 0.2.
@export_range(0.0, 3.0, 0.05) var stretch_hold_seconds: float = 0.2
## How long he takes to lower himself from the stretch onto all fours, in
## seconds. Start: 0.7.
@export_range(0.05, 3.0, 0.05) var lower_seconds: float = 0.7
## How far his back arches backward at the top of the stretch, in degrees,
## spread along his spine (waist to chest). Start: 40.
@export_range(0.0, 90.0, 1.0) var stretch_arch_degrees: float = 40.0
## How far his head tips back at the top of the stretch, in degrees.
## Start: 20.
@export_range(0.0, 90.0, 1.0) var stretch_head_back_degrees: float = 20.0
## How much of his all-fours body length (the torso, neck and tail
## stretches) he already has at the top of the stretch. 1 = all of it, so he
## lengthens as he stretches (with his all-fours stretches that makes him
## very tall standing up); 0 = he only lengthens as he goes down.
## Start: 0.5.
@export_range(0.0, 1.0, 0.05) var stretch_lengthen: float = 0.5
## Which way his upper arms point in the stretch: (forward, out to the side,
## up). Start: (-0.15, 0.6, 0.79): up and out, a little back (the Y).
@export var stretch_upper_arm_direction: Vector3 = Vector3(-0.15, 0.6, 0.79)
## Which way his forearms point in the stretch. Start: (-0.15, 0.5, 0.85).
@export var stretch_forearm_direction: Vector3 = Vector3(-0.15, 0.5, 0.85)
## Which way his hands point in the stretch. Start: (-0.1, 0.45, 0.89).
@export var stretch_hand_direction: Vector3 = Vector3(-0.1, 0.45, 0.89)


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
## How far he travels during one full step cycle at walking speed, in feet
## (measured at his normal model size; it grows with him). In one cycle every
## limb takes one step. The cycle is driven by distance, not time. Too short
## and his planted feet slide backward; too long and they slide forward.
## Start: 0.9.
@export_range(0.2, 6.0, 0.05) var stride_feet: float = 0.9
## His stride at run speed, in feet at his normal size. Longer strides mean
## fewer, bigger steps. The limbs swing farther to match, so his feet still
## keep pace with the ground. Start: 1.8.
@export_range(0.2, 10.0, 0.05) var run_stride_feet: float = 1.8
## His stride at sprint speed, in feet at his normal size. Start: 2.15.
@export_range(0.2, 12.0, 0.05) var sprint_stride_feet: float = 2.15
## How far the thighs and upper arms swing forward and back while walking
## (in the same units as the directions). Faster strides swing farther,
## in proportion to the stride. Start: 0.4.
@export_range(0.0, 1.5, 0.01) var swing: float = 0.4
## The farthest the limbs may ever swing, however long the stride. If his
## feet slide at a sprint, the swing has hit this cap. Start: 1.6.
@export_range(0.2, 3.0, 0.05) var max_swing: float = 1.6
## Foot lock: measures his planted hands and feet every frame and adjusts the
## swing of his legs and arms so they stand still on the ground instead of
## skating, at any speed and stride. Start: on.
@export var foot_lock: bool = true
## How quickly the foot lock adjusts. Bigger = faster but twitchier.
## Start: 3.
@export_range(0.5, 20.0, 0.5) var foot_lock_speed: float = 3.0
## The speed where his diagonal walk starts turning into a gallop, in miles
## per hour. Start: 6.
@export_range(0.0, 80.0, 0.5) var gallop_starts_mph: float = 6.0
## The speed where he is in a full gallop (front legs together, then back legs
## together), in miles per hour. Start: 9.
@export_range(0.0, 80.0, 0.5) var gallop_full_mph: float = 9.0
## In a gallop, how far one side's foot lands after the other's, as a share
## of the step cycle. 0 = both together (a bound). Start: 0.08.
@export_range(0.0, 0.25, 0.01) var gallop_lead: float = 0.08
## At his run speed (before any gallop), how much of each stride a hand or
## foot spends on the ground. 0.5 = half; smaller = a springy trot with a
## moment in the air between steps, for long strides at speed. It eases in
## from his walk. Start: 0.5.
@export_range(0.1, 0.5, 0.01) var run_ground_time: float = 0.5
## In a full gallop, how much of each stride a hand or foot spends on the
## ground. 0.5 = half (the same as walking); smaller = quick pushes and long
## leaps, with all four feet in the air between them, so a long stride
## doesn't need the legs to reach farther than they can. Start: 0.5.
@export_range(0.1, 0.5, 0.01) var gallop_ground_time: float = 0.5
## In a gallop, how far his body folds up in the middle once every stride,
## in degrees: how steeply his back rises just in front of his hips. His back
## bows up in a hump from hips to chest, and the hips and shoulders are drawn
## closer together. 0 = no fold. Start: 70.
@export_range(0.0, 100.0, 0.5) var gallop_back_arch_degrees: float = 70.0
## In a gallop, how far the middle of his back dips down when he is stretched
## out (front legs reaching forward, back legs pushing back), in degrees
## (measured the same way as the arch).
## 0 = it only goes flat. Start: 0.
@export_range(0.0, 30.0, 0.5) var gallop_back_stretch_degrees: float = 0.0
## When in the stride the arch is highest, as a share of one stride.
## 0 = when his back legs have swung all the way forward under him (and his
## front legs are back), the gathered moment of a real gallop. 0.5 = half a
## stride later, when he is stretched out. Small changes (0.05 to 0.1) shift
## it a little earlier (minus) or later (plus). Start: 0.
@export_range(-0.5, 0.5, 0.01) var gallop_arch_timing: float = 0.0
## In a gallop, how high his whole body (and with it all four feet) leaves
## the ground once every stride, at the top of the jump, in inches. It
## happens at the gathered moment, just after his front feet push off and
## just before his back feet land. 0 = no airborne moment. (A real croc at
## these speeds would only leave the ground by a fraction of an inch; this is
## made bigger so you can see it.) Start: 4.
@export_range(0.0, 24.0, 0.5) var gallop_air_height_inches: float = 4.0
## How long the airborne moment lasts, as a share of one stride. 0.2 = a
## fifth of the stride. Longer = floatier. Start: 0.2.
@export_range(0.02, 0.5, 0.01) var gallop_air_time: float = 0.2
## When in the stride he is in the air, as a share of one stride. 0 = at the
## gathered moment (back legs forward under him, front legs back), the same
## moment as the top of the back arch with Gallop Arch Timing at 0. Minus =
## earlier, plus = later; 0.5 puts it at the stretched-out moment instead.
## Start: 0.
@export_range(-0.5, 0.5, 0.01) var gallop_air_timing: float = 0.0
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
@export_range(0.0, 24.0, 0.1) var tail_ground_height_inches: float = 2.5
## How much more steeply than the line of his back the base of the tail
## slopes down from his rump, in degrees. 0 = it carries straight on from his
## back. Negative numbers lift the base. Too steep and his rump looks
## collapsed. Start: 0.
@export_range(-30.0, 60.0, 1.0) var tail_base_slope_degrees: float = 0.0
## The steepest the tail may slope down toward its tip to reach the floor, in
## degrees. The slope grows bone by bone from the base slope to this.
## Start: 40.
@export_range(0.0, 80.0, 1.0) var tail_max_slope_degrees: float = 40.0
## How many tail bones it takes to curve from the base slope to the steepest
## slope. Fewer = the tail bends down to the floor sooner; more = a long,
## gentle curve (and a tail held higher). Start: 2.
@export_range(0.5, 6.0, 0.5) var tail_curve_bones: float = 2.0
