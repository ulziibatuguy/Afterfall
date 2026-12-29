class_name Spawner
extends Node
## Keeps the wild populated, runs story encounters and throws in surprises.

const CAP := 22

# encounter id -> [site, offset, kinds]
const ENCOUNTERS := {
	"road_hollows": ["camp", Vector3(19, 0, -16), ["hollow", "hollow", "hollow"]],
	"wave1": ["village", Vector3(0, 0, -30), ["hollow", "hollow", "hollow", "hollow"]],
	"wave2": ["village", Vector3(4, 0, 30), ["hollow", "hollow", "hollow", "hollow", "spitter", "spitter"]],
	"wave3": ["village", Vector3(0, 0, -30), ["hollow", "hollow", "hollow", "hollow", "bloater", "spitter", "brute"]],
	"log_truck": ["truck", Vector3(4, 0, 3), ["wolf", "wolf", "wolf", "wolf"]],
	"log_tower": ["tower", Vector3(-4, 0, 4), ["spider", "spider", "spider", "spider"]],
	"log_hunters": ["hunters", Vector3(3, 0, -5), ["boar", "boar", "hollow", "hollow", "hollow"]],
	"raider_outpost": ["city", Vector3(0, 0, 44), ["raider", "raider", "raider", "raider", "raider"]],
	"raider_camp": ["city", Vector3(10, 0, 4), ["raider", "raider", "raider", "raider", "bloater", "raider"]],
	"rook": ["city", Vector3(12, 0, -2), ["rook"]],
	"fort_yard": ["fort", Vector3(6, 0, 0), ["golem", "hollow", "hollow", "hollow", "spitter", "spitter", "brute"]],
	"warden": ["fort", Vector3(-3, 0, 0), ["warden"]],
}

var active := {}  # encounter id -> remaining creatures
var timer := 0.0
var event_time := 150.0
var events_done := 0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()

func reset() -> void:
	active.clear()
	event_time = 150.0
	for c in get_tree().get_nodes_in_group("creature"):
		c.remove_from_group("creature")
		c.queue_free()
	for p in get_tree().get_nodes_in_group("pickup"):
		p.queue_free()

func spawn(kind: String, at: Vector3, id := 0) -> Creature:
	at.y = Game.ground(at.x, at.z)
	var c := Creature.make(kind, at, id)
	c.died.connect(_on_died)
	c.surrendered.connect(_on_surrender)
	Game.entities.add_child(c)
	return c

func creatures() -> Array:
	return get_tree().get_nodes_in_group("creature").filter(func(c): return c.alive())

func _on_surrender(c: Creature) -> void:
	active.erase(c.encounter)
	Game.main.surrendered(c)

func _on_died(c: Creature) -> void:
	for d in c.def["drops"]:
		if rng.randf() <= d[3]:
			var at := c.global_position + Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
			at.y = Game.ground(at.x, at.z)
			Pickup.drop(d[0], rng.randi_range(d[1], d[2]), at)
	Game.main.story_event("kill", c.kind)
	if c.encounter != "" and active.has(c.encounter):
		active[c.encounter] -= 1
		if active[c.encounter] <= 0:
			active.erase(c.encounter)
			Game.main.story_event("encounter", c.encounter)
	if c.kind in ["warden", "broodmother", "choir"]:
		Game.main.story_event("boss", c.kind)

func anchor(id: String) -> Vector3:
	var e: Array = ENCOUNTERS[id]
	var s: Vector3 = Game.main.gen.site(e[0])
	return s + e[1]

func _start(id: String) -> void:
	var e: Array = ENCOUNTERS[id]
	var at := anchor(id)
	active[id] = e[2].size()
	for i in e[2].size():
		var a: float = TAU * i / float(e[2].size())
		var c := spawn(e[2][i], at + Vector3(cos(a), 0, sin(a)) * (0.0 if e[2].size() == 1 else 3.0 + i % 3))
		c.encounter = id
		if id.begins_with("wave"):
			c.alert(Game.player)
	if id.begins_with("wave"):
		Game.say("Something is coming out of the trees...")
		Audio.play("roar", 1.2, 0.5)

func _process(delta: float) -> void:
	var main := Game.main
	if main == null or main.state != "play" and not Net.active or not Game.authority() or main.dungeon.layer > 0:
		return
	timer -= delta
	if timer > 0.0:
		return
	timer = 1.0
	var targets := Game.targets()
	if targets.is_empty():
		return
	var all := creatures()
	for c in get_tree().get_nodes_in_group("creature"):
		if c.alive() and c.encounter == "":
			var near := false
			for t in targets:
				if c.global_position.distance_to(t.global_position) < 75.0:
					near = true
			if not near:
				c.queue_free()
	# encounters the story is asking for right now
	for want in main.story.encounters():
		if active.has(want):
			continue
		var at := anchor(want)
		for t in targets:
			if Vector2(t.global_position.x - at.x, t.global_position.z - at.z).length() < (60.0 if want.begins_with("wave") else 38.0):
				_start(want)
				break
	# an encounter whose monsters vanished (fell out of the world, reloaded) restarts
	for id in active.keys():
		var found := false
		for c in all:
			if c.encounter == id:
				found = true
		if not found:
			active.erase(id)
	var night: bool = main.daynight.is_night()
	var budget := 14 if night else 9
	var t: Node3D = targets[rng.randi() % targets.size()]
	var near_count := 0
	for c in all:
		if c.global_position.distance_to(t.global_position) < 60.0:
			near_count += 1
	if near_count < budget and all.size() < CAP:
		_populate(t.global_position, night)
	event_time -= 1.0
	if event_time <= 0.0:
		event_time = rng.randf_range(170.0, 260.0)
		_random_event(t.global_position)

func _populate(around: Vector3, night: bool) -> void:
	var a := rng.randf() * TAU
	var at := around + Vector3(cos(a), 0, sin(a)) * rng.randf_range(27.0, 46.0)
	if not Game.main.gen.is_wild(at.x, at.z):
		return
	var kinds := []
	var z := at.z
	if night:
		kinds = ["hollow", "hollow", "hollow", "wolf", "wraith", "spider"]
	else:
		kinds = ["deer", "deer", "rabbit", "rabbit", "rabbit", "boar", "boar", "wolf", "hollow", "hollow"]
	if z < -250.0:
		kinds += ["hollow", "bloater", "raider", "spitter"]
	if at.x < -150.0:
		kinds += ["golem", "brute", "spitter"]
	if at.length() < 80.0:  # gentle near the starting camp
		kinds = ["deer", "rabbit", "rabbit", "boar", "hollow"] if not night else ["hollow", "rabbit", "wolf"]
	var k: String = kinds[rng.randi() % kinds.size()]
	var count := rng.randi_range(2, 4) if k == "wolf" else (rng.randi_range(1, 3) if k in ["hollow", "deer", "spider", "raider"] else 1)
	for i in count:
		spawn(k, at + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)))

func _random_event(around: Vector3) -> void:
	var a := rng.randf() * TAU
	var at := around + Vector3(cos(a), 0, sin(a)) * 34.0
	if not Game.main.gen.is_wild(at.x, at.z):
		return
	at.y = Game.ground(at.x, at.z)
	events_done += 1
	match events_done % 3:
		1:
			Game.main.announce("A supply crate drops nearby. Follow the red smoke.")
			Game.main.add_event_marker(at, 120.0)
			Fx.beam(at, at + Vector3(0, 40, 0), Color(1.0, 0.25, 0.2, 0.5), 0.5, 25.0)
			for d in Loot.roll(3, rng):
				Pickup.drop(d[0], d[1], at + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5)), 0, 0.2)
		2:
			Game.main.announce("A pack has caught your scent.")
			var kind := "hollow" if Game.main.daynight.is_night() else "wolf"
			for i in 5:
				var c := spawn(kind, at + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)))
				c.alert(Game.targets()[0] if not Game.targets().is_empty() else null)
		0:
			Game.main.announce("Distress flare! Someone is pinned down by raiders.")
			Game.main.add_event_marker(at, 120.0)
			Fx.beam(at, at + Vector3(0, 40, 0), Color(1.0, 0.8, 0.3, 0.5), 0.3, 20.0)
			for i in 3:
				spawn("raider", at + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)))
			for d in Loot.roll(2, rng):
				Pickup.drop(d[0], d[1], at, 0, 0.2)
