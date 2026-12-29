class_name CanTarget
extends Node3D
## A tin can that flies off when shot or struck, then returns.

var home := Vector3.ZERO
var velocity := Vector3.ZERO
var down := 0.0
var body: StaticBody3D

signal knocked

func _ready() -> void:
	home = position
	add_to_group("can")
	Build.cylinder(self, Vector3(0, 0.09, 0), 0.065, 0.18, Build.mat("metal", Color(1.5, 1.5, 1.6)))
	Build.cylinder(self, Vector3(0, 0.09, 0), 0.068, 0.08, Build.mat("", Color(0.8, 0.22, 0.18)))
	body = StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.24, 0.3, 0.24)
	cs.shape = shape
	cs.position.y = 0.1
	body.add_child(cs)
	body.set_meta("target", self)
	add_child(body)

func hit(direction: Vector3) -> void:
	if down > 0.0:
		return
	down = 6.0
	velocity = direction.normalized() * 4.0 + Vector3(0, 3.0, 0)
	body.collision_layer = 0
	Audio.play("can", randf_range(0.9, 1.15))
	knocked.emit()

func _physics_process(delta: float) -> void:
	if down <= 0.0:
		return
	down -= delta
	if position.y > -home.y + 0.1 or velocity.y > 0.0:
		velocity.y -= 14.0 * delta
		position += velocity * delta
		rotate_x(velocity.length() * delta * 2.0)
	if down <= 0.0:
		position = home
		rotation = Vector3.ZERO
		body.collision_layer = 2
