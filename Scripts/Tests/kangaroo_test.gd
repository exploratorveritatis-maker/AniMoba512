extends Node3D
## kangaroo_test.gd
##
## FOR TESTING ONLY. A playground for the Kangaroo's procedural movement
## (HopStance): the five-legged walk and hopping.
##
## Controls
##   Gamepad stick  push a little: five-legged walk (speed follows the push).
##                  Push past the walk zone: he hops, and the push sets how
##                  LONG each hop is (a full push = his normal run). A quick flick
##                  of the stick gives one hop as long as the flick.
##   Click stick /  sprint: while hopping, hops at his sprint length (his top
##   right trigger  speed)
##   W A S D        move (relative to the camera) at the mouse-wheel setting
##   Shift          sprint
##   Mouse wheel    sets the hop length (or, low down, the walk speed). While
##                  it is set to hop, a marker on the ground shows where the
##                  next hop will land.
##   C              crouch lock: only the five-legged walk, and he stays down
##                  when still, tail relaxed
##   Right mouse    hold and drag to turn the camera
##   Ctrl + wheel   zoom
##   Tab            show or hide the tuning sliders
##
## With auto_check on, it runs a scripted test instead and saves
## measurements (lines starting with CHECK) and pictures into the hidden
## .godot/kangaroo_shots folder.

const FOOT: float = 0.3048
const INCH: float = 0.0254
const MPH: float = 0.44704
const HopStanceScript = preload("res://Scripts/procedural/hop_stance.gd")
const HopSettingsScript = preload("res://Scripts/procedural/hop_stance_settings.gd")

## The model file (a Tripo glb with tail bones), loaded directly so a fresh
## export shows up without Godot re-importing it.
@export_file("*.glb") var glb_path: String = "res://Characters/Kangaroo/Kangaroo.glb"
## His movement settings.
@export var settings: HopSettingsScript = preload("res://Characters/Kangaroo/kangaroo_hop_stance.tres")
## His head-and-body length (snout tip to the base of the tail, along the
## body), in feet. The whole model is scaled evenly to match. Start: 3.5
## (3 ft 6 in: a bit of a runt for a male red kangaroo, whose head and body
## run about 3 ft 1 in to 4 ft 7 in).
@export_range(1.0, 8.0, 0.01) var snout_to_vent_feet: float = 3.5
## The mouse-wheel setting he starts at (0 to 1, the same as a stick push).
## Start: 0.2 (a walk).
@export_range(0.0, 1.0, 0.05) var wheel_setting: float = 0.2
## How much one notch of the mouse wheel changes the setting. Start: 0.05.
@export_range(0.01, 0.5, 0.01) var wheel_step: float = 0.05
## How fast he turns to face where he moves, in degrees per second.
@export_range(30.0, 1080.0, 10.0) var turn_rate: float = 360.0
## Runs the scripted measurement test instead of taking input.
@export var auto_check: bool = false
@export var shots_folder: String = "kangaroo_shots"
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
var stance: HopStanceScript
var anim: AnimationPlayer
var camera: Camera3D
var marker: MeshInstance3D
var info: Label
var panel: CanvasLayer
var yaw: float = 0.0
var camera_yaw: float = PI
var camera_pitch: float = -0.3
# (Loaded by file path, which works before Godot has indexed class names.)
# Hold-push-direction mode: the push it was set from, and the direction on
# the ground it holds.
var _held_push: Vector2 = Vector2.ZERO
var _held_move: Vector3 = Vector3.ZERO
var _turning: bool = false
var follow = preload("res://Scripts/Tests/follow_camera.gd").new()
var camera_distance: float = 2.6
var size: float = 1.0
var crouched: bool = false
var forced: bool = false
var forced_push: float = 0.0
var forced_dir: Vector2 = Vector2(0, 1)
var forced_sprint: bool = false
var posed: Dictionary = {}
const WATCHED: Array[String] = ["Hip", "Head", "L_Foot", "R_Foot", "L_ToeBase", "L_Hand", "R_Hand", "Tail03", "Tail06"]


func _ready() -> void:
	_build_world()
	body = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.2
	capsule.height = 0.8
	shape.shape = capsule
	shape.position.y = 0.4
	body.add_child(shape)
	add_child(body)
	model = _load_glb()
	body.add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	size = snout_to_vent_feet * FOOT / maxf(_model_snout_to_vent(), 0.01)
	model.scale = Vector3.ONE * size
	capsule.height *= size
	capsule.radius *= size
	shape.position.y *= size
	camera_distance *= size
	stance = HopStanceScript.new()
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
	# The landing marker: a flat ring on the ground.
	marker = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.16
	ring.outer_radius = 0.22
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.2)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material = mat
	marker.mesh = ring
	marker.scale = Vector3(size, 0.15 * size, size) * 0.5
	marker.visible = false
	add_child(marker)
	panel = preload("res://Scripts/procedural/tuning_panel.gd").new()
	panel.settings = settings
	add_child(panel)
	var layer := CanvasLayer.new()
	var help := Label.new()
	help.text = "WASD move   Wheel hop length / walk speed   Shift sprint   C crouch lock   Right-drag camera   V camera mode   Ctrl+Wheel zoom   Tab sliders"
	help.position = Vector2(10, 8)
	layer.add_child(help)
	info = Label.new()
	info.position = Vector2(10, 34)
	layer.add_child(info)
	add_child(layer)
	if auto_check:
		_run_check()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_V:
			camera_turn_mode = 1 - camera_turn_mode
		if (event as InputEventKey).physical_keycode == KEY_C:
			crouched = not crouched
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
				camera_distance = clampf(camera_distance * (0.9 if wheel > 0 else 1.1), 0.6 * size, 40.0 * size)
			else:
				wheel_setting = clampf(wheel_setting + wheel * wheel_step, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	# Input: a direction (relative to the camera) and how far it is pushed.
	var keys := Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	var dir: Vector2 = Vector2.ZERO
	var push: float = 0.0
	var using_keys: bool = false
	if forced:
		dir = forced_dir
		push = forced_push
	elif keys != Vector2.ZERO:
		dir = keys.normalized()
		push = wheel_setting
		using_keys = true
	elif not Input.get_connected_joypads().is_empty():
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		if stick.length() > 0.15:
			dir = stick.normalized()
			push = clampf(stick.length(), 0.0, 1.0)
	var look := Vector3(-sin(camera_yaw), 0, -cos(camera_yaw))
	var right := Vector3(-look.z, 0, look.x)
	var move: Vector3 = look * dir.y + right * dir.x
	# Hold push direction: keep heading the same way on the ground while the
	# push stays the same, even if the camera swings.
	if camera_turn_mode == 1 and not forced:
		if dir.length() < 0.05:
			_held_push = Vector2.ZERO
		elif _held_push == Vector2.ZERO or _held_push.normalized().dot(dir.normalized()) < 0.97:
			_held_push = dir
			_held_move = move
		else:
			move = _held_move.normalized() * move.length()
	# Tell the stance; it decides walk or hop and how fast to travel.
	stance.crouched = crouched
	stance.move_amount = push
	stance.sprinting = forced_sprint if forced else _sprint_held()
	# Turn toward the input and travel the way he faces.
	var old_yaw: float = yaw
	_turning = false
	if move.length() > 0.05:
		var want: float = atan2(move.x, move.z)
		_turning = absf(wrapf(want - yaw, -PI, PI)) > deg_to_rad(20.0)
		yaw += clampf(wrapf(want - yaw, -PI, PI), -deg_to_rad(turn_rate) * delta, deg_to_rad(turn_rate) * delta)
	model.rotation.y = yaw
	var heading := Vector3(sin(yaw), 0, cos(yaw))
	body.velocity.x = heading.x * stance.travel_speed
	body.velocity.z = heading.z * stance.travel_speed
	body.velocity.y = 0.0 if body.is_on_floor() else body.velocity.y - 9.8 * delta
	body.move_and_slide()
	# The landing marker: shown while the wheel (or stick) is set to hop.
	# (The stick's push when it is pushed or in the scripted test; otherwise
	# the mouse-wheel setting, so it shows before the keys are pressed.)
	var setting: float = push if (forced or (push > 0.0 and not using_keys)) else wheel_setting
	var ahead: float = stance.landing_distance_for(setting)
	marker.visible = ahead > 0.0
	if marker.visible:
		var aim: Vector3 = heading if (stance.hopping or move.length() > 0.05) else look
		marker.global_position = body.global_position + aim.normalized() * ahead + Vector3(0, 0.01, 0)
	# On-screen numbers.
	var s: HopSettingsScript = settings
	var kind: String
	if crouched:
		kind = "Crouch lock (walk only)"
	elif setting > s.walk_zone:
		var plan: Array = stance.hop_plan_for(setting)
		var height: float = 9.8 * plan[1] * plan[1] / 8.0 * s.hop_height_scale
		kind = "%s %.1f ft, %.0f in high, %.2f s hang (%.1f mph if repeated)" % ["Sprint hop" if stance.sprinting else "Hop",
				plan[0] / FOOT, height / INCH, plan[1], plan[0] / (plan[1] + plan[2]) / MPH]
	else:
		kind = "Walk %.1f mph" % (s.walk_mph * setting / s.walk_zone)
	info.text = "Wheel: %d%%  %s   Now: %.1f mph" % [roundi(wheel_setting * 100.0), kind, stance.travel_speed / MPH]
	info.text += "   Camera: " + ("waits while he turns" if camera_turn_mode == 0 else "holds push direction")
	if camera_follow and not auto_check:
		follow.turn_speed = camera_turn_speed
		follow.pause_seconds = camera_pause_seconds
		follow.height_rate = camera_height_follow
		follow.toward_zone_degrees = camera_toward_zone_degrees
		follow.wait_while_turning = camera_turn_mode == 0
		camera_yaw = follow.update(delta, body.global_position, camera_yaw, yaw, stance.travel_speed / maxf(settings.run_mph * MPH, 0.1), _turning)
	_place_camera()


func _sprint_held() -> bool:
	if Input.is_physical_key_pressed(KEY_SHIFT):
		return true
	if Input.get_connected_joypads().is_empty():
		return false
	return Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5


## His head-and-body length as built: snout tip, back along head, neck and
## spine, to the base of the tail.
func _model_snout_to_vent() -> float:
	var snout_tip: float = -INF
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (mesh as MeshInstance3D).get_aabb()
		snout_tip = maxf(snout_tip, box.position.z + box.size.z)
	var chain: Array[String] = ["Head", "NeckTwist02", "NeckTwist01", "Spine02", "Spine01", "Waist", "Hip", "Tail01"]
	var points: Array[Vector3] = []
	for bone_name in chain:
		points.append(skeleton.get_bone_global_rest(skeleton.find_bone(bone_name)).origin)
	var length: float = snout_tip - points[0].z
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return length


func _load_glb() -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = document.append_from_file(ProjectSettings.globalize_path(glb_path), state)
	if err != OK:
		push_error("Could not read %s (error %d)." % [glb_path, err])
		return Node3D.new()
	return document.generate_scene(state) as Node3D


func _place_camera() -> void:
	# The follow camera looks at its smoothly trailing point; the scripted
	# test (and following switched off) looks straight at him.
	var base: Vector3 = follow.focus if (camera_follow and not auto_check) else body.global_position
	var target: Vector3 = base + Vector3(0, 0.35 * size, 0)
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
	box.size = Vector3(2000, 1, 2000)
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

func _capture() -> void:
	for bone in WATCHED:
		posed[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _point(bone: String) -> Vector3:
	if posed.has(bone):
		return posed[bone]
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _run_check() -> void:
	var path: String = ProjectSettings.globalize_path("res://.godot/" + shots_folder + "/check.txt")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	forced = true
	camera_yaw = PI
	await _wait(1.0)
	var top: float = 0.0
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (mesh as MeshInstance3D).get_aabb()
		top = maxf(top, box.position.y + box.size.y)
	_say("CHECK size: head and body ", _feet_inches(snout_to_vent_feet * FOOT), ", model scaled ", snappedf(size, 0.01),
			" times; standing (as built, ears up) ", _feet_inches(top * size), "; hips ", snappedf((_point("Hip").y - body.global_position.y) / INCH, 0.1), " in up")
	await _shot("idle_side", PI / 2, -0.1, 2.4)
	# Crouch lock, still.
	crouched = true
	await _wait(1.0)
	_say("CHECK crouched, still: weight ", snappedf(stance.weight, 0.01), "; hips ", snappedf((_point("Hip").y - body.global_position.y) / INCH, 0.1),
			" in up; paws ", snappedf((_point("L_Hand").y - body.global_position.y) / INCH, 0.1), " in up; feet ", snappedf((_point("L_Foot").y - body.global_position.y) / INCH, 0.1),
			" in up; tail tip ", snappedf((_point("Tail06").y - body.global_position.y) / INCH, 0.1), " in up")
	await _shot("crouch_side", PI / 2, -0.1, 2.4)
	await _shot("crouch_front", 0.0, -0.1, 2.4)
	# Five-legged walk at two thirds of the walk zone, still crouch-locked.
	forced_push = settings.walk_zone * 0.67
	await _wait(1.5)
	await _measure("walk", 2.5)
	await _shot("walk_side", PI / 2, -0.1, 2.4)
	crouched = false
	# Hopping: a medium push and a full push.
	for test in [["hop medium", 0.6, false], ["hop full (run)", 1.0, false], ["sprint", 1.0, true]]:
		forced_push = test[1]
		forced_sprint = test[2]
		await _wait(1.5)
		await _measure(test[0], 3.0)
		var tag: String = "sprint" if test[2] else str(test[1])
		await _frozen_shot("hop_" + tag + "_air", 0.5)
		await _frozen_shot("hop_" + tag + "_ground", 0.0)
	forced_sprint = false
	# Stop, then a quick flick.
	forced_push = 0.0
	await _wait(1.5)
	_say("CHECK stopped: weight ", snappedf(stance.weight, 0.01), " (0 = his idle animation)")
	var start: Vector3 = body.global_position
	var hops: int = stance.hops_done
	for flick in [0.35, 0.6, 1.0]:
		start = body.global_position
		hops = stance.hops_done
		var predicted: float = stance.landing_distance_for(flick)
		forced_push = flick
		await get_tree().create_timer(0.08).timeout
		forced_push = 0.0
		await _wait(1.5)
		_say("CHECK flick (0.08 s at ", flick, "): ", stance.hops_done - hops, " hop(s), travelled ", _feet_inches((body.global_position - start).length()),
				"; the marker said ", _feet_inches(predicted))
	get_tree().quit()


## Measures a gait: speed, cycles a second, hop length, time in the air,
## how high the feet go, and how far planted feet and paws slide.
func _measure(label: String, seconds: float) -> void:
	var t: float = 0.0
	var start: Vector3 = body.global_position
	var hops: int = stance.hops_done
	var walk_start: float = stance.walk_phase
	var walk_cycles: float = 0.0
	var last_walk: float = stance.walk_phase
	var foot_slide: float = 0.0
	var foot_time: float = 0.0
	var paw_slide: float = 0.0
	var paw_time: float = 0.0
	var air: float = 0.0
	var foot_top: float = 0.0
	var hip := Vector2(INF, -INF)
	var last_foot: Vector3 = _point("L_Foot")
	var last_paw: Vector3 = _point("L_Hand")
	var was_feet: bool = stance.feet_planted
	var was_paws: bool = stance.paws_planted
	while t < seconds:
		await get_tree().physics_frame
		await get_tree().process_frame
		var dt: float = get_physics_process_delta_time()
		t += dt
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var foot: Vector3 = _point("L_Foot")
		var paw: Vector3 = _point("L_Hand")
		if stance.feet_planted and was_feet:
			foot_slide += (foot - last_foot).dot(fwd)
			foot_time += dt
		if stance.hop_amount < 0.5 and stance.paws_planted and was_paws:
			paw_slide += (paw - last_paw).dot(fwd)
			paw_time += dt
		if not stance.feet_planted and stance.hop_amount > 0.5:
			air += dt
		was_feet = stance.feet_planted
		was_paws = stance.paws_planted
		last_foot = foot
		last_paw = paw
		foot_top = maxf(foot_top, foot.y - body.global_position.y)
		var hy: float = _point("Hip").y - body.global_position.y
		hip = Vector2(minf(hip.x, hy), maxf(hip.y, hy))
		walk_cycles += fposmod(stance.walk_phase - last_walk, 1.0)
		last_walk = stance.walk_phase
	var moved: float = Vector2(body.global_position.x - start.x, body.global_position.z - start.z).length()
	var speed: float = moved / t
	var hop_count: int = stance.hops_done - hops
	_say("CHECK ", label, ": ", snappedf(speed / MPH, 0.1), " mph; ",
			("%.2f hops a second, hop %s, hang %.2f s, feet down %.2f s, in the air %d%% of the time, hips rise up to %.1f in" % [hop_count / t, _feet_inches(stance.hop_length), stance.hop_air_time, stance.hop_ground_time, roundi(100.0 * air / t), (hip.y - hip.x) / INCH])
			if stance.hop_amount > 0.5 else ("%.2f walk cycles a second" % (walk_cycles / t)))
	_say("CHECK   planted feet slide ", snappedf(100.0 * foot_slide / maxf(foot_time, 0.001) / maxf(speed, 0.001), 1.0), "% of his speed",
			("; planted paws slide %d%%" % roundi(100.0 * paw_slide / maxf(paw_time, 0.001) / maxf(speed, 0.001))) if stance.hop_amount < 0.5 else "",
			"; ankle up to ", snappedf(foot_top / INCH, 0.1), " in; hips ", snappedf(hip.x / INCH, 0.1), " to ", snappedf(hip.y / INCH, 0.1), " in up")


## Waits for a moment in the hop (0 = feet touching down, 0.5 = middle of
## the air time) and takes a frozen side picture there.
func _frozen_shot(name_: String, where: float) -> void:
	var target: float = stance.ground_share + (1.0 - stance.ground_share) * where if where > 0.0 else stance.ground_share * 0.5
	var t: float = 0.0
	while absf(stance.hop_phase - target) > 0.04 and t < 3.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	Engine.time_scale = 0.0
	await _shot(name_, PI / 2, -0.05, 2.6)
	Engine.time_scale = 1.0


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


func _say(a: Variant = "", b: Variant = "", c: Variant = "", d: Variant = "", e: Variant = "", f: Variant = "",
		g: Variant = "", h: Variant = "", i: Variant = "", j: Variant = "", k: Variant = "", l: Variant = "") -> void:
	var line: String = "".join([str(a), str(b), str(c), str(d), str(e), str(f), str(g), str(h), str(i), str(j), str(k), str(l)])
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
