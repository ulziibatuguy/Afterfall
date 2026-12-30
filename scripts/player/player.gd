class_name Player
extends CharacterBody3D
## Movement, stats, weapons and actions. Both camera modes share this one character.

signal message(text: String)
signal died

const WALK := 2.1
const RUN := 4.3
const SPRINT := 6.6
const CROUCH := 1.6
const GRAVITY := 16.0
const JUMP := 5.4
const BLEED_OUT := 35.0
const FLY_UPWARD := 7.0
const FLY_SIDEWAYS := 13.0
const FLY_CEILING := 45.0

var rig: CameraRig
var gen: WorldGen
var camp: Camp
var input := PlayerInput.new()
var inv := Inventory.new()
var weapon := WeaponState.new(inv)
var sprite := CharacterSprite.new()
var shadow := MeshInstance3D.new()
var lamp := OmniLight3D.new()
var health := 100.0
var stamina := 100.0
var mana := 100.0
var hunger := 100.0
var thirst := 100.0
var exhausted := false
var grounded := true
var crouching := false
var downed := false
var bleed := 0.0
var facing := Vector3(0, 0, -1)
var action := ""
var action_time := 0.0
var combat_time := 0.0  # keeps the character facing the crosshair after an attack
var since_damage := 99.0
var step_distance := 0.0
var burn_timer := 0.0
var pending := -1.0  # seconds until the swing or spell lands
var pending_id := ""
var swinging := ""  # weapon shown during a quick melee
var knocked := Vector3.ZERO
var invulnerable := 0.0
var focused: Interactable
var gather_use := Interactable.new()
var gather_target := {}

func _ready() -> void:
	gather_use.action = func(_by): gather()
	collision_layer = 4
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.5
	cs.shape = shape
	cs.position.y = 0.95
	add_child(cs)
	add_child(sprite)
	var disc := QuadMesh.new()
	disc.size = Vector2(0.9, 0.9)
	disc.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.albedo_texture = Fx.radial()
	m.albedo_color = Color(0, 0, 0, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material = m
	shadow.mesh = disc
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	lamp.position = Vector3(0, 2.4, 0)
	lamp.light_color = Color(1.0, 0.82, 0.6)
	lamp.omni_range = 9.0
	lamp.light_energy = 1.1
	lamp.visible = false
	add_child(lamp)

func respawn(pos: Vector3) -> void:
	position = pos
	velocity = Vector3.ZERO
	health = 100.0
	stamina = 100.0
	mana = 100.0
	hunger = maxf(hunger, 45.0)
	thirst = maxf(thirst, 45.0)
	exhausted = false
	crouching = false
	downed = false
	action = ""
	action_time = 0.0
	pending = -1.0
	swinging = ""
	knocked = Vector3.ZERO
	invulnerable = 2.0
	weapon.cancel()
	sprite.restart("idle")

func start_action(name: String, length := -1.0) -> void:
	action = name
	action_time = length if length > 0.0 else sprite.duration(name)
	sprite.restart(name)

func knock(v: Vector3) -> void:
	knocked = v

func hurt(amount: float, _from := Vector3.ZERO) -> void:
	if health <= 0.0 or downed or invulnerable > 0.0 or Game.admin:
		return
	amount *= 1.0 - inv.armor_block()
	health = maxf(0.0, health - amount)
	since_damage = 0.0
	Audio.play("hurt", randf_range(0.9, 1.1))
	Settings.vibrate(60)
	Game.add_shake(0.08 + amount * 0.004)
	if health <= 0.0:
		weapon.cancel()
		swinging = ""
		pending = -1.0
		if Net.active and not Net.remotes.is_empty():
			# in co-op a friend has a while to get you back up
			downed = true
			bleed = BLEED_OUT
			start_action("death", BLEED_OUT + 1.0)
			message.emit("You are down! A friend can revive you.")
		else:
			start_action("death", 3.0)
	elif action != "melee" and action != "cast":
		weapon.cancel()
		start_action("hurt")

func revive() -> void:
	if not downed:
		return
	downed = false
	health = 40.0
	invulnerable = 2.0
	action = ""
	action_time = 0.0
	sprite.restart("idle")
	message.emit("You were revived")
	Audio.play("heal")

## Eat, drink, patch up or wear whatever is in a slot.
func consume_slot(i: int) -> bool:
	if not consume(inv.slots[i]):
		return false
	if inv.slots[i].is_empty():
		inv.slots[i] = {}
	inv.changed.emit()
	return true

## Uses one item from a stack, changing the stack in place (a worn vest swaps back into it).
func consume(stack: Dictionary) -> bool:
	var id: String = stack.get("id", "")
	if Items.ARMOR.has(id):
		var old := inv.armor
		inv.armor = id
		stack.clear()
		if old != "":
			stack["id"] = old
			stack["n"] = 1
		message.emit(Lang.t("Wearing the %s") % Items.title(id))
		Audio.play("craft")
		return true
	if not Items.FOOD.has(id) or health <= 0.0:
		return false
	var fx: Dictionary = Items.FOOD[id][2]
	health = clampf(health + fx.get("health", 0), 1.0, 100.0)
	hunger = clampf(hunger + fx.get("hunger", 0), 0.0, 100.0)
	thirst = clampf(thirst + fx.get("thirst", 0), 0.0, 100.0)
	mana = clampf(mana + fx.get("mana", 0), 0.0, 100.0)
	stack["n"] -= 1
	if stack["n"] <= 0:
		stack.clear()
	Audio.play("heal")
	Fx.burst(global_position + Vector3(0, 1.2, 0), Color(0.5, 1.0, 0.55) if fx.has("health") else Color(0.55, 0.75, 1.0), 10, 1.0, 0.05, 1.5, 0.7, true)
	return true

## Use the best healing item available without opening the bag.
func quick_heal() -> void:
	for id in ["medkit", "bandage", "stew", "herb_tea", "meat_cooked"]:
		if inv.count(id) > 0 and health < 100.0:
			for i in Inventory.SIZE:
				if inv.slots[i].get("id", "") == id:
					consume_slot(i)
					message.emit(Lang.t("Used %s") % Items.title(id))
					return
	message.emit("Nothing to heal with" if health < 100.0 else "You are unhurt")

func shown_weapon() -> String:
	return swinging if swinging != "" else weapon.id()

func _physics_process(delta: float) -> void:
	if gen == null:
		return
	if weapon.tick(delta):
		Audio.play("ui", 0.8)
	combat_time = maxf(0.0, combat_time - delta)
	since_damage += delta
	invulnerable -= delta
	if action_time > 0.0:
		action_time -= delta
		if action_time <= 0.0:
			if action == "death":
				died.emit()
			action = ""
			swinging = ""
	if downed:
		bleed -= delta
		if bleed <= 0.0:
			downed = false
			action = "death"
			action_time = 0.1
	if Game.admin:
		if downed:
			revive()
		if health <= 0.0 and action == "death":
			action = ""
			action_time = 0.0
		health = 100.0
		hunger = 100.0
		thirst = 100.0
		stamina = 100.0
		mana = 100.0
		exhausted = false
	var flying := Game.admin and not grounded
	var dead := health <= 0.0
	rig.look(input.look)
	if input.camera:
		rig.first_person = not rig.first_person
		Audio.play("ui", 1.2)
	var move := input.move.limit_length(1.0) if not dead else Vector2.ZERO
	var fwd := rig.forward()
	var right := fwd.cross(Vector3.UP)
	var wish := fwd * move.y + right * move.x
	var aiming := input.aim and weapon.kind() in ["gun", "bow"] and not dead

	if input.crouch != crouching and grounded and not flying:
		crouching = input.crouch
	var sprinting := input.sprint and move.length() > 0.5 and not crouching and not aiming and not exhausted and combat_time <= 0.0
	if sprinting:
		stamina = maxf(0.0, stamina - 16.0 * delta)
		exhausted = stamina <= 0.0
	else:
		stamina = minf(100.0, stamina + (14.0 if hunger > 0.0 and thirst > 0.0 else 6.0) * delta)
		if stamina > 25.0:
			exhausted = false
	mana = minf(100.0, mana + 7.0 * delta)
	if not Game.admin:
		hunger = maxf(0.0, hunger - delta * (0.11 if sprinting else 0.075))
		thirst = maxf(0.0, thirst - delta * (0.16 if sprinting else 0.1))
	if not dead:
		if hunger > 25.0 and thirst > 25.0 and since_damage > 6.0:
			health = minf(100.0, health + 1.6 * delta)
		elif hunger <= 0.0 or thirst <= 0.0:
			health = maxf(5.0, health - 0.8 * delta)

	var top := RUN
	if crouching:
		top = CROUCH
	elif sprinting:
		top = SPRINT
	elif aiming or action in ["melee", "reload", "cast"]:
		top = WALK
	elif action in ["interact", "hurt"]:
		top = 1.2
	if flying:
		top = FLY_SIDEWAYS
	var target := wish * top
	velocity.x = move_toward(velocity.x, target.x, 28.0 * delta) + knocked.x
	velocity.z = move_toward(velocity.z, target.z, 28.0 * delta) + knocked.z
	if input.jump and grounded and not crouching and not dead:
		velocity.y = JUMP
		grounded = false
		stamina = maxf(0.0, stamina - 6.0)
	if Game.admin and not grounded and not dead:
		# hold jump to climb, hold crouch to sink, let go to hover
		velocity.y = FLY_UPWARD if input.up else (-FLY_UPWARD if input.down else (velocity.y - GRAVITY * delta if input.jump else 0.0))
	else:
		velocity.y -= GRAVITY * delta
	var was_grounded := grounded
	move_and_slide()
	velocity.x -= knocked.x
	velocity.z -= knocked.z
	knocked = knocked.move_toward(Vector3.ZERO, 30.0 * delta)
	var floor_y := gen.height(position.x, position.z)
	if position.y <= floor_y or (was_grounded and velocity.y <= 0.0 and position.y - floor_y < 0.35):
		position.y = floor_y
		velocity.y = 0.0
		grounded = true
	else:
		grounded = false
	if Game.admin and position.y > floor_y + FLY_CEILING:
		position.y = floor_y + FLY_CEILING
	var flat := Vector2(velocity.x, velocity.z).length()

	if not dead:
		_actions(aiming)
	_impact(delta)
	_footsteps(flat * delta, sprinting)

	if camp and Vector2(position.x - Camp.FIRE_POS.x, position.z - Camp.FIRE_POS.z).length() < 0.6 and grounded and not dead:
		burn_timer -= delta
		if burn_timer <= 0.0:
			burn_timer = 0.8
			hurt(12.0)
			message.emit("The fire burns!")
	else:
		burn_timer = 0.0

	var face_aim := aiming or combat_time > 0.0 or rig.first_person
	if not dead:
		var want := fwd if face_aim else (wish if wish.length() > 0.1 else facing)
		var heading := lerp_angle(atan2(facing.x, facing.z), atan2(want.x, want.z), minf(1.0, delta * 16.0))
		facing = Vector3(sin(heading), 0.0, cos(heading))
	_animate(delta, flat, aiming, sprinting)
	rig.zoom = weapon.def().get("zoom", 50.0)
	rig.underground = position.x > WorldGen.UNDER_X
	lamp.visible = rig.underground
	rig.update_view(delta, position, crouching, aiming, flat if grounded else 0.0, floor_y)
	sprite.visible = not rig.first_person
	var boom := rig.camera.global_position.distance_to(position + Vector3(0, 1.4, 0))
	sprite.material.set_shader_parameter("opacity", clampf((boom - 0.5) / 1.8, 0.0, 1.0))
	sprite.material.set_shader_parameter("flash", clampf(0.6 - since_damage * 3.0, 0.0, 0.6))
	shadow.position.y = floor_y - position.y + 0.03
	_find_interactable()
	if input.interact and focused and not dead and action == "":
		start_action("interact")
		focused.interact(self)
	input.consume()

func _actions(aiming: bool) -> void:
	if input.slot >= 0 and input.slot < Inventory.HOTBAR and input.slot != inv.selected:
		inv.selected = input.slot
		_switched()
	if input.swap and action != "melee":
		inv.cycle()
		_switched()
	if input.heal:
		quick_heal()
	if input.reload and weapon.try_reload():
		start_action("reload", weapon.def()["reload"])
		Audio.play("reload")
	var kind := weapon.kind()
	if input.melee and kind != "melee":
		_quick_melee()
		return
	if not (input.fire or input.melee):
		return
	# one press, one shot, unless the weapon is automatic or swung
	if kind in ["gun", "bow"] and not input.pressed and not weapon.def().get("auto", false):
		return
	if kind == "melee":
		if action != "reload" and weapon.try_use():
			_begin_swing(weapon.id())
	elif kind == "magic":
		var cost: float = weapon.def()["mana"]
		if weapon.busy():
			return
		if mana < cost:
			weapon.cooldown = 0.5
			Audio.play("deny")
			message.emit("Not enough mana")
		elif weapon.try_use():
			mana -= cost
			start_action("cast")
			pending = 0.22
			pending_id = weapon.id()
			combat_time = 1.2
	elif kind in ["gun", "bow"]:
		if weapon.try_use():
			_shoot(aiming)
		elif not weapon.busy() and weapon.mag() == 0:
			if weapon.try_reload():
				start_action("reload", weapon.def()["reload"])
				Audio.play("reload")
			else:
				weapon.cooldown = 0.4
				Audio.play("empty")
				message.emit(Lang.t("Out of %s") % Items.title(weapon.def()["ammo"]).to_lower())
	elif input.pressed and inv.held().has("id"):
		consume_slot(inv.selected)

func _switched() -> void:
	weapon.cancel()
	weapon.cooldown = 0.2
	action = ""
	action_time = 0.0
	swinging = ""
	pending = -1.0
	inv.changed.emit()
	Audio.play("ui", 0.7)

## The melee button works whatever you are holding.
func _quick_melee() -> void:
	if weapon.cooldown > 0.0 and action == "melee":
		return
	var best := ""
	for i in Inventory.HOTBAR:
		var id: String = inv.slots[i].get("id", "")
		if Items.is_weapon(id) and Items.WEAPONS[id]["type"] == "melee" and (best == "" or Items.WEAPONS[id]["dmg"] > Items.WEAPONS[best]["dmg"]):
			best = id
	if best == "" or action == "melee":
		return
	weapon.cancel()
	weapon.cooldown = Items.WEAPONS[best]["delay"]
	swinging = best
	_begin_swing(best)

func _begin_swing(id: String) -> void:
	var delay: float = Items.WEAPONS[id]["delay"]
	start_action("melee")
	sprite.speed = 1.0
	action_time = minf(sprite.duration("melee"), maxf(delay, 0.3))
	combat_time = 0.8
	pending = action_time * 0.45
	pending_id = id
	Audio.play("swing", randf_range(0.9, 1.1) * clampf(0.6 / delay, 0.75, 1.3))

func aim_direction(spread: float) -> Vector3:
	var b := rig.camera.global_basis
	return (-b.z + b.x * randf_range(-spread, spread) + b.y * randf_range(-spread, spread)).normalized()

## Where the crosshair is pointing, seen from the muzzle rather than the camera.
func _aim_point(reach: float) -> Vector3:
	var cam := rig.camera.global_position
	var dir := -rig.camera.global_basis.z
	var start := cam + dir * cam.distance_to(position + Vector3(0, 1.4, 0))
	var q := PhysicsRayQueryParameters3D.create(start, start + dir * reach, 1 | 8)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position if hit else start + dir * reach

func muzzle() -> Vector3:
	return position + Vector3(0, 1.0 if crouching else 1.35, 0) + facing * 0.7

func _shoot(aiming: bool) -> void:
	var w := weapon.def()
	start_action("shoot")
	action_time = minf(action_time, maxf(w["delay"], 0.1))
	combat_time = 1.2
	var quiet: bool = w.get("quiet", false)
	var heavy: bool = w["dmg"] * w.get("pellets", 1) > 80
	if quiet:
		Audio.play("bow", randf_range(0.95, 1.05))
	else:
		Audio.play("shot", randf_range(0.94, 1.06) * (0.7 if heavy else (1.25 if w.get("auto", false) else 1.0)), 0.8)
	Settings.vibrate(60 if heavy else 30)
	var spread: float = w["spread"] * (0.35 if aiming else 1.0)
	if crouching:
		spread *= 0.6
	var kick := 0.05 if heavy else 0.02
	rig.kick += kick * (0.6 if aiming else 1.0)
	Game.add_shake(0.09 if heavy else 0.02)
	var from := muzzle()
	if not quiet:
		Fx.pop(from, Color(1.0, 0.8, 0.4, 0.95), 1.1 if heavy else 0.7, 0.08)
		Fx.light(from, Color(1.0, 0.75, 0.4), 2.5, 5.0, 0.08)
		Fx.burst(from, Color(1.0, 0.85, 0.4), 4, 2.0, 0.025, -5.0, 0.3, true)
		for c in get_tree().get_nodes_in_group("creature"):
			c.hear(position, 24.0)
	if w.has("proj"):
		var dir := (_aim_point(60.0) - from).normalized()
		dir = (dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		var dmg: float = w["dmg"]
		Projectile.fire(w["proj"], from, dir * float(w["speed"]), dmg, true, {"blast": w.get("blast", 0.0), "burn": w.get("burn", 0.0)})
		Net.send_shot(w["proj"], from, dir * float(w["speed"]))
		return
	var cam := rig.camera
	for i in w.get("pellets", 1):
		_attack_ray(cam.global_position, aim_direction(spread), w.get("range", 85), w["dmg"], from, {})

## The swing or spell that was started a moment ago takes effect.
func _impact(delta: float) -> void:
	if pending < 0.0:
		return
	pending -= delta
	if pending >= 0.0:
		return
	var w: Dictionary = Items.WEAPONS[pending_id]
	if w["type"] == "magic":
		_cast(w)
	else:
		_swing(w)

func _swing(w: Dictionary) -> void:
	var fwd := rig.forward()
	var eye := position + Vector3(0, 1.0, 0)
	var reach: float = w["reach"]
	var color := Color(1.0, 0.85, 0.35, 0.9) if w.get("holy", false) else Color(0.95, 0.97, 1.0, 0.55)
	Fx.slash(eye + Vector3(0, 0.1, 0), rig.yaw, color, reach)
	var opts := {"knock": w.get("knock", 0.0), "mine": w.get("mine", 0), "holy": w.get("holy", false)}
	var victims := []
	for c in get_tree().get_nodes_in_group("creature"):
		if not c.alive():
			continue
		var to: Vector3 = c.global_position - position
		to.y = 0.0
		var d: float = to.length() - c.radius
		if d < reach and (to.normalized().dot(fwd) > 0.45 or d < 0.3):
			victims.append([d, c])
	victims.sort_custom(func(a, b): return a[0] < b[0])
	if not w.get("cleave", false) and victims.size() > 1:
		victims.resize(1)
	for v in victims:
		var dmg: float = w["dmg"]
		var o := opts.duplicate()
		if randf() < w.get("crit", 0.05):
			dmg *= 2.0
			o["crit"] = true
		v[1].hit(dmg, fwd, o)
		Fx.burst(v[1].global_position + Vector3(0, v[1].height * 0.55, 0), Color(0.65, 0.1, 0.14), 9, 2.4)
	for n in get_tree().get_nodes_in_group("can"):
		var to: Vector3 = n.global_position - eye
		if to.length() < reach and Vector3(to.x, 0, to.z).normalized().dot(fwd) > 0.5:
			n.hit(fwd)
			victims.append([0, n])
	if not victims.is_empty():
		Audio.play("hit", randf_range(0.9, 1.1))
		Game.add_shake(0.06 + w.get("knock", 0.0) * 0.012)
		Settings.vibrate(25)
	else:
		_harvest(w, fwd)
	if w.get("wave", false):
		Projectile.fire("wave", position + Vector3(0, 1.0, 0) + fwd, fwd * 18.0, w["dmg"] * 0.5, true, {"pierce": true, "life": 0.6})
		Net.send_shot("wave", position + Vector3(0, 1.0, 0) + fwd, fwd * 18.0)

## Hitting trees, boulders and bushes gives materials.
func _harvest(w: Dictionary, fwd: Vector3) -> void:
	var e: Dictionary = Game.main.chunks.resource_near(position, fwd, w["reach"] + 0.3, ["tree", "rock"])
	if e.is_empty():
		return
	var at: Vector3 = e["pos"] + Vector3(0, 0.9, 0)
	var power := 0
	var got := []
	if e["kind"] == "tree":
		power = w.get("chop", 0)
		got = [["log", maxi(1, power)]]
		if power == 0:
			got = [["stick", 1]]
			power = 1 if randf() < 0.25 else 0
	else:
		power = w.get("mine", 0)
		got = [["stone", maxi(1, power)]]
		if randf() < 0.22 * power:
			got.append(["iron_ore", 1])
		if power >= 3 and randf() < 0.06:
			got.append(["crystal", 1])
		if power == 0:
			message.emit("You need a pickaxe, crowbar or sledgehammer for stone")
			got = []
	Audio.play("hit", 0.65)
	Fx.burst(at, Color(0.55, 0.4, 0.24) if e["kind"] == "tree" else Color(0.6, 0.58, 0.62), 10, 2.6)
	for g in got:
		var left := inv.add(g[0], g[1])
		if left < g[1]:
			Game.main.on_collected(g[0], g[1] - left)
	e["hp"] -= maxi(power, 0)
	if e["hp"] <= 0:
		Game.main.chunks.deplete(e)
		Fx.burst(at + Vector3(0, 1.0, 0), Color(0.35, 0.55, 0.22) if e["kind"] == "tree" else Color(0.5, 0.48, 0.52), 40, 3.5, 0.12, -5.0, 1.0)
		Audio.play("boom", 1.8, 0.25)

func _cast(w: Dictionary) -> void:
	var from := muzzle() + Vector3(0, 0.15, 0)
	var dir := (_aim_point(45.0) - from).normalized()
	Game.add_shake(0.06)
	match w["spell"]:
		"fire":
			Audio.play("cast_fire", randf_range(0.9, 1.1))
			Fx.pop(from, Color(1.0, 0.55, 0.15), 1.6)
			Projectile.fire("fire", from, dir * 20.0, w["dmg"], true, {"blast": 3.0, "burn": 3.0})
			Net.send_shot("fire", from, dir * 20.0)
		"frost":
			Audio.play("cast_ice", randf_range(0.9, 1.15), 0.8)
			Fx.pop(from, Color(0.5, 0.85, 1.0), 1.2)
			for a in [-0.11, 0.0, 0.11]:
				var d := dir.rotated(Vector3.UP, a)
				Projectile.fire("frost", from, d * 28.0, w["dmg"], true, {"slow": 3.0, "life": 0.9})
				Net.send_shot("frost", from, d * 28.0)
		"storm":
			Audio.play("zap", randf_range(0.9, 1.1))
			_chain(from, dir, w["dmg"])
		"void":
			Audio.play("void")
			Fx.pop(from, Color(0.7, 0.3, 1.0), 2.0, 0.4)
			Projectile.fire("void", from, dir * 7.0, w["dmg"], true, {"life": 3.0, "pierce": true})
			Net.send_shot("void", from, dir * 7.0)

## Lightning jumps to the nearest enemy in front, then on to others close by.
func _chain(from: Vector3, dir: Vector3, dmg: float) -> void:
	var hit := []
	var at := from
	for jump in 5:
		var best: Creature = null
		var bd := 18.0 if jump == 0 else 7.0
		for c in get_tree().get_nodes_in_group("creature"):
			if not c.alive() or c in hit:
				continue
			var p: Vector3 = c.global_position + Vector3(0, c.height * 0.55, 0)
			var d := at.distance_to(p)
			if d < bd and (jump > 0 or (p - from).normalized().dot(dir) > 0.9):
				bd = d
				best = c
		if best == null:
			break
		var p := best.global_position + Vector3(0, best.height * 0.55, 0)
		Fx.lightning(at, p)
		best.hit(dmg * pow(0.8, jump), (p - at).normalized(), {"magic": true, "slow": 0.4})
		hit.append(best)
		at = p
	if hit.is_empty():
		Fx.lightning(from, _aim_point(14.0))
	Fx.light(from, Color(0.75, 0.65, 1.0), 3.0, 9.0, 0.2)

func _attack_ray(cam_from: Vector3, dir: Vector3, length: float, dmg: float, muzzle_at: Vector3, opts: Dictionary) -> void:
	var q := PhysicsRayQueryParameters3D.create(cam_from, cam_from + dir * length, 1 | 2 | 8)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var point := cam_from + dir * length
	var color := Color(0.62, 0.45, 0.3)
	var found := false
	var body: Object = null
	if hit:
		point = hit.position
		found = true
		body = hit.collider
	# the terrain has no collider, so march the ray against the height function
	var reach := cam_from.distance_to(point)
	var d := 1.0
	while d < reach:
		var p := cam_from + dir * d
		if p.y < gen.height(p.x, p.z):
			point = p
			found = true
			body = null
			color = Color(0.45, 0.36, 0.24)
			break
		d += 0.7
	if body is Creature:
		# falloff for spread weapons
		var scale := 1.0 if length > 50.0 else clampf(1.3 - cam_from.distance_to(point) / length, 0.35, 1.0)
		body.hit(dmg * scale, dir, opts)
		color = Color(0.65, 0.1, 0.14)
	elif body and body.has_meta("target"):
		body.get_meta("target").hit(dir)
		color = Color(1.0, 0.85, 0.4)
	Fx.tracer(muzzle_at, point)
	if found:
		Fx.burst(point, color, 8, 2.4, 0.035)

func _footsteps(distance: float, sprinting: bool) -> void:
	if not grounded or health <= 0.0:
		return
	step_distance += distance
	var stride := 1.7 if sprinting else (0.8 if crouching else 1.3)
	if step_distance > stride:
		step_distance = 0.0
		var indoors := (absf(position.x) < 3.6 and position.z < -4.3 and position.z > -12.0) or position.x > WorldGen.UNDER_X
		Audio.play("step_%s%d" % ["wood" if indoors else "grass", randi() % 3], randf_range(0.9, 1.1), 0.35 if crouching else 0.7)
		if sprinting and not indoors:
			Fx.burst(position + Vector3(0, 0.05, 0), Color(0.55, 0.45, 0.3), 4, 0.9, 0.05, -2.0, 0.35)

func _animate(delta: float, flat: float, aiming: bool, sprinting: bool) -> void:
	var anim := "idle"
	var rate := 1.0
	if action == "death":
		anim = "death"
	elif action in ["hurt", "reload", "melee", "interact", "cast"]:
		anim = action
	elif action == "shoot" and flat < 0.4 and not crouching:
		anim = "shoot"
	elif not grounded:
		anim = "jump"
	elif crouching:
		anim = "crouch_walk" if flat > 0.2 else "crouch_idle"
		rate = clampf(flat / CROUCH, 0.6, 1.3)
	elif aiming or (combat_time > 0.0 and weapon.kind() in ["gun", "bow"]):
		anim = "aim_walk" if flat > 0.2 else "aim"
		rate = clampf(flat / WALK, 0.7, 1.6)
	elif sprinting and flat > 4.5:
		anim = "sprint"
	elif flat > 2.8:
		anim = "run"
		rate = flat / RUN
	elif flat > 0.2:
		anim = "walk"
		rate = clampf(flat / WALK, 0.5, 1.5)
	sprite.set_weapon(shown_weapon())
	sprite.play(anim, rate)
	sprite.forced_frame = -1
	if anim == "jump":
		sprite.forced_frame = 1 if velocity.y > 3.0 else (2 if velocity.y > 0.0 else (3 if velocity.y > -3.0 else 4))
	elif anim == "melee":
		var total := clampf(Items.WEAPONS[pending_id]["delay"], 0.3, sprite.duration("melee")) if Items.is_weapon(pending_id) else sprite.duration("melee")
		sprite.forced_frame = clampi(int((1.0 - action_time / total) * 6.0), 0, 5)
	sprite.advance(delta, facing, rig.camera.global_basis)

func _find_interactable() -> void:
	focused = null
	var best := 99.0
	var fwd := rig.forward()
	for n in get_tree().get_nodes_in_group("interactable"):
		if not n.enabled or not n.is_visible_in_tree():
			continue
		var to: Vector3 = n.global_position - position
		var flat := Vector2(to.x, to.z).length()
		if flat > n.reach or absf(to.y) > 2.5:
			continue
		var score := flat * 0.5 - Vector3(to.x, 0, to.z).normalized().dot(fwd) * 2.0
		if (Vector3(to.x, 0, to.z).normalized().dot(fwd) > 0.1 or flat < 0.8) and score < best:
			best = score
			focused = n
	if focused == null and Game.main.chunks.active:
		var e: Dictionary = Game.main.chunks.resource_near(position, fwd, 1.8, ["bush"])
		if not e.is_empty():
			gather_target = e
			gather_use.prompt = "Gather"
			focused = gather_use

func gather() -> void:
	if gather_target.is_empty():
		return
	var id := "herb" if randf() < 0.55 else "berry"
	var n := randi_range(1, 2)
	var left := inv.add(id, n)
	if left < n:
		message.emit("+%d %s" % [n - left, Items.title(id)])
		Game.main.on_collected(id, n - left)
	Audio.play("pickup")
	Fx.burst(gather_target["pos"] + Vector3(0, 0.6, 0), Color(0.45, 0.7, 0.3), 12, 1.6, 0.05)
	Game.main.chunks.deplete(gather_target)
	gather_target = {}
