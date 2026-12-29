class_name Creature
extends CharacterBody3D
## One monster or animal. The authority thinks for it; other players' devices
## only mirror what they are told (puppet).

signal died(c: Creature)
signal surrendered(c: Creature)

const PPM := 61.0
const ANIMS := {"idle": [0, 4, 5.0], "walk": [4, 6, 9.0], "attack": [10, 5, 10.0], "death": [15, 5, 8.0]}
const SHADER := preload("res://shaders/creature.gdshader")
static var next_id := 1
static var quads := {}

var kind := "hollow"
var def := {}
var net_id := 0
var hp := 1.0
var max_hp := 1.0
var damage_scale := 1.0
var radius := 0.4
var height := 1.7
var puppet := false
var encounter := ""
var minion := false

var state := "wander"
var facing := Vector3(0, 0, 1)
var anim := "idle"
var anim_time := 0.0
var home := Vector3.ZERO
var goal := Vector3.ZERO
var prey: Node3D
var think := 0.0
var cooldown := 0.0
var attack_time := -1.0
var attack_done := false
var burn_time := 0.0
var burn_tick := 0.0
var slow_time := 0.0
var push := Vector3.ZERO
var flash := 0.0
var dead_time := 0.0
var lost_time := 0.0
var special := 4.0
var charge := 0.0
var strafe := 1.0
var voice_time := 3.0
var path: PackedVector3Array = []
var path_age := 0.0
var summoned := 0
var given_up := false
var net_pos := Vector3.ZERO
var last_hit_by := 0

var mesh := MeshInstance3D.new()
var material := ShaderMaterial.new()

static func make(k: String, at: Vector3, id := 0) -> Creature:
	var c := Creature.new()
	c.kind = k
	c.def = Bestiary.LIST[k]
	c.max_hp = c.def["hp"]
	c.hp = c.max_hp
	c.radius = c.def["radius"]
	c.height = c.def["height"]
	c.net_id = id
	if id == 0:
		c.net_id = next_id
		next_id += 1
	c.home = at
	c.goal = at
	c.position = at
	c.net_pos = at
	return c

static func quad(cell: int) -> ArrayMesh:
	if not quads.has(cell):
		var w := cell / PPM
		var feet := 9.0 / PPM
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-w / 2, w - feet, 0), Vector3(w / 2, w - feet, 0), Vector3(w / 2, -feet, 0), Vector3(-w / 2, -feet, 0)])
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.custom_aabb = AABB(Vector3(-w, -feet, -w), Vector3(w * 2, w, w * 2))
		quads[cell] = m
	return quads[cell]

func _ready() -> void:
	add_to_group("creature")
	collision_layer = 8
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = maxf(height, radius * 2.0)
	cs.shape = shape
	cs.position.y = shape.height * 0.5 + 0.02
	add_child(cs)
	mesh.mesh = quad(def["cell"])
	material.shader = SHADER
	material.set_shader_parameter("tex", load("res://assets/sprites/creatures/%s.png" % def.get("sheet", kind)))
	material.set_shader_parameter("tint", def.get("tint", Color.WHITE))
	if def.get("ghost", false):
		material.set_shader_parameter("opacity", 0.82)
	mesh.material_override = material
	mesh.scale = Vector3.ONE * float(def.get("scale", 1.0))
	add_child(mesh)
	var disc := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * radius * 2.6
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.albedo_texture = Fx.radial()
	m.albedo_color = Color(0, 0, 0, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = m
	disc.mesh = q
	disc.position.y = 0.04
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	strafe = 1.0 if randf() < 0.5 else -1.0
	voice_time = randf_range(1.0, 7.0)

func alive() -> bool:
	return hp > 0.0 and not given_up

func set_anim(a: String) -> void:
	if a != anim:
		anim = a
		anim_time = 0.0

func shove(v: Vector3) -> void:
	push += v * (0.25 if def.get("boss", false) else 1.0)

## Damage from a player. opts: magic, holy, burn, slow, knock, mine, crit.
func hit(amount: float, dir: Vector3, opts := {}) -> void:
	if not alive():
		return
	var raw := amount
	if def.get("armored", false) and not opts.get("magic", false):
		amount *= 1.6 if opts.get("mine", 0) >= 2 else 0.6
	if def.get("ghost", false):
		amount *= 1.5 if opts.get("magic", false) or opts.get("holy", false) else 0.7
	if opts.get("holy", false) and kind == "choir":
		amount *= 1.4
	flash = 0.85
	Fx.number(global_position + Vector3(0, height + 0.1, 0), amount, Color(1.0, 0.75, 0.3) if opts.get("crit", false) else (Color(0.65, 0.85, 1.0) if opts.get("magic", false) else Color(1.0, 0.95, 0.82)))
	if puppet:
		Net.send_hit(net_id, raw, dir, opts)
		return
	hp -= amount
	burn_time = maxf(burn_time, opts.get("burn", 0.0))
	slow_time = maxf(slow_time, opts.get("slow", 0.0))
	shove(Vector3(dir.x, 0, dir.z).normalized() * (1.5 + opts.get("knock", 0.0)))
	if kind == "rook" and hp <= max_hp * 0.25:
		_surrender()
		return
	if hp <= 0.0:
		_die()
	elif def.get("timid", false):
		state = "flee"
		think = 4.0
		goal = global_position + Vector3(dir.x, 0, dir.z).normalized() * 20.0
	elif not state in ["chase", "attack"]:
		alert(_nearest_target(60.0))
		_call_friends()

func alert(target: Node3D) -> void:
	if target == null or not alive() or def.get("timid", false) or state in ["chase", "attack"]:
		return
	prey = target
	state = "chase"
	lost_time = 0.0
	if def["voice"] != "":
		_voice(0.8)

func hear(at: Vector3, loudness: float) -> void:
	if not puppet and alive() and global_position.distance_to(at) < loudness:
		if def.get("timid", false):
			state = "flee"
			think = 4.0
			goal = global_position + (global_position - at).normalized() * 20.0
		elif not def.get("animal", false) or def.get("pack", false):
			alert(_nearest_target(loudness + 10.0))

func _call_friends() -> void:
	for c in get_tree().get_nodes_in_group("creature"):
		if c != self and c.alive() and c.global_position.distance_to(global_position) < 14.0 and (c.kind == kind or not def.get("animal", false)):
			c.alert(prey)

func _voice(gain := 0.5) -> void:
	if def["voice"] == "" or Game.player == null:
		return
	var d := global_position.distance_to(Game.player.position)
	if d < 30.0:
		Audio.play(def["voice"], randf_range(0.85, 1.15), gain * clampf(1.0 - d / 32.0, 0.1, 1.0))

func _nearest_target(limit: float) -> Node3D:
	var best: Node3D = null
	var bd := limit
	for t in Game.targets():
		var d: float = global_position.distance_to(t.global_position)
		if d < bd:
			bd = d
			best = t
	return best

func _sees(t: Node3D) -> bool:
	var eye := global_position + Vector3(0, height * 0.8, 0)
	var q := PhysicsRayQueryParameters3D.create(eye, t.global_position + Vector3(0, 1.2, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _surrender() -> void:
	hp = max_hp * 0.25
	given_up = true
	state = "given_up"
	velocity = Vector3.ZERO
	set_anim("idle")
	surrendered.emit(self)

func _die() -> void:
	hp = 0.0
	state = "dead"
	collision_layer = 0
	set_anim("death")
	_voice(0.9)
	if def["voice"] != "":
		Audio.play("die", randf_range(0.8, 1.2), 0.5)
	Fx.burst(global_position + Vector3(0, height * 0.6, 0), Color(0.55, 0.08, 0.12) if not def.get("ghost", false) else Color(0.5, 0.9, 1.0), 18, 3.0, 0.07)
	if def.has("bursts") and not puppet:
		Fx.explosion(global_position + Vector3(0, 0.8, 0), 3.0, Color(0.7, 0.9, 0.2))
		for t in Game.targets():
			if t.global_position.distance_to(global_position) < 3.2:
				Game.damage(t, def["bursts"] * damage_scale, global_position)
	died.emit(self)

func _process(delta: float) -> void:
	anim_time += delta
	flash = maxf(0.0, flash - delta * 6.0)
	var a: Array = ANIMS[anim]
	var f := int(anim_time * a[2])
	f = f % int(a[1]) if anim in ["idle", "walk"] else mini(f, a[1] - 1)
	var cam := Game.rig.camera.global_basis
	var row := CharacterSprite.direction_row(facing, cam)
	var mirrored := row > 4
	if mirrored:
		row = 8 - row
	material.set_shader_parameter("cell", Vector2(a[0] + f, row))
	material.set_shader_parameter("mirror", mirrored)
	var burning := burn_time > 0.0
	material.set_shader_parameter("flash", flash)
	material.set_shader_parameter("tint", Color(1.5, 0.8, 0.5) if burning else (Color(0.6, 0.85, 1.4) if slow_time > 0.0 else def.get("tint", Color.WHITE)))
	if def.get("floats", false) and alive():
		mesh.position.y = 0.12 + sin(anim_time * 2.0) * 0.06

func _physics_process(delta: float) -> void:
	if state == "dead":
		dead_time += delta
		if dead_time > 5.0:
			queue_free()
		return
	if puppet:
		global_position = global_position.lerp(net_pos, minf(1.0, delta * 10.0))
		return
	if given_up:
		return
	if burn_time > 0.0:
		burn_time -= delta
		burn_tick -= delta
		if burn_tick <= 0.0:
			burn_tick = 0.5
			hp -= 7.0
			Fx.burst(global_position + Vector3(0, height * 0.5, 0), Color(1.0, 0.5, 0.1), 5, 1.0, 0.06, 2.0, 0.4, true)
			if hp <= 0.0:
				_die()
				return
	slow_time -= delta
	cooldown -= delta
	think -= delta
	voice_time -= delta
	if voice_time <= 0.0:
		voice_time = randf_range(5.0, 11.0)
		if state in ["chase", "attack"]:
			_voice()
	if think <= 0.0:
		think = 0.2
		_perceive()
	var move := Vector3.ZERO
	var speed: float = def["speed"]
	match state:
		"wander":
			if global_position.distance_to(goal) < 0.6:
				if randf() < delta * 0.4:
					goal = home + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			else:
				move = goal - global_position
				speed *= 0.7
		"flee":
			move = goal - global_position
			speed = def["run"]
			special -= delta
			if global_position.distance_to(goal) < 1.0 or special <= 0.0:
				state = "wander"
				home = global_position
				goal = home
				special = 4.0
		"search":
			lost_time += delta
			move = goal - global_position
			speed = def["run"] * 0.6
			if global_position.distance_to(goal) < 1.0 or lost_time > 7.0:
				state = "wander"
				home = global_position
		"chase", "attack":
			move = _fight(delta)
			speed = def["run"]
	if slow_time > 0.0:
		speed *= 0.45
	if charge > 0.0:
		charge -= delta
		speed = 8.5
		move = facing
		if prey and global_position.distance_to(prey.global_position) < radius + 0.9:
			Game.damage(prey, def["dmg"] * 1.3 * damage_scale, global_position)
			charge = 0.0
	move.y = 0.0
	if move.length() > 0.15 and attack_time < 0.0:
		var dir := move.normalized()
		# keep monsters from standing inside one another
		for c in get_tree().get_nodes_in_group("creature"):
			if c != self and c.alive():
				var away: Vector3 = global_position - c.global_position
				away.y = 0.0
				if away.length() < radius + c.radius and away.length() > 0.01:
					dir += away.normalized() * 0.6
		velocity = dir.normalized() * speed
		facing = facing.slerp(dir.normalized(), minf(1.0, delta * 8.0)).normalized() if facing.dot(dir.normalized()) > -0.95 else dir.normalized()
		set_anim("walk")
	else:
		velocity = Vector3.ZERO
		if attack_time < 0.0:
			set_anim("idle")
	velocity += push
	push = push.move_toward(Vector3.ZERO, 22.0 * delta)
	velocity.y = 0.0
	move_and_slide()
	if get_slide_collision_count() > 0 and velocity.length() < speed * 0.4 and move.length() > 0.5:
		var side := Vector3(-move.z, 0, move.x).normalized() * strafe
		velocity = side * speed
		move_and_slide()
		if randf() < delta:
			strafe = -strafe
	position.y = Game.ground(position.x, position.z)

func _perceive() -> void:
	if def.get("animal", false) and def.get("timid", false):
		var near := _nearest_target(def["sight"])
		if near and (near != Game.player or not Game.player.crouching or global_position.distance_to(near.global_position) < 4.0):
			state = "flee"
			special = 4.0
			goal = global_position + (global_position - near.global_position).normalized() * 18.0
		return
	if state in ["chase", "attack"]:
		if prey == null or not is_instance_valid(prey) or not prey in Game.targets():
			prey = _nearest_target(def["sight"] * 1.5)
			if prey == null:
				state = "wander"
				home = global_position
		elif global_position.distance_to(prey.global_position) > def["sight"] * 2.2 and not def.get("boss", false):
			state = "search"
			goal = prey.global_position
			lost_time = 0.0
		return
	var t := _nearest_target(def["sight"])
	if t == null:
		return
	var d: float = global_position.distance_to(t.global_position)
	var sight: float = def["sight"]
	if t == Game.player and Game.player.crouching:
		sight *= 0.55
	var ahead: float = facing.dot((t.global_position - global_position).normalized())
	if d < sight and (ahead > 0.15 or d < sight * 0.35) and (def.get("boss", false) or _sees(t)):
		alert(t)
		_call_friends()

## Steering while fighting; returns the direction wanted and runs attacks.
func _fight(delta: float) -> Vector3:
	if prey == null or not is_instance_valid(prey):
		return Vector3.ZERO
	var to := prey.global_position - global_position
	to.y = 0.0
	var d := to.length()
	var dir := to / maxf(d, 0.01)
	var ranged := def.has("shot")
	_specials(delta, d, dir)
	if attack_time >= 0.0:
		attack_time += delta
		facing = dir
		if not attack_done and attack_time > 0.25:
			attack_done = true
			_strike_now(d, dir)
		if attack_time > 0.55:
			attack_time = -1.0
			state = "chase"
		return Vector3.ZERO
	var visible_now := _sees(prey)
	if cooldown <= 0.0 and d < def["reach"] + (0.0 if ranged else radius * 0.5) and (not ranged or visible_now):
		state = "attack"
		attack_time = 0.0
		attack_done = false
		cooldown = def["cool"] * randf_range(0.85, 1.2)
		facing = dir
		anim = ""
		set_anim("attack")
		return Vector3.ZERO
	if ranged and visible_now and d < def["reach"]:
		facing = dir
		var side := Vector3(-dir.z, 0, dir.x) * strafe
		if d < 6.0 and not def.get("boss", false):
			return (side * 0.4 - dir) * 2.0
		if def.get("cover", false) or kind == "choir":
			if randf() < delta * 0.5:
				strafe = -strafe
			return side * 2.0 if cooldown < def["cool"] * 0.7 else Vector3.ZERO
		return Vector3.ZERO
	if d < radius + 0.7:
		facing = dir
		return Vector3.ZERO
	if Game.underground() and Game.main.dungeon and not (visible_now and d < 6.0):
		path_age -= delta
		if path_age <= 0.0 or path.is_empty():
			path_age = 0.5
			path = Game.main.dungeon.path(global_position, prey.global_position)
		while not path.is_empty() and Vector2(path[0].x - position.x, path[0].z - position.z).length() < 0.8:
			path.remove_at(0)
		if not path.is_empty():
			return (path[0] - global_position).normalized() * 3.0
	if def.get("pack", false) and d > 3.0:
		dir = dir.rotated(Vector3.UP, strafe * 0.7)
	return dir * 3.0

func _strike_now(d: float, dir: Vector3) -> void:
	var dmg: float = def["dmg"] * damage_scale
	if def.has("shot"):
		var from := global_position + Vector3(0, height * 0.72, 0) + dir * (radius + 0.3)
		var aim := (prey.global_position + Vector3(0, 1.0, 0) - from).normalized()
		var spread := 0.045 if def["shot"] == "bullet" else 0.02
		aim = (aim + Vector3(randf_range(-spread, spread), randf_range(-spread, spread) * 0.5, randf_range(-spread, spread))).normalized()
		var speed := 30.0 if def["shot"] == "bullet" else 12.0
		_shoot(def["shot"], from, aim * speed, dmg)
		if def["shot"] == "bullet":
			Audio.play("shot", randf_range(0.7, 0.85), clampf(1.0 - d / 40.0, 0.15, 0.6))
			Fx.pop(from, Color(1.0, 0.8, 0.4), 0.8, 0.08)
		else:
			_voice(0.7)
	elif d < def["reach"] + radius:
		Game.damage(prey, dmg, global_position)
		if def.get("knock", false) and prey == Game.player:
			Game.player.knock(dir * 7.0)

func _shoot(shot: String, from: Vector3, vel: Vector3, dmg: float) -> void:
	Projectile.fire(shot, from, vel, dmg, false, {"life": 3.0})
	Net.send_shot(shot, from, vel)

func _specials(delta: float, d: float, dir: Vector3) -> void:
	special -= delta
	if special > 0.0:
		return
	match kind:
		"brute", "boar":
			special = 6.0
			if d > 4.0 and d < 13.0:
				facing = dir
				charge = 1.1
				_voice(1.0)
		"broodmother":
			special = 9.0
			if _minions() < 4:
				for i in 2:
					_summon("spiderling", global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
		"warden":
			special = 7.0 if hp > max_hp * 0.5 else 4.5
			if d < 7.0:
				_slam(4.5, 34.0)
			elif hp < max_hp * 0.6 and summoned < 3 and _minions() == 0:
				summoned += 1
				for i in 3:
					_summon("hollow", global_position + Vector3(cos(i * 2.1) * 3.0, 0, sin(i * 2.1) * 3.0))
		"golem":
			special = 8.0
			if d < 4.0:
				_slam(3.2, 22.0)
		"choir":
			var phase := 1 if hp > max_hp * 0.66 else (2 if hp > max_hp * 0.33 else 3)
			special = [6.0, 5.0, 3.8][phase - 1]
			var count: int = [10, 14, 18][phase - 1]
			var from := global_position + Vector3(0, 1.1, 0)
			var turn := randf() * TAU
			for i in count:
				var a := turn + TAU * i / count
				_shoot("hex", from + Vector3(cos(a), 0, sin(a)) * 1.6, Vector3(cos(a), 0, sin(a)) * 7.5, 14.0 * damage_scale)
			Fx.ring(global_position + Vector3(0, 0.1, 0), 4.0, Color(1.0, 0.3, 0.8, 0.8), 0.5, true)
			Audio.play("void", 1.2, 0.8)
			if phase >= 2 and _minions() < phase:
				_summon("wraith", global_position + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)))
			if phase == 3 and prey:
				# a marked circle that erupts a moment later
				var at := prey.global_position
				Fx.ring(at + Vector3(0, 0.08, 0), 2.6, Color(1.0, 0.2, 0.5), 1.1)
				get_tree().create_timer(1.1).timeout.connect(_erupt.bind(at, 2.6, 30.0))
		_:
			special = 999.0

func _slam(reach: float, dmg: float) -> void:
	var at := global_position
	Fx.ring(at + Vector3(0, 0.08, 0), reach, Color(1.0, 0.45, 0.1), 0.85)
	attack_time = -1.0
	cooldown = 1.4
	anim = ""
	set_anim("attack")
	get_tree().create_timer(0.85).timeout.connect(_erupt.bind(at, reach, dmg))

func _erupt(at: Vector3, reach: float, dmg: float) -> void:
	if not alive():
		return
	Fx.explosion(at + Vector3(0, 0.2, 0), reach, Color(0.95, 0.4, 0.9) if kind == "choir" else Color(1.0, 0.55, 0.15))
	for t in Game.targets():
		if Vector2(t.global_position.x - at.x, t.global_position.z - at.z).length() < reach:
			Game.damage(t, dmg * damage_scale, at)

func _minions() -> int:
	var n := 0
	for c in get_tree().get_nodes_in_group("creature"):
		if c.minion and c.alive():
			n += 1
	return n

func _summon(k: String, at: Vector3) -> void:
	var c: Creature = Game.main.spawner.spawn(k, at)
	c.minion = true
	c.damage_scale = damage_scale
	c.alert(prey)
	Fx.pop(at + Vector3(0, 0.8, 0), Color(0.8, 0.3, 1.0), 2.2, 0.4)
