extends Node
## Automated checks: rules, world, saving, every weapon, the whole story,
## all ten dungeon floors and the touch interface, run on the real game.
## Run: godot --fixed-fps 60 res://tests/tests.tscn   (exit code = number of failures)

var game: Node
var p: Player
var failures := 0
var passed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame

func _ready() -> void:
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps; only logic is tested here
	var backup: Dictionary = Settings.values.duplicate(true)
	Settings.values["language"] = "en"
	TranslationServer.set_locale("en")
	_rules()
	_world()
	_saving()
	_dungeon_plans()
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	p = game.player
	await frames(5)
	await _weapons()
	await _story()
	await _side_jobs()
	await _reload_check()
	await _touch()
	await _chat_and_admin()
	await _mongolian()
	Settings.values = backup
	Settings.store()
	print("\n%d passed, %d failed" % [passed, failures])
	get_tree().quit(failures)

# ------------------------------------------------------------------ rules

func _rules() -> void:
	print("[items and crafting]")
	var all: Array = Items.WEAPONS.keys() + Items.OTHER.keys() + Items.FOOD.keys() + Items.ARMOR.keys()
	var missing := all.filter(func(id): return not ResourceLoader.exists("res://assets/icons/items/%s.png" % id))
	check(missing.is_empty(), "all %d items have an icon %s" % [all.size(), str(missing)])
	check(Items.WEAPONS.size() >= 28, "%d weapons (%d magic)" % [Items.WEAPONS.size(), Items.WEAPONS.values().filter(func(w): return w["type"] == "magic").size()])
	missing = Items.WEAPONS.keys().filter(func(id): return not ResourceLoader.exists("res://assets/sprites/weapons/%s.png" % id) \
		or not (ResourceLoader.exists("res://assets/sprites/viewmodel/%s.png" % id) or id == "pistol"))
	check(missing.is_empty(), "every weapon has a held sprite and a first-person sprite %s" % str(missing))
	var wrong := []
	for i in Recipes.LIST.size():
		if Recipes.find(Recipes.layout(i)) != i:
			wrong.append(Recipes.LIST[i][0])
		for id in Recipes.needs(i):
			if not Items.exists(id):
				wrong.append("unknown ingredient " + id)
	check(wrong.is_empty(), "all %d recipes are distinct and use real items %s" % [Recipes.LIST.size(), str(wrong)])
	var inv := Inventory.new()
	check(inv.add("log", 70) == 0 and inv.count("log") == 70 and inv.slots[2]["n"] == 6, "stacks fill up to their limit")
	check(inv.remove("log", 40) and inv.count("log") == 30 and not inv.remove("log", 31), "removing takes exactly what is asked")
	inv.clear()
	for i in Inventory.SIZE:
		inv.add("hatchet")
	check(inv.add("hatchet") == 1 and inv.add("log", 3) == 3, "a full pack refuses more")
	for cost in Story.TRADES.values():
		for t in cost:
			if not (Items.exists(t[0]) and Items.exists(t[2])):
				check(false, "trade uses unknown item " + str(t))

	print("[weapon rules]")
	inv.clear()
	inv.add("pistol", 1, {"mag": 9})
	inv.add("ammo_pistol", 20)
	var w := WeaponState.new(inv)
	check(w.try_use() and w.mag() == 8, "firing spends one round")
	check(not w.try_use(), "cooldown blocks an immediate second shot")
	w.tick(0.3)
	check(w.try_reload() and not w.try_use(), "cannot fire while reloading")
	w.tick(1.4)
	check(w.mag() == 9 and w.reserve() == 19, "reload takes only what is missing")

func _world() -> void:
	print("[world generation]")
	var a := WorldGen.new(4242)
	var b := WorldGen.new(4242)
	var c := WorldGen.new(9)
	var same := true
	for k in [Vector2i(0, 0), Vector2i(3, -5), Vector2i(-40, 77), Vector2i(1000, -1000)]:
		same = same and var_to_str(a.chunk_population(k.x, k.y, 1.0)) == var_to_str(b.chunk_population(k.x, k.y, 1.0))
	check(same, "same seed gives identical chunks, including far away")
	check(var_to_str(a.chunk_population(3, 3, 1.0)) != var_to_str(c.chunk_population(3, 3, 1.0)), "different seed differs")
	var flat := []
	for id in WorldGen.SITES:
		var at := a.site(id)
		if absf(a.height(at.x + 3.0, at.z + 2.0) - at.y) > 0.4:
			flat.append(id)
	check(flat.is_empty(), "the ground is level at every story place %s" % str(flat))
	var houses := 0
	for x in range(-10, 10):
		for z in range(-10, 10):
			houses += 0 if a.house(x, z).is_empty() else 1
	check(houses > 15, "lone houses are scattered through the world (%d in 400 chunks)" % houses)

func _saving() -> void:
	print("[saving]")
	var path := "user://test_save.dat"
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(path + suffix)
	var first := {"seed": 1, "position": Vector3(1, 2, 3), "crates": [0, 2]}
	check(SaveSystem.write(first, path) and SaveSystem.read(path) == first, "round trip keeps types")
	var second := first.duplicate()
	second["seed"] = 2
	SaveSystem.write(second, path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("garbage from a crash")
	f.close()
	check(SaveSystem.read(path) == first, "corrupted save falls back to the previous copy")
	f = FileAccess.open(path + ".bak", FileAccess.WRITE)
	f.store_string("also garbage")
	f.close()
	check(SaveSystem.read(path).is_empty(), "two bad copies are rejected, not loaded")

func _dungeon_plans() -> void:
	print("[undercroft layouts]")
	var bad := []
	var d := Dungeon.new()
	for s in [1, 1987, 4242, 77, 999999]:
		for floor_number in range(1, Dungeon.LAYERS + 1):
			d.plan(floor_number, s)
			if d.rooms.size() < 4:
				bad.append("seed %d floor %d: %d rooms" % [s, floor_number, d.rooms.size()])
				continue
			for i in range(1, d.rooms.size()):
				if d.astar.get_id_path(d.rooms[0].get_center(), d.rooms[i].get_center()).is_empty():
					bad.append("seed %d floor %d: room %d cut off" % [s, floor_number, i])
	d.free()
	check(bad.is_empty(), "every room on all 10 floors can be reached, over 5 seeds %s" % str(bad.slice(0, 4)))

# ------------------------------------------------------------------ helpers

func creatures() -> Array:
	return get_tree().get_nodes_in_group("creature").filter(func(c): return c.alive())

func tp(pos: Vector3) -> void:
	p.position = Vector3(pos.x, game.gen.height(pos.x, pos.z), pos.z)
	p.velocity = Vector3.ZERO
	if game.dungeon.layer == 0:
		game.chunks.update_focus(p.position)
		game.chunks.build_now(9)

func face(target: Vector3) -> void:
	var d := target - p.position
	game.rig.yaw = atan2(-d.x, -d.z)
	p.facing = Vector3(d.x, 0, d.z).normalized()

func clear_dialogue() -> void:
	for i in 60:
		if not game.dialogue.visible or game.dialogue.asking:
			return
		game.dialogue.advance()
		await frames(1)

func choose(i: int) -> bool:
	if not game.dialogue.asking or i < 0 or i >= game.dialogue.choices.get_child_count():
		return false
	game.dialogue.choices.get_child(i).pressed.emit()
	await frames(2)
	return true

func kill(c: Creature) -> void:
	if c.kind == "rook":
		while c.alive():
			c.hit(60.0, Vector3.FORWARD, {"magic": true})
	else:
		c.hit(999999.0, Vector3.FORWARD, {"magic": true})

func use(prompt: String, near: Vector3, radius := 12.0) -> bool:
	for n in get_tree().get_nodes_in_group("interactable"):
		if n.enabled and n.prompt == prompt and n.global_position.distance_to(near) < radius:
			n.interact(p)
			await frames(2)
			return true
	return false

func wait_for(condition: Callable, limit := 900) -> bool:
	for i in limit:
		if condition.call():
			return true
		p.invulnerable = 60.0
		p.health = 100.0
		await clear_dialogue()
		await frames(1)
	return condition.call()

func fight_encounter(id: String) -> bool:
	var at: Vector3 = game.spawner.anchor(id)
	tp(at + Vector3(0, 0, 14))
	await clear_dialogue()
	if not await wait_for(func(): return game.spawner.active.has(id) or id in game.story.flags["cleared"]):
		return false
	await frames(3)
	for c in creatures():
		if c.encounter == id:
			kill(c)
	await frames(3)
	return true

# ------------------------------------------------------------------ weapons

func _weapons() -> void:
	print("[weapons in play]")
	game.start_new(3, 1987)
	await frames(20)
	await clear_dialogue()
	var dud := []
	var spot := Vector3(40, 0, 30)
	for id in Items.WEAPONS:
		game.spawner.reset()
		await frames(2)
		tp(spot)
		p.inv.clear()
		p.inv.add(id)
		var w: Dictionary = Items.WEAPONS[id]
		if w.has("ammo"):
			p.inv.add(w["ammo"], 30)
		p.mana = 100.0
		p.weapon.cancel()
		p.weapon.cooldown = 0.0
		p.action = ""
		p.action_time = 0.0
		p.invulnerable = 999.0
		var reach: float = minf(w.get("reach", 8.0) * 0.8, 8.0) if w["type"] != "magic" else 5.0
		var dummy: Creature = game.spawner.spawn("brute", spot + Vector3(0, 0, -reach - 0.6))
		dummy.puppet = false
		dummy.max_hp = 99999.0
		dummy.hp = 99999.0
		dummy.def = dummy.def.duplicate()
		dummy.def["speed"] = 0.0
		dummy.def["run"] = 0.0
		dummy.def["dmg"] = 0
		dummy.def["sight"] = 0.0
		face(dummy.position)
		game.rig.first_person = true
		var eye: Vector3 = p.position + Vector3(0, 1.6, 0)
		var to: Vector3 = dummy.position + Vector3(0, 1.0, 0) - eye
		game.rig.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		await frames(5)
		p.input.aim = true
		await frames(12)
		p.input.fire = true
		p.input.pressed = true
		await frames(4)
		p.input.fire = false
		await frames(100)
		p.input.aim = false
		if not is_instance_valid(dummy) or dummy.hp >= 99999.0:
			dud.append(id)
		# third person pose of the same weapon
		game.rig.first_person = false
		await frames(3)
		if p.sprite.weapon != id:
			dud.append(id + " not shown in hand")
	check(dud.is_empty(), "all %d weapons damage an enemy and appear in hand %s" % [Items.WEAPONS.size(), str(dud)])
	p.inv.clear()
	p.inv.add("iron_vest")
	p.consume_slot(0)
	p.health = 100.0
	p.invulnerable = 0.0
	p.hurt(50.0)
	check(p.inv.armor == "iron_vest" and absf(p.health - 69.0) < 0.5, "a vest blocks part of the damage (health %.1f)" % p.health)
	p.inv.clear()
	p.inv.add("bandage", 2)
	p.health = 40.0
	p.quick_heal()
	check(p.health == 75.0 and p.inv.count("bandage") == 1, "the heal button uses a bandage")

# ------------------------------------------------------------------ story

func _harvest_logs(n: int) -> bool:
	p.inv.add("hatchet")
	for i in Inventory.HOTBAR:
		if p.inv.slots[i].get("id", "") == "hatchet":
			p.inv.selected = i
	p.weapon.cancel()
	for attempt in 60:
		if p.inv.count("log") >= n:
			return true
		var tree := {}
		var best := 1.0e9
		for list in game.chunks.resources.values():
			for e in list:
				var d: float = e["pos"].distance_to(p.position)
				if e["kind"] == "tree" and d < best:
					best = d
					tree = e
		if tree.is_empty():
			return false
		tp(tree["pos"] + Vector3(0, 0, 1.0))
		face(tree["pos"])
		p.input.fire = true
		p.input.pressed = true
		await frames(200)
		p.input.fire = false
		await clear_dialogue()
	return p.inv.count("log") >= n

func _craft(output: String) -> bool:
	for i in Recipes.LIST.size():
		if Recipes.LIST[i][0] == output:
			var before := p.inv.count(output)
			game.bag._fill(i)
			game.bag._craft(false)
			return p.inv.count(output) > before
	return false

func _records_and_pages() -> void:
	for spec in [["shrine", "Read the torn page"], ["grave", "Read the torn page"]]:
		var at: Vector3 = game.gen.site(spec[0])
		tp(at + Vector3(0, 0, 6))
		await frames(3)
		await use(spec[1], at)
		await clear_dialogue()

func _story() -> void:
	print("[the whole story, start to ending]")
	game.to_title(false)
	for i in range(1, 4):
		for suffix in ["", ".bak"]:
			DirAccess.remove_absolute(SaveSystem.slot_path(i) + suffix)
	game.start_new(1, 1987)
	await frames(30)
	var story: Story = game.story
	var words := 0
	for s in Story.STEPS:
		for line in s.get("say", []) + s.get("intro", []):
			words += String(line[1]).split(" ").size()
	print("        %d story steps, %d words of dialogue in them" % [Story.STEPS.size(), words])
	var guard := 0
	while not story.finished() and guard < 80:
		guard += 1
		var at_index := story.index
		var s: Dictionary = story.step()
		p.invulnerable = 60.0
		p.health = 100.0
		await clear_dialogue()
		match s["type"]:
			"interact":
				match s["arg"]:
					"radio":
						game.camp.radio_used.emit()
					"antenna":
						for id in s["need"]:
							p.inv.add(id, s["need"][id])
						tp(game.gen.site("village") + Vector3(4.5, 0, 9))
						await frames(3)
						check(await use("Repair antenna", p.position), "the antenna can be used")
					"armory":
						var fort: Vector3 = game.gen.site("fort")
						tp(fort + Vector3(-9, 0, 0))
						await frames(3)
						check(await use("Armory door", p.position), "the armory door can be used")
					"record":
						var inside: Vector3 = game.gen.site("fort") + Vector3(-13, 0, -2)
						tp(inside)
						await frames(3)
						check(await use("Ilse's record", p.position), "Ilse's record can be played")
			"crate":
				for i in 3:
					game.camp.open_crate(i, true)
			"can":
				for attempt in 8:
					if story.index != at_index:
						break
					for n in get_tree().get_nodes_in_group("can"):
						n.hit(Vector3.LEFT)
					await frames(420)
			"collect":
				if s["arg"] == "log":
					check(await _harvest_logs(s["n"]), "chopping trees gives logs")
				elif s["arg"] == "herb":
					for attempt in 30:
						if story.index != at_index:
							break
						var bush := {}
						for list in game.chunks.resources.values():
							for e in list:
								if e["kind"] == "bush" and (bush.is_empty() or e["pos"].distance_to(p.position) < bush["pos"].distance_to(p.position)):
									bush = e
						tp(bush["pos"] + Vector3(0, 0, 0.9))
						face(bush["pos"])
						p.action = ""
						p.action_time = 0.0
						await frames(3)
						p.input.interact = true
						await frames(50)
					check(p.inv.count("herb") >= s["n"], "herbs can be gathered from bushes")
				else:
					game.spawner.reset()
					for i in 12:
						if story.index != at_index:
							break
						var boar: Creature = game.spawner.spawn("boar", p.position + Vector3(3, 0, 0))
						kill(boar)
						await frames(3)
						for drop in get_tree().get_nodes_in_group("pickup"):
							if not is_instance_valid(drop):
								continue
							tp(drop.position)
							await frames(45)
					check(p.inv.count("meat_raw") >= 1, "hunting drops meat that can be picked up")
			"craft":
				game.open_bag()
				check(game.state == "bag", "the bag opens")
				var made := _craft("plank") and _craft("stick") and _craft("baseball_bat")
				game.bag.close()
				check(made, "logs become planks, sticks and then a baseball bat at the table")
			"encounter":
				check(await fight_encounter(s["arg"]), "encounter %s appears when approached" % s["arg"])
			"waves":
				for wave in s["arg"]:
					check(await fight_encounter(wave), "%s attacks the village" % wave)
					await frames(3)
			"reach":
				tp(game.gen.site(s["arg"]) + Vector3(2, 0, 4))
			"talk":
				for id in s.get("take", {}):
					p.inv.add(id, maxi(0, s["take"][id] - p.inv.count(id)))
				game.talk(s["arg"])
				if s["arg"] == "rook":
					check(await choose(0), "Rook's fate is offered as a choice")
			"record":
				for id in ["truck", "tower", "hunters"]:
					if not "log_" + id in story.flags["records"]:
						await fight_encounter("log_" + id)
						var at: Vector3 = game.gen.site(id)
						tp(at + Vector3(0, 0, 5))
						await frames(3)
						check(await use("Take the relay log", at), "relay log at the %s" % id)
						await clear_dialogue()
			"surrender":
				var at: Vector3 = game.spawner.anchor("rook")
				tp(at + Vector3(0, 0, 14))
				check(await wait_for(func(): return game.spawner.active.has("rook")), "Rook appears")
				for c in creatures():
					if c.kind == "rook":
						kill(c)
			"generator":
				tp(game.gen.site("fort"))
				await frames(3)
				for i in 3:
					await use("Start generator", p.position, 40.0)
					for n in get_tree().get_nodes_in_group("interactable"):
						if n.prompt == "Start generator" and not story.index != at_index:
							n.interact(p)
			"boss":
				if s["arg"] == "warden":
					check(await fight_encounter("warden"), "the Iron Warden appears")
				else:
					var want := 5 if s["arg"] == "broodmother" else 10
					await _descend_to(want)
					check(game.dungeon.layer == want and game.dungeon.guardian != null and game.dungeon.guardian.kind == s["arg"], "%s waits on floor %d" % [s["arg"], want])
					kill(game.dungeon.guardian)
			"layer":
				if game.dungeon.layer == 0:
					if not "page_shrine" in story.flags["records"]:
						await _records_and_pages()
						check(story.flags["records"].has("page_shrine") and story.flags["records"].has("page_grave"), "Ilse's pages can be found")
					tp(game.gen.site("gate") + Vector3(0, 0, 4))
					await frames(3)
					check(await use("Enter the Undercroft", game.gen.site("gate")), "the gate leads down")
					if game.dialogue.asking:
						await choose(1)
					check(game.dungeon.layer >= 1 and p.position.x > 5000.0, "arrived in the Undercroft, floor %d" % game.dungeon.layer)
				await _descend_to(s["n"])
			"ending":
				check(await wait_for(func(): return game.dialogue.asking, 120), "the ending is put to the player")
				check(game.dialogue.choices.get_child_count() == 3, "sparing Rook and finding all pages unlocks the third ending")
				await choose(2)
		if not await wait_for(func(): return story.index != at_index):
			check(false, "stuck at step %d: %s (%s)" % [at_index, s["text"], game.story.objective(p.inv)])
			break
		await frames(2)
	await clear_dialogue()
	check(story.finished() and story.flags.get("ending", "") == "relay", "story completed with the true ending in %d steps" % story.index)

## Fight down through the floors the way a player has to: guardian first, then stairs.
func _descend_to(n: int) -> void:
	while game.dungeon.layer < n:
		var layer: int = game.dungeon.layer
		var d: Dungeon = game.dungeon
		p.invulnerable = 60.0
		await clear_dialogue()
		await frames(5)
		var outside := creatures().filter(func(c): return d.cell(d.grid(c.position).x, d.grid(c.position).y) != 1)
		var strength := 0.0
		for c in creatures():
			strength += c.max_hp
		print("        floor %2d: %2d monsters, %5d total health, %d rooms, %d traps" % [layer, creatures().size(), int(strength), d.rooms.size(), d.traps.size()])
		if not outside.is_empty():
			check(false, "floor %d has %d monsters inside walls" % [layer, outside.size()])
		if d.open:  # its guardian was killed as a story step
			game.descend()
			await frames(5)
			continue
		if d.guardian == null:
			check(false, "floor %d has no guardian" % layer)
			return
		check(not d.open, "floor %d stairs start sealed" % layer)
		game.descend()
		check(game.dungeon.layer == layer, "a sealed stair does not let you pass")
		if layer == 7:
			await use("Read the torn page", d.world(d.rooms[2].get_center()), 6.0)
			await clear_dialogue()
		kill(d.guardian)
		await frames(5)
		check(d.open, "killing the guardian opens floor %d" % layer)
		await clear_dialogue()
		game.descend()
		await frames(5)
		if game.dungeon.layer != layer + 1:
			check(false, "could not descend from floor %d" % layer)
			return

func _side_jobs() -> void:
	print("[side jobs, trading, storage]")
	game.leave_dungeon()
	await frames(5)
	check(game.dungeon.layer == 0 and p.position.x < 5000.0, "the way up returns to the gate")
	var village: Vector3 = game.gen.site("village")
	tp(village)
	await frames(10)
	for id in Story.SIDE:
		var q: Dictionary = Story.SIDE[id]
		game.story_event("side_accept", id)
		if q.has("kill"):
			for i in q["n"]:
				var c: Creature = game.spawner.spawn(q["kill"], village + Vector3(8, 0, i))
				kill(c)
				await frames(2)
		else:
			for item in q["items"]:
				p.inv.add(item, q["items"][item])
		var reward: String = q["give"][0][0]
		var had := p.inv.count(reward)
		check(game._side_ready(id), "side job '%s' can be completed" % q["title"])
		game.talk(q["npc"])
		var pick := -1
		for i in game.dialogue.choices.get_child_count():
			if game.dialogue.choices.get_child(i).text == "Finish: " + q["title"]:
				pick = i
		await choose(pick)
		await clear_dialogue()
		check(game.story.side[id]["done"] and p.inv.count(reward) == had + 1, "and pays a %s" % Items.title(reward))
	p.inv.add("scrap", 10)
	var rounds := p.inv.count("ammo_pistol")
	game._open_screen("trade", Story.TRADES["bram"], "Trade")
	game.bag._trade(0)
	game.bag.close()
	check(p.inv.count("ammo_pistol") == rounds + 14, "trading swaps scrap for rounds")
	game.open_storage()
	var logs := p.inv.count("plank")
	p.inv.add("plank", 5)
	for i in Inventory.SIZE:
		if p.inv.slots[i].get("id", "") == "plank":
			game.bag._take("inv", i)
			game.bag._place("chest", 0)
			break
	game.bag.close()
	check(game.storage[0].get("id", "") == "plank" and p.inv.count("plank") <= logs, "items can be put in shared storage")

func _reload_check() -> void:
	print("[continue after quitting]")
	var saved: Dictionary = game.snapshot()
	game.save_game()
	game.to_title(false)
	await frames(10)
	check(creatures().is_empty() and game.state == "title", "quitting clears the world")
	game.start_continue(SaveSystem.latest())
	await frames(20)
	check(game.story.finished() and game.story.flags.get("ending") == "relay", "the story position and ending are restored")
	check(p.inv.save_data() == saved["inv"] and game.storage[0] == saved["storage"][0], "pack and storage are restored")
	check(p.position.distance_to(saved["position"]) < 0.5 and game.chunks.harvested.size() == saved["harvested"].size(), "position and felled trees are restored")
	# dying and coming back
	p.invulnerable = 0.0
	p.inv.armor = ""
	p.hurt(500.0)
	await frames(260)
	check(p.health == 100.0 and p.action != "death", "death respawns you")
	for q in 4:
		Settings.set_value("quality", q)
		await frames(40)
		var n: int = game.chunks.radius * 2 + 1
		check(game.chunks.chunks.size() == n * n, "%s preset rebuilds the world" % Settings.PRESETS[q]["name"])
	Settings.set_value("quality", 2)

# ------------------------------------------------------------------ touch

func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _to_window(canvas_pos: Vector2) -> Vector2:
	return get_viewport().get_final_transform() * canvas_pos

func _finger(pos: Vector2, down: bool, index := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = _to_window(pos)
	e.pressed = down
	_send(e)

func _slide(from: Vector2, to: Vector2, index := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = _to_window(to)
	e.relative = _to_window(to) - _to_window(from)
	_send(e)
	if index == 0:  # the bag listens to the emulated mouse
		var m := InputEventMouseMotion.new()
		m.position = _to_window(to)
		m.relative = e.relative
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		_send(m)

func _press(pos: Vector2, hold := 2) -> void:
	_finger(pos, true)
	await frames(hold)
	_finger(pos, false)
	await frames(3)

func _tap(id: String) -> void:
	var c: Vector2 = game.touch.button_center(id)
	_finger(c, true, 3)
	await frames(3)
	_finger(c, false, 3)
	await frames(3)

func _button_named(root: Node, text: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		if n.text == text and not n.is_queued_for_deletion():
			return n
	return null

func _click(control: Control) -> void:
	await _press(control.get_global_rect().get_center())

func _slot_center(area: String, index: int) -> Vector2:
	for h in game.bag._hits():
		if h[1] == area and h[2] == index:
			return h[0].get_center() + game.bag.global_position
	return Vector2.ZERO

func _touch() -> void:
	print("[touch]  canvas %s" % str(game.touch.size))
	Settings.values["hud_positions"] = {}
	game.to_title(false)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(SaveSystem.slot_path(2) + suffix)
	await frames(10)
	await _click(_button_named(game.menus, "New game"))
	await _click(_button_named(game.menus, "Slot 2  -  empty"))
	check(game.state == "play" and game.slot == 2, "tapping New game and a slot starts play")
	await frames(20)
	await clear_dialogue()
	game.dialogue.open([["BRAM", "A line long enough to need wrapping if the box were ever squeezed narrow again."]])
	await frames(3)
	var talk: Vector2 = game.dialogue.size
	game.dialogue.close()
	game.dialogue.ask("BRAM", "Pick one.", ["One", "Two", "Three"], func(_i): pass)
	await frames(3)
	var asked: Vector2 = game.dialogue.size
	game.dialogue.close()
	await frames(3)
	game.dialogue.open([["BRAM", "Short again."]])
	await frames(3)
	var after: Vector2 = game.dialogue.size
	game.dialogue.close()
	await frames(5)  # the touch controls come back once the box is gone
	check(talk.x > 900.0 and asked.x > 900.0 and after.x > 900.0 and after.y < 200.0, "the dialogue box stays a wide strip (%d, %d, then %d x %d)" % [talk.x, asked.x, after.x, after.y])

	var size: Vector2 = game.touch.size
	var overlap := []
	var ids: Array = TouchControls.BUTTONS.keys()
	for i in ids.size():
		var a: Vector2 = game.touch.button_center(ids[i])
		var r: float = game.touch.button_radius(ids[i])
		if a.x - r < 0 or a.x + r > size.x or a.y > size.y:
			overlap.append(ids[i] + " off screen")
		for j in range(i + 1, ids.size()):
			if a.distance_to(game.touch.button_center(ids[j])) < r + game.touch.button_radius(ids[j]):
				overlap.append(ids[i] + "+" + ids[j])
		for s in Inventory.HOTBAR:
			if game.hud.slot_rect(s).grow(r - 4.0).has_point(a):
				overlap.append(ids[i] + " on hotbar")
		if game.minimap.get_global_rect().grow(r - 4.0).has_point(a):
			overlap.append(ids[i] + " on minimap")
	check(overlap.is_empty(), "no buttons overlap each other, the hotbar or the map %s" % str(overlap))

	var origin := Vector2(200, size.y - 180)
	var z0 := p.position.z
	_finger(origin, true, 1)
	_slide(origin, origin + Vector2(0, -90), 1)
	await frames(45)
	check(p.position.z < z0 - 1.5, "left stick walks forward")
	var yaw0: float = game.rig.yaw
	var look := Vector2(size.x * 0.62, size.y * 0.3)
	_finger(look, true, 2)
	_slide(look, look + Vector2(120, 0), 2)
	await frames(5)
	check(absf(game.rig.yaw - yaw0) > 0.3 and p.input.move.y > 0.9, "second finger looks while the first keeps walking")
	_finger(look, false, 2)
	_finger(origin, false, 1)
	await frames(30)
	check(p.input.move == Vector2.ZERO, "lifting the finger stops")
	await _tap("camera")
	check(game.rig.first_person, "camera button switches to first person")
	await _tap("camera")
	var mag: int = p.weapon.mag()
	await _tap("fire")
	check(p.weapon.mag() == mag - 1, "fire button shoots")
	await frames(30)
	await _tap("reload")
	check(p.weapon.reloading > 0.0, "reload button reloads")
	await frames(100)
	await _press(game.hud.slot_rect(1).get_center())
	await frames(3)
	check(p.inv.selected == 1 and p.weapon.id() == "hatchet", "tapping a hotbar slot draws that item")
	await _tap("swap")
	check(p.weapon.id() == "pistol", "swap button changes weapon")
	await _tap("jump")
	check(not p.grounded, "jump button jumps")
	await frames(60)
	p.health = 50.0
	await _tap("heal")
	await frames(5)
	check(p.health > 80.0, "heal button uses a bandage")

	await _press(game.minimap.get_global_rect().get_center())
	check(game.minimap.full, "tapping the minimap opens the map")
	await _press(size * 0.5)
	check(not game.minimap.full, "and tapping closes it")

	await _tap("bag")
	check(game.state == "bag" and game.bag.visible, "bag button opens the inventory")
	p.inv.clear()
	p.inv.add("log", 3)
	await frames(3)
	await _press(_slot_center("inv", 0))
	check(game.bag.cursor.get("n", 0) == 3 and p.inv.slots[0].is_empty(), "tapping a stack picks it up")
	await _press(_slot_center("grid", 4))
	check(game.bag.grid[4].get("n", 0) == 3 and game.bag.cursor.is_empty(), "tapping the table puts it down")
	await _press(_slot_center("out", 0))
	check(p.inv.count("plank") == 4 and game.bag.grid[4].get("n", 0) == 2, "tapping the result crafts planks")
	# drag from the table back to the pack
	var a := _slot_center("grid", 4)
	var b := _slot_center("inv", 20)
	_finger(a, true)
	await frames(2)
	_slide(a, b)
	await frames(2)
	_finger(b, false)
	await frames(3)
	check(p.inv.slots[20].get("id", "") == "log" and game.bag.grid[4].is_empty(), "items can be dragged")
	await _press(b, 40)
	check(game.bag.cursor.get("n", 0) == 1 and p.inv.slots[20].get("n", 0) == 1, "holding a stack takes half")
	await _press(_slot_center("close", 0))
	check(game.state == "play" and p.inv.count("log") == 2, "closing the bag keeps everything")

	await _tap("pause")
	check(game.state == "pause" and game.menus.visible, "pause button opens the menu")
	await _click(_button_named(game.menus, "Settings"))
	await _click(_button_named(game.menus, "Move buttons"))
	var was: Vector2 = game.touch.button_center("jump")
	_finger(was, true, 2)
	_slide(was, was + Vector2(-60, -20), 2)
	_finger(was + Vector2(-60, -20), false, 2)
	await frames(5)
	check(game.touch.button_center("jump").distance_to(was + Vector2(-60, -20)) < 3.0, "a dragged button stays where it was put")
	await _click(_button_named(game.edit_bar, "Reset"))
	await _click(_button_named(game.edit_bar, "Done"))
	await _click(_button_named(game.menus, "Back"))
	await _click(_button_named(game.menus, "Resume"))
	check(game.state == "play", "Resume returns to the game")
	game.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await frames(3)
	check(game.state == "pause", "Android back button pauses")
	game.resume()

# ------------------------------------------------------------------ chat and admin mode

func _type(words: String) -> void:
	await _tap("chat")
	game.chat.entry.text = words
	await _click(game.chat.send_button)

func _said(words: String) -> bool:
	return game.chat.log_lines.any(func(l): return l[1] == words)

func _chat_and_admin() -> void:
	print("[chat and admin]")
	if game.state != "play":
		game.resume()
	await clear_dialogue()
	await frames(5)
	await _tap("chat")
	check(game.chat.is_open and game.chat.panel.visible, "the chat button opens the message box")
	check(game.entities.process_mode == Node.PROCESS_MODE_DISABLED, "alone, the world waits while you type")
	await _click(game.chat.close_button)
	check(not game.chat.is_open and game.entities.process_mode == Node.PROCESS_MODE_INHERIT, "Close puts it away")
	await _type("hello there")
	check(_said("hello there") and not game.chat.is_open, "a sent message appears in the log")

	await _type("/admin wrong")
	check(not Game.admin and _said("Unknown command"), "a wrong command does nothing")
	await _type("/Admin  ulzii")
	check(Game.admin and not game.chat.log_lines.any(func(l): return "ulzii" in l[1].to_lower()), "/Admin ulzii turns admin mode on without printing the code")
	p.health = 100.0
	p.invulnerable = 0.0
	p.hurt(5000.0, p.position + Vector3.FORWARD)
	p.hunger = 1.0
	await frames(5)
	check(p.health == 100.0 and p.hunger == 100.0 and not p.downed, "an admin cannot be hurt or starve")

	var floor_y: float = game.gen.height(p.position.x, p.position.z)
	var jump: Vector2 = game.touch.button_center("jump")
	_finger(jump, true, 3)
	await frames(90)
	var high := p.position.y
	check(high > floor_y + 6.0, "holding jump flies up (%.1f m)" % (high - floor_y))
	_finger(jump, false, 3)
	await frames(30)
	var hover := p.position.y
	await frames(60)
	check(absf(p.position.y - hover) < 0.1 and hover > floor_y + 5.0, "letting go hovers")
	var sink: Vector2 = game.touch.button_center("crouch")
	_finger(sink, true, 3)
	await frames(150)
	_finger(sink, false, 3)
	await frames(10)
	check(p.position.y < floor_y + 0.6 and not p.crouching, "holding crouch comes down")
	_finger(jump, true, 3)
	await frames(400)
	_finger(jump, false, 3)
	check(p.position.y - game.gen.height(p.position.x, p.position.z) <= 46.0, "flight has a ceiling")

	p.inv.clear()
	p.inv.add("pistol", 1, {"mag": 9})
	p.inv.selected = 0
	await frames(40)
	for i in 4:
		await _tap("fire")
		await frames(20)
	check(p.weapon.mag() == 9, "admin guns never run out")

	await _tap("bag")
	await _press(game.bag._toggle_rect().get_center() + game.bag.global_position)
	check(game.bag.catalogue, "the bag has an All items page")
	var ids: Array = InventoryScreen.all_items()
	var shown: Array = game.bag._hits().filter(func(h): return h[1] == "give")
	var panel := Rect2(game.bag.origin(), InventoryScreen.PANEL)
	check(shown.size() == ids.size() and shown.all(func(h): return panel.encloses(h[0])), "all %d items fit on the page" % ids.size())
	await _press(_slot_center("give", ids.find("log")))
	check(p.inv.count("log") == Items.stack_size("log"), "tapping one gives a full stack")
	p.inv.clear()
	var given := 0
	for k in ids.size():
		if given >= Inventory.SIZE:
			break
		game.bag._give(ids[k])
		given += 1
	check(p.inv.slots.all(func(s): return not s.is_empty()), "items can fill the whole pack")
	game.bag._give("log")
	await _press(_slot_center("close", 0))
	check(game.state == "play", "closing the All items page returns to the game")

	await _type("/admin ulzii")
	check(not Game.admin and _said("Admin mode off"), "the same code turns it off")
	await frames(400)
	check(p.position.y - game.gen.height(p.position.x, p.position.z) < 0.6, "without it you come back down")
	p.health = 100.0
	p.invulnerable = 0.0
	p.hurt(5.0, p.position + Vector3.FORWARD)
	check(p.health < 100.0, "and can be hurt again")
	Game.admin = true
	game.to_title(false)
	await frames(5)
	check(not Game.admin and not game.chat.visible and game.chat.log_lines.is_empty(), "leaving the game clears admin mode and the chat")

# ------------------------------------------------------------------ Mongolian

func _story_text() -> Array:
	var out := []
	for st in Story.STEPS:
		out.append_array([st["ch"], st["text"]])
		for line in st.get("say", []) + st.get("intro", []):
			out.append_array(line)
	for group in Story.RECORDS.values() + Story.LAYER_TALK.values():
		for line in group:
			out.append_array(line)
	for e in Story.ENDINGS.values():
		out.append_array(e)
	for q in Story.SIDE.values():
		out.append_array([q["title"], q["offer"], q["done"]])
	for k in Story.CHAT:
		if k != "rook":
			out.append(Story.CHAT[k])
	return out

func _mongolian() -> void:
	print("[mongolian]")
	check(Menus.lift_for(500.0, 720.0, 0.0) == 0.0 and Menus.lift_for(200.0, 720.0, 360.0) == 0.0 and Menus.lift_for(500.0, 720.0, 360.0) == 152.0, "text fields slide above the phone keyboard only when it would cover them")
	var missing := []
	var texts := _story_text()
	for id in InventoryScreen.all_items():
		texts.append(Items._english_title(id))
	for o in Items.OTHER.values():
		texts.append(o[2])
	for c in Bestiary.LIST.values():
		texts.append(c["name"])
	for t in texts:
		if not LangMn.TEXT.has(t) and not t in missing:
			missing.append(t)
	check(missing.is_empty(), "all %d story, item and creature phrases have Mongolian %s" % [texts.size(), str(missing.slice(0, 6))])

	game.to_title(false)
	await frames(5)
	check(Lang.current() == "en" and Items.title("log") == "Log", "English to start with")
	await _click(_button_named(game.menus, "Монгол хэл"))
	check(Lang.current() == "mn" and Settings.get_value("language") == "mn", "the language button switches to Mongolian")
	check(Items.title("log") == "Гуалин" and Lang.t("New game") == "Шинэ тоглоом", "names and menus follow")
	var odd := []
	for id in InventoryScreen.all_items():
		var d := Items.describe(id)
		if d == "" or RegEx.create_from_string("[A-Za-z]{3,}").search(d) != null:
			odd.append(id + ": " + d)
	check(odd.is_empty(), "every item description reads in Mongolian %s" % str(odd.slice(0, 4)))
	check("ү".to_upper() == "Ү" and "ө".to_upper() == "Ө" and Lang.t("Dead Air").to_upper() == "ЧИМЭЭГҮЙ ДОЛГИОН", "Mongolian capitals work")
	var font: Font = game.menus.get_theme_default_font()
	var lost := ""
	for text in LangMn.TEXT.values():
		for ch in text:
			if ch.unicode_at(0) > 127 and not ch in "→" and not font.has_char(ch.unicode_at(0)) and not ch in lost:
				lost += ch
	check(lost == "", "the font has every letter used %s" % lost)

	# a new game, read in Mongolian
	game.start_new(2, 1987)
	await frames(20)
	check(game.story.objective(p.inv) == "Овоохой дахь радиог сонс", "the goal is in Mongolian")
	check(game.hud.banner == "ЧИМЭЭГҮЙ ДОЛГИОН" and game.hud.toast == "Овоохой дотор радио шаржигнаж байна.", "so are the title card and messages")
	game.dialogue.open([["BRAM", "Trade's open. Scrap is as good as money."]])
	check(game.dialogue.speaker.text == "БРАМ" and game.dialogue.text.text.begins_with("Наймаа нээлттэй"), "and what people say")
	game.dialogue.close()
	await frames(5)
	await _type("/admin ulzii")
	check(Game.admin and _said(Lang.t("Admin mode on: you cannot be hurt, hold Jump to fly, and your pack has an All items page.")), "the code works in Mongolian too")
	await _type("Сайн уу")
	check(_said("Сайн уу"), "Mongolian can be typed into chat")
	game.to_title(false)
	await frames(5)
	await _click(_button_named(game.menus, "English"))
	check(Lang.current() == "en" and Items.title("log") == "Log", "and back to English")
