extends Node3D
## croc_crawl_test.gd
##
## FOR TESTING ONLY. A small playground for an animal's procedural standing
## and four-legged stances (made for the Croc first; any Tripo-rigged animal
## works: its test scene sets the model, settings files and size below). It builds everything it needs (floor, light, camera, the
## Croc and a simple controller), so it touches no other scene. Safe to delete
## once the stance is part of the real fighter controller.
##
## Controls
##   W A S D        move (relative to the camera) at the keyboard speed
##   Mouse wheel    keyboard speed: up = faster, down = slower, from a crawl
##                  to his full run speed for the stance he is in (it is a
##                  share of the run speed, so it carries over when he
##                  changes stance)
##   Shift          sprint
##   Gamepad        left stick moves at any speed up to his run speed;
##                  click the stick or pull the right trigger to sprint
##   C              drop to all fours / stand back up
##   Right mouse    hold and drag to turn the camera
##   Ctrl + wheel   zoom
##   Tab            show or hide the tuning sliders
##
## Standing, he walks and runs on two legs (BipedStance); on all fours he
## crawls and gallops (QuadStance). The sliders show the settings for the
## stance he is in.
##
## With auto_check on, it runs a scripted test instead: drops to all fours,
## crawls, turns, prints measurements (lines starting with CHECK) and saves
## pictures into the hidden .godot/croc_shots folder.

const FOOT: float = 0.3048
const INCH: float = 0.0254
# The standing stance's scripts, loaded by file path (works even before Godot
# has indexed their class names).
const BipedStanceScript = preload("res://Scripts/procedural/biped_stance.gd")
const BipedSettingsScript = preload("res://Scripts/procedural/biped_stance_settings.gd")

## The animal's model (a Tripo glb with tail bones).
@export var model_scene: PackedScene = preload("res://Characters/Croc/Croc.glb")
## Loads the model straight from its .glb file each time the scene starts,
## instead of using Godot's imported copy. Then a freshly exported model shows
## up without Godot having to re-import it first (no clicking the editor).
## Test scenes only; the real game uses the imported copy.
@export var load_glb_directly: bool = true
@export_file("*.glb") var glb_path: String = "res://Characters/Croc/Croc.glb"
## His four-legged stance settings.
@export var settings: QuadStanceSettings = preload("res://Characters/Croc/croc_quad_stance.tres")
## His standing (two-legged) stance settings.
@export var biped_settings: BipedSettingsScript = preload("res://Characters/Croc/croc_biped_stance.tres")
## The keyboard speed he starts at, as a share of his run speed (the mouse
## wheel changes it while playing). 0.4 is about a walk. Start: 0.4.
@export_range(0.0, 1.0, 0.05) var keyboard_speed: float = 0.4
## How much one notch of the mouse wheel changes the keyboard speed, as a
## share of his run speed. Start: 0.05 (20 notches from stopped to full run).
@export_range(0.01, 0.5, 0.01) var wheel_speed_step: float = 0.05
## His snout-to-vent length, in feet: snout tip to the base of the tail
## (head and body length), measured along his body. The whole model is scaled evenly to match, so his
## legs and tail end up wherever his proportions put them. Start: 6.83
## (6 ft 10 in, an average adult male Nile crocodile).
@export_range(1.0, 15.0, 0.01) var snout_to_vent_feet: float = 6.83
## How fast he turns to face where he moves, in degrees per second.
@export_range(30.0, 1080.0, 10.0) var turn_rate: float = 300.0
## Runs the scripted measurement test instead of taking keyboard input.
@export var auto_check: bool = false
## The hidden folder (inside .godot) where the scripted test saves its
## pictures and measurements. One per animal, so they don't overwrite each
## other.
@export var shots_folder: String = "croc_shots"
## Spyro-style camera: while he moves, the camera swings around behind him
## on its own and trails him smoothly (see follow_camera.gd). Off = it stays
## where you put it.
@export var camera_follow: bool = true
## How the camera and his turning get along (so he can always turn to face
## the camera, even at speed). Press V while playing to switch.
##   0 = "Camera waits": the camera holds still while he is still turning to
##       face where you push, and only swings once he's facing that way.
##   1 = "Hold push direction": while you keep pushing the same way, the
##       direction he heads for stays fixed on the ground, even if the
##       camera swings; push a new way to pick a new direction.
@export_enum("Camera waits", "Hold push direction") var camera_turn_mode: int = 0
## How quickly the camera swings behind him, in turns per second at his run
## speed (it scales with his speed). Start: 1.
@export_range(0.0, 3.0, 0.05) var camera_turn_speed: float = 1.0
## How long after you turn the camera by hand before it starts following
## again, in seconds. Start: 1.5.
@export_range(0.0, 10.0, 0.1) var camera_pause_seconds: float = 1.5
## How tightly the camera follows his height (lower = smoother over hops and
## bobs). Start: 2.5.
@export_range(0.2, 20.0, 0.1) var camera_height_follow: float = 2.5
## How far off straight-at-the-camera he can run with the camera letting
## him come at it (not swinging around), in degrees. Start: 50.
@export_range(0.0, 90.0, 1.0) var camera_toward_zone_degrees: float = 50.0

var body: CharacterBody3D
var model: Node3D
var skeleton: Skeleton3D
var stance: QuadStance
var biped: BipedStanceScript
var speed_label: Label
# True while the keyboard (not a gamepad stick) is moving him.
var _using_keys: bool = false
var panel: CanvasLayer
var anim: AnimationPlayer
var camera: Camera3D
var crawling: bool = false
var yaw: float = 0.0
var camera_yaw: float = PI   # looking at him from behind-ish
var camera_pitch: float = -0.35
# (Loaded by file path, which works before Godot has indexed class names.)
# Hold-push-direction mode: the push it was set from, and the direction on
# the ground it holds.
var _held_push: Vector2 = Vector2.ZERO
var _held_move: Vector3 = Vector3.ZERO
var _turning: bool = false
var follow = preload("res://Scripts/Tests/follow_camera.gd").new()
var camera_distance: float = 2.2
var forced_move: Vector2 = Vector2.ZERO   # used by the scripted test
var forced: bool = false
var forced_sprint: bool = false
var speed_mph: float = 0.0    # his current ground speed
var size: float = 1.0         # how much the model is scaled up
const MPH: float = 0.44704
# Bone positions captured right after the stance has posed them (bone poses
# read at any other time are the animation's, before the stance's changes).
var posed: Dictionary = {}
const WATCHED: Array[String] = ["L_Thigh", "L_Calf", "Waist", "Spine01", "Spine02", "L_Upperarm", "Hip", "Head", "L_Hand", "R_Hand", "L_Mid1", "R_Mid1", "L_Foot", "R_Foot",
		"L_ToeBase", "R_ToeBase", "Tail01", "Tail02", "Tail03", "Tail04", "Tail05", "Tail06"]


func _ready() -> void:
	_build_world()
	body = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.22
	capsule.height = 0.72
	shape.shape = capsule
	shape.position.y = 0.36
	body.add_child(shape)
	add_child(body)
	model = _load_glb() if load_glb_directly else model_scene.instantiate()
	body.add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	# Scale him evenly so his snout-to-vent length matches.
	size = snout_to_vent_feet * FOOT / maxf(_model_snout_to_vent(), 0.01)
	model.scale = Vector3.ONE * size
	# Height before radius: Godot stretches a capsule's height to fit a radius
	# that is too big for it, which would push his feet off the floor.
	capsule.height *= size
	capsule.radius *= size
	shape.position.y *= size
	camera_distance *= size
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	# The standing stance goes first, so the all-fours stance works on top of
	# it while he changes stance.
	biped = BipedStanceScript.new()
	biped.settings = biped_settings
	skeleton.add_child(biped)
	stance = QuadStance.new()
	stance.settings = settings
	skeleton.add_child(stance)
	stance.modification_processed.connect(_capture)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	if anim.has_animation("idle"):
		anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		anim.play("idle")
	camera = Camera3D.new()
	camera.fov = 60
	add_child(camera)
	panel = preload("res://Scripts/procedural/tuning_panel.gd").new()
	panel.settings = biped_settings
	add_child(panel)
	var help := Label.new()
	help.text = "WASD move   Wheel speed   Shift sprint   C all fours / stand   Right-drag camera   V camera mode   Ctrl+Wheel zoom   Tab sliders"
	help.position = Vector2(10, 8)
	var layer := CanvasLayer.new()
	layer.add_child(help)
	speed_label = Label.new()
	speed_label.position = Vector2(10, 34)
	layer.add_child(speed_label)
	add_child(layer)
	if auto_check:
		_run_check()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_V:
			camera_turn_mode = 1 - camera_turn_mode
		if (event as InputEventKey).physical_keycode == KEY_C:
			crawling = not crawling
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_yaw -= event.relative.x * 0.006
		follow.dragged()
		camera_pitch = clampf(camera_pitch - event.relative.y * 0.006, -1.5, 0.6)
	if event is InputEventMouseButton and event.pressed:
		var wheel: int = 0
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			wheel = 1
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			wheel = -1
		if wheel != 0:
			if (event as InputEventMouseButton).ctrl_pressed:
				# Ctrl + wheel: zoom the camera (up = closer).
				camera_distance = clampf(camera_distance * (0.9 if wheel > 0 else 1.1), 0.6 * size, 40.0 * size)
			else:
				# Wheel: the keyboard speed (up = faster).
				keyboard_speed = clampf(keyboard_speed + wheel * wheel_speed_step, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	var input: Vector2 = forced_move if forced else _read_input()
	input = input.limit_length(1.0)
	var sprinting: bool = forced_sprint if forced else _sprint_held()
	# The camera looks along this flat direction; W moves that way.
	var look := Vector3(-sin(camera_yaw), 0, -cos(camera_yaw))
	var right := Vector3(-look.z, 0, look.x)
	var move: Vector3 = look * input.y + right * input.x
	# Hold push direction: keep heading the same way on the ground while the
	# push stays the same, even if the camera swings.
	if camera_turn_mode == 1 and not forced:
		if input.length() < 0.05:
			_held_push = Vector2.ZERO
		elif _held_push == Vector2.ZERO or _held_push.normalized().dot(input.normalized()) < 0.97:
			_held_push = input
			_held_move = move
		else:
			move = _held_move.normalized() * move.length()
	# The stick (or the keyboard, at the speed the mouse wheel sets) sets a
	# target speed from 0 to his run speed; sprint raises the target to his sprint speed. His actual
	# speed eases toward it at his acceleration or braking rate. Each stance
	# has its own speeds.
	# (Standing speeds come from the standing stance, scaled for his legs.)
	var top: float = settings.run_mph if crawling else biped.real_mph(biped_settings.run_mph)
	# Sprint works with the stick pushed past halfway, or with any key speed.
	if sprinting and (input.length() > 0.5 or (_using_keys and not forced)):
		top = settings.sprint_mph if crawling else biped.real_mph(biped_settings.sprint_mph)
	var target_mph: float = top * input.length()
	var speeding_up: bool = target_mph > speed_mph
	var rate: float
	if crawling:
		rate = settings.acceleration_mph_per_second if speeding_up else settings.braking_mph_per_second
	else:
		rate = biped.real_mph(biped_settings.acceleration_mph_per_second if speeding_up else biped_settings.braking_mph_per_second)
	speed_mph = move_toward(speed_mph, target_mph, rate * delta)
	var heading := Vector3(sin(yaw), 0, cos(yaw))
	var direction: Vector3 = move.normalized() if move.length() > 0.05 else heading
	body.velocity.x = direction.x * speed_mph * MPH
	body.velocity.z = direction.z * speed_mph * MPH
	body.velocity.y = 0.0 if body.is_on_floor() else body.velocity.y - 9.8 * delta
	body.move_and_slide()
	# Turn to face where he moves. The model faces its own +Z.
	var old_yaw: float = yaw
	_turning = false
	if move.length() > 0.05:
		var want: float = atan2(move.x, move.z)
		_turning = absf(wrapf(want - yaw, -PI, PI)) > deg_to_rad(20.0)
		var diff: float = wrapf(want - yaw, -PI, PI)
		yaw += clampf(diff, -deg_to_rad(turn_rate) * delta, deg_to_rad(turn_rate) * delta)
	model.rotation.y = yaw
	# Tell the stance what he is doing.
	stance.want_all_fours = crawling   # the stance plays the change itself
	stance.ground_speed = Vector2(body.velocity.x, body.velocity.z).length()
	biped.weight = 1.0 - stance.stance_weight
	biped.ground_speed = stance.ground_speed
	if crawling:
		panel.show_settings(settings, "All fours")
	else:
		panel.show_settings(biped_settings, "Standing")
	# (When the game is paused, no time passes; keep the last turn speed
	# instead of dividing by zero, which would break the tail.)
	if delta > 0.0:
		stance.turn_speed = wrapf(yaw - old_yaw, -PI, PI) / delta
		biped.turn_speed = stance.turn_speed
	if camera_follow and not auto_check:
		follow.turn_speed = camera_turn_speed
		follow.pause_seconds = camera_pause_seconds
		follow.height_rate = camera_height_follow
		follow.toward_zone_degrees = camera_toward_zone_degrees
		follow.wait_while_turning = camera_turn_mode == 0
		camera_yaw = follow.update(delta, body.global_position, camera_yaw, yaw, speed_mph / maxf(settings.run_mph if crawling else biped.real_mph(biped_settings.run_mph), 0.1), _turning)
	_place_camera()
	if speed_label != null:
		speed_label.text = "Keyboard speed: %d%% of run (%.1f mph)   Now: %.1f mph" % [roundi(keyboard_speed * 100.0), keyboard_speed * (settings.run_mph if crawling else biped.real_mph(biped_settings.run_mph)), speed_mph]
		speed_label.text += "   Camera: " + ("waits while he turns" if camera_turn_mode == 0 else "holds push direction")


## The model's own snout-to-vent length as built (before any scaling): from
## the tip of the snout, back along the head, neck and spine, to the base of
## the tail. Measured along the body, so it means the same thing whether he
## stands or lies flat.
func _model_snout_to_vent() -> float:
	var snout_tip: float = -INF
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (mesh as MeshInstance3D).get_aabb()
		snout_tip = maxf(snout_tip, box.position.z + box.size.z)   # he faces +Z
	var chain: Array[String] = ["Head", "NeckTwist02", "NeckTwist01", "Spine02", "Spine01", "Waist", "Hip", "Tail01"]
	var points: Array[Vector3] = []
	for bone_name in chain:
		points.append(skeleton.get_bone_global_rest(skeleton.find_bone(bone_name)).origin)
	# From the snout tip straight back to the head joint (the snout points forward).
	var length: float = snout_tip - points[0].z
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return length


func _load_glb() -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = document.append_from_file(ProjectSettings.globalize_path(glb_path), state)
	if err != OK:
		push_warning("Could not read %s directly (error %d); using the imported copy." % [glb_path, err])
		return model_scene.instantiate()
	return document.generate_scene(state) as Node3D


func _read_input() -> Vector2:
	var keys := Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	_using_keys = keys != Vector2.ZERO
	if _using_keys:
		return keys.normalized() * keyboard_speed
	if Input.get_connected_joypads().is_empty():
		return Vector2.ZERO
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() < 0.15:   # ignore a stick resting slightly off center
		return Vector2.ZERO
	return stick


func _sprint_held() -> bool:
	if Input.is_physical_key_pressed(KEY_SHIFT):
		return true
	if Input.get_connected_joypads().is_empty():
		return false
	return Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5


func _place_camera() -> void:
	# The follow camera looks at its smoothly trailing point; the scripted
	# test (and following switched off) looks straight at him.
	var base: Vector3 = follow.focus if (camera_follow and not auto_check) else body.global_position
	var target: Vector3 = base + Vector3(0, 0.3 * size, 0)
	var offset := Vector3(sin(camera_yaw) * cos(camera_pitch), -sin(camera_pitch),
			cos(camera_yaw) * cos(camera_pitch)) * camera_distance
	camera.global_position = target + offset
	# Never below the floor: when looking up from low down, the camera slides
	# along the ground instead, so you can look up at his underside.
	camera.global_position.y = maxf(camera.global_position.y, body.global_position.y + 2.0 * INCH)
	camera.look_at(target)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2000, 1, 2000)   # big enough to sprint across
	shape.shape = box
	ground.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://Assets/Textures/grid_green.png")
	mat.uv1_triplanar = true
	bm.material = mat
	mesh.mesh = bm
	ground.add_child(mesh)
	ground.position.y = -0.5
	add_child(ground)


# ---------------------------------------------------------------------------
# Scripted measurement test (auto_check)
# ---------------------------------------------------------------------------

func _run_check() -> void:
	var old_log: String = ProjectSettings.globalize_path("res://.godot/" + shots_folder + "/check.txt")
	if FileAccess.file_exists(old_log):
		DirAccess.remove_absolute(old_log)
	_say("CHECK size: snout to vent ", _feet_inches(snout_to_vent_feet * FOOT), ", model scaled ",
			snappedf(size, 0.01), " times")
	var top: float = 0.0
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (mesh as MeshInstance3D).get_aabb()
		top = maxf(top, (box.position.y + box.size.y) * size)
		_say("CHECK   standing height ", _feet_inches(top), ", nose to tail tip as built ",
				_feet_inches(box.size.z * size))
	await _wait(1.0)
	_report("standing")
	_say("CHECK standing speeds for his legs (x", snappedf(biped.speed_factor(), 0.01), " of the humanoid base): walk ",
			snappedf(biped.real_mph(biped_settings.walk_mph), 0.1), ", run ", snappedf(biped.real_mph(biped_settings.run_mph), 0.1),
			", sprint ", snappedf(biped.real_mph(biped_settings.sprint_mph), 0.1), " mph")
	await _check_standing_moves()
	crawling = true
	await _check_drop()
	_report("on all fours, still")
	_say("CHECK   on all fours, snout joint to tail tip: ",
			_feet_inches((_point("Head") - _point("Tail06")).length()), " (plus the snout ahead of the head joint)")
	# Try the rear torso and tail stretch, then put them back.
	var keep_hind: float = settings.rear_torso_stretch
	var keep_tail: float = settings.tail_stretch
	var before_len: float = (_point("Hip") - _point("Tail06")).length()
	var before_base: float = (_point("Tail01") - body.global_position).y
	var before_body: float = (_point("Hip") - _point("Head")).length()
	settings.rear_torso_stretch = 1.4
	settings.tail_stretch = 1.4
	await _wait(0.3)
	_say("CHECK   hips to tail tip ", _feet_inches(before_len), " -> ", _feet_inches((_point("Hip") - _point("Tail06")).length()),
			" with rear torso and tail stretch 1.4; tail base height ", snappedf(before_base / INCH, 0.1), " -> ",
			snappedf((_point("Tail01") - body.global_position).y / INCH, 0.1), " in; lowest tail joint ", snappedf((_point("Tail06") - body.global_position).y / INCH, 0.1), " in")
	_say("CHECK   hips to head ", _feet_inches(before_body), " -> ", _feet_inches((_point("Hip") - _point("Head")).length()))
	await _shot("stretch_side", PI / 2, -0.15, 1.8)
	settings.rear_torso_stretch = keep_hind
	settings.tail_stretch = keep_tail
	await _wait(0.3)
	await _shot("still_side", PI / 2, -0.15, 1.8)
	await _shot("still_top", PI, -1.3, 2.4)
	await _shot("still_rump", PI * 0.62, -0.1, 1.0)
	await _wait(0.2)
	_say("CHECK   belly: lowest point ", snappedf(belly_now / INCH, 0.1), " in above the floor with belly tuck ",
			settings.belly_tuck, " (", _belly_ids.size(), " belly points checked); crotch lowest ",
			snappedf(crotch_now / INCH, 0.1), " in (", _crotch_ids.size(), " points)")
	await _shot("belly_low", PI / 2, 0.05, 1.3)
	await _shot("under_back", PI * 0.85, -0.12, 0.75)
	await _shot("under_back_low", PI * 0.97, -0.02, 0.6)
	await _shot("under_side_low", PI * 0.6, 0.0, 0.55)
	_lowest_body_skin(4)
	# Save every skin point, as built and as posed on all fours, with the belly
	# tuck off and on, so the shape around the belly can be checked in detail.
	var keep_tuck: float = settings.belly_tuck
	settings.belly_tuck = 0.0
	await _wait(0.3)
	_dump_request = "posed_tuck0.json"
	await _wait(0.1)
	settings.belly_tuck = 1.0
	await _wait(0.3)
	_dump_request = "posed_tuck1.json"
	await _wait(0.1)
	settings.belly_tuck = keep_tuck
	await _wait(0.3)
	_say("CHECK   -- most stretched skin on all fours --")
	_spike_request = 8
	await _wait(0.1)
	_say("CHECK   -- under the tail base --")
	_lowest_body_skin(10, true)
	var keep_belly: float = settings.belly_tuck
	settings.belly_tuck = 0.0
	await _wait(0.3)
	_say("CHECK   belly: lowest point ", snappedf(belly_now / INCH, 0.1), " in above the floor with no tuck; crotch lowest ",
			snappedf(crotch_now / INCH, 0.1), " in")
	await _shot("belly_low_untucked", PI / 2, 0.05, 1.3)
	settings.belly_tuck = keep_belly
	var tucked: int = 0
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		tucked += int((mesh as MeshInstance3D).find_blend_shape_by_name("BellyTuck") >= 0)
	_say("CHECK   meshes with the belly tuck shape key: ", tucked)
	camera_yaw = PI
	forced = true
	# Walk (stick pushed a little), run (full stick), sprint.
	for test in [["walk", settings.walk_mph / settings.run_mph, false], ["run", 1.0, false], ["sprint", 1.0, true]]:
		forced_move = Vector2(0, test[1])
		forced_sprint = test[2]
		await _wait(2.0)
		await _measure_slip(test[0], 2.5)
		if test[0] == "sprint":
			await _measure_arch(1.5)
			await _gallop_shots()
		await _shot(test[0] + "_side", PI / 2, -0.12, 2.0)
	forced_sprint = false
	forced_move = Vector2(0, 1)
	await _measure_turn(2.0)
	forced_move = Vector2.ZERO
	await _wait(2.0)
	_report("stopped")
	crawling = false
	await _wait(1.0)
	_report("standing again")
	_say("CHECK done")
	get_tree().quit()


func _point(bone: String) -> Vector3:
	if posed.has(bone):
		return posed[bone]
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


## Belly measurement: works out where the belly skin really is (skinning done
## by hand, the same way the graphics card does it), and returns how high its
## lowest point is above the floor. Only the gut is checked: the skin in front
## of his hips and thighs, between chest and crotch, in the model as built.
var _belly_ids: PackedInt32Array = []
var _crotch_ids: PackedInt32Array = []
var crotch_now: float = 0.0
var _belly_mesh: MeshInstance3D
var _belly_arrays: Array = []
var _belly_shapes: Array = []
func _belly_low(region: int = 0) -> float:
	if _belly_mesh == null:
		for node in model.find_children("*", "MeshInstance3D", true, false):
			_belly_mesh = node
		_belly_arrays = _belly_mesh.mesh.surface_get_arrays(0)
		_belly_shapes = _belly_mesh.mesh.surface_get_blend_shape_arrays(0)
		var all_verts: PackedVector3Array = _belly_arrays[Mesh.ARRAY_VERTEX]
		for i in all_verts.size():
			var v: Vector3 = all_verts[i]
			if v.y > 0.12 and v.y < 0.32 and v.z > 0.15 and absf(v.x) < 0.15:
				_belly_ids.append(i)
			# Between the back legs, under the hips (the crotch and vent).
			if v.y < 0.22 and v.z > -0.06 and v.z < 0.15 and absf(v.x) < 0.06:
				_crotch_ids.append(i)
	var verts: PackedVector3Array = _belly_arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = _belly_arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = _belly_arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = floori(bones.size() / float(verts.size()))
	var skin: Skin = _belly_mesh.skin
	var lowest: float = INF
	for i in (_belly_ids if region == 0 else _crotch_ids):
		var v: Vector3 = verts[i]
		# Shape keys (belly tuck), at their current values.
		for k in _belly_shapes.size():
			var amount: float = _belly_mesh.get_blend_shape_value(k)
			if amount != 0.0:
				var shaped: Vector3 = (_belly_shapes[k][Mesh.ARRAY_VERTEX] as PackedVector3Array)[i]
				var change: Vector3 = shaped - verts[i]
				if change.length() > 0.2:   # this Godot stores the change itself, not the new spot
					change = shaped
				v += change * amount
		var placed := Vector3.ZERO
		for j in per:
			var wt: float = weights[i * per + j]
			if wt <= 0.0:
				continue
			var bind: int = bones[i * per + j]
			var bone: int = skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(skin.get_bind_name(bind))
			placed += (skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind) * v) * wt
		lowest = minf(lowest, (skeleton.global_transform * placed).y - body.global_position.y)
	return lowest


var belly_now: float = 0.0
# Skin checks waiting for the next posed frame (see _capture).
var _dump_request: String = ""
var _spike_request: int = 0
## Finds the lowest skin on his body (not his legs or feet) right now, and
## prints where those points are on the model as built, and what they are
## attached to. Used to track down lumps that hang below him.
## Finds spikes: edges of the skin that are stretched far more than normal in
## the current pose. Prints the worst ones, with where their points are on the
## model as built and which bones they follow.
func _find_spikes(count: int) -> void:
	_belly_low()
	var verts: PackedVector3Array = _belly_arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = _belly_arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = _belly_arrays[Mesh.ARRAY_WEIGHTS]
	var tris: PackedInt32Array = _belly_arrays[Mesh.ARRAY_INDEX]
	var per: int = floori(bones.size() / float(verts.size()))
	var skin: Skin = _belly_mesh.skin
	var posed := PackedVector3Array()
	posed.resize(verts.size())
	var names: Array = []
	for i in verts.size():
		var v: Vector3 = verts[i]
		for k in _belly_shapes.size():
			var amount: float = _belly_mesh.get_blend_shape_value(k)
			if amount != 0.0:
				var change: Vector3 = (_belly_shapes[k][Mesh.ARRAY_VERTEX] as PackedVector3Array)[i] - verts[i]
				if change.length() > 0.2:
					change = (_belly_shapes[k][Mesh.ARRAY_VERTEX] as PackedVector3Array)[i]
				v += change * amount
		var placed := Vector3.ZERO
		var parts: Dictionary = {}
		for j in per:
			var wt: float = weights[i * per + j]
			if wt <= 0.0:
				continue
			var bind: int = bones[i * per + j]
			var bone: int = skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(skin.get_bind_name(bind))
			parts[skeleton.get_bone_name(bone)] = snappedf(wt, 0.01)
			placed += (skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind) * v) * wt
		posed[i] = placed
		names.append(parts)
	var edges: Array = []
	for t in range(0, tris.size(), 3):
		for e in 3:
			var a: int = tris[t + e]
			var b: int = tris[t + (e + 1) % 3]
			var rest: float = verts[a].distance_to(verts[b])
			if rest < 0.0005:
				continue
			edges.append([posed[a].distance_to(posed[b]) / rest, a, b])
	edges.sort_custom(func(x, y): return x[0] > y[0])
	var shown: Dictionary = {}
	for k in edges.size():
		if shown.size() >= count:
			break
		var a: int = edges[k][1]
		var b: int = edges[k][2]
		var key: String = str(mini(a, b)) + "-" + str(maxi(a, b))
		if shown.has(key):
			continue
		shown[key] = true
		for i in [a, b]:
			var v: Vector3 = verts[i]
			_say("CHECK   spike x", snappedf(edges[k][0], 0.1), " point (Blender) ", snappedf(v.x, 0.001), ", ",
					snappedf(-v.z, 0.001), ", ", snappedf(v.y, 0.001), " follows ", names[i])


## Saves every skin point of the model to .godot/croc_shots/<file_name>: where
## it is as built ("rest") and where it is right now in the current pose,
## including the shape keys ("posed"), both in the skeleton's own space. Used
## to look for dents and creases while he is on all fours.
func _dump_posed(file_name: String) -> void:
	_belly_low()
	var verts: PackedVector3Array = _belly_arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = _belly_arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = _belly_arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = floori(bones.size() / float(verts.size()))
	var skin: Skin = _belly_mesh.skin
	var rest: Array = []
	var posed: Array = []
	for i in verts.size():
		var v: Vector3 = verts[i]
		for k in _belly_shapes.size():
			var amount: float = _belly_mesh.get_blend_shape_value(k)
			if amount != 0.0:
				var shaped: Vector3 = (_belly_shapes[k][Mesh.ARRAY_VERTEX] as PackedVector3Array)[i]
				var change: Vector3 = shaped - verts[i]
				if change.length() > 0.2:   # this Godot stores the change itself, not the new spot
					change = shaped
				v += change * amount
		var placed := Vector3.ZERO
		for j in per:
			var wt: float = weights[i * per + j]
			if wt <= 0.0:
				continue
			var bind: int = bones[i * per + j]
			var bone: int = skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(skin.get_bind_name(bind))
			placed += (skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind) * v) * wt
		rest.append([verts[i].x, verts[i].y, verts[i].z])
		posed.append([placed.x, placed.y, placed.z])
	# Each bone's skinning transform right now (bone pose times bind pose), so
	# other weight choices can be tried out away from Godot.
	var mats: Dictionary = {}
	for bind in skin.get_bind_count():
		var bone: int = skin.get_bind_bone(bind)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		var m: Transform3D = skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind)
		mats[skeleton.get_bone_name(bone)] = [m.basis.x.x, m.basis.x.y, m.basis.x.z, m.basis.y.x, m.basis.y.y, m.basis.y.z,
				m.basis.z.x, m.basis.z.y, m.basis.z.z, m.origin.x, m.origin.y, m.origin.z]
	var file := FileAccess.open(ProjectSettings.globalize_path("res://.godot/" + shots_folder + "/" + file_name), FileAccess.WRITE)
	file.store_string(JSON.stringify({"rest": rest, "posed": posed, "bones": mats, "tris": Array(_belly_arrays[Mesh.ARRAY_INDEX])}))
	file.close()


func _lowest_body_skin(count: int, under_tail_base: bool = false) -> void:
	_belly_low()
	var arrays: Array = _belly_arrays
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = floori(bones.size() / float(verts.size()))
	var skin: Skin = _belly_mesh.skin
	var found: Array = []
	for i in verts.size():
		var leg: float = 0.0
		var parts: Dictionary = {}
		for j in per:
			var wt: float = weights[i * per + j]
			if wt <= 0.0:
				continue
			var bone_name: String = skin.get_bind_name(bones[i * per + j])
			if bone_name == "":
				bone_name = skeleton.get_bone_name(skin.get_bind_bone(bones[i * per + j]))
			parts[bone_name] = snappedf(wt, 0.01)
			if bone_name.contains("Thigh") or bone_name.contains("Calf") or bone_name.contains("Foot") \
					or bone_name.contains("Toe") or bone_name.contains("Knee"):
				leg += wt
		var v: Vector3 = verts[i]
		if under_tail_base:
			# Blender coordinates: y between -0.06 and 0.08, height 0.08 to 0.25, middle only.
			if not (-v.z > -0.06 and -v.z < 0.08 and v.y > 0.08 and v.y < 0.25 and absf(v.x) < 0.05):
				continue
		elif leg > 0.3:
			continue
		var rest_spot: Vector3 = v
		# Shape keys (belly tuck), at their current values.
		for k in _belly_shapes.size():
			var amount: float = _belly_mesh.get_blend_shape_value(k)
			if amount != 0.0:
				var shaped: Vector3 = (_belly_shapes[k][Mesh.ARRAY_VERTEX] as PackedVector3Array)[i]
				var change: Vector3 = shaped - verts[i]
				if change.length() > 0.2:
					change = shaped
				v += change * amount
		var placed := Vector3.ZERO
		for j in per:
			var wt: float = weights[i * per + j]
			if wt <= 0.0:
				continue
			var bind: int = bones[i * per + j]
			var bone: int = skin.get_bind_bone(bind)
			if bone < 0:
				bone = skeleton.find_bone(skin.get_bind_name(bind))
			placed += (skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind) * v) * wt
		found.append([(skeleton.global_transform * placed).y - body.global_position.y, rest_spot, parts])
	found.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(count, found.size()):
		var v: Vector3 = found[k][1]
		# Blender's coordinates for the same point: x, -z, y.
		_say("CHECK   low body skin ", snappedf(found[k][0] / INCH, 0.1), " in up; model point (Blender) ",
				snappedf(v.x, 0.001), ", ", snappedf(-v.z, 0.001), ", ", snappedf(v.y, 0.001), " ", found[k][2])
func _capture() -> void:
	if auto_check and stance.stance_weight > 0.99:
		belly_now = _belly_low(0)
		crotch_now = _belly_low(1)
	# Skin checks have to run here, right after the stance has posed the bones;
	# anywhere else the bones read back in their unposed state.
	if _dump_request != "":
		_dump_posed(_dump_request)
		_dump_request = ""
	if _spike_request > 0:
		_find_spikes(_spike_request)
		_spike_request = 0
	for bone in WATCHED:
		posed[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


## Prints where the main body parts are, in inches, relative to the spot on
## the floor under his hips (forward = the way he faces).
func _report(label: String) -> void:
	var base: Vector3 = body.global_position
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var left := Vector3(cos(yaw), 0, -sin(yaw))
	var parts: PackedStringArray = []
	for bone in ["Hip", "Head", "L_Hand", "R_Hand", "L_Mid1", "L_Foot", "R_Foot", "L_ToeBase",
			"Tail01", "Tail03", "Tail06"]:
		var p: Vector3 = _point(bone) - base
		parts.append("%s(fwd %.1f, left %.1f, up %.1f)" % [bone, p.dot(fwd) / INCH, p.dot(left) / INCH, p.y / INCH])
	var low: float = INF
	for bone in ["L_Foot", "R_Foot", "L_ToeBase", "R_ToeBase", "L_Hand", "R_Hand", "L_Mid1", "R_Mid1"]:
		low = minf(low, (_point(bone) - base).y)
	var tail_low: float = INF
	for bone in ["Tail01", "Tail02", "Tail03", "Tail04", "Tail05", "Tail06"]:
		tail_low = minf(tail_low, (_point(bone) - base).y)
	_say("CHECK ", label, ": weight ", snappedf(stance.stance_weight, 0.01), " lowest hand/foot joint ",
			snappedf(low / INCH, 0.1), " in, lowest tail joint ", snappedf(tail_low / INCH, 0.1),
			" in, level tilt ", snappedf(rad_to_deg(stance.level_tilt), 0.1), " deg")
	_say("CHECK   ", " ".join(parts))
	var tail_line: Vector3 = _point("Tail02") - _point("Tail01")
	var back_line: Vector3 = _point("Hip") - _point("Head")
	_say("CHECK   his feet spot (body origin) is ", snappedf(body.global_position.y / INCH, 0.01),
			" in above the floor; on floor: ", body.is_on_floor(), "; skeleton origin y ",
			snappedf(skeleton.global_position.y / INCH, 0.01), " in, model y ", snappedf(model.global_position.y / INCH, 0.01), " in")
	_say("CHECK   tail base slopes down ", snappedf(rad_to_deg(asin(-tail_line.normalized().y)), 0.1),
			" deg; head-to-hips line slopes down ", snappedf(rad_to_deg(asin(-back_line.normalized().y)), 0.1), " deg")
	_say("CHECK   hips to head ", snappedf((_point("Head") - _point("Hip")).length() / INCH, 0.1),
			" in, hips to shoulders ", snappedf((_point("L_Hand") - _point("L_Foot")).dot(fwd) / INCH, 0.1), " in (hand ahead of foot)")


## Crawls for a while and measures how much each planted hand and foot slides
## over the ground. A perfect stride has them standing still while planted.
func _measure_slip(label: String, seconds: float) -> void:
	var ends: Array[String] = ["L_ToeBase", "R_ToeBase", "L_Mid1", "R_Mid1"]
	var last: Array = []
	for e in ends:
		last.append(_point(e))
	var slide: Array = [0.0, 0.0, 0.0, 0.0]
	var planted_time: Array = [0.0, 0.0, 0.0, 0.0]
	var lift_max: Array = [0.0, 0.0, 0.0, 0.0]
	var start: Vector3 = body.global_position
	var phase_start: float = stance.gait_phase
	var t: float = 0.0
	while t < seconds:
		await get_tree().physics_frame
		await get_tree().process_frame
		var dt: float = get_physics_process_delta_time()
		t += dt
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		for i in ends.size():
			var now: Vector3 = _point(ends[i])
			if cos(stance.limb_phases[i]) < -0.5:   # firmly planted part of the step
				slide[i] += (now - last[i]).dot(fwd)
				planted_time[i] += dt
			lift_max[i] = maxf(lift_max[i], now.y - body.global_position.y)
			last[i] = now
	var moved: Vector3 = body.global_position - start
	var speed: float = Vector2(moved.x, moved.z).length() / t
	var cycles: float = (stance.gait_phase - phase_start) / TAU
	_say("CHECK ", label, ": ", snappedf(speed / MPH, 0.1), " mph, ", snappedf(cycles / t, 0.01),
			" step cycles a second, stride ", snappedf(speed * t / maxf(cycles, 0.01) / FOOT, 0.1),
			" ft, gallop ", snappedf(stance.gallop_amount, 0.01), ", foot lock legs x",
			snappedf(stance.swing_gain[0], 0.01), " arms x", snappedf(stance.swing_gain[1], 0.01))
	var total_ratio: float = 0.0
	for i in ends.size():
		var v: float = slide[i] / maxf(planted_time[i], 0.001)
		total_ratio += v / speed
		_say("CHECK   ", ends[i], ": planted slide ", snappedf(100.0 * v / speed, 1.0),
				"% of body speed (+ = forward), lifts to ", snappedf(lift_max[i] / INCH, 0.1), " in")
	var average: float = total_ratio / ends.size()
	_say("CHECK   stride setting that would stop the sliding: ",
			snappedf(stance.stride_now * (1.0 - average), 0.01), " ft (now ", snappedf(stance.stride_now, 0.01), ")")


## Measures the gallop's back arch: how high the middle of the back (Spine01)
## rises above the straight line from the hips to the chest, at its highest
## and lowest in the stride, and how much the shoulders and hips bob.
func _measure_arch(seconds: float) -> void:
	var t: float = 0.0
	var top: float = -INF
	var low: float = INF
	var top_phase: float = 0.0
	var shoulder := Vector2(INF, -INF)
	var hip := Vector2(INF, -INF)
	var span := Vector2(INF, -INF)
	var air_time: float = 0.0
	var air_top: float = 0.0
	while t < seconds:
		await get_tree().physics_frame
		await get_tree().process_frame
		t += get_physics_process_delta_time()
		var waist: Vector3 = _point("Hip")
		var chest: Vector3 = _point("Spine02")
		var gap: float = Vector2(chest.x - waist.x, chest.z - waist.z).length()
		# Airborne: every hand and foot joint at least an inch off the floor (a
		# planted one sits about a third of an inch up).
		var lowest_end: float = INF
		for end in ["L_ToeBase", "R_ToeBase", "L_Mid1", "R_Mid1"]:
			lowest_end = minf(lowest_end, _point(end).y - body.global_position.y)
		if lowest_end > 1.0 * INCH:
			air_time += get_physics_process_delta_time()
		air_top = maxf(air_top, lowest_end)
		span = Vector2(minf(span.x, gap), maxf(span.y, gap))
		var mid: Vector3 = _point("Spine01")
		var along: float = clampf((mid - waist).dot(chest - waist) / maxf((chest - waist).length_squared(), 0.0001), 0.0, 1.0)
		var rise: float = mid.y - waist.lerp(chest, along).y
		if rise > top:
			top = rise
			top_phase = fposmod(stance.gait_phase, TAU) / TAU
		low = minf(low, rise)
		var s_y: float = _point("L_Upperarm").y - body.global_position.y
		var h_y: float = _point("Hip").y - body.global_position.y
		shoulder = Vector2(minf(shoulder.x, s_y), maxf(shoulder.y, s_y))
		hip = Vector2(minf(hip.x, h_y), maxf(hip.y, h_y))
	_say("CHECK   gallop back arch: middle of back up to ", snappedf(top / INCH, 0.1), " in above the hips-to-chest line (lowest ",
			snappedf(low / INCH, 0.1), " in), highest at ", snappedf(top_phase, 0.01), " of the stride; shoulders move ",
			snappedf((shoulder.y - shoulder.x) / INCH, 0.1), " in up and down, hips ", snappedf((hip.y - hip.x) / INCH, 0.1), " in; hips to chest ", snappedf(span.y / INCH, 0.1),
			" in stretched out, ", snappedf(span.x / INCH, 0.1), " in folded")
	_say("CHECK   gallop airborne: all four off the floor ", snappedf(100.0 * air_time / seconds, 1.0),
			"% of the time, highest ", snappedf(air_top / INCH, 0.1), " in (lowest hand or foot joint)")


## Dropping to all fours: pictures and measurements at the top of the
## stretch and halfway down, then waits until he is fully down.
func _check_drop() -> void:
	var t: float = 0.0
	if not settings.stretch_before_dropping:
		while stance.change_stage != "all fours" and t < 5.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		_say("CHECK drop to all fours (no stretch): fully down after ", snappedf(t, 0.01), " s")
		await _wait(0.5)
		return
	while stance.change_stage != "holding" and t < 5.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	_say("CHECK drop to all fours: reached the top of the stretch after ", snappedf(t, 0.01), " s")
	await get_tree().process_frame
	var base: Vector3 = body.global_position
	_say("CHECK   top of the stretch: hands ", snappedf((_point("L_Hand").y - base.y) / INCH, 0.1), " and ",
			snappedf((_point("R_Hand").y - base.y) / INCH, 0.1), " in up, finger tips ", snappedf((_point("L_Mid1").y - base.y) / INCH, 0.1),
			" in up, head ", snappedf((_point("Head").y - base.y) / INCH, 0.1), " in up and ", snappedf((_point("Head") - base).dot(Vector3(sin(yaw), 0, cos(yaw))) / INCH, 0.1),
			" in forward of his feet spot, hips ", snappedf((_point("Hip").y - base.y) / INCH, 0.1), " in up")
	Engine.time_scale = 0.0
	await _shot("drop_stretch_side", PI / 2, -0.05, 2.4)
	await _shot("drop_stretch_front", 0.0, -0.05, 2.4)
	Engine.time_scale = 1.0
	while stance.stance_weight < 0.5 and t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	Engine.time_scale = 0.0
	await _shot("drop_halfway_side", PI / 2, -0.05, 2.4)
	Engine.time_scale = 1.0
	while stance.change_stage != "all fours" and t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	_say("CHECK   fully on all fours after ", snappedf(t, 0.01), " s")
	await _wait(0.5)


## Standing: walks, runs and sprints on two legs, measures each (how fast,
## how many step cycles a second, how far planted feet slide, how much of the
## time both feet are off the ground), takes side pictures, then stops and
## turns back around to where he started facing.
func _check_standing_moves() -> void:
	camera_yaw = PI
	forced = true
	for test in [["walk", biped_settings.walk_mph / biped_settings.run_mph, false], ["run", 1.0, false], ["sprint", 1.0, true]]:
		forced_move = Vector2(0, test[1])
		forced_sprint = test[2]
		await _wait(2.0)
		await _measure_standing(test[0], 2.0)
		await _shot("stand_" + test[0] + "_side", PI / 2, -0.1, 1.6)
		await _shot("stand_" + test[0] + "_front", 0.0, -0.1, 1.6)
	forced_sprint = false
	forced_move = Vector2.ZERO
	await _wait(1.5)
	forced = false


func _measure_standing(label: String, seconds: float) -> void:
	var feet: Array[String] = ["L_Foot", "R_Foot"]
	var last: Array = [_point("L_Foot"), _point("R_Foot")]
	var was_planted: Array = [false, false]
	var slide: Array = [0.0, 0.0]
	var planted_time: Array = [0.0, 0.0]
	var both_up: float = 0.0
	var ankle_low: float = INF
	var ankle_high: float = -INF
	var hip_y := Vector2(INF, -INF)
	# How straight his left leg is (hip joint to ankle, as a share of the
	# thigh plus shin length): when the foot lands, in the middle of its time
	# on the ground, and when it pushes off; and the most bent in the air.
	var full: float = (_point("L_Thigh").distance_to(_point("L_Calf")) + _point("L_Calf").distance_to(_point("L_Foot")))
	var straight := {"land": 0.0, "middle": 1.0, "push": 0.0, "air": 1.0}
	var start: Vector3 = body.global_position
	var phase_start: float = biped.gait_phase
	var t: float = 0.0
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	while t < seconds:
		await get_tree().physics_frame
		await get_tree().process_frame
		var dt: float = get_physics_process_delta_time()
		t += dt
		fwd = Vector3(sin(yaw), 0, cos(yaw))
		for i in 2:
			var now: Vector3 = _point(feet[i])
			if biped.foot_planted[i] and was_planted[i]:
				slide[i] += (now - last[i]).dot(fwd)
				planted_time[i] += dt
			was_planted[i] = biped.foot_planted[i]
			last[i] = now
			ankle_low = minf(ankle_low, now.y - body.global_position.y)
			ankle_high = maxf(ankle_high, now.y - body.global_position.y)
		if not biped.foot_planted[0] and not biped.foot_planted[1]:
			both_up += dt
		var h: float = _point("Hip").y - body.global_position.y
		hip_y = Vector2(minf(hip_y.x, h), maxf(hip_y.y, h))
		var ext: float = _point("L_Thigh").distance_to(_point("L_Foot")) / full
		var p: float = fposmod(biped.gait_phase / TAU, 1.0)
		var duty: float = biped.ground_time_now
		if p < duty * 0.15:
			straight["land"] = maxf(straight["land"], ext)
		elif absf(p - duty * 0.5) < duty * 0.1:
			straight["middle"] = minf(straight["middle"], ext)
		elif p < duty and p > duty * 0.85:
			straight["push"] = maxf(straight["push"], ext)
		elif p > duty:
			straight["air"] = minf(straight["air"], ext)
	var moved: Vector3 = body.global_position - start
	var speed: float = Vector2(moved.x, moved.z).length() / t
	var cycles: float = (biped.gait_phase - phase_start) / TAU
	_say("CHECK standing ", label, ": ", snappedf(speed / MPH, 0.1), " mph, ", snappedf(cycles / t, 0.01),
			" step cycles a second, stride ", snappedf(biped.stride_now, 0.01), " ft, feet on the ground ",
			snappedf(biped.ground_time_now, 0.01), " of each cycle, both feet up ", snappedf(100.0 * both_up / t, 1.0), "% of the time")
	for i in 2:
		_say("CHECK   ", feet[i], ": planted slide ", snappedf(100.0 * slide[i] / maxf(planted_time[i], 0.001) / maxf(speed, 0.001), 1.0),
				"% of body speed (+ = forward)")
	_say("CHECK   left leg straightness (1 = straight): landing ", snappedf(straight["land"], 0.01), ", middle of step ",
			snappedf(straight["middle"], 0.01), ", push-off ", snappedf(straight["push"], 0.01), ", most bent in the air ", snappedf(straight["air"], 0.01))
	_say("CHECK   ankle joints from ", snappedf(ankle_low / INCH, 0.1), " to ", snappedf(ankle_high / INCH, 0.1),
			" in up (", snappedf(_rest_ankle_height() / INCH, 0.1), " in standing still); hips from ",
			snappedf(hip_y.x / INCH, 0.1), " to ", snappedf(hip_y.y / INCH, 0.1), " in up")


## How high his ankle joint is in the rest pose, in real meters.
func _rest_ankle_height() -> float:
	return skeleton.get_bone_global_rest(skeleton.find_bone("L_Foot")).origin.y * size


## Takes side pictures of the gallop frozen at the top of the back arch
## (gallop_folded.png) and half a stride later, stretched out
## (gallop_stretched.png). Time is stopped while each picture is taken.
func _gallop_shots() -> void:
	for pick in [["gallop_folded", 0.25], ["gallop_stretched", 0.75], ["gallop_air", 0.25 + settings.gallop_air_timing - settings.gallop_arch_timing]]:
		var target: float = fposmod(pick[1] + settings.gallop_arch_timing, 1.0)
		while absf(angle_difference(fposmod(stance.gait_phase, TAU), target * TAU)) > 0.2:
			await get_tree().process_frame
		Engine.time_scale = 0.0
		await _shot(pick[0], PI / 2, -0.15, 2.4)
		Engine.time_scale = 1.0


func _measure_turn(seconds: float) -> void:
	var t: float = 0.0
	var widest: float = 0.0
	while t < seconds:
		forced_move = Vector2(sin(t * 3.0), -cos(t * 3.0))
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var left := Vector3(cos(yaw), 0, -sin(yaw))
		var side: float = (_point("Tail06") - _point("Tail01")).dot(left)
		if absf(side) > absf(widest):
			widest = side
	_say("CHECK turning: tail tip swung ", snappedf(widest / INCH, 0.1), " in to the side (+ = his left), turn speed ",
			snappedf(rad_to_deg(stance.turn_speed), 1.0), " deg/s")


func _shot(name_: String, cam_yaw: float, cam_pitch: float, distance: float) -> void:
	var keep: Array = [camera_yaw, camera_pitch, camera_distance]
	camera_yaw = yaw + cam_yaw
	camera_pitch = cam_pitch
	camera_distance = distance * size
	_place_camera()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var dir: String = ProjectSettings.globalize_path("res://.godot/" + shots_folder)
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/" + name_ + ".png")
	camera_yaw = keep[0]
	camera_pitch = keep[1]
	camera_distance = keep[2]


func _feet_inches(meters: float) -> String:
	var inches: int = roundi(meters / INCH)
	return "%d ft %d in" % [floori(inches / 12.0), inches % 12]


## Prints a line and also keeps it in .godot/croc_shots/check.txt.
func _say(a: Variant = "", b: Variant = "", c: Variant = "", d: Variant = "", e: Variant = "", f: Variant = "",
		g: Variant = "", h: Variant = "", i: Variant = "", j: Variant = "", k: Variant = "", l: Variant = "",
		m: Variant = "", n: Variant = "", o: Variant = "", q: Variant = "") -> void:
	var line: String = "".join([str(a), str(b), str(c), str(d), str(e), str(f), str(g), str(h), str(i), str(j),
			str(k), str(l), str(m), str(n), str(o), str(q)])
	print(line)
	var dir: String = ProjectSettings.globalize_path("res://.godot/" + shots_folder)
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir + "/check.txt"
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(line)
	file.close()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
