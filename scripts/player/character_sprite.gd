class_name CharacterSprite
extends MeshInstance3D
## Animated eight-direction billboard. Sheet rows are facings, columns are frames.
## The held weapon comes from its own sheet, placed at the hand each frame.

const PPM := 61.0
const BASE := "res://assets/sprites/characters/"
static var meta_cache := {}

var sheets := {}
var meta := {}
var material := ShaderMaterial.new()
var current := ""
var time := 0.0
var frame := 0
var forced_frame := -1
var speed := 1.0
var weapon := ""
var weapon_class := ""

static func load_meta() -> Dictionary:
	if meta_cache.is_empty():
		meta_cache = JSON.parse_string(FileAccess.get_file_as_string(BASE + "animations.json"))
	return meta_cache

func setup(look: String, only: Array = []) -> void:
	meta = load_meta()
	sheets.clear()
	for a in meta:
		if only.is_empty() or a in only:
			sheets[a] = load(BASE + "%s/%s.png" % [look, a])
	var w := 192.0 / PPM
	var feet := (192.0 - 32.0 - 119.0) / PPM
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-w / 2, w - feet, 0), Vector3(w / 2, w - feet, 0), Vector3(w / 2, -feet, 0), Vector3(-w / 2, -feet, 0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.custom_aabb = AABB(Vector3(-w / 2, -feet, -w / 2), Vector3(w, w, w))
	material.shader = preload("res://shaders/actor.gdshader")
	m.surface_set_material(0, material)
	mesh = m
	current = ""
	play("idle")

## "" for empty hands.
func set_weapon(id: String) -> void:
	if id == weapon:
		return
	weapon = id
	material.set_shader_parameter("armed", id != "")
	if id == "":
		return
	weapon_class = Items.pose_class(id)
	var tex: Texture2D = load("res://assets/sprites/weapons/%s.png" % id)
	material.set_shader_parameter("weapon", tex)
	material.set_shader_parameter("wcells", Vector2(tex.get_width() / 128.0, 8.0))

func play(anim: String, rate := 1.0) -> void:
	speed = rate
	if anim == current or not sheets.has(anim):
		return
	current = anim
	time = 0.0
	forced_frame = -1
	material.set_shader_parameter("tex", sheets[anim])
	material.set_shader_parameter("cells", Vector2(float(meta[anim]["frames"]), 8.0))

func restart(anim: String) -> void:
	current = ""
	play(anim)

func duration(anim: String) -> float:
	return float(meta[anim]["frames"]) / float(meta[anim]["fps"])

## Row for a facing vector as seen from a camera: 0 looks at the viewer, 2 looks screen-right.
static func direction_row(facing: Vector3, cam_basis: Basis) -> int:
	var right := Vector3(cam_basis.x.x, 0, cam_basis.x.z).normalized()
	var toward_viewer := Vector3(cam_basis.z.x, 0, cam_basis.z.z).normalized()
	var angle := atan2(facing.dot(right), facing.dot(toward_viewer))
	return posmod(roundi(angle / (TAU / 8.0)), 8)

## Which pose column of the weapon sheet matches this moment.
func weapon_column(anim: String, f: int) -> int:
	match weapon_class:
		"gun":
			if anim == "reload":
				return 3
			if anim == "shoot":
				return 2 if f == 1 else 1
			return 1 if anim in ["aim", "aim_walk"] else 0
		"melee":
			return 1 + f if anim == "melee" else 0
		_:
			return 1 + f if anim == "cast" else 0

func advance(delta: float, facing: Vector3, cam_basis: Basis) -> void:
	var n := int(meta[current]["frames"])
	time += delta * speed
	var f := int(time * float(meta[current]["fps"]))
	frame = f % n if meta[current]["loop"] else mini(f, n - 1)
	if forced_frame >= 0:
		frame = forced_frame
	var row := direction_row(facing, cam_basis)
	material.set_shader_parameter("cell", Vector2(frame, row))
	if weapon != "":
		var a: Array = meta[current]["a"][row * n + frame]
		material.set_shader_parameter("woff", Vector2(a[0] - 64, a[1] - 64))
		material.set_shader_parameter("wfront", a[2] > 0)
		material.set_shader_parameter("wcell", Vector2(weapon_column(current, frame), row))
		material.set_shader_parameter("armed", not current in ["death", "interact"])
