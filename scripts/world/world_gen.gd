class_name WorldGen
extends RefCounted
## Deterministic world description: the same seed and chunk always give the same result.

const CHUNK := 32.0
const CAMP_RADIUS := 15.0
const UNDER_X := 5000.0  # anything past this is the Undercroft, which is flat
## Story places: [x, z, radius]. An x of 9999 means "on the road at this z".
const SITES := {
	"camp": [0.0, 0.0, 15.0], "village": [9999.0, -140.0, 32.0], "city": [9999.0, -340.0, 62.0], "fort": [-230.0, -60.0, 34.0],
	"gate": [-40.0, 230.0, 14.0], "truck": [-80.0, -90.0, 8.0], "tower": [110.0, -170.0, 8.0], "hunters": [90.0, 60.0, 8.0],
	"shrine": [-150.0, -200.0, 7.0], "grave": [180.0, -60.0, 7.0],
}

var seed_value: int
var hills := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var woods := FastNoiseLite.new()
var species := FastNoiseLite.new()
var flats: Array = []  # [x, z, radius, height]
var houses := {}  # chunk -> Dictionary, {} when there is none

func _init(s: int) -> void:
	seed_value = s
	var i := 0
	for n in [hills, detail, woods, species]:
		n.seed = s + i * 1013
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		i += 1
	hills.frequency = 0.009
	detail.frequency = 0.07
	woods.frequency = 0.016
	species.frequency = 0.006
	for id in SITES:
		if id != "camp":
			var c := site_xz(id)
			flats.append([c.x, c.y, SITES[id][2], _raw(c.x, c.y)])

## Centre of a story place on the map. Never asks for the ground height, so it
## is safe to use while the ground itself is still being worked out.
func site_xz(id: String) -> Vector2:
	var e: Array = SITES[id]
	return Vector2(road_x(e[1]) if e[0] == 9999.0 else e[0], e[1])

## Centre of a story place, at ground level.
func site(id: String) -> Vector3:
	var at := site_xz(id)
	return Vector3(at.x, height(at.x, at.y), at.y)

## True away from the story places, where wildlife may appear.
func is_wild(x: float, z: float) -> bool:
	for id in SITES:
		if Vector2(x, z).distance_to(site_xz(id)) < SITES[id][2] + 8.0:
			return false
	return x < UNDER_X

## The lone house in a chunk, if it has one.
func house(cx: int, cz: int) -> Dictionary:
	var key := Vector2i(cx, cz)
	if not houses.has(key):
		var r := chunk_rng(cx, cz, 9)
		var h := {}
		if r.randf() < 0.11:
			var x := cx * CHUNK + r.randf_range(10.0, 22.0)
			var z := cz * CHUNK + r.randf_range(10.0, 22.0)
			if road_distance(x, z) > 9.0 and Vector2(x, z).length() > 40.0 and is_wild(x, z):
				h = {"x": x, "z": z, "turn": r.randi() % 4, "style": r.randi() % 3, "ruined": r.randf() < 0.4,
					"y": _raw(x, z), "id": "house_%d_%d" % [cx, cz], "seed": r.randi()}
		houses[key] = h
	return houses[key]

func _raw(x: float, z: float) -> float:
	var h := hills.get_noise_2d(x, z) * 5.0 + detail.get_noise_2d(x, z) * 0.3
	var camp := smoothstep(16.0, 38.0, Vector2(x, z).length())
	var road := lerpf(0.3, 1.0, smoothstep(3.0, 11.0, road_distance(x, z)))
	return h * camp * road

func road_x(z: float) -> float:
	return 17.0 + sin(z * 0.031) * 5.0 + sin(z * 0.011) * 8.0

func road_distance(x: float, z: float) -> float:
	return absf(x - road_x(z))

func height(x: float, z: float) -> float:
	if x > UNDER_X:
		return 0.0
	var h := _raw(x, z)
	for f in flats:
		var d := Vector2(x - f[0], z - f[1]).length()
		if d < f[2] + 14.0:
			h = lerpf(f[3], h, smoothstep(f[2], f[2] + 14.0, d))
	var lone := house(floori(x / CHUNK), floori(z / CHUNK))
	if not lone.is_empty():
		var d := Vector2(x - lone["x"], z - lone["z"]).length()
		if d < 10.0:
			h = lerpf(lone["y"], h, smoothstep(5.0, 10.0, d))
	return h

## Ground splat weights: r = dirt path, g = forest litter, b = asphalt, a = 1 - rubble.
func ground_weights(x: float, z: float) -> Color:
	var dist := Vector2(x, z + 2.0).length()
	var dirt := 1.0 - smoothstep(3.0, 9.0, dist + detail.get_noise_2d(x * 2.0, z * 2.0) * 3.0)
	var rd := road_distance(x, z)
	var asphalt := 1.0 - smoothstep(2.1, 2.7, rd + detail.get_noise_2d(x * 3.0, z * 3.0) * 0.5)
	dirt = maxf(dirt, (1.0 - smoothstep(2.7, 4.2, rd)) * (1.0 - asphalt))
	var forest := smoothstep(-0.05, 0.3, woods.get_noise_2d(x, z)) * smoothstep(CAMP_RADIUS, CAMP_RADIUS + 6.0, dist)
	var rubble := 0.0
	var wobble := detail.get_noise_2d(x * 1.5, z * 1.5) * 5.0
	for id in ["village", "city", "fort", "gate"]:
		var e: Array = SITES[id]
		var cx: float = road_x(e[1]) if e[0] == 9999.0 else e[0]
		var d := Vector2(x - cx, z - e[1]).length() + wobble
		var inside := 1.0 - smoothstep(e[2] - 6.0, e[2] + 4.0, d)
		if inside > 0.0:
			forest *= 1.0 - inside
			if id == "village":
				dirt = maxf(dirt, inside * clampf(0.35 + detail.get_noise_2d(x, z) * 1.6, 0.0, 1.0))
			else:
				rubble = maxf(rubble, inside)
	return Color(dirt, forest, asphalt, 1.0 - rubble * (1.0 - asphalt))

func clear_of_structures(x: float, z: float, margin: float) -> bool:
	if road_distance(x, z) <= 3.6 + margin:
		return false
	for id in SITES:
		var e: Array = SITES[id]
		var cx: float = road_x(e[1]) if e[0] == 9999.0 else e[0]
		if Vector2(x - cx, z - e[1]).length() <= e[2] + margin:
			return false
	var h := house(floori(x / CHUNK), floori(z / CHUNK))
	return h.is_empty() or Vector2(x - h["x"], z - h["z"]).length() > 5.5 + margin

func chunk_rng(cx: int, cz: int, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, cx, cz, salt])
	return r

## Returns {sprite_name: [[x, z, flip, shade], ...]} for one chunk.
func chunk_population(cx: int, cz: int, density: float) -> Dictionary:
	var out := {}
	var ox := cx * CHUNK
	var oz := cz * CHUNK
	var r := chunk_rng(cx, cz, 1)
	for gx in 6:
		for gz in 6:
			var x := ox + (gx + r.randf_range(0.15, 0.85)) * CHUNK / 6.0
			var z := oz + (gz + r.randf_range(0.15, 0.85)) * CHUNK / 6.0
			var chance := 0.14 + smoothstep(-0.25, 0.35, woods.get_noise_2d(x, z)) * 0.68
			var roll := r.randf()
			var pick := r.randf()
			var flip := r.randi() % 2
			var shade := r.randf_range(0.86, 1.08)
			if roll > chance or not clear_of_structures(x, z, 1.0):
				continue
			var sp := species.get_noise_2d(x, z)
			var kind := "oak_a"
			if sp > 0.12:
				kind = "pine_a" if pick < 0.55 else "pine_b"
			elif sp < -0.22:
				kind = "birch" if pick < 0.7 else "oak_b"
			else:
				kind = "oak_a" if pick < 0.6 else ("oak_b" if pick < 0.78 else ("pine_a" if pick < 0.94 else "dead"))
			_put(out, kind, x, z, flip, shade)
	_scatter(out, chunk_rng(cx, cz, 2), cx, cz, ["bush_a", "bush_b"], 14, 0.6)
	_scatter(out, chunk_rng(cx, cz, 3), cx, cz, ["rock_0", "rock_1", "rock_2"], 5, 0.4)
	_scatter(out, chunk_rng(cx, cz, 4), cx, cz, ["log"], 2, 0.5)
	# undergrowth is cosmetic, so its count follows the graphics preset
	_scatter(out, chunk_rng(cx, cz, 5), cx, cz, ["grass_0", "grass_1", "grass_2"], int(520 * density), -2.0)
	_scatter(out, chunk_rng(cx, cz, 6), cx, cz, ["flower_white", "flower_blue", "flower_red"], int(34 * density), -1.0)
	_scatter(out, chunk_rng(cx, cz, 7), cx, cz, ["reeds"], int(12 * density), 0.0)
	return out

func _scatter(out: Dictionary, r: RandomNumberGenerator, cx: int, cz: int, kinds: Array, count: int, margin: float) -> void:
	for i in count:
		var x := (cx + r.randf()) * CHUNK
		var z := (cz + r.randf()) * CHUNK
		var kind: String = kinds[r.randi() % kinds.size()]
		var flip := r.randi() % 2
		var shade := r.randf_range(0.86, 1.1)
		if margin < 0.0:
			# small plants may grow inside the clearing, but not on paths or road
			var w := ground_weights(x, z)
			var h := house(cx, cz)
			if w.r > 0.25 or w.b > 0.05 or w.a < 0.6 or (absf(x) < 5.0 and z > -12.0 and z < -4.0) or (not h.is_empty() and Vector2(x - h["x"], z - h["z"]).length() < 4.0):
				continue
		elif not clear_of_structures(x, z, margin):
			continue
		_put(out, kind, x, z, flip, shade)

func _put(out: Dictionary, kind: String, x: float, z: float, flip: int, shade: float) -> void:
	if not out.has(kind):
		out[kind] = []
	out[kind].append([x, z, flip, shade])
