class_name CameraRig
extends Node3D
## First-person and over-the-shoulder views driven by one yaw and pitch.

var yaw := 0.0
var pitch := -0.12
var first_person := false
var aim_blend := 0.0
var kick := 0.0
var bob := 0.0
var eye := 1.55
var camera := Camera3D.new()
var zoom := 50.0  # field of view while aiming
var underground := false

func _ready() -> void:
	camera.near = 0.08
	camera.far = 220.0
	add_child(camera)
	camera.make_current()

func look(delta_look: Vector2) -> void:
	yaw = wrapf(yaw - delta_look.x, -PI, PI)
	var lim := 1.4 if first_person else 0.9
	pitch = clampf(pitch - delta_look.y, -lim, lim if first_person else 0.6)

func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func update_view(delta: float, feet: Vector3, crouching: bool, aiming: bool, speed: float, ground: float) -> void:
	aim_blend = move_toward(aim_blend, 1.0 if aiming else 0.0, delta * 6.0)
	kick = move_toward(kick, 0.0, delta * 0.35)
	var target_eye := 1.08 if crouching else 1.6
	eye = lerpf(eye, target_eye, minf(1.0, delta * 10.0))
	var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * Game.shake * 0.06
	Game.shake = move_toward(Game.shake, 0.0, delta * 1.1)
	var b := Basis.from_euler(Vector3(pitch + kick + shake.x, yaw + shake.y, 0))
	if first_person:
		bob += delta * speed * 2.1
		var lift := sin(bob * 2.0) * 0.025 * clampf(speed / 4.0, 0.0, 1.0)
		camera.global_transform = Transform3D(b, feet + Vector3(0, eye + lift, 0))
		camera.fov = lerpf(72.0, zoom, aim_blend)
		return
	var pivot := feet + Vector3(0, eye - 0.05, 0)
	var shoulder := b.x * lerpf(0.55, 0.62, aim_blend)
	var back := b.z * lerpf(3.5, 2.0, aim_blend)
	var want := pivot + shoulder + back + Vector3(0, lerpf(0.35, 0.15, aim_blend), 0)
	if underground:  # look down over the walls so corridors stay readable
		pivot.y += 0.5
		want = pivot + shoulder * 0.5 + back * 0.9 + Vector3(0, lerpf(1.9, 0.5, aim_blend), 0)
	var q := PhysicsShapeQueryParameters3D.new()
	var probe := SphereShape3D.new()
	probe.radius = 0.2
	q.shape = probe
	q.transform = Transform3D(Basis(), pivot)
	q.motion = want - pivot
	q.collision_mask = 1
	var safe: float = get_world_3d().direct_space_state.cast_motion(q)[0]
	want = pivot + (want - pivot) * safe
	want.y = maxf(want.y, ground + 0.25)
	camera.global_transform = Transform3D(b, want)
	camera.fov = lerpf(64.0, zoom, aim_blend)
