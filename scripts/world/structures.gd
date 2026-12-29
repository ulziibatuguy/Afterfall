class_name Structures
extends Node3D
## The handcrafted places: the village, the ruined city, the fort and the rest,
## plus the lone houses scattered through the woods.

var sites := {}  # id -> Node3D
var armory_door: Node3D
var check := 0.0

static func _box(p: Node3D, at: Vector3, size: Vector3, tex: String, solid := true, rot := Vector3.ZERO, tint := Color.WHITE) -> MeshInstance3D:
	return Build.box(p, at, size, Build.mat(tex, tint), solid, rot)

static func usable(parent: Node3D, at: Vector3, prompt: String, action: Callable, reach := 2.3) -> Interactable:
	var i := Interactable.new()
	i.position = at
	i.prompt = prompt
	i.action = action
	i.reach = reach
	parent.add_child(i)
	return i

## A loot chest that stays empty once opened.
static func chest(parent: Node3D, at: Vector3, yaw: float, id: String, tier: int) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	parent.add_child(root)
	Build.box(root, Vector3(0, 0.26, 0), Vector3(0.9, 0.52, 0.6), Build.mat("crate", Color.WHITE, false), true)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.52, -0.3)
	root.add_child(lid)
	Build.box(lid, Vector3(0, 0.08, 0.3), Vector3(0.96, 0.16, 0.66), Build.mat("planks", Color(0.75, 0.62, 0.5), false))
	Build.box(lid, Vector3(0, 0.08, 0.64), Vector3(0.14, 0.16, 0.04), Build.mat("metal", Color(1.6, 1.3, 0.6)))
	var opened: bool = id in Game.main.story.flags["opened"]
	if opened:
		lid.rotation.x = -1.9
		return
	var glint := Fx.glow(Color(1.0, 0.8, 0.35, 0.3), 1.3)
	glint.position.y = 0.6
	root.add_child(glint)
	var use := usable(root, Vector3(0, 0.6, 0.2), "Open chest", Callable())
	use.action = func(_p):
		use.enabled = false
		glint.queue_free()
		lid.create_tween().tween_property(lid, "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK)
		Audio.play("crate")
		Game.main.open_chest(id, tier)

static func lantern(p: Node3D, at: Vector3, lit := false) -> void:
	_box(p, at + Vector3(0, 1.3, 0), Vector3(0.12, 2.6, 0.12), "planks", true, Vector3.ZERO, Color(0.6, 0.5, 0.45))
	var m := Fx.flat(Color(1.0, 0.72, 0.3))
	Build.box(p, at + Vector3(0, 2.7, 0), Vector3(0.24, 0.3, 0.24), m)
	var g := Fx.glow(Color(1.0, 0.65, 0.25, 0.55), 1.8)
	g.position = at + Vector3(0, 2.7, 0)
	p.add_child(g)
	if lit:
		var l := OmniLight3D.new()
		l.position = at + Vector3(0, 2.6, 0)
		l.light_color = Color(1.0, 0.7, 0.4)
		l.light_energy = 1.4
		l.omni_range = 9.0
		p.add_child(l)

## A small house. turn is quarter turns; the door faces local +z.
static func house(parent: Node3D, at: Vector3, turn: int, style: int, ruined: bool, id: String, tier: int) -> Node3D:
	var h := Node3D.new()
	h.position = at
	h.rotation.y = turn * PI * 0.5
	parent.add_child(h)
	var wall: String = ["brick", "plaster", "logwall"][style % 3]
	var roof: String = ["shingles", "rustpaint", "shingles"][style % 3]
	var tall := 2.8
	_box(h, Vector3(0, 0.03, 0), Vector3(6.0, 0.06, 5.0), "planks", false)
	_box(h, Vector3(0, tall / 2, -2.4), Vector3(6.0, tall, 0.25), wall)
	_box(h, Vector3(-2.9, tall / 2, 0), Vector3(0.25, tall, 4.8), wall)
	if ruined:
		_box(h, Vector3(2.9, 0.6, 0.9), Vector3(0.25, 1.2, 3.0), wall)
		_box(h, Vector3(2.9, tall / 2, -1.6), Vector3(0.25, tall, 1.6), wall)
	else:
		_box(h, Vector3(2.9, tall / 2, 0), Vector3(0.25, tall, 4.8), wall)
	_box(h, Vector3(-1.95, tall / 2, 2.4), Vector3(2.1, tall, 0.25), wall)
	_box(h, Vector3(1.95, tall / 2, 2.4), Vector3(2.1, tall, 0.25), wall)
	_box(h, Vector3(0, tall - 0.25, 2.4), Vector3(1.8, 0.5, 0.25), wall)
	for x in [-1.95, 1.95]:  # windows
		Build.box(h, Vector3(x, 1.55, 2.5), Vector3(0.9, 0.8, 0.08), Build.mat("", Color(0.16, 0.18, 0.28)))
		_box(h, Vector3(x, 1.55, 2.55), Vector3(0.08, 0.8, 0.04), "planks", false)
		_box(h, Vector3(x, 1.08, 2.56), Vector3(1.1, 0.1, 0.14), "planks", false)
	for i in (3 if ruined else 6):
		_box(h, Vector3(0, tall + 0.1 + i * 0.24, -2.4), Vector3(5.6 - i * 0.95, 0.24, 0.24), wall, false)
		if not ruined:
			_box(h, Vector3(0, tall + 0.1 + i * 0.24, 2.4), Vector3(5.6 - i * 0.95, 0.24, 0.24), wall, false)
	var sides: Array = [-1.0] if ruined else [-1.0, 1.0]
	for s in sides:
		_box(h, Vector3(s * 1.6, tall + 0.68, 0), Vector3(3.6, 0.14, 5.6), roof, true, Vector3(0, 0, -s * 0.46))
	_box(h, Vector3(1.6, 0.5, -1.7), Vector3(1.4, 0.08, 0.8), "planks")
	for dx in [-0.6, 0.6]:
		_box(h, Vector3(1.6 + dx, 0.24, -1.7), Vector3(0.1, 0.48, 0.7), "planks", false)
	_box(h, Vector3(-1.9, 0.3, -1.3), Vector3(1.3, 0.34, 2.0), "planks")
	Build.box(h, Vector3(-1.9, 0.52, -1.2), Vector3(1.2, 0.14, 1.8), Build.mat("cloth"))
	if ruined:
		for i in 6:
			_box(h, Vector3(2.4 + (i % 3) * 0.5, 0.15 + (i % 2) * 0.2, -0.2 + i * 0.35), Vector3(0.5, 0.3, 0.45), wall, false, Vector3(0.2 * i, 0.5 * i, 0.1))
	Build.merge(h)
	chest(h, Vector3(0.2, 0, -1.85), 0.0, id, tier)
	return h

static func car(p: Node3D, at: Vector3, yaw: float, tint: Color) -> void:
	var c := Node3D.new()
	c.position = at
	c.rotation.y = yaw
	p.add_child(c)
	_box(c, Vector3(0, 0.62, 0), Vector3(1.8, 0.55, 4.0), "rustpaint", true, Vector3.ZERO, tint)
	_box(c, Vector3(0, 1.12, -0.3), Vector3(1.66, 0.5, 2.0), "rustpaint", true, Vector3.ZERO, tint)
	Build.box(c, Vector3(0, 1.14, -0.3), Vector3(1.7, 0.34, 1.7), Build.mat("", Color(0.14, 0.17, 0.26)))
	for x in [-0.9, 0.9]:
		for z in [-1.35, 1.35]:
			Build.cylinder(c, Vector3(x, 0.36, z), 0.36, 0.24, Build.mat("", Color(0.09, 0.08, 0.1)), Vector3(0, 0, PI * 0.5))
	Build.merge(c)

static func barrel_fire(p: Node3D, at: Vector3) -> void:
	Build.cylinder(p, at + Vector3(0, 0.45, 0), 0.34, 0.9, Build.mat("rustpaint", Color(0.7, 0.5, 0.4)))
	var fire := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * 0.09
	mesh.material = Fx.flat(Color(1.0, 0.55, 0.15, 0.9), true)
	fire.mesh = mesh
	fire.amount = 14
	fire.lifetime = 0.7
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.2
	fire.direction = Vector3.UP
	fire.spread = 12.0
	fire.gravity = Vector3(0, 1.6, 0)
	fire.initial_velocity_min = 0.3
	fire.initial_velocity_max = 0.9
	fire.position = at + Vector3(0, 0.95, 0)
	p.add_child(fire)
	var g := Fx.glow(Color(1.0, 0.5, 0.15, 0.7), 2.4)
	g.position = at + Vector3(0, 1.2, 0)
	p.add_child(g)
	var l := OmniLight3D.new()
	l.position = at + Vector3(0, 1.7, 0)
	l.light_color = Color(1.0, 0.6, 0.3)
	l.light_energy = 1.6
	l.omni_range = 9.0
	p.add_child(l)

func build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	sites.clear()
	var gen: WorldGen = Game.main.gen
	for id in ["village", "city", "fort", "gate", "truck", "tower", "hunters", "shrine", "grave"]:
		var root := Node3D.new()
		root.position = gen.site(id)
		add_child(root)
		sites[id] = root
		call("_" + id, root)
		Build.merge(root)

func _process(delta: float) -> void:
	check -= delta
	if check > 0.0 or Game.player == null:
		return
	check = 0.5
	var eye := Game.rig.camera.global_position
	for id in sites:
		var s: Node3D = sites[id]
		var near: bool = Vector2(s.position.x - eye.x, s.position.z - eye.z).length() < WorldGen.SITES[id][2] + 100.0
		s.visible = near

func _village(r: Node3D) -> void:
	for h in [[-12.0, -20.0, 1, 0], [12.5, -19.0, 3, 1], [-13.0, -3.0, 1, 2], [13.5, 2.0, 3, 0], [-12.0, 15.0, 1, 1], [12.0, 19.0, 3, 2]]:
		house(r, Vector3(h[0], 0, h[1]), h[2], h[3], false, "village_%d_%d" % [int(h[0]), int(h[1])], 0)
	# Bram's stall
	var s := Vector3(-6.2, 0, 4.0)
	_box(r, s + Vector3(0, 0.5, 0), Vector3(0.7, 1.0, 2.6), "planks")
	for dz in [-1.35, 1.35]:
		_box(r, s + Vector3(-0.7, 1.2, dz), Vector3(0.1, 2.4, 0.1), "planks")
		_box(r, s + Vector3(0.4, 1.1, dz), Vector3(0.1, 2.2, 0.1), "planks")
	_box(r, s + Vector3(-0.1, 2.42, 0), Vector3(1.8, 0.08, 3.1), "cloth", false, Vector3(0, 0, -0.18))
	for i in 5:
		_box(r, s + Vector3(0, 1.12, -1.0 + i * 0.5), Vector3(0.3, 0.24, 0.3), "crate", false, Vector3(0, i, 0))
	r.add_child(Npc.make("bram", s + Vector3(-0.9, 0, 0)))
	# Sena's clinic tent
	var t := Vector3(7.0, 0, -8.0)
	for side in [-1.0, 1.0]:
		Build.box(r, t + Vector3(0, 1.45, side * 1.1), Vector3(3.4, 0.08, 2.5), Build.mat("cloth", Color(1.6, 1.75, 1.7)), false, Vector3(side * 0.62, 0, 0))
	for x in [-1.6, 1.6]:
		_box(r, t + Vector3(x, 1.1, 0), Vector3(0.1, 2.2, 0.1), "planks", false)
	Build.box(r, t + Vector3(-1.75, 1.7, 0), Vector3(0.05, 0.6, 0.18), Build.mat("", Color(0.2, 0.65, 0.4)))
	Build.box(r, t + Vector3(-1.75, 1.7, 0), Vector3(0.05, 0.18, 0.6), Build.mat("", Color(0.2, 0.65, 0.4)))
	_box(r, t + Vector3(0.4, 0.4, 0), Vector3(2.0, 0.4, 0.9), "planks")
	r.add_child(Npc.make("sena", t + Vector3(-1.2, 0, 1.0)))
	# antenna mast
	var a := Vector3(7.5, 0, 9.0)
	for i in 8:
		var w := 0.9 - i * 0.09
		for x in [-w, w]:
			for z in [-w, w]:
				_box(r, a + Vector3(x, i * 1.1 + 0.55, z), Vector3(0.09, 1.15, 0.09), "metal", i == 0)
		_box(r, a + Vector3(0, i * 1.1 + 1.1, w), Vector3(w * 2, 0.06, 0.06), "metal", false)
		_box(r, a + Vector3(0, i * 1.1 + 1.1, -w), Vector3(w * 2, 0.06, 0.06), "metal", false)
	_box(r, a + Vector3(-1.4, 0.6, 0), Vector3(0.6, 1.2, 0.9), "rustpaint")
	usable(r, a + Vector3(-1.8, 1.0, 0), "Repair antenna", func(_p): Game.main.use_thing("antenna"))
	# services
	var w := Vector3(6.6, 0, 1.5)
	for i in 8:
		var an := TAU * i / 8.0
		_box(r, w + Vector3(cos(an) * 0.65, 0.35, sin(an) * 0.65), Vector3(0.26, 0.7, 0.52), "stone", true, Vector3(0, -an, 0))
	Build.cylinder(r, w + Vector3(0, 0.5, 0), 0.55, 0.05, Build.mat("", Color(0.14, 0.3, 0.42)))
	usable(r, w + Vector3(0, 0.8, 0), "Drink and fill canteens", func(_p): Game.main.drink())
	var st := Vector3(-6.2, 0, 8.4)
	_box(r, st + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 1.6), "crate")
	usable(r, st + Vector3(0.4, 0.8, 0), "Open shared storage", func(_p): Game.main.open_storage())
	var f := Vector3(-6.4, 0, -9.0)
	barrel_fire(r, f)
	usable(r, f + Vector3(0, 0.9, 0), "Cook raw meat", func(_p): Game.main.cook())
	for z in [-26.0, -11.0, 7.0, 26.0]:
		lantern(r, Vector3(-4.6, 0, z), z == 7.0 or z == -11.0)
		lantern(r, Vector3(4.6, 0, z + 2.0))
	for side in [-1.0, 1.0]:
		for i in 7:
			_box(r, Vector3(side * (5.5 + i * 2.2), 0.5, -27.0), Vector3(2.0, 0.12, 0.1), "planks")
			_box(r, Vector3(side * (4.6 + i * 2.2), 0.45, -27.0), Vector3(0.14, 0.9, 0.14), "planks")

func _city(r: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	for x in [-30.0, -13.0, 13.0, 30.0]:
		for row in 7:
			var z := -45.0 + row * 15.0
			if x > 0.0 and absf(z) < 16.0:
				continue  # the raiders' plaza
			var wide := Vector3(rng.randf_range(8.0, 10.5), 0, rng.randf_range(9.0, 12.0))
			var ruined := rng.randf() < 0.28
			var tall := rng.randf_range(2.0, 3.5) if ruined else 3.0 * rng.randi_range(2, 5)
			var tex: String = ["facade", "facade_b", "brick", "facade"][rng.randi() % 4]
			var mat := Build.mat(tex)
			if tex.begins_with("facade"):
				mat = Build.mat(tex, Color(0.99, 0.99, 1.0))
				mat.uv1_scale = Vector3.ONE / 3.0
			var at := Vector3(x + (4.0 if absf(x) > 20.0 else 0.0) * signf(x), 0, z)
			Build.box(r, at + Vector3(0, tall / 2, 0), Vector3(wide.x, tall, wide.z), mat, true)
			_box(r, at + Vector3(0, tall + 0.12, 0), Vector3(wide.x + 0.4, 0.3, wide.z + 0.4), "concrete", false)
			_box(r, at + Vector3(0, 0.2, 0), Vector3(wide.x + 0.5, 0.4, wide.z + 0.5), "concrete", false)
			if ruined:
				for i in 7:
					var off := Vector3(rng.randf_range(-wide.x, wide.x) * 0.4, tall, rng.randf_range(-wide.z, wide.z) * 0.4)
					Build.box(r, at + off + Vector3(0, rng.randf_range(0.1, 0.9), 0), Vector3(rng.randf_range(0.5, 2.0), rng.randf_range(0.6, 2.4), 0.35), mat, false, Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * 3.0, rng.randf_range(-0.4, 0.4)))
				for i in 8:
					var side := -signf(x)
					_box(r, at + Vector3(side * (wide.x / 2 + rng.randf_range(0.2, 2.0)), 0.2, rng.randf_range(-4, 4)), Vector3(rng.randf_range(0.4, 1.3), rng.randf_range(0.25, 0.6), rng.randf_range(0.4, 1.3)), "concrete", i < 3, Vector3(rng.randf() * 0.5, rng.randf() * 3.0, rng.randf() * 0.5))
			elif rng.randf() < 0.45:
				chest(r, at + Vector3(-signf(x) * (wide.x / 2 + 0.8), 0, rng.randf_range(-3, 3)), -signf(x) * PI * 0.5, "city_%d_%d" % [int(x), row], 3)
	var gen: WorldGen = Game.main.gen
	for i in 7:
		var z := rng.randf_range(-50.0, 50.0)
		var x := gen.road_x(r.position.z + z) - r.position.x + rng.randf_range(-2.2, 2.2)
		car(r, Vector3(x, 0, z), rng.randf_range(-0.5, 0.5), [Color(1, 1, 1), Color(1.4, 0.7, 0.6), Color(0.7, 0.8, 1.3), Color(1.5, 1.3, 0.6)][i % 4])
	barrel_fire(r, Vector3(14.0, 0, 7.0))
	barrel_fire(r, Vector3(20.0, 0, -8.0))
	for i in 6:
		_box(r, Vector3(9.0 + (i % 2) * 0.2, 0.45, -12.0 + i * 1.3), Vector3(0.8, 0.9, 1.2), "crate", true, Vector3(0, i * 0.3, 0))
	chest(r, Vector3(21.0, 0, 2.0), -PI * 0.5, "city_camp", 4)
	chest(r, Vector3(20.0, 0, 10.0), -PI * 0.5, "city_camp2", 3)
	for z in [-36.0, -6.0, 24.0, 48.0]:
		lantern(r, Vector3(-6.0, 0, z), z == -6.0)

func _fort(r: Node3D) -> void:
	var half := 23.0
	for s in [-1.0, 1.0]:
		_box(r, Vector3(0, 2.0, s * half), Vector3(half * 2 + 1.0, 4.0, 1.0), "concrete")
		_box(r, Vector3(half, 2.0, s * 13.5), Vector3(1.0, 4.0, 19.0), "concrete")
	_box(r, Vector3(-half, 2.0, 0), Vector3(1.0, 4.0, half * 2), "concrete")
	_box(r, Vector3(half, 4.3, 0), Vector3(1.0, 0.7, 8.0), "metal", false)
	for x in [-half, half]:
		for z in [-half, half]:
			_box(r, Vector3(x, 3.2, z), Vector3(4.0, 6.4, 4.0), "concrete")
			_box(r, Vector3(x, 6.7, z), Vector3(4.8, 0.5, 4.8), "metal", false)
	# armory on the west side
	var a := Vector3(-15.0, 0, 0)
	_box(r, a + Vector3(-4.0, 1.7, 0), Vector3(0.5, 3.4, 9.0), "brick")
	for s in [-1.0, 1.0]:
		_box(r, a + Vector3(0, 1.7, s * 4.5), Vector3(8.5, 3.4, 0.5), "brick")
		_box(r, a + Vector3(4.0, 1.7, s * 3.0), Vector3(0.5, 3.4, 3.0), "brick")
	_box(r, a + Vector3(4.0, 3.1, 0), Vector3(0.5, 0.6, 3.0), "brick", false)
	_box(r, a + Vector3(0, 3.55, 0), Vector3(9.0, 0.3, 9.6), "metal")
	armory_door = Node3D.new()
	armory_door.position = a + Vector3(4.0, 0, 0)
	r.add_child(armory_door)
	_box(armory_door, Vector3(0, 1.4, 0), Vector3(0.3, 2.8, 3.0), "rustpaint")
	usable(r, a + Vector3(4.6, 1.2, 0), "Armory door", func(_p): Game.main.use_thing("armory"))
	_box(r, a + Vector3(-3.3, 0.9, -2.0), Vector3(0.7, 1.8, 1.4), "metal")
	Build.box(r, a + Vector3(-2.9, 1.4, -2.0), Vector3(0.06, 0.5, 0.9), Fx.flat(Color(0.3, 1.0, 0.6)))
	usable(r, a + Vector3(-2.5, 1.2, -2.0), "Ilse's record", func(_p): Game.main.use_thing("record"))
	chest(r, a + Vector3(-3.0, 0, 1.8), PI * 0.5, "fort_armory", 4)
	chest(r, a + Vector3(-0.5, 0, 3.6), PI, "fort_armory2", 3)
	if "armory" in Game.main.story.flags["cleared"]:
		open_armory()
	var i := 0
	for g in [Vector3(10, 0, -15), Vector3(10, 0, 15), Vector3(-6, 0, -16)]:
		_box(r, g + Vector3(0, 0.8, 0), Vector3(1.8, 1.6, 1.2), "rustpaint")
		_box(r, g + Vector3(0, 1.75, 0), Vector3(0.3, 0.3, 0.3), "metal", false)
		var lamp := Fx.glow(Color(1.0, 0.2, 0.15, 0.8), 1.0)
		lamp.position = g + Vector3(0, 2.1, 0)
		r.add_child(lamp)
		var gid := i
		if gid in Game.main.story.flags["gens"]:
			lamp.mesh.material.albedo_color = Color(0.2, 1.0, 0.4, 0.8)
		usable(r, g + Vector3(0, 1.0, 0.9 * (1.0 if g.z < 0 else -1.0)), "Start generator", func(_p):
			if Game.main.start_generator(gid):
				lamp.mesh.material.albedo_color = Color(0.2, 1.0, 0.4, 0.8))
		i += 1
	for p in [Vector3(4, 0, -9), Vector3(5, 0, 10), Vector3(-8, 0, 9), Vector3(14, 0, 4)]:
		_box(r, p + Vector3(0, 0.6, 0), Vector3(2.4, 1.2, 1.0), "concrete")
	lantern(r, Vector3(24.5, 0, -6), true)
	lantern(r, Vector3(24.5, 0, 6))

func open_armory() -> void:
	if armory_door and armory_door.position.y < 1.0:
		armory_door.create_tween().tween_property(armory_door, "position:y", 3.2, 1.2)

func _gate(r: Node3D) -> void:
	for i in 12:
		var a := TAU * i / 12.0 + 0.26
		var tall := 2.0 + float((i * 7) % 5)
		_box(r, Vector3(cos(a) * 9.0, tall / 2, sin(a) * 9.0), Vector3(1.1, tall, 1.1), "dwall", true, Vector3(0, -a, 0))
		_box(r, Vector3(cos(a) * 9.0, tall + 0.15, sin(a) * 9.0), Vector3(1.4, 0.3, 1.4), "stone", false, Vector3(0, -a, 0))
	for x in [-2.6, 2.6]:
		_box(r, Vector3(x, 3.0, 3.0), Vector3(1.8, 6.0, 1.8), "bonewall")
	_box(r, Vector3(0, 6.4, 3.0), Vector3(7.8, 1.0, 2.0), "bonewall", false)
	Build.box(r, Vector3(0, 0.03, 2.2), Vector3(3.4, 0.08, 4.0), Build.mat("", Color(0.03, 0.01, 0.05)))
	for i in 4:
		_box(r, Vector3(0, 0.12 - i * 0.02, 0.2 + i * 0.6), Vector3(3.4 - i * 0.2, 0.06, 0.4), "dfloor", false)
	var veil := Fx.glow(Color(0.65, 0.2, 0.9, 0.65), 5.5)
	veil.position = Vector3(0, 2.2, 3.4)
	r.add_child(veil)
	usable(r, Vector3(0, 1.0, 2.0), "Enter the Undercroft", func(_p): Game.main.enter_dungeon(), 3.0)
	for x in [-5.0, 5.0]:
		barrel_fire(r, Vector3(x, 0, -3.0))

func _record(r: Node3D, at: Vector3, id: String, prompt: String) -> void:
	if id in Game.main.story.flags["records"]:
		return
	var glint := Fx.glow(Color(1.0, 0.8, 0.3, 0.8), 1.2)
	glint.position = at
	r.add_child(glint)
	var spr := Sprite3D.new()
	spr.texture = Items.icon("radio_log" if id.begins_with("log") else "diary_page")
	spr.pixel_size = 0.01
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = false
	spr.position = at
	r.add_child(spr)
	var use := usable(r, at, prompt, Callable())
	use.action = func(_p):
		use.enabled = false
		spr.queue_free()
		glint.queue_free()
		Game.main.take_record(id)

func _truck(r: Node3D) -> void:
	car(r, Vector3(0, 0, 0), 0.9, Color(0.8, 1.1, 0.8))
	_record(r, Vector3(2.0, 0.9, 0.5), "log_truck", "Take the relay log")
	chest(r, Vector3(-2.5, 0, -1.5), 0.6, "truck", 1)

func _tower(r: Node3D) -> void:
	for x in [-1.6, 1.6]:
		for z in [-1.6, 1.6]:
			_box(r, Vector3(x, 3.5, z), Vector3(0.3, 7.0, 0.3), "planks")
	_box(r, Vector3(0, 7.0, 0), Vector3(4.6, 0.25, 4.6), "planks")
	for s in [-1.0, 1.0]:
		_box(r, Vector3(s * 2.2, 7.8, 0), Vector3(0.12, 1.2, 4.6), "planks", false)
		_box(r, Vector3(0, 7.8, s * 2.2), Vector3(4.6, 1.2, 0.12), "planks", false)
		_box(r, Vector3(0, 9.3, s * 1.3), Vector3(5.2, 0.14, 3.0), "shingles", false, Vector3(s * 0.5, 0, 0))
		_box(r, Vector3(s * 1.6, 3.0, 0), Vector3(0.15, 4.6, 0.15), "planks", false, Vector3(0.6, 0, 0))
	_record(r, Vector3(0, 0.9, 2.4), "log_tower", "Take the relay log")
	chest(r, Vector3(0, 0, 0), 0.0, "tower", 2)

func _hunters(r: Node3D) -> void:
	for s in [-1.0, 1.0]:
		Build.box(r, Vector3(-1.0 + s * 0.8, 0.9, -1.0), Vector3(0.08, 2.2, 3.0), Build.mat("cloth", Color(0.9, 1.3, 0.8)), false, Vector3(0, 0, s * 0.7))
	barrel_fire(r, Vector3(2.0, 0, 0.5))
	_record(r, Vector3(-1.0, 0.8, 1.0), "log_hunters", "Take the relay log")
	chest(r, Vector3(3.0, 0, -2.0), -0.6, "hunters", 2)
	for i in 3:
		_box(r, Vector3(0.5 + i * 0.6, 0.2, 2.4), Vector3(0.5, 0.4, 0.5), "crate")

func _shrine(r: Node3D) -> void:
	for i in 3:
		_box(r, Vector3(0, 0.15 + i * 0.3, -0.6), Vector3(4.0 - i, 0.3, 3.0 - i * 0.8), "stone")
	_box(r, Vector3(0, 2.2, -0.8), Vector3(0.8, 2.6, 0.5), "stone")
	_box(r, Vector3(0, 3.6, -0.8), Vector3(1.3, 0.3, 0.7), "stone", false)
	_record(r, Vector3(0, 1.3, 0.4), "page_shrine", "Read the torn page")
	chest(r, Vector3(2.6, 0, 1.0), -0.4, "shrine", 3)

func _grave(r: Node3D) -> void:
	for i in 7:
		var at := Vector3(-3.6 + i * 1.2, 0.45, -1.0 - (i % 2) * 0.8)
		_box(r, at, Vector3(0.6, 0.9, 0.18), "stone", true, Vector3(0, 0, (i % 3 - 1) * 0.1))
		Build.box(r, at + Vector3(0, -0.4, 0.8), Vector3(0.6, 0.12, 1.2), Build.mat("", Color(0.3, 0.22, 0.18)))
	_record(r, Vector3(0, 0.8, 1.2), "page_grave", "Read the torn page")
	chest(r, Vector3(-4.0, 0, 1.6), 0.5, "grave", 3)
