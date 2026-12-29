class_name ChunkManager
extends Node3D
## Streams terrain and vegetation around a focus point, one chunk per frame.

const SIZE := WorldGen.CHUNK
const CELLS := 16

var gen: WorldGen
var radius := 2
var density := 1.0
var chunks := {}
var queue: Array[Vector2i] = []
var focus := Vector2i(99999, 99999)
var ground: ShaderMaterial
var active := true
var resources := {}  # chunk -> [{pos, kind, hp, node, index, shape}]
var harvested := {}  # "cx,cz,i" of things already used up

func setup(world: WorldGen, view_radius: int, plant_density: float) -> void:
	gen = world
	radius = view_radius
	density = plant_density
	ground = ShaderMaterial.new()
	ground.shader = preload("res://shaders/ground.gdshader")
	for n in ["grass", "dirt", "forest", "asphalt", "rubble"]:
		ground.set_shader_parameter(n, load("res://assets/textures/%s.png" % n))
	clear()

func clear() -> void:
	for c in chunks.values():
		c.queue_free()
	chunks.clear()
	resources.clear()
	queue.clear()
	focus = Vector2i(99999, 99999)

static func chunk_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / SIZE), floori(pos.z / SIZE))

func update_focus(pos: Vector3) -> void:
	var c := chunk_of(pos)
	if c == focus:
		return
	focus = c
	for k in chunks.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > radius:
			chunks[k].queue_free()
			chunks.erase(k)
			resources.erase(k)
	queue.clear()
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var k := c + Vector2i(dx, dz)
			if not chunks.has(k):
				queue.append(k)
	queue.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())

func build_now(count: int) -> void:
	while count > 0 and not queue.is_empty():
		var k: Vector2i = queue.pop_front()
		chunks[k] = _build(k)
		add_child(chunks[k])
		count -= 1

func _process(_delta: float) -> void:
	if gen and active:
		build_now(1)

func _build(k: Vector2i) -> Node3D:
	var root := Node3D.new()
	root.add_child(_ground_mesh(k))
	var body := StaticBody3D.new()
	root.add_child(body)
	var pop := gen.chunk_population(k.x, k.y, density)
	var res: Array = []
	resources[k] = res
	var lone := gen.house(k.x, k.y)
	if not lone.is_empty() and Game.main:
		var at := Vector3(lone["x"], lone["y"], lone["z"])
		at.y = gen.height(at.x, at.z)
		var tier := clampi(int(Vector2(at.x, at.z).length() / 120.0), 0, 3)
		Structures.house(root, at, lone["turn"], lone["style"], lone["ruined"], lone["id"], tier)
	for kind in pop:
		var list: Array = pop[kind]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = SpriteLibrary.mesh(kind)
		mm.instance_count = list.size()
		for i in list.size():
			var e: Array = list[i]
			var p := Vector3(e[0], gen.height(e[0], e[1]) - 0.04, e[1])
			mm.set_instance_transform(i, Transform3D(Basis(), p))
			mm.set_instance_custom_data(i, Color(float(e[2]), e[3], 0, 0))
			var type := ""
			var shape: CollisionShape3D
			if kind in SpriteLibrary.TREES:
				shape = _collider(body, p, 0.28, 4.0)
				type = "tree"
			elif kind.begins_with("rock"):
				shape = _collider(body, p, 0.55, 0.9)
				type = "rock"
			elif kind.begins_with("bush"):
				type = "bush"
			if type != "":
				var key := "%d,%d,%s,%d" % [k.x, k.y, kind, i]
				if harvested.has(key):
					_fell(mm, i, p, type, shape)
				else:
					res.append({"pos": p, "kind": type, "hp": 5 if type == "tree" else (6 if type == "rock" else 1), "mm": mm, "index": i, "shape": shape, "key": key})
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var small: bool = kind.begins_with("grass") or kind.begins_with("flower") or kind == "reeds"
		if small:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 26.0 + radius * 9.0
		root.add_child(mmi)
	return root

## Uses up a tree, rock or bush. Bushes stay standing but give nothing more.
func deplete(entry: Dictionary, tell := true) -> void:
	harvested[entry["key"]] = true
	if tell:
		Net.send_harvest(entry["key"])
	_fell(entry["mm"], entry["index"], entry["pos"], entry["kind"], entry["shape"])
	for list in resources.values():
		list.erase(entry)

## Someone else in the party used this up.
func remote_deplete(key: String) -> void:
	harvested[key] = true
	for list in resources.values():
		for e in list:
			if e["key"] == key:
				deplete(e, false)
				return

func _fell(mm: MultiMesh, i: int, p: Vector3, type: String, shape: CollisionShape3D) -> void:
	if type == "bush":
		mm.set_instance_custom_data(i, Color(0.0, 0.72, 0, 0))
		return
	mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), p))
	if shape:
		shape.set_deferred("disabled", true)

## The closest usable tree, rock or bush in front of someone, or {}.
func resource_near(pos: Vector3, forward: Vector3, reach: float, kinds: Array) -> Dictionary:
	var best := {}
	var bd := reach
	var c := chunk_of(pos)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for e in resources.get(c + Vector2i(dx, dz), []):
				if not e["kind"] in kinds:
					continue
				var to: Vector3 = e["pos"] - pos
				to.y = 0.0
				var d := to.length()
				if d < bd and (d < 0.9 or to.normalized().dot(forward) > 0.4):
					bd = d
					best = e
	return best

func _collider(body: StaticBody3D, p: Vector3, r: float, h: float) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = h
	cs.shape = shape
	cs.position = p + Vector3(0, h * 0.5, 0)
	body.add_child(cs)
	return cs

func _ground_mesh(k: Vector2i) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var step := SIZE / CELLS
	for j in CELLS + 1:
		for i in CELLS + 1:
			var x := k.x * SIZE + i * step
			var z := k.y * SIZE + j * step
			verts.append(Vector3(x, gen.height(x, z), z))
			normals.append(Vector3(gen.height(x - 1.0, z) - gen.height(x + 1.0, z), 2.0, gen.height(x, z - 1.0) - gen.height(x, z + 1.0)).normalized())
			colors.append(gen.ground_weights(x, z))
	var n := CELLS + 1
	for j in CELLS:
		for i in CELLS:
			var a := j * n + i
			indices.append_array(PackedInt32Array([a, a + 1, a + n, a + 1, a + n + 1, a + n]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, ground)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
