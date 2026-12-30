class_name Camp
extends Node3D
## Handcrafted starting location: the Relay Nine ranger camp.

signal radio_used
signal crate_opened(id: int)
signal can_hit

const FIRE_POS := Vector3(4.2, 0.0, 0.5)

var door: Node3D
var door_open := false
var crates := {}
var fire_light: OmniLight3D
var time := 0.0

func _ready() -> void:
	_cabin()
	_campfire()
	_truck(Vector3(15.6, 0, -3.0), 0.22)
	for d in [[0, Vector3(-4.6, 0, -6.2), 0.3], [1, Vector3(2.4, 0, -10.2), 0.0], [2, Vector3(12.8, 0, 1.2), -0.5]]:
		_crate(d[0], d[1], d[2])
	_range()
	_props()
	_services()
	_merge_static()

func _cabin() -> void:
	var log := Build.mat("logwall")
	var planks := Build.mat("planks")
	var stone := Build.mat("stone")
	var shingle := Build.mat("shingles")
	var trim := Build.mat("planks", Color(0.62, 0.55, 0.5))
	var c := Vector3(0, 0, -9.0)
	Build.box(self, c + Vector3(0, 0.01, 0), Vector3(7.0, 0.06, 6.0), planks)
	Build.box(self, c + Vector3(0, 0.02, 3.7), Vector3(7.0, 0.06, 1.4), trim)
	# walls: back, sides with window openings, front with a doorway
	Build.box(self, c + Vector3(0, 1.5, -3.0), Vector3(7.0, 3.0, 0.3), log, true)
	for side in [-1.0, 1.0]:
		var x: float = side * 3.5
		Build.box(self, c + Vector3(x, 1.5, -1.9), Vector3(0.3, 3.0, 2.2), log, true)
		Build.box(self, c + Vector3(x, 1.5, 1.9), Vector3(0.3, 3.0, 2.2), log, true)
		Build.box(self, c + Vector3(x, 0.55, 0), Vector3(0.3, 1.1, 1.6), log, true)
		Build.box(self, c + Vector3(x, 2.6, 0), Vector3(0.3, 0.8, 1.6), log, true)
		for dz in [-0.8, 0.0, 0.8]:
			Build.box(self, c + Vector3(x, 1.65, dz), Vector3(0.36, 1.1, 0.08), trim)
		Build.box(self, c + Vector3(x, 1.65, 0), Vector3(0.36, 0.08, 1.6), trim)
		Build.box(self, c + Vector3(x, 0.14, 0), Vector3(0.45, 0.3, 6.3), stone)
		for dz in [-3.0, 3.0]:
			Build.cylinder(self, c + Vector3(x, 1.5, dz), 0.2, 3.1, log)
	Build.box(self, c + Vector3(-2.15, 1.5, 3.0), Vector3(2.7, 3.0, 0.3), log, true)
	Build.box(self, c + Vector3(2.15, 1.5, 3.0), Vector3(2.7, 3.0, 0.3), log, true)
	Build.box(self, c + Vector3(0, 2.68, 3.0), Vector3(1.6, 0.66, 0.3), log, true)
	for dx in [-0.8, 0.8]:
		Build.box(self, c + Vector3(dx, 1.2, 3.02), Vector3(0.14, 2.4, 0.4), trim, true)
	# gabled roof with stepped gable ends
	var pitch := 0.56
	for side in [-1.0, 1.0]:
		Build.box(self, c + Vector3(side * 1.95, 4.02, 0.2), Vector3(4.65, 0.16, 7.3), shingle, true, Vector3(0, 0, -side * pitch))
	Build.box(self, c + Vector3(0, 5.27, 0.2), Vector3(0.3, 0.18, 7.4), trim)
	for dz in [-3.0, 3.0]:
		for i in 6:
			Build.box(self, c + Vector3(0, 3.15 + i * 0.34, dz), Vector3(6.6 - i * 1.1, 0.34, 0.28), log)
	Build.box(self, c + Vector3(2.4, 4.4, -1.6), Vector3(0.7, 2.6, 0.7), stone)
	# door on a hinge
	door = Node3D.new()
	door.position = c + Vector3(-0.72, 0, 3.0)
	add_child(door)
	Build.box(door, Vector3(0.72, 1.17, 0), Vector3(1.44, 2.32, 0.1), Build.mat("planks", Color(0.8, 0.7, 0.62), false), true)
	Build.box(door, Vector3(1.22, 1.1, 0.09), Vector3(0.1, 0.1, 0.08), Build.mat("metal", Color(1.4, 1.2, 0.8)))
	var use := _usable(c + Vector3(0, 1.0, 3.0), "Open door", Callable())
	use.action = func(_p):
		door_open = not door_open
		use.prompt = "Close door" if door_open else "Open door"
		Audio.play("door")
		create_tween().tween_property(door, "rotation:y", 1.75 if door_open else 0.0, 0.5).set_trans(Tween.TRANS_SINE)
	# furniture
	var wood := Build.mat("planks", Color(1.05, 0.95, 0.85))
	var table := c + Vector3(1.6, 0, -2.2)
	Build.box(self, table + Vector3(0, 0.82, 0), Vector3(1.8, 0.09, 0.9), wood, true)
	for dx in [-0.8, 0.8]:
		for dz in [-0.35, 0.35]:
			Build.box(self, table + Vector3(dx, 0.4, dz), Vector3(0.1, 0.8, 0.1), trim)
	Build.box(self, table + Vector3(-0.2, 1.05, -0.1), Vector3(0.6, 0.36, 0.3), Build.mat("rustpaint", Color(0.9, 1.0, 0.95)))
	Build.box(self, table + Vector3(-0.33, 1.06, 0.06), Vector3(0.24, 0.22, 0.02), Build.mat("", Color(0.12, 0.1, 0.12)))
	var dial := StandardMaterial3D.new()
	dial.albedo_color = Color(1.0, 0.66, 0.2)
	dial.emission_enabled = true
	dial.emission = Color(1.0, 0.55, 0.1)
	Build.box(self, table + Vector3(-0.02, 1.1, 0.06), Vector3(0.14, 0.07, 0.02), dial)
	Build.cylinder(self, table + Vector3(0.02, 1.45, -0.18), 0.008, 0.6, Build.mat("metal"), Vector3(0, 0, -0.25))
	_usable(table + Vector3(-0.2, 1.0, 0.3), "Listen to radio", func(_p): radio_used.emit())
	Build.box(self, c + Vector3(-2.5, 0.35, -1.6), Vector3(1.4, 0.4, 2.3), trim, true)
	Build.box(self, c + Vector3(-2.5, 0.62, -1.5), Vector3(1.3, 0.18, 2.1), Build.mat("cloth"))
	Build.box(self, c + Vector3(-2.5, 0.78, -2.35), Vector3(1.0, 0.16, 0.5), Build.mat("", Color(0.85, 0.82, 0.74)))
	for y in [1.2, 1.85]:
		Build.box(self, c + Vector3(-1.2, y, -2.7), Vector3(1.6, 0.07, 0.35), wood)
		for i in 6:
			Build.cylinder(self, c + Vector3(-1.85 + i * 0.27, y + 0.16, -2.7), 0.08, 0.24, Build.mat("", Color.from_hsv(0.07 + i * 0.09, 0.45, 0.6)))
	Build.box(self, c + Vector3(0.4, 0.05, -0.2), Vector3(2.4, 0.02, 1.7), Build.mat("cloth", Color(0.72, 0.68, 0.7)))
	var lamp := OmniLight3D.new()
	lamp.position = c + Vector3(0.3, 2.5, -0.8)
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 1.5
	lamp.omni_range = 6.0
	add_child(lamp)
	var iron := Build.mat("metal", Color(0.5, 0.45, 0.42))
	Build.box(self, lamp.position + Vector3(0, 0.08, 0), Vector3(0.12, 0.16, 0.12), dial)
	for y in [-0.02, 0.18]:
		Build.box(self, lamp.position + Vector3(0, y, 0), Vector3(0.2, 0.045, 0.2), iron)
	for dx in [-0.075, 0.075]:
		for dz in [-0.075, 0.075]:
			Build.box(self, lamp.position + Vector3(dx, 0.08, dz), Vector3(0.022, 0.18, 0.022), iron)
	Build.cylinder(self, lamp.position + Vector3(0, 1.3, 0), 0.012, 2.2, iron)

func _usable(pos: Vector3, prompt: String, action: Callable) -> Interactable:
	var i := Interactable.new()
	i.position = pos
	i.prompt = prompt
	i.action = action
	add_child(i)
	return i

func _campfire() -> void:
	var stone := Build.mat("stone", Color(0.8, 0.78, 0.8))
	for i in 9:
		var a := TAU * i / 9.0
		Build.box(self, FIRE_POS + Vector3(cos(a) * 0.55, 0.09, sin(a) * 0.55), Vector3(0.3, 0.2, 0.24), stone, false, Vector3(0, -a, 0.15))
	for i in 3:
		Build.cylinder(self, FIRE_POS + Vector3(0, 0.12, 0), 0.07, 0.85, Build.mat("logwall", Color(0.55, 0.45, 0.4)), Vector3(PI * 0.5, i * PI / 3.0, 0))
	for layer in [[Color(1.0, 0.42, 0.08), 0.09, 46, 0.7], [Color(1.0, 0.84, 0.3), 0.055, 28, 0.5]]:
		var p := CPUParticles3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * float(layer[1])
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		q.material = m
		p.mesh = q
		p.amount = layer[2]
		p.lifetime = layer[3]
		p.position = FIRE_POS + Vector3(0, 0.22, 0)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.2
		p.direction = Vector3.UP
		p.spread = 8.0
		p.gravity = Vector3(0, 1.2, 0)
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 0.8
		p.color = layer[0]
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1.2))
		curve.add_point(Vector2(1, 0.1))
		p.scale_amount_curve = curve
		add_child(p)
	fire_light = OmniLight3D.new()
	fire_light.position = FIRE_POS + Vector3(0, 0.8, 0)
	fire_light.light_color = Color(1.0, 0.55, 0.22)
	fire_light.omni_range = 7.0
	add_child(fire_light)
	var crackle := AudioStreamPlayer3D.new()
	crackle.stream = Audio.looped("fire")
	crackle.position = FIRE_POS
	crackle.unit_size = 2.5
	crackle.max_distance = 18.0
	crackle.autoplay = true
	add_child(crackle)

func _truck(pos: Vector3, yaw: float) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation.y = yaw
	add_child(t)
	var paint := Build.mat("rustpaint", Color.WHITE, false)
	var dark := Build.mat("metal", Color(0.45, 0.45, 0.5), false)
	var glass := Build.mat("", Color(0.16, 0.24, 0.31))
	Build.box(t, Vector3(0, 0.72, 0), Vector3(2.0, 0.34, 4.6), dark, true)
	Build.box(t, Vector3(0, 1.08, -1.65), Vector3(1.96, 0.5, 1.3), paint, true)
	Build.box(t, Vector3(0, 1.12, -0.35), Vector3(2.05, 0.6, 1.4), paint, true)
	Build.box(t, Vector3(0, 1.72, -0.25), Vector3(1.8, 0.62, 1.12), glass, true)
	Build.box(t, Vector3(0, 2.08, -0.22), Vector3(1.98, 0.14, 1.3), paint)
	for x in [-0.93, 0.93]:
		for z in [-0.84, 0.36]:
			Build.box(t, Vector3(x, 1.72, z), Vector3(0.11, 0.66, 0.11), paint)
		Build.box(t, Vector3(x, 1.14, 1.35), Vector3(0.12, 0.55, 1.95), paint, true)
		for z in [-1.55, 1.45]:
			Build.cylinder(t, Vector3(x * 1.08, 0.46, z), 0.46, 0.34, Build.mat("", Color(0.11, 0.1, 0.11)), Vector3(0, 0, PI * 0.5))
			Build.cylinder(t, Vector3(x * 1.1, 0.46, z), 0.2, 0.36, Build.mat("rustpaint", Color(0.7, 0.6, 0.55), false), Vector3(0, 0, PI * 0.5))
		Build.box(t, Vector3(x * 0.68, 1.12, -2.31), Vector3(0.3, 0.2, 0.05), Build.mat("", Color(0.9, 0.86, 0.66)))
		Build.box(t, Vector3(x * 0.9, 1.1, 2.34), Vector3(0.16, 0.28, 0.05), Build.mat("", Color(0.6, 0.13, 0.12)))
	Build.box(t, Vector3(0, 1.14, 2.3), Vector3(1.9, 0.55, 0.12), paint, true)
	Build.box(t, Vector3(0, 0.78, -2.36), Vector3(2.1, 0.2, 0.14), dark)
	Build.box(t, Vector3(0, 1.08, -2.31), Vector3(0.9, 0.34, 0.05), dark)

func _crate(id: int, pos: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	add_child(n)
	var m := Build.mat("crate", Color.WHITE, false)
	m.uv1_scale = Vector3.ONE / 0.8
	m.uv1_offset = Vector3(0.5, 0.5, 0.5)
	Build.box(n, Vector3(0, 0.32, 0), Vector3(0.8, 0.64, 0.8), m, true)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.64, -0.4)
	n.add_child(lid)
	Build.box(lid, Vector3(0, 0.08, 0.4), Vector3(0.82, 0.16, 0.82), m)
	var use := _usable(pos + Vector3(0, 0.6, 0), "Search crate", Callable())
	use.action = func(_p): open_crate(id, true)
	crates[id] = {"lid": lid, "use": use}

func open_crate(id: int, announce: bool) -> void:
	var c: Dictionary = crates[id]
	var use: Interactable = c["use"]
	if not use.enabled:
		return
	use.enabled = false
	if announce:
		Audio.play("crate")
		create_tween().tween_property(c["lid"], "rotation:x", -1.9, 0.35)
		crate_opened.emit(id)
	else:
		c["lid"].rotation.x = -1.9

## Fold motionless meshes that share a material into one draw call each.
## Moving parts (door, crate lids, cans) and object-mapped materials stay separate.
func _merge_static() -> void:
	var moving: Array = [door]
	for c in crates.values():
		moving.append(c["lid"])
	var groups := {}
	var stack: Array = [[self, Transform3D()]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		for child in entry[0].get_children():
			if child in moving or child is CanTarget or not child is Node3D:
				continue
			var xf: Transform3D = entry[1] * child.transform
			stack.append([child, xf])
			if child is MeshInstance3D and child.mesh is PrimitiveMesh:
				var m := child.mesh.material as StandardMaterial3D
				if m == null or (m.uv1_triplanar and not m.uv1_world_triplanar):
					continue
				if not groups.has(m):
					groups[m] = SurfaceTool.new()
				groups[m].append_from(child.mesh, 0, xf)
				child.mesh = null
	for m in groups:
		var mesh: ArrayMesh = groups[m].commit()
		mesh.surface_set_material(0, m)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		add_child(mi)

func reset() -> void:
	for c in crates.values():
		c["use"].enabled = true
		c["lid"].rotation.x = 0.0

func _range() -> void:
	var wood := Build.mat("planks", Color(0.8, 0.72, 0.62))
	var origin := Vector3(-8.5, 0, -1.0)
	for z in [-2.4, -0.8, 0.8, 2.4]:
		Build.box(self, origin + Vector3(0, 0.55, z), Vector3(0.16, 1.1, 0.16), wood, true)
	Build.box(self, origin + Vector3(0, 1.06, 0), Vector3(0.22, 0.1, 5.0), wood, true)
	Build.box(self, origin + Vector3(0, 0.6, 0), Vector3(0.08, 0.1, 4.9), wood)
	for i in 5:
		var can := CanTarget.new()
		can.position = origin + Vector3(0, 1.11, -1.8 + i * 0.9)
		add_child(can)
		can.knocked.connect(func(): can_hit.emit())

func _props() -> void:
	var wood := Build.mat("planks", Color(0.75, 0.66, 0.56))
	# woodpile, well and signpost
	for row in 3:
		for i in 6 - row:
			Build.cylinder(self, Vector3(-4.3 + 0.0, 0.14 + row * 0.24, -11.4 + i * 0.27 + row * 0.13), 0.13, 0.9, Build.mat("logwall", Color.WHITE, false), Vector3(0, 0, PI * 0.5))
	var w := Vector3(-6.5, 0, 6.0)
	for i in 10:
		var a := TAU * i / 10.0
		Build.box(self, w + Vector3(cos(a) * 0.7, 0.35, sin(a) * 0.7), Vector3(0.24, 0.7, 0.46), Build.mat("stone"), true, Vector3(0, -a, 0))
	Build.cylinder(self, w + Vector3(0, 0.52, 0), 0.58, 0.05, Build.mat("", Color(0.14, 0.27, 0.36)))
	for x in [-0.75, 0.75]:
		Build.box(self, w + Vector3(x, 1.1, 0), Vector3(0.12, 2.2, 0.12), wood)
	for s in [-1.0, 1.0]:
		Build.box(self, w + Vector3(0, 2.25, s * 0.3), Vector3(2.0, 0.08, 0.75), Build.mat("shingles"), false, Vector3(s * 0.55, 0, 0))
	var sp := Vector3(12.0, 0, 6.0)
	Build.box(self, sp + Vector3(0, 0.9, 0), Vector3(0.14, 1.8, 0.14), wood, true)
	Build.box(self, sp + Vector3(0, 1.62, 0), Vector3(1.5, 0.45, 0.08), wood)
	var label := Label3D.new()
	label.text = Lang.t("RELAY 9  →")
	label.font_size = 64
	label.pixel_size = 0.004
	label.position = sp + Vector3(0, 1.62, 0.05)
	label.modulate = Color(0.16, 0.1, 0.08)
	label.outline_size = 0
	add_child(label)

## What the camp offers: a fire to cook on, clean water and somewhere to store things.
func _services() -> void:
	_usable(FIRE_POS + Vector3(0, 0.6, 0.7), "Cook raw meat", func(_p): Game.main.cook())
	_usable(Vector3(-6.5, 0.8, 6.0), "Drink and fill canteens", func(_p): Game.main.drink())
	var at := Vector3(2.7, 0, -7.0)
	Build.box(self, at + Vector3(0, 0.32, 0), Vector3(0.7, 0.64, 1.1), Build.mat("planks", Color(0.7, 0.5, 0.36)), true)
	Build.box(self, at + Vector3(0, 0.68, 0), Vector3(0.74, 0.1, 1.14), Build.mat("metal", Color(1.2, 1.0, 0.6)))
	_usable(at + Vector3(-0.4, 0.7, 0), "Open shared storage", func(_p): Game.main.open_storage())

func _process(delta: float) -> void:
	time += delta
	fire_light.light_energy = 1.7 + sin(time * 11.0) * 0.18 + sin(time * 23.0) * 0.12
