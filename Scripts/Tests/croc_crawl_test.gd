extends Node3D
## croc_crawl_test.gd
##
## FOR TESTING ONLY. A small playground for the Croc's procedural four-legged
## stance and crawl. It builds everything it needs (floor, light, camera, the
## Croc and a simple controller), so it touches no other scene. Safe to delete
## once the stance is part of the real fighter controller.
##
## Controls
##   W A S D        move (relative to the camera)
##   C              drop to all fours / stand back up
##   Right mouse    hold and drag to turn the camera
##   Mouse wheel    zoom
##   Tab            show or hide the tuning sliders
##
## Standing, he only slides around with his idle (the procedural standing
## walk comes next). On all fours he crawls.
##
## With auto_check on, it runs a scripted test instead: drops to all fours,
## crawls, turns, prints measurements (lines starting with CHECK) and saves
## pictures into the hidden .godot/croc_shots folder.

const FOOT: float = 0.3048
const INCH: float = 0.0254

## The animal's model (a Tripo glb with tail bones).
@export var model_scene: PackedScene = preload("res://Characters/Croc/Croc.glb")
## His four-legged stance settings.
@export var settings: QuadStanceSettings = preload("res://Characters/Croc/croc_quad_stance.tres")
## Crawling speed, in feet per second.
@export_range(0.5, 20.0, 0.1) var crawl_speed: float = 3.0
## Speed while standing (he just slides for now), in feet per second.
@export_range(0.5, 20.0, 0.1) var walk_speed: float = 4.0
## How fast he turns to face where he moves, in degrees per second.
@export_range(30.0, 1080.0, 10.0) var turn_rate: float = 300.0
## Runs the scripted measurement test instead of taking keyboard input.
@export var auto_check: bool = false

var body: CharacterBody3D
var model: Node3D
var skeleton: Skeleton3D
var stance: QuadStance
var anim: AnimationPlayer
var camera: Camera3D
var crawling: bool = false
var yaw: float = 0.0
var camera_yaw: float = PI   # looking at him from behind-ish
var camera_pitch: float = -0.35
var camera_distance: float = 2.2
var forced_move: Vector2 = Vector2.ZERO   # used by the scripted test
var forced: bool = false
# Bone positions captured right after the stance has posed them (bone poses
# read at any other time are the animation's, before the stance's changes).
var posed: Dictionary = {}
const WATCHED: Array[String] = ["Hip", "Head", "L_Hand", "R_Hand", "L_Mid1", "R_Mid1", "L_Foot", "R_Foot",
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
	model = model_scene.instantiate()
	body.add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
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
	var panel: CanvasLayer = preload("res://Scripts/procedural/tuning_panel.gd").new()
	panel.settings = settings
	add_child(panel)
	var help := Label.new()
	help.text = "WASD move   C all fours / stand   Right-drag camera   Wheel zoom   Tab sliders"
	help.position = Vector2(10, 8)
	var layer := CanvasLayer.new()
	layer.add_child(help)
	add_child(layer)
	if auto_check:
		_run_check()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).physical_keycode == KEY_C:
			crawling = not crawling
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_yaw -= event.relative.x * 0.006
		camera_pitch = clampf(camera_pitch - event.relative.y * 0.006, -1.4, 0.3)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_distance = maxf(0.6, camera_distance * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_distance = minf(12.0, camera_distance * 1.1)


func _physics_process(delta: float) -> void:
	var input: Vector2 = forced_move if forced else Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S)))
	input = input.limit_length(1.0)
	# The camera looks along this flat direction; W moves that way.
	var look := Vector3(-sin(camera_yaw), 0, -cos(camera_yaw))
	var right := Vector3(-look.z, 0, look.x)
	var move: Vector3 = look * input.y + right * input.x
	var speed: float = (crawl_speed if crawling else walk_speed) * FOOT
	body.velocity.x = move.x * speed
	body.velocity.z = move.z * speed
	body.velocity.y = 0.0 if body.is_on_floor() else body.velocity.y - 9.8 * delta
	body.move_and_slide()
	# Turn to face where he moves. The model faces its own +Z.
	var old_yaw: float = yaw
	if move.length() > 0.05:
		var want: float = atan2(move.x, move.z)
		var diff: float = wrapf(want - yaw, -PI, PI)
		yaw += clampf(diff, -deg_to_rad(turn_rate) * delta, deg_to_rad(turn_rate) * delta)
	model.rotation.y = yaw
	# Tell the stance what he is doing.
	var target: float = 1.0 if crawling else 0.0
	stance.stance_weight = move_toward(stance.stance_weight, target, delta / settings.stance_change_seconds)
	stance.ground_speed = Vector2(body.velocity.x, body.velocity.z).length()
	stance.turn_speed = wrapf(yaw - old_yaw, -PI, PI) / delta
	_place_camera()


func _place_camera() -> void:
	var target: Vector3 = body.global_position + Vector3(0, 0.3, 0)
	var offset := Vector3(sin(camera_yaw) * cos(camera_pitch), -sin(camera_pitch),
			cos(camera_yaw) * cos(camera_pitch)) * camera_distance
	camera.global_position = target + offset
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
	box.size = Vector3(60, 1, 60)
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
	var old_log: String = ProjectSettings.globalize_path("res://.godot/croc_shots/check.txt")
	if FileAccess.file_exists(old_log):
		DirAccess.remove_absolute(old_log)
	await _wait(1.0)
	_report("standing")
	crawling = true
	await _wait(1.0)
	_report("on all fours, still")
	await _shot("still_side", PI / 2, -0.15, 1.8)
	await _shot("still_back", PI * 0.8, -0.45, 2.0)
	# Crawl straight ahead (+Z in the world) and measure foot sliding.
	camera_yaw = PI
	forced = true
	forced_move = Vector2(0, 1)    # straight away from the camera = world +Z
	await _wait(0.8)
	await _measure_slip(3.0)
	await _shot("crawl_side", PI / 2, -0.15, 1.8)
	await _shot("crawl_top", PI, -1.3, 2.2)
	# Turn in a circle and watch the tail.
	await _measure_turn(2.0)
	await _shot("turn_top", PI, -1.3, 2.2)
	forced_move = Vector2.ZERO
	await _wait(1.5)
	_report("stopped after turning")
	crawling = false
	await _wait(1.0)
	_report("standing again")
	_say("CHECK done")
	get_tree().quit()


func _point(bone: String) -> Vector3:
	if posed.has(bone):
		return posed[bone]
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _capture() -> void:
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


## Crawls for a while and measures how much each planted hand and foot slides
## over the ground. A perfect stride has them standing still while planted.
func _measure_slip(seconds: float) -> void:
	var ends: Array = [["L_ToeBase", PI], ["R_ToeBase", 0.0], ["L_Mid1", 0.0], ["R_Mid1", PI]]
	var last: Array = []
	for e in ends:
		last.append(_point(e[0]))
	var slide: Array = [0.0, 0.0, 0.0, 0.0]
	var planted_time: Array = [0.0, 0.0, 0.0, 0.0]
	var travelled: float = 0.0
	var start: Vector3 = body.global_position
	var t: float = 0.0
	var lift_max: Array = [0.0, 0.0, 0.0, 0.0]
	var phase_start: float = stance.gait_phase
	while t < seconds:
		await get_tree().physics_frame
		await get_tree().process_frame
		var dt: float = get_physics_process_delta_time()
		t += dt
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		for i in ends.size():
			var now: Vector3 = _point(ends[i][0])
			var phase: float = stance.gait_phase + ends[i][1]
			if cos(phase) < -0.5:   # firmly planted part of the step
				slide[i] += (now - last[i]).dot(fwd)
				planted_time[i] += dt
			lift_max[i] = maxf(lift_max[i], now.y - body.global_position.y)
			last[i] = now
	travelled = (body.global_position - start).length()
	var speed: float = travelled / t
	_say("CHECK crawl: speed ", snappedf(speed / FOOT, 0.01), " ft/s, step cycles ",
			snappedf((stance.gait_phase - phase_start) / TAU, 0.01), " in ", snappedf(t, 0.01), " s")
	var total_ratio: float = 0.0
	for i in ends.size():
		var v: float = slide[i] / maxf(planted_time[i], 0.001)
		total_ratio += v / speed
		_say("CHECK   ", ends[i][0], ": slides ", snappedf(v / FOOT, 0.01), " ft/s while planted (",
				snappedf(100.0 * v / speed, 1.0), "% of body speed, + = forward), highest point ",
				snappedf(lift_max[i] / INCH, 0.1), " in")
	var average: float = total_ratio / ends.size()
	_say("CHECK   stride now ", settings.stride_feet, " ft; stride that would stop the sliding: ",
			snappedf(settings.stride_feet * (1.0 - average), 0.01), " ft")


## Turns in a circle and records how far the tail tip swings out to the side.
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
	camera_distance = distance
	_place_camera()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var dir: String = ProjectSettings.globalize_path("res://.godot/croc_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/" + name_ + ".png")
	camera_yaw = keep[0]
	camera_pitch = keep[1]
	camera_distance = keep[2]


## Prints a line and also keeps it in .godot/croc_shots/check.txt.
func _say(a: Variant = "", b: Variant = "", c: Variant = "", d: Variant = "", e: Variant = "", f: Variant = "",
		g: Variant = "", h: Variant = "", i: Variant = "", j: Variant = "", k: Variant = "", l: Variant = "") -> void:
	var line: String = "".join([str(a), str(b), str(c), str(d), str(e), str(f), str(g), str(h), str(i), str(j), str(k), str(l)])
	print(line)
	var dir: String = ProjectSettings.globalize_path("res://.godot/croc_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = dir + "/check.txt"
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(line)
	file.close()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
