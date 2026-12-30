class_name Dungeon
extends Node3D
## The Undercroft: ten generated floors, each harder than the last.

const ORIGIN := Vector3(6000, 0, 6000)
const CELL := 2.0
const WALL := 3.0
const LAYERS := 10

# floor number -> {kinds}. The guardian holds the stair key.
const FLOORS := [
	{"tex": "dwall", "foes": {"hollow": 9}, "guard": "hollow"},
	{"tex": "dwall", "foes": {"hollow": 9, "spider": 4}, "guard": "bloater"},
	{"tex": "dwall", "foes": {"spider": 8, "hollow": 7, "bloater": 2}, "guard": "brute"},
	{"tex": "bonewall", "foes": {"hollow": 10, "spitter": 4, "bloater": 2}, "guard": "brute"},
	{"tex": "bonewall", "foes": {"spider": 10, "spitter": 3}, "guard": "broodmother"},
	{"tex": "bonewall", "foes": {"hollow": 9, "brute": 2, "spitter": 5, "bloater": 2}, "guard": "golem"},
	{"tex": "crystalwall", "foes": {"golem": 2, "wraith": 5, "spider": 8, "spitter": 3}, "guard": "golem"},
	{"tex": "crystalwall", "foes": {"golem": 3, "wraith": 7, "spitter": 5, "raider": 4}, "guard": "brute"},
	{"tex": "crystalwall", "foes": {"brute": 4, "golem": 2, "wraith": 7, "bloater": 3, "spitter": 4}, "guard": "golem"},
	{"tex": "choirwall", "foes": {"wraith": 4, "hollow": 4}, "guard": "choir"},
]
const AMBIENT := {"dwall": Color(0.42, 0.4, 0.55), "bonewall": Color(0.55, 0.44, 0.4), "crystalwall": Color(0.36, 0.48, 0.66), "choirwall": Color(0.55, 0.3, 0.58)}

var layer := 0
var size := 0
var cells := PackedByteArray()
var seen := PackedByteArray()
var rooms: Array[Rect2i] = []
var astar := AStarGrid2D.new()
var traps: Array = []  # [Vector3, spikes node, phase]
var clock := 0.0
var guardian: Creature
var open := false
var stairs: Interactable
var seal: Node3D
var rng := RandomNumberGenerator.new()

func ambient() -> Color:
	return AMBIENT[FLOORS[layer - 1]["tex"]]

func cell(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= size or y >= size:
		return 0
	return cells[y * size + x]

func world(c: Vector2i) -> Vector3:
	return ORIGIN + Vector3(c.x * CELL, 0, c.y * CELL)

func grid(p: Vector3) -> Vector2i:
	var l := (p - ORIGIN) / CELL
	return Vector2i(roundi(l.x), roundi(l.z))

func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := grid(from)
	var b := grid(to)
	var out := PackedVector3Array()
	if not astar.is_in_boundsv(a) or not astar.is_in_boundsv(b) or astar.is_point_solid(a) or astar.is_point_solid(b):
		return out
	for p in astar.get_id_path(a, b):
		out.append(world(p))
	return out

func clear() -> void:
	layer = 0
	traps.clear()
	rooms.clear()
	guardian = null
	stairs = null
	for c in get_children():
		remove_child(c)
		c.queue_free()

func entry() -> Vector3:
	return world(rooms[0].get_center()) + Vector3(0, 0, 1.0)

## Lays out rooms and corridors for one floor. The same seed always matches.
func plan(floor_number: int, world_seed: int) -> void:
	layer = floor_number
	rng.seed = hash([world_seed, floor_number, "undercroft"])
	size = 34 + floor_number
	cells = PackedByteArray()
	cells.resize(size * size)
	seen = PackedByteArray()
	seen.resize(size * size)
	rooms.clear()
	var want := 6 + floor_number / 2
	var tries := 0
	while rooms.size() < want and tries < 600:
		tries += 1
		var w := rng.randi_range(4, 7)
		var h := rng.randi_range(4, 7)
		if floor_number == LAYERS and rooms.size() == 1:
			w = 13
			h = 13
		elif floor_number == 5 and rooms.size() == 1:
			w = 10
			h = 10
		var r := Rect2i(rng.randi_range(2, size - w - 3), rng.randi_range(2, size - h - 3), w, h)
		var ok := true
		for o in rooms:
			if o.grow(2).intersects(r):
				ok = false
		if ok:
			rooms.append(r)
	for r in rooms:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				cells[y * size + x] = 1
	# join every room to the nearest one already joined, then add a couple of loops
	var joined := [0]
	while joined.size() < rooms.size():
		var best := Vector2i(-1, -1)
		var bd := 1.0e9
		for a in joined:
			for b in rooms.size():
				if not b in joined:
					var d := Vector2(rooms[a].get_center() - rooms[b].get_center()).length()
					if d < bd:
						bd = d
						best = Vector2i(a, b)
		_corridor(rooms[best.x].get_center(), rooms[best.y].get_center())
		joined.append(best.y)
	for i in 2:
		_corridor(rooms[rng.randi() % rooms.size()].get_center(), rooms[rng.randi() % rooms.size()].get_center())
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, size, size)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in size:
		for x in size:
			if cell(x, y) == 0:
				astar.set_point_solid(Vector2i(x, y))

func _corridor(a: Vector2i, b: Vector2i) -> void:
	var p := a
	var x_first := rng.randi() % 2 == 0
	while p != b:
		if (x_first and p.x != b.x) or p.y == b.y:
			p.x += signi(b.x - p.x)
		else:
			p.y += signi(b.y - p.y)
		for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var c: Vector2i = p + o
			if c.x > 0 and c.y > 0 and c.x < size - 1 and c.y < size - 1:
				cells[c.y * size + c.x] = 1

## Room farthest from the entrance along the corridors.
func far_room() -> int:
	var best := rooms.size() - 1
	var bd := 0
	var from := rooms[0].get_center()
	for i in range(1, rooms.size()):
		var d := astar.get_id_path(from, rooms[i].get_center()).size()
		if d > bd:
			bd = d
			best = i
	return best

func generate(floor_number: int, world_seed: int) -> void:
	clear()
	plan(floor_number, world_seed)
	open = false
	var theme: Dictionary = FLOORS[floor_number - 1]
	_geometry(theme["tex"])
	var boss_room := far_room()
	if floor_number in [5, LAYERS]:
		boss_room = 1
	var start := rooms[0].get_center()
	# way back up
	var up := world(start) + Vector3(0, 0, -2.0)
	_portal(up, Color(0.5, 0.75, 1.0))
	Structures.usable(self, up + Vector3(0, 1, 0), "Leave the Undercroft", func(_p): Game.main.leave_dungeon())
	var down := world(rooms[boss_room].get_center())
	seal = _portal(down, Color(1.0, 0.2, 0.3))
	if floor_number < LAYERS:
		stairs = Structures.usable(self, down + Vector3(0, 1, 0), "Stairs down (sealed)", Callable(), 2.6)
		stairs.action = func(_p): Game.main.descend()
	var colors := {"dwall": Color(1.0, 0.62, 0.28), "bonewall": Color(1.0, 0.5, 0.25), "crystalwall": Color(0.4, 0.8, 1.0), "choirwall": Color(1.0, 0.35, 0.85)}
	for i in rooms.size():
		var r := rooms[i]
		for corner in [r.position, r.end - Vector2i(1, 1)]:
			_torch(world(corner), colors[theme["tex"]], i % 2 == 0 or r.size.x > 8 or corner == r.position)
		if i > 0 and i != boss_room and rng.randf() < 0.45:
			var at := world(Vector2i(r.position.x + 1, r.end.y - 1))
			Structures.chest(self, at, 0.0, "d%d_%d_%d" % [world_seed, floor_number, i], clampi(1 + floor_number / 2, 1, 5))
		for k in rng.randi_range(1, 4):
			_prop(theme["tex"], world(Vector2i(rng.randi_range(r.position.x, r.end.x - 1), r.position.y)))
	Structures.chest(self, world(start) + Vector3(2.0, 0, -1.0), 0.0, "d%d_%d_start" % [world_seed, floor_number], clampi(1 + floor_number / 3, 1, 4))
	if floor_number == 7 and not "page_deep" in Game.main.story.flags["records"]:
		var at := world(rooms[2].get_center()) + Vector3(0, 0.8, 0)
		var note := Fx.glow(Color(1.0, 0.8, 0.3, 0.9), 1.2)
		note.position = at
		add_child(note)
		var use := Structures.usable(self, at, "Read the torn page", Callable())
		use.action = func(_p):
			use.enabled = false
			note.queue_free()
			Game.main.take_record("page_deep")
	if floor_number >= 3:
		for i in (floor_number - 1) * 3:
			var r := rooms[rng.randi_range(1, rooms.size() - 1)]
			_trap(world(Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1))), rng.randf() * 3.0)

## Monsters are only placed by the authority.
func populate(boss_down: bool) -> void:
	var theme: Dictionary = FLOORS[layer - 1]
	var boss_room := far_room()
	if layer in [5, LAYERS]:
		boss_room = 1
	var hp_scale := 1.0 + 0.17 * (layer - 1)
	var dmg_scale := 1.0 + 0.11 * (layer - 1)
	var spots := []
	for i in range(1, rooms.size()):
		spots.append(i)
	var n := 0
	for kind in theme["foes"]:
		for k in theme["foes"][kind]:
			var r := rooms[spots[n % spots.size()]]
			var at := world(Vector2i(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1)))
			var c: Creature = Game.main.spawner.spawn(kind, at)
			_toughen(c, hp_scale, dmg_scale)
			n += 1
	if boss_down and theme["guard"] in ["broodmother", "choir"]:
		unlock()
		return
	guardian = Game.main.spawner.spawn(theme["guard"], world(rooms[boss_room].get_center()) + Vector3(0, 0, 2.0))
	var elite: bool = not guardian.def.get("boss", false)
	_toughen(guardian, hp_scale * (3.0 if elite else 1.0), dmg_scale * (1.2 if elite else 1.0))
	if elite:
		guardian.mesh.scale *= 1.25
		var halo := Fx.glow(Color(1.0, 0.75, 0.2, 0.5), 2.6)
		halo.position.y = 1.0
		guardian.add_child(halo)
	guardian.died.connect(func(_c): unlock())

func _toughen(c: Creature, hp_scale: float, dmg_scale: float) -> void:
	c.max_hp *= hp_scale
	c.hp = c.max_hp
	c.damage_scale = dmg_scale

func unlock() -> void:
	if open:
		return
	open = true
	Net.send_unlock()
	if seal:
		seal.get_child(0).mesh.material.albedo_color = Color(0.3, 1.0, 0.55, 0.85)
	if stairs:
		stairs.prompt = Lang.t("Stairs down to floor %d") % (layer + 1)
		Game.say("The seal on the stairs breaks.")
		Audio.play("quest")

func _portal(at: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	root.position = at
	add_child(root)
	var g := Fx.glow(Color(color, 0.75), 3.6)
	g.position.y = 0.7
	root.add_child(g)
	Build.box(root, Vector3(0, 0.02, 0), Vector3(2.2, 0.05, 2.2), Build.mat("", Color(0.02, 0.01, 0.04)))
	for s in [-1.0, 1.0]:
		Build.box(root, Vector3(s * 1.2, 0.2, 0), Vector3(0.2, 0.4, 2.4), Fx.flat(color))
		Build.box(root, Vector3(0, 0.2, s * 1.2), Vector3(2.4, 0.4, 0.2), Fx.flat(color))
	return root

func _torch(at: Vector3, color: Color, lit: bool) -> void:
	Build.box(self, at + Vector3(0, 0.8, 0), Vector3(0.14, 1.6, 0.14), Build.mat("planks", Color(0.5, 0.4, 0.35)))
	var g := Fx.glow(Color(color, 0.85), 1.7)
	g.position = at + Vector3(0, 1.8, 0)
	add_child(g)
	Build.box(self, at + Vector3(0, 1.72, 0), Vector3(0.16, 0.22, 0.16), Fx.flat(color.lightened(0.4)))
	if lit:
		var l := OmniLight3D.new()
		l.position = at + Vector3(0, 2.2, 0)
		l.light_color = color
		l.light_energy = 2.2
		l.omni_range = 10.0
		add_child(l)

func _prop(theme: String, at: Vector3) -> void:
	at.x += rng.randf_range(-0.4, 0.4)
	at.z -= 0.4
	match theme:
		"crystalwall":
			for i in 3:
				var h := rng.randf_range(0.4, 1.3)
				Build.box(self, at + Vector3(i * 0.22 - 0.2, h / 2, 0), Vector3(0.16, h, 0.16), Fx.flat([Color(0.4, 0.9, 1.0), Color(0.65, 0.55, 1.0), Color(0.45, 0.65, 1.0)][i]), false, Vector3(rng.randf_range(-0.3, 0.3), i, rng.randf_range(-0.3, 0.3)))
			var g := Fx.glow(Color(0.4, 0.7, 1.0, 0.4), 2.0)
			g.position = at + Vector3(0, 0.6, 0)
			add_child(g)
		"bonewall", "choirwall":
			for i in 5:
				Build.box(self, at + Vector3(rng.randf_range(-0.6, 0.6), 0.08, rng.randf_range(0, 0.7)), Vector3(rng.randf_range(0.3, 0.6), 0.08, 0.09), Build.mat("", Color(0.8, 0.76, 0.66)), false, Vector3(0, rng.randf() * 3.0, 0))
			Build.box(self, at + Vector3(0.1, 0.2, 0.2), Vector3(0.28, 0.26, 0.28), Build.mat("", Color(0.82, 0.78, 0.68)))
		_:
			Build.box(self, at + Vector3(0, 0.35, 0), Vector3(0.7, 0.7, 0.7), Build.mat("crate", Color(0.7, 0.66, 0.7)), false, Vector3(0, rng.randf(), 0))

func _trap(at: Vector3, phase: float) -> void:
	Build.box(self, at + Vector3(0, 0.015, 0), Vector3(1.5, 0.03, 1.5), Build.mat("metal", Color(0.6, 0.45, 0.45)))
	var spikes := Node3D.new()
	spikes.position = at + Vector3(0, -0.5, 0)
	add_child(spikes)
	for x in [-0.45, 0.0, 0.45]:
		for z in [-0.45, 0.0, 0.45]:
			Build.box(spikes, Vector3(x, 0.25, z), Vector3(0.07, 0.5, 0.07), Build.mat("metal", Color(1.5, 1.5, 1.6)))
	Build.merge(spikes)
	traps.append([at, spikes, phase, 0.0])

func _geometry(tex: String) -> void:
	var floor_mat := Build.mat("dfloor")
	var wall_mat := Build.mat(tex, Color(1.0, 1.0, 1.0))
	var top_mat := Build.mat(tex, Color(0.42, 0.4, 0.48))
	var body := StaticBody3D.new()
	add_child(body)
	const SECTOR := 6
	for sy in range(0, size, SECTOR):
		for sx in range(0, size, SECTOR):
			var tools := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
			var used := [false, false, false]
			for t in tools:
				t.begin(Mesh.PRIMITIVE_TRIANGLES)
			for y in range(sy, mini(sy + SECTOR, size)):
				for x in range(sx, mini(sx + SECTOR, size)):
					var p := Vector3(x * CELL, 0, y * CELL) + ORIGIN
					var h := CELL * 0.5
					if cell(x, y) == 1:
						_quad(tools[0], p + Vector3(-h, 0, -h), p + Vector3(h, 0, -h), p + Vector3(h, 0, h), p + Vector3(-h, 0, h), Vector3.UP)
						used[0] = true
						continue
					var edge := false
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							if cell(x + dx, y + dy) == 1:
								edge = true
					if not edge:
						continue
					var top := Vector3(0, WALL, 0)
					_quad(tools[2], p + Vector3(-h, WALL, -h), p + Vector3(h, WALL, -h), p + Vector3(h, WALL, h), p + Vector3(-h, WALL, h), Vector3.UP)
					used[2] = true
					for side in [[0, 1, Vector3(-h, 0, h), Vector3(h, 0, h)], [0, -1, Vector3(h, 0, -h), Vector3(-h, 0, -h)],
							[1, 0, Vector3(h, 0, h), Vector3(h, 0, -h)], [-1, 0, Vector3(-h, 0, -h), Vector3(-h, 0, h)]]:
						if cell(x + side[0], y + side[1]) == 1:
							_quad(tools[1], p + side[2] + top, p + side[3] + top, p + side[3], p + side[2], Vector3(side[0], 0, side[1]))
							used[1] = true
			for i in 3:
				if not used[i]:
					continue
				var mi := MeshInstance3D.new()
				mi.mesh = tools[i].commit()
				mi.mesh.surface_set_material(0, [floor_mat, wall_mat, top_mat][i])
				add_child(mi)
	# one collision box per horizontal run of wall cells
	for y in size:
		var x := 0
		while x < size:
			if cell(x, y) == 1:
				x += 1
				continue
			var start := x
			while x < size and cell(x, y) == 0:
				x += 1
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3((x - start) * CELL, WALL * 2.0, CELL)
			cs.shape = box
			cs.position = ORIGIN + Vector3((start + x - 1) * 0.5 * CELL, WALL, y * CELL)
			body.add_child(cs)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.add_vertex(v)

func _process(delta: float) -> void:
	if layer == 0 or Game.player == null:
		return
	clock += delta
	var here := grid(Game.player.position)
	for y in range(maxi(here.y - 5, 0), mini(here.y + 6, size)):
		for x in range(maxi(here.x - 5, 0), mini(here.x + 6, size)):
			seen[y * size + x] = 1
	for t in traps:
		var cycle := fmod(clock + t[2], 3.0)
		var up := cycle > 2.0
		t[1].position.y = t[0].y + move_toward(t[1].position.y - t[0].y, 0.0 if up else -0.48, delta * 5.0)
		t[3] -= delta
		if up and t[3] <= 0.0:
			var p := Game.player
			if absf(p.position.x - t[0].x) < 0.75 and absf(p.position.z - t[0].z) < 0.75 and p.position.y < 0.4:
				t[3] = 1.0
				p.hurt(8.0 + layer * 2.0, t[0])
