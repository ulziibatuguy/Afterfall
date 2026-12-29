class_name SpriteLibrary
extends RefCounted
## Cropped billboard quads for environment art, all at one texel density.

const PPM := 61.0
const SHADER := preload("res://shaders/billboard.gdshader")
const TREES := ["oak_a", "oak_b", "birch", "pine_a", "pine_b", "dead"]
static var cache := {}

static func mesh(name: String) -> ArrayMesh:
	if cache.has(name):
		return cache[name]
	var tex: Texture2D = load("res://assets/sprites/environment/%s.png" % name)
	var img := tex.get_image()
	var used := img.get_used_rect()
	var size := Vector2(img.get_size())
	var x0 := (used.position.x - size.x * 0.5) / PPM
	var x1 := (used.end.x - size.x * 0.5) / PPM
	var y1 := used.size.y / PPM
	var u0 := used.position.x / size.x
	var u1 := used.end.x / size.x
	var v0 := used.position.y / size.y
	var v1 := used.end.y / size.y
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(x0, y1, 0), Vector3(x1, y1, 0), Vector3(x1, 0, 0), Vector3(x0, 0, 0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)])
	# UV2.x mirrors the sprite, UV2.y marks the vertices that sway in the wind
	arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2(u0 + u1, 1), Vector2(u0 + u1, 1), Vector2(u0 + u1, 0), Vector2(u0 + u1, 0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var half := maxf(absf(x0), absf(x1))
	m.custom_aabb = AABB(Vector3(-half, 0, -half), Vector3(half * 2.0, y1, half * 2.0))
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("tex", tex)
	mat.set_shader_parameter("near_fade", not name.begins_with("rock") and name != "log")
	var sway := 0.0
	if name.begins_with("grass") or name.begins_with("flower") or name == "reeds":
		sway = 0.045
	elif name in TREES:
		sway = 0.03 if name != "dead" else 0.008
	elif name.begins_with("bush"):
		sway = 0.015
	mat.set_shader_parameter("sway", sway)
	m.surface_set_material(0, mat)
	cache[name] = m
	return m
