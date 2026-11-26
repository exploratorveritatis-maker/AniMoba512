class_name BipedStanceSettings
extends Resource
## biped_stance_settings.gd
##
## All the tuning numbers for one animal's standing (two-legged) walk and run.
## Every animal gets its own settings file made from this script (the Croc's
## is Characters/Croc/croc_biped_stance.tres). Change the numbers in the
## Inspector, or live in the test scene with the sliders (press Tab), then
## press Save there to keep them.
##
## Speeds are in miles per hour. Distances (strides, foot lifts, sways, the
## tail's height) are in feet and inches for an animal whose legs are
## size_reference_leg_feet long; for longer or shorter legs they all scale to
## match, so a short-legged animal takes shorter, quicker steps with the same
## settings. "Start" is the number it began with, so you can always get back
## to it.
##
## How to tune, roughly in this order:
##   1. Speed: how fast he walks, runs and sprints.
##   2. Steps: stride (how far one full step cycle carries him), how long each
##      foot stays on the ground, and how high the feet lift. If his planted
##      feet slide, the stride is wrong for the speed: the test prints the
##      stride that would stop the sliding.
##   3. Body: how much his hips bob, sway and twist, and how far he leans.
##   4. Arms: where they hang and how much they swing.
##   5. Tail: dragging at a walk, lifting as he speeds up.

@export_group("Speed")
## The speeds below are the humanoid base speeds, for legs as long as a
## human's (human_leg_feet). Each animal's real speeds are scaled from them by
## the square root of its own leg length over that (half the leg length =
## about 70% of the speed). Its stats will change them further later.
## The leg length (hip joint to ankle, in feet) the base speeds are for.
## Start: 2.6 (an average adult human).
@export_range(0.5, 10.0, 0.05) var human_leg_feet: float = 2.6
## Walking speed, in miles per hour, for human-length legs: the stick pushed
## a little. Humanoid base: 3.5 mph. Start: 3.5.
@export_range(0.5, 20.0, 0.1) var walk_mph: float = 3.5
## Normal run speed, in miles per hour, for human-length legs: the stick
## pushed all the way. Humanoid base: 9 mph. Start: 9.
@export_range(1.0, 60.0, 0.5) var run_mph: float = 9.0
## Sprint speed, in miles per hour, for human-length legs (sprint button).
## Humanoid base: 14 mph. Start: 14.
@export_range(1.0, 80.0, 0.5) var sprint_mph: float = 14.0
## How quickly he speeds up, in miles per hour gained each second. Start: 20.
@export_range(1.0, 200.0, 1.0) var acceleration_mph_per_second: float = 20.0
## How quickly he slows down, in miles per hour lost each second. Start: 30.
@export_range(1.0, 200.0, 1.0) var braking_mph_per_second: float = 30.0

@export_group("Steps")
## The leg length (hip joint to ankle, in feet, at game size) that the step,
## body and tail distances below are written for. Leave it alone unless you
## want every distance to grow (smaller number) or shrink (bigger number)
## together. Start: 1.85 (the Croc's legs, so his numbers are real feet and
## inches).
@export_range(0.2, 10.0, 0.01) var size_reference_leg_feet: float = 1.85
## How far one full step cycle (a left step and a right step) carries him at
## his walking speed, in feet. Shorter = quicker little steps; longer = slower,
## reaching steps (his hips sink lower so his short legs can reach). Start: 2.6.
@export_range(0.5, 10.0, 0.05) var walk_stride_feet: float = 2.6
## The same at his run speed, in feet. Start: 5.5.
@export_range(0.5, 15.0, 0.05) var run_stride_feet: float = 5.5
## The same at his sprint speed, in feet. Start: 7.
@export_range(0.5, 20.0, 0.05) var sprint_stride_feet: float = 7.0
## At a walk, how much of each step cycle a foot spends on the ground. Over
## 0.5 means both feet are down together for a moment (a walk). Start: 0.6.
@export_range(0.3, 0.8, 0.01) var walk_ground_time: float = 0.6
## At a run, the same. Under 0.5 means a moment with both feet in the air (a
## run). Start: 0.36.
@export_range(0.15, 0.6, 0.01) var run_ground_time: float = 0.36
## At a sprint, the same. Start: 0.3.
@export_range(0.15, 0.6, 0.01) var sprint_ground_time: float = 0.3
## How high a foot lifts as it swings forward at a walk, in inches.
## Start: 3.
@export_range(0.0, 24.0, 0.25) var walk_foot_lift_inches: float = 3.0
## The same at a run, in inches: his heel kicks up behind him, folding the
## knee. Start: 10.
@export_range(0.0, 36.0, 0.25) var run_foot_lift_inches: float = 10.0
## When in its swing a foot is highest, as a share of the swing. 0.5 = in the
## middle; smaller = the heel kicks up early, right after push-off, and the
## leg then reaches out straight for the landing. Start: 0.4.
@export_range(0.2, 0.8, 0.01) var foot_lift_peak: float = 0.4
## How far apart his feet are, as a share of how far apart they are standing
## still. 1 = the same; smaller = he steps closer to his middle. Start: 0.9.
@export_range(0.3, 1.5, 0.01) var foot_spacing: float = 0.9
## Moves where his feet land forward (+) or back (-) of their resting spot,
## in inches. Start: 0.
@export_range(-12.0, 12.0, 0.25) var foot_forward_inches: float = 0.0
## How far his toes tip down as a foot pushes off, and up before it lands, in
## degrees. Start: 20.
@export_range(0.0, 60.0, 1.0) var toe_tip_degrees: float = 20.0

@export_group("Body")
## How straight his legs get when a foot lands and when it pushes off, as a
## share of the leg's full length. 1 = locked straight. His hips sit at
## whatever height lets the legs reach that far, so a longer stride lowers
## his hips. Between landing and push-off the leg bends under him. Start: 0.97.
@export_range(0.8, 1.0, 0.005) var leg_straightness: float = 0.97
## At a walk, how much his knee gives (his hips dip) as he passes over a
## planted foot, in inches. 0 = he vaults over a stiff leg, rising in the
## middle of each step like a person walking. Start: 0.
@export_range(0.0, 8.0, 0.05) var walk_knee_give_inches: float = 0.0
## At a run, the same: his knee bends as the foot takes his weight, so his
## hips are lowest over the planted foot. Start: 2.
@export_range(0.0, 10.0, 0.05) var run_knee_give_inches: float = 2.0
## At a run, how high his hips rise while both feet are off the ground, in
## inches. Start: 1.5.
@export_range(0.0, 10.0, 0.05) var run_air_rise_inches: float = 1.5
## How far his hips shift sideways over the planted foot, in inches, at a
## walk (it shrinks as he speeds up). Start: 1.
@export_range(0.0, 6.0, 0.05) var side_sway_inches: float = 1.0
## How far his hips twist with each step, in degrees (the hip of the forward
## leg turns forward). Start: 8.
@export_range(0.0, 40.0, 0.5) var hip_twist_degrees: float = 8.0
## How much his shoulders twist the other way, as a share of the hip twist.
## Start: 0.6.
@export_range(0.0, 1.5, 0.05) var shoulder_counter_twist: float = 0.6
## How far his upper body leans forward at a walk, in degrees. Start: 3.
@export_range(-20.0, 45.0, 0.5) var walk_lean_degrees: float = 3.0
## How far his upper body leans forward at a run, in degrees. Start: 10.
@export_range(-20.0, 60.0, 0.5) var run_lean_degrees: float = 10.0
## How far his upper body leans forward at a sprint, in degrees. Start: 18.
@export_range(-20.0, 70.0, 0.5) var sprint_lean_degrees: float = 18.0
## How much of the lean his neck takes back out, so his head stays level.
## 1 = all of it, 0 = his head tips forward with his body. Start: 0.8.
@export_range(0.0, 1.0, 0.05) var head_level: float = 0.8

@export_group("Arms")
## Which way his upper arms hang, standing: (forward, out to the side, up).
## Start: (0.05, 0.45, -0.89): down and a little out, clear of his belly.
@export var upper_arm_direction: Vector3 = Vector3(0.05, 0.45, -0.89)
## Which way his forearms point at a walk. Start: (0.35, 0.3, -0.89).
@export var forearm_direction: Vector3 = Vector3(0.35, 0.3, -0.89)
## Which way his forearms point at a run (elbows bent more). Start:
## (0.85, 0.2, -0.45).
@export var run_forearm_direction: Vector3 = Vector3(0.85, 0.2, -0.45)
## Which way his hands point. Start: (0.45, 0.2, -0.87).
@export var hand_direction: Vector3 = Vector3(0.45, 0.2, -0.87)
## How far his arms swing forward and back at a walk, in degrees each way.
## Each arm swings with the opposite leg. Start: 15.
@export_range(0.0, 90.0, 0.5) var walk_arm_swing_degrees: float = 15.0
## The same at a run, in degrees. Start: 40.
@export_range(0.0, 120.0, 0.5) var run_arm_swing_degrees: float = 40.0

@export_group("Tail")
## How far his tail swings side to side at a walk, in degrees, in an S-wave
## that runs from base to tip. Start: 12.
@export_range(0.0, 60.0, 0.5) var tail_sway_degrees: float = 12.0
## How many tail bones one S-wave spans. Fewer = tighter wiggles. Start: 7.
@export_range(1.0, 20.0, 0.5) var tail_wave_bones: float = 7.0
## How much of the sway the stiff base of the tail takes (the tip takes all
## of it). Start: 0.15.
@export_range(0.0, 1.0, 0.05) var tail_base_share: float = 0.15
## The tail drags along the floor this high (its bones' line), in inches.
## Start: 4.6 (the same as on all fours).
@export_range(0.0, 24.0, 0.1) var tail_ground_height_inches: float = 4.6
## The steepest the tail slopes down from his rump to reach the floor while
## dragging, in degrees. Start: 40.
@export_range(0.0, 85.0, 1.0) var tail_drag_slope_degrees: float = 40.0
## Held up at a run, how far the tail slopes down from his rump, in degrees.
## 0 = straight back, level; minus = it rises. Start: 12.
@export_range(-30.0, 60.0, 0.5) var tail_lifted_slope_degrees: float = 12.0
## The speed where the tail starts lifting off the floor, in miles per hour
## for human-length legs (scaled like the walk and run). Start: 4.
@export_range(0.0, 40.0, 0.5) var tail_lift_starts_mph: float = 4.0
## The speed where the tail is fully held up, in miles per hour. Start: 8.
@export_range(0.0, 60.0, 0.5) var tail_lift_full_mph: float = 8.0
