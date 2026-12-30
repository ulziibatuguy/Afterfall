extends Node3D
## Builds the scene, moves between screens, and connects the story to the world.

const START := Vector3(0.0, 0.0, 3.0)
const NAMES := {"bram": "BRAM", "sena": "SENA", "rook": "ROOK"}
const CRATE_LOOT := [
	[["ammo_pistol", 18], ["bandage", 2], ["scrap", 4]],
	[["ammo_pistol", 12], ["water", 2], ["cloth", 2]],
	[["ammo_pistol", 27], ["iron", 2], ["scrap", 6]],
]
const GATE_STEP := 32  # the Undercroft opens once the story reaches it
## What a guest's device may ask the host's story to do. The rest only the host sees happen.
const GUEST_EVENTS := ["opened", "crate", "generator", "record", "interact", "collect", "craft", "talk", "rook_choice", "side_accept", "side_done", "can"]
const REACH := {"village": 30.0, "city": 55.0, "fort": 36.0, "gate": 17.0}

var state := "title"  # title, play, pause, bag
var gen: WorldGen
var chunks := ChunkManager.new()
var camp := Camp.new()
var structures := Structures.new()
var dungeon := Dungeon.new()
var spawner := Spawner.new()
var daynight := DayNight.new()
var entities := Node3D.new()
var player := Player.new()
var rig := CameraRig.new()
var story := Story.new()
var ui := CanvasLayer.new()
var flare := SunFlare.new()
var hud := Hud.new()
var minimap := Minimap.new()
var touch := TouchControls.new()
var bag := InventoryScreen.new()
var dialogue := DialogueBox.new()
var menus := Menus.new()
var chat := Chat.new()
var edit_bar := HBoxContainer.new()
var leaves := CPUParticles3D.new()

var seed_value := 1987
var slot := 1
var played := 0.0
var storage: Array = []
var guests := {}        # name -> what a friend was carrying
var markers: Array = [] # [position, seconds left]
var rook_npc: Npc
var autosave := 0.0
var slow_tick := 0.0
var orbit := 0.0
var key_down := {}
var dialogue_hidden := false
var server := false

func _ready() -> void:
	_bind_actions()
	Game.main = self
	Game.player = player
	Game.rig = rig
	Game.entities = entities
	for n in [daynight, chunks, camp, structures, dungeon, entities, spawner, rig, player]:
		add_child(n)
	_leaves()
	player.rig = rig
	player.camp = camp
	player.message.connect(hud.say)
	player.died.connect(_on_died)
	camp.radio_used.connect(_on_radio)
	camp.crate_opened.connect(_on_crate)
	camp.can_hit.connect(func(): story_event("can"))
	ui.layer = 1
	add_child(ui)
	for n in [flare, hud, minimap, touch, bag, dialogue, chat, menus]:
		ui.add_child(n)
	dialogue.theme = UIStyle.theme()
	dialogue.finished.connect(_on_dialogue_done)
	touch.input = player.input
	touch.hud = hud
	touch.minimap = minimap
	touch.pause_pressed.connect(pause)
	touch.bag_pressed.connect(open_bag)
	touch.map_pressed.connect(func(): minimap.set_full(true))
	touch.chat_pressed.connect(open_chat)
	chat.submitted.connect(say_in_chat)
	bag.closed.connect(_on_bag_closed)
	bag.crafted.connect(func(id, _n):
		story_event("craft", id)
		_check_collect())
	bag.threw.connect(throw_item)
	bag.chest_changed.connect(func(): Net.send_chest(storage))
	menus.new_game.connect(start_new)
	menus.load_game.connect(start_continue)
	menus.resume.connect(resume)
	menus.quit_to_title.connect(to_title)
	menus.edit_hud.connect(_start_edit)
	menus.save_now.connect(save_game)
	menus.host_game.connect(host_session)
	menus.host_online_game.connect(host_session.bind(true))
	menus.join_game.connect(join_session)
	menus.start_session.connect(begin_session)
	menus.leave_session.connect(func(): to_title(false))
	multiplayer.connected_to_server.connect(func(): menus.show_lobby())
	Net.failed.connect(func(reason):
		menus.status = reason
		to_title(false)
		menus.show_multiplayer())
	Net.ended.connect(func(reason):
		menus.status = reason
		to_title(false))
	_build_edit_bar()
	Settings.changed.connect(_apply_quality)
	player.sprite.setup(Settings.get_value("character"))
	storage = _empty_storage()
	_load_world(seed_value)
	_apply_quality()
	to_title(false)
	if "--server" in OS.get_cmdline_user_args():
		_start_server()

func _leaves() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.07, 0.05)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	leaves.mesh = q
	leaves.amount = 60
	leaves.lifetime = 7.0
	leaves.preprocess = 7.0
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	leaves.emission_box_extents = Vector3(14, 1, 14)
	leaves.direction = Vector3(1, -0.4, 0.3)
	leaves.gravity = Vector3(0.05, -0.12, 0)
	leaves.initial_velocity_min = 0.2
	leaves.initial_velocity_max = 0.7
	leaves.angle_max = 360.0
	leaves.color = Color(0.93, 0.62, 0.24)
	leaves.position = Vector3(0, 4.5, 0)
	add_child(leaves)

# ------------------------------------------------------------------ chat

func open_chat(prefill := "") -> void:
	if state != "play" or server:
		return
	minimap.set_full(false)
	chat.open(prefill)
	_apply_freeze()

## A line typed into the chat box.
func say_in_chat(words: String) -> void:
	if words.begins_with("/"):
		run_command(words)
		return
	chat.add(Net.my_name, words)
	Net.send_chat(words)

## Commands stay on this device: nobody else sees them.
func run_command(words: String) -> void:
	var parts := words.substr(1).to_lower().split(" ", false)
	if " ".join(parts) == "admin ulzii":
		set_admin(not Game.admin)
	else:
		chat.add("", tr("Unknown command"))

func set_admin(on: bool) -> void:
	Game.admin = on
	touch.flying = on
	if on:
		Audio.play("quest", 1.4)
		chat.add("", tr("Admin mode on: you cannot be hurt, hold Jump to fly, and your pack has an All items page."))
	else:
		chat.add("", tr("Admin mode off"))

# ------------------------------------------------------------------ sessions

func _empty_storage() -> Array:
	var out := []
	for i in 27:
		out.append({})
	return out

func _reset_session() -> void:
	Game.admin = false
	touch.flying = false
	chat.close()
	chat.clear()
	story = Story.new()
	storage = _empty_storage()
	guests = {}
	markers = []
	played = 0.0
	player.inv.clear()
	player.weapon.cancel()
	player.hunger = 100.0
	player.thirst = 100.0
	daynight.time = 0.30
	daynight.rain = 0.0
	daynight.rain_wait = 260.0
	dialogue.close()
	camp.reset()
	if rook_npc and is_instance_valid(rook_npc):
		rook_npc.queue_free()
	rook_npc = null

func _load_world(s: int) -> void:
	seed_value = s
	gen = WorldGen.new(s)
	player.gen = gen
	_leave_dungeon()
	spawner.reset()
	var p := Settings.preset()
	chunks.harvested = {}
	chunks.setup(gen, p["radius"], p["density"])
	structures.build()
	minimap.reset()

func _apply_quality() -> void:
	var p := Settings.preset()
	# never shade more than 1080 lines: sharper than that costs battery for no visible gain
	var lines := maxf(1.0, float(DisplayServer.window_get_size().y))
	get_viewport().scaling_3d_scale = float(p["scale"]) * minf(1.0, 1080.0 / lines)
	daynight.set_quality(clampi(Settings.get_value("quality"), 0, 3))
	RenderingServer.directional_shadow_atlas_set_size(p["shadow_size"], true)
	Engine.max_fps = Settings.get_value("fps")
	leaves.emitting = Settings.get_value("quality") > 0
	if gen and (chunks.radius != p["radius"] or not is_equal_approx(chunks.density, p["density"])):
		chunks.radius = p["radius"]
		chunks.density = p["density"]
		chunks.clear()
		if dungeon.layer == 0:
			chunks.update_focus(player.position)
			chunks.build_now(9)

func _prepare(pos: Vector3) -> void:
	player.sprite.setup(Settings.get_value("character"))
	player.respawn(pos)
	player.facing = rig.forward()
	if pos.x < WorldGen.UNDER_X:
		chunks.update_focus(pos)
		chunks.build_now(9)

func _starter_kit() -> void:
	player.inv.add("pistol", 1, {"mag": 9})
	player.inv.add("hatchet")
	player.inv.add("bandage", 2)
	player.inv.add("water", 2)
	player.inv.add("meat_cooked", 2)
	player.inv.add("ammo_pistol", 9)

func start_new(slot_i: int, s: int) -> void:
	slot = slot_i
	_reset_session()
	_load_world(s)
	_starter_kit()
	rig.yaw = 0.0
	rig.pitch = -0.12
	rig.first_person = false
	player.facing = Vector3(0, 0, -1)
	_prepare(START)
	_play()
	hud.title_card("DEAD AIR", "Relay Nine, eleven days after the lights went out")
	hud.say("A radio is crackling inside the cabin.")
	save_game()

func start_continue(slot_i: int) -> void:
	var d := SaveSystem.read(SaveSystem.slot_path(slot_i))
	if d.is_empty():
		return
	slot = slot_i
	_reset_session()
	if d.has("story"):
		story.load_data(d["story"])
	_load_world(d["seed"])
	for key in d.get("harvested", []):
		chunks.harvested[key] = true
	if d.has("inv"):
		player.inv.load_data(d["inv"])
	else:
		_migrate(d)
	for id in story.flags["crates"]:
		camp.open_crate(id, false)
	storage = d.get("storage", _empty_storage())
	guests = d.get("guests", {})
	daynight.time = d.get("time", 0.30)
	played = d.get("played", 0.0)
	rig.yaw = d.get("yaw", 0.0)
	rig.first_person = d.get("first_person", false)
	_prepare(d.get("position", START))
	if d.get("floor", 0) > 0:
		goto_floor(d["floor"], false)
	player.health = maxf(20.0, d.get("health", 100.0))
	player.hunger = d.get("hunger", 100.0)
	player.thirst = d.get("thirst", 100.0)
	_play()
	hud.say("Welcome back.")
	_enter_step()

## A 0.1 save knew only the camp: carry its progress into the new story.
func _migrate(d: Dictionary) -> void:
	_starter_kit()
	player.inv.slots[0]["mag"] = d.get("mag", 9)
	player.inv.add("ammo_pistol", d.get("reserve", 0))
	story.flags["crates"] = d.get("crates", []).duplicate()
	if d.get("radio", false):
		story.index = 1 if story.flags["crates"].size() < 3 else (2 if d.get("cans", 0) < 5 else 3)
		story.count = story.flags["crates"].size() if story.index == 1 else 0

func snapshot() -> Dictionary:
	return {"version": 2, "saved_at": Time.get_unix_time_from_system(), "played": played, "seed": seed_value,
		"position": player.position, "yaw": rig.yaw, "first_person": rig.first_person,
		"health": player.health, "hunger": player.hunger, "thirst": player.thirst,
		"inv": player.inv.save_data(), "story": story.save_data(), "harvested": chunks.harvested.keys(),
		"storage": storage.duplicate(true), "time": daynight.time, "floor": dungeon.layer, "guests": guests.duplicate(true)}

func save_game() -> void:
	if state == "title" or not Game.authority():
		return
	if not server and (player.health <= 0.0 or player.downed):
		return
	SaveSystem.write(snapshot(), SaveSystem.slot_path(slot))

func _play() -> void:
	state = "play"
	menus.visible = false
	bag.visible = false
	hud.player = player
	hud.visible = true
	chat.visible = true
	minimap.visible = true
	flare.visible = true
	touch.visible = true
	touch.release_all()
	_apply_freeze()

## Alone, the world holds still while you read, pack or pause. With friends it cannot.
func _apply_freeze() -> void:
	var still := state == "title" or (not Net.active and (state in ["pause", "bag"] or dialogue.visible or dialogue_hidden or chat.is_open))
	var mode := Node.PROCESS_MODE_DISABLED if still else Node.PROCESS_MODE_INHERIT
	for n in [entities, spawner, dungeon, daynight]:
		n.process_mode = mode
	player.process_mode = Node.PROCESS_MODE_DISABLED if still or server else Node.PROCESS_MODE_INHERIT

func pause() -> void:
	if state == "bag":
		bag.close()
	if state != "play":
		return
	chat.close()
	save_game()
	state = "pause"
	touch.visible = false
	touch.release_all()
	minimap.set_full(false)
	dialogue_hidden = dialogue.visible
	dialogue.visible = false
	menus.show_pause()
	_apply_freeze()
	if not Net.active:
		Engine.max_fps = 30

func resume() -> void:
	Engine.max_fps = Settings.get_value("fps")
	dialogue.visible = dialogue_hidden
	dialogue_hidden = false
	_play()

func to_title(save := true) -> void:
	if state == "bag":
		bag.close()
	if save:
		save_game()
	Net.leave()
	state = "title"
	chat.close()
	chat.clear()
	chat.visible = false
	Game.admin = false
	touch.flying = false
	dialogue_hidden = false
	touch.visible = false
	hud.visible = false
	hud.player = null
	minimap.visible = false
	minimap.set_full(false)
	flare.visible = false
	bag.visible = false
	dialogue.close()
	edit_bar.visible = false
	_leave_dungeon()
	spawner.reset()
	daynight.time = 0.705
	daynight.rain = 0.0
	daynight.apply()
	player.position = START
	player.sprite.visible = false
	_apply_freeze()
	chunks.update_focus(START)
	chunks.build_now(9)
	menus.show_title()
	Engine.max_fps = Settings.get_value("fps")

# ------------------------------------------------------------------ co-op

func host_session(slot_i: int, s: int, online := false) -> void:
	if s >= 0:
		slot_i = 0
		for i in range(1, SaveSystem.SLOTS + 1):
			if slot_i == 0 and SaveSystem.read(SaveSystem.slot_path(i)).is_empty():
				slot_i = i
		if slot_i == 0:
			menus.status = "All save slots are full. Host an existing world, or free a slot with New game."
			menus.show_multiplayer()
			return
	Net.stop_search()
	if online:
		Net.host_online()
	elif not Net.host():
		menus.status = "Could not open the port. Is another game already hosting?"
		menus.show_multiplayer()
		return
	menus.status = ""
	slot = slot_i
	menus.set_meta("seed", s)
	menus.show_lobby()

func begin_session() -> void:
	if Net.started:
		resume()
		return
	var s: int = menus.get_meta("seed", -1)
	if s >= 0:
		start_new(slot, s)
	else:
		start_continue(slot)
	Net.begin()

func join_session(address: String) -> void:
	var room := RelayPeer.read_code(address)
	menus.status = tr("Looking for game %s...") % RelayPeer.pretty(room) if room != "" else tr("Connecting to %s...") % address
	if not Net.join(address):
		menus.status = "That is not right. A room code has 7 letters and numbers, like AK7-M2QX."
	menus.show_multiplayer()

## What a newcomer needs to stand in the same world.
func session_state(guest: String) -> Dictionary:
	return {"seed": seed_value, "story": story.save_data(), "harvested": chunks.harvested.keys(), "time": daynight.time,
		"floor": dungeon.layer, "position": START if server else player.position, "guest": guests.get(guest, {})}

func guest_state() -> Dictionary:
	return {"inv": player.inv.save_data(), "health": player.health, "hunger": player.hunger, "thirst": player.thirst}

func join_world(d: Dictionary) -> void:
	_reset_session()
	story.load_data(d["story"])
	_load_world(d["seed"])
	for key in d["harvested"]:
		chunks.harvested[key] = true
	var g: Dictionary = d["guest"]
	if g.is_empty():
		_starter_kit()
	else:
		player.inv.load_data(g["inv"])
		player.hunger = g["hunger"]
		player.thirst = g["thirst"]
	daynight.time = d["time"]
	for id in story.flags["crates"]:
		camp.open_crate(id, false)
	_prepare(d["position"] + Vector3(1.2, 0, 1.2))
	if d["floor"] > 0:
		goto_floor(d["floor"], false)
	if not g.is_empty():
		player.health = maxf(20.0, g["health"])
	menus.status = ""
	_play()
	_sync_rook()
	hud.title_card("You're in", "Stay close. The host's story is everyone's.")

func _start_server() -> void:
	server = true
	Net.dedicated = true
	var s := 1987
	var args := OS.get_cmdline_user_args()
	if "--seed" in args and args.find("--seed") + 1 < args.size():
		s = int(args[args.find("--seed") + 1])
	if SaveSystem.read(SaveSystem.slot_path(1)).is_empty():
		start_new(1, s)
	else:
		start_continue(1)
	if not Net.host():
		push_error("Could not open port %d" % Net.PORT)
		get_tree().quit(1)
		return
	Net.begin()
	ui.visible = false
	player.sprite.visible = false
	_apply_freeze()
	print("AFTERFALL server on port %d  %s" % [Net.PORT, " ".join(Net.addresses())])

func creature_snapshot(around: Vector3) -> Array:
	var out := []
	for c in get_tree().get_nodes_in_group("creature"):
		if c.global_position.distance_to(around) > 90.0:
			continue
		out.append([c.net_id, c.kind, c.global_position, atan2(c.facing.x, c.facing.z), c.anim, c.hp, c.max_hp, c.slow_time > 0.0, c.burn_time > 0.0])
	return out

func apply_creatures(list: Array) -> void:
	var have := {}
	for c in get_tree().get_nodes_in_group("creature"):
		if c.puppet:
			have[c.net_id] = c
	for d in list:
		var c: Creature = have.get(d[0])
		have.erase(d[0])
		if c == null:
			if d[5] <= 0.0:
				continue
			c = Creature.make(d[1], d[2], d[0])
			c.puppet = true
			entities.add_child(c)
		c.net_pos = d[2]
		c.facing = Vector3(sin(d[3]), 0, cos(d[3]))
		c.max_hp = d[6]
		if d[5] <= 0.0:
			if c.hp > 0.0:
				c._die()
		else:
			c.hp = d[5]
			c.set_anim(d[4])
		c.slow_time = 0.3 if d[7] else 0.0
		c.burn_time = 0.3 if d[8] else 0.0
	for c in have.values():
		if c.state != "dead":
			c.queue_free()

# ------------------------------------------------------------------ story

## A guest did something that matters to the story.
func remote_event(event: String, arg: String, n: int) -> void:
	if not event in GUEST_EVENTS:
		return
	if (event == "crate" and not (arg.is_valid_int() and int(arg) >= 0 and int(arg) < CRATE_LOOT.size())) \
		or (event == "generator" and not arg in ["0", "1", "2"]) or (event == "record" and not Story.RECORDS.has(arg)):
		return
	story_event(event, arg, clampi(n, 1, 999))

func story_event(event: String, arg := "", n := 1) -> void:
	if not Game.authority():
		Net.send_event(event, arg, n)
		return
	var flags: Dictionary = story.flags
	match event:
		"opened":
			if not arg in flags["opened"]:
				flags["opened"].append(arg)
				_sync()
			return
		"crate":
			if int(arg) in flags["crates"]:
				return
			flags["crates"].append(int(arg))
			camp.open_crate(int(arg), false)
		"generator":
			if int(arg) in flags["gens"]:
				return
			flags["gens"].append(int(arg))
		"record":
			if not arg in flags["records"]:
				flags["records"].append(arg)
		"interact":
			if arg == "armory" and story.step().get("arg", "") is String and story.step().get("arg", "") == "armory":
				flags["cleared"].append("armory")
				structures.open_armory()
		"boss":
			if not arg in flags["cleared"]:
				flags["cleared"].append(arg)
		"collect":
			var s := story.step()
			if s["type"] == "collect" and s["arg"] == arg and n >= s["n"]:
				_complete_step()
			return
		"layer":
			flags["deepest"] = maxi(int(flags.get("deepest", 1)), int(arg))
		"side_accept":
			if Story.SIDE.has(arg) and not story.side.has(arg):
				story.side[arg] = {"n": 0, "done": false}
				_sync()
			return
		"side_done":
			if story.side.has(arg) and not story.side[arg]["done"]:
				story.side[arg]["done"] = true
				var q: Dictionary = Story.SIDE[arg]
				var lines := [[NAMES[q["npc"]], q["done"]]]
				_present(lines, q["give"])
				Net.send_story(story.save_data(), lines, q["give"])
				save_game()
			return
		"rook_choice":
			_resolve_rook(arg)
			return
		"ending":
			if story.step()["type"] != "ending" or not Story.ENDINGS.has(arg):
				return
			flags["ending"] = arg
	if story.notify(event, arg, n):
		_complete_step()
		if event == "ending":
			var e: Array = Story.ENDINGS[arg]
			var lines := [[e[0], e[1]], ["AFTERFALL", "The road is still yours. Thank you for playing."]]
			_present(lines, [])
			Net.send_story(story.save_data(), lines, [])
	else:
		_sync()

func _sync() -> void:
	Net.send_story(story.save_data(), [], [])

## Show what was said and hand out what was given.
func _present(lines: Array, gifts: Array) -> void:
	Audio.play("quest")
	if not server:
		dialogue.open(lines)
	for g in gifts:
		receive(g[0], g[1])

func _complete_step() -> void:
	var before: String = story.step()["ch"]
	var done := story.advance()
	var lines: Array = done.get("say", []).duplicate()
	var gifts: Array = done.get("give", [])
	var step := story.step()
	lines.append_array(step.get("intro", []))
	_chapter_card(before)
	_present(lines, gifts)
	Net.send_story(story.save_data(), lines, gifts)
	_enter_step()
	save_game()

func _chapter_card(before: String) -> void:
	var now: String = story.step()["ch"]
	if now != before:
		hud.title_card(Lang.t(now).to_upper(), story.step()["text"])
	else:
		hud.say(Lang.t("New objective: %s") % Lang.t(story.step()["text"]))

## A step may already be satisfied by what the player did earlier.
func _enter_step() -> void:
	if not Game.authority():
		return
	var s := story.step()
	var flags: Dictionary = story.flags
	var met := false
	match s["type"]:
		"crate":
			story.count = flags["crates"].size()
			met = story.count >= s["n"]
		"generator":
			story.count = flags["gens"].size()
			met = story.count >= s["n"]
		"record":
			story.count = flags["records"].filter(func(r): return r.begins_with("log")).size()
			met = story.count >= s["n"]
		"encounter", "boss":
			met = s["arg"] in flags["cleared"]
		"collect":
			met = not server and player.inv.count(s["arg"]) >= s["n"]
		"layer":
			met = int(flags.get("deepest", 0)) >= s["n"] and dungeon.layer > 0
		"surrender":
			met = flags.has("rook")
		"ending":
			_ask_ending.call_deferred()
	_sync_rook()
	if met:
		_complete_step()

func _ask_ending() -> void:
	if story.step()["type"] != "ending" or server or dialogue.asking:
		return
	var pages: bool = ["page_shrine", "page_grave", "page_deep"].all(func(p): return p in story.flags["records"])
	var options := ["Pull the core out.  (Silence)", "Tell it your name.  (Answer)"]
	if pages and story.flags.get("rook", "") == "spared":
		options.append("Give it Ilse's words.  (The True Relay)")
	dialogue.ask("THE CORE", "The Choir has stopped, and waits. Whatever you give it, it will repeat.", options,
		func(i): story_event("ending", ["silence", "answer", "relay"][i]))

func apply_story(data: Dictionary, lines: Array, gifts: Array) -> void:
	var before: String = story.step()["ch"]
	var index := story.index
	story.load_data(data)
	if story.index != index:
		_chapter_card(before)
		Audio.play("quest")
	dialogue.open(lines)
	for g in gifts:
		receive(g[0], g[1])
	if "armory" in story.flags["cleared"]:
		structures.open_armory()
	for id in story.flags["crates"]:
		camp.open_crate(id, false)
	_sync_rook()
	if story.index != index:
		_check_collect()

func _check_collect() -> void:
	var s := story.step()
	if s["type"] == "collect" and player.inv.count(s["arg"]) >= s["n"]:
		story_event("collect", s["arg"], player.inv.count(s["arg"]))

## Keeps Rook standing wherever the story has put him.
func _sync_rook() -> void:
	var want := Vector3.INF
	var s := story.step()
	if s["type"] == "talk" and s["arg"] == "rook":
		want = story.flags.get("rook_at", spawner.anchor("rook"))
	elif story.flags.get("rook", "") == "spared":
		want = gen.site("village") + Vector3(-9.0, 0, -3.0)
	if want != Vector3.INF:
		want.y = gen.height(want.x, want.z)
	if rook_npc and is_instance_valid(rook_npc):
		if want != Vector3.INF and rook_npc.position.distance_to(want) < 1.0:
			return
		rook_npc.queue_free()
		rook_npc = null
	if want != Vector3.INF:
		rook_npc = Npc.make("rook", want)
		add_child(rook_npc)

func surrendered(c: Creature) -> void:
	story.flags["rook_at"] = c.position
	c.remove_from_group("creature")
	c.queue_free()
	story_event("surrender", c.kind)

func _resolve_rook(choice: String) -> void:
	var s := story.step()
	if s["type"] != "talk" or s["arg"] != "rook":
		return
	story.flags["rook"] = choice
	var lines := [["ROOK", "Huh. Didn't expect that. ...There's people up at your village? Then I owe them some walls."]] if choice == "spared" else [["YOU", "The chain comes off easier than it should. Nobody says anything."]]
	if story.notify("talk", "rook"):
		_present(lines, [["keycard", 1]])
		Net.send_story(story.save_data(), lines, [["keycard", 1]])
		_complete_step()

func talk(who: String) -> void:
	var s := story.step()
	if s["type"] == "talk" and s["arg"] == who:
		if who == "rook":
			dialogue.ask("ROOK", "Card's on the chain. Take it. What you do with the rest of me is your business.",
				["Take the card and let him walk", "Take the card off his body"], func(i): story_event("rook_choice", "spared" if i == 0 else "dead"))
			return
		var take: Dictionary = s.get("take", {})
		if not player.inv.has_all(take):
			var want := []
			for id in take:
				want.append("%d x %s" % [take[id], Items.title(id)])
			_npc_menu(who, Lang.t("I still need %s.") % (" %s " % Lang.t("and")).join(want))
			return
		for id in take:
			player.inv.remove(id, take[id])
		story_event("talk", who)
		return
	if who == "rook":
		dialogue.open([["ROOK", "I keep the night watch now. Nobody's asked me to stop."]])
		return
	_npc_menu(who)

func _side_ready(id: String) -> bool:
	var q: Dictionary = Story.SIDE[id]
	if q.has("items"):
		return player.inv.has_all(q["items"])
	return story.side.get(id, {}).get("n", 0) >= q["n"]

func _npc_menu(who: String, line := "") -> void:
	var options := []
	var actions := []
	for id in Story.SIDE:
		var q: Dictionary = Story.SIDE[id]
		if q["npc"] != who or story.index <= q["after"]:
			continue
		if not story.side.has(id):
			options.append(Lang.t("Job: %s") % Lang.t(q["title"]))
			actions.append(["offer", id])
		elif not story.side[id]["done"]:
			if _side_ready(id):
				options.append(Lang.t("Finish: %s") % Lang.t(q["title"]))
				actions.append(["finish", id])
			else:
				options.append(Lang.t("About: %s%s") % [Lang.t(q["title"]), "  (%d/%d)" % [story.side[id]["n"], q["n"]] if q.has("kill") else ""])
				actions.append(["offer", id])
	if Story.TRADES.has(who):
		options.append("Trade")
		actions.append(["trade", who])
	options.append("Goodbye")
	actions.append(["bye", ""])
	dialogue.ask(NAMES[who], line if line != "" else Story.CHAT[who], options, func(i): _npc_choice(who, actions[i]))

func _npc_choice(who: String, action: Array) -> void:
	match action[0]:
		"offer":
			dialogue.open([[NAMES[who], Story.SIDE[action[1]]["offer"]]])
			story_event("side_accept", action[1])
		"finish":
			var q: Dictionary = Story.SIDE[action[1]]
			for id in q.get("items", {}):
				player.inv.remove(id, q["items"][id])
			story_event("side_done", action[1])
		"trade":
			_open_screen("trade", Story.TRADES[who], Lang.t("Trade with %s") % Lang.t(String(NAMES[who]).capitalize()))

func use_thing(id: String) -> void:
	var s := story.step()
	var now: bool = s["type"] == "interact" and s["arg"] == id
	match id:
		"antenna":
			if not now:
				hud.say(Lang.t("The antenna mast.") + ("" if story.index > 18 else " " + Lang.t("Half of it is on the ground.")))
				return
			var need: Dictionary = s["need"]
			if not player.inv.has_all(need):
				var parts := []
				for k in need:
					parts.append("%d %s" % [need[k], Items.title(k)])
				hud.say(Lang.t("The mast needs %s") % ", ".join(parts))
				return
			for k in need:
				player.inv.remove(k, need[k])
			story_event("interact", id)
		"armory":
			if now:
				story_event("interact", id)
			else:
				hud.say("The armory stands open." if "armory" in story.flags["cleared"] else "A blast door with a card reader. No power.")
		"record":
			if now:
				story_event("interact", id)
			else:
				hud.say("Ilse's recorder has nothing more to say." if "armory" in story.flags["cleared"] else "It has no power.")

func take_record(id: String) -> void:
	receive("radio_log" if id.begins_with("log") else "diary_page", 1)
	dialogue.open(Story.RECORDS[id])
	if not Game.authority() and not id in story.flags["records"]:
		story.flags["records"].append(id)
	story_event("record", id)

func _on_radio() -> void:
	Audio.play("radio")
	var s := story.step()
	if s["type"] == "interact" and s["arg"] == "radio":
		story_event("interact", "radio")
	else:
		dialogue.open([["RADIO", "Static. Under it, very faintly, somebody is counting."]])

func _on_crate(id: int) -> void:
	for item in CRATE_LOOT[id]:
		receive(item[0], item[1])
	story_event("crate", str(id))
	save_game()

# ------------------------------------------------------------------ things in the world

## Put something in this player's pack, dropping what will not fit.
func receive(id: String, n: int, extra := {}) -> void:
	if server:
		return
	var left := player.inv.add(id, n, extra)
	if left > 0:
		throw_item(id, left)
		hud.say("Your pack is full")
	if left < n:
		on_collected(id, n - left)

func on_collected(id: String, n: int) -> void:
	hud.collected(id, n)
	Audio.play("pickup", randf_range(0.95, 1.1), 0.6)
	_check_collect()

func throw_item(id: String, n: int) -> void:
	var at := player.position + rig.forward() * 1.8
	if dungeon.layer > 0 and dungeon.cell(dungeon.grid(at).x, dungeon.grid(at).y) == 0:
		at = player.position
	at.y = gen.height(at.x, at.z)
	if Game.authority():
		Pickup.drop(id, n, at, 0, 1.5)
	else:
		Net.send_throw(id, n, at)

func open_chest(id: String, tier: int) -> void:
	if id in story.flags["opened"]:
		hud.say("Empty. Someone got here first.")
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, id])
	for item in Loot.roll(tier, rng):
		receive(item[0], item[1])
	if not Game.authority():
		story.flags["opened"].append(id)
	story_event("opened", id)

func drink() -> void:
	player.thirst = 100.0
	var have := player.inv.count("water")
	if have < 3:
		receive("water", 3 - have)
	Audio.play("heal", 1.3, 0.6)
	hud.say("You drink your fill.")

func cook() -> void:
	var raw := player.inv.count("meat_raw")
	if raw == 0:
		hud.say("Nothing raw to cook")
		return
	player.inv.remove("meat_raw", raw)
	receive("meat_cooked", raw)
	Audio.play("cast_fire", 1.5, 0.35)

func start_generator(id: int) -> bool:
	if id in story.flags["gens"]:
		hud.say("Already running")
		return false
	if not Game.authority():
		story.flags["gens"].append(id)
		Net.send_event("generator", str(id), 1)
		hud.say("The generator coughs into life")
	else:
		hud.say(Lang.t("Generator %d of 3 running") % (story.flags["gens"].size() + 1))
		story_event("generator", str(id))
	Audio.play("radio", 0.7)
	return true

func announce(text: String) -> void:
	hud.say(text)
	Net.send_announce(text)

func add_event_marker(at: Vector3, seconds: float) -> void:
	markers.append([at, seconds])

# ------------------------------------------------------------------ the bag

func open_bag() -> void:
	if state != "play" or dialogue.visible or player.health <= 0.0 or player.downed:
		return
	_open_screen("craft")

func _open_screen(mode: String, data: Array = [], title := "") -> void:
	chat.close()
	state = "bag"
	touch.release_all()
	touch.visible = false
	minimap.set_full(false)
	bag.open(player, mode, data, title)
	_apply_freeze()

func _on_bag_closed() -> void:
	if bag.mode == "chest":
		Net.send_chest_close()
	if state == "bag":
		state = "play"
		touch.visible = true
		touch.release_all()
		_apply_freeze()
		_check_collect()
		save_game()

func open_storage() -> void:
	if Game.authority():
		if Net.hosting and Net.chest_user != 0:
			hud.say("Someone else is using the storage")
			return
		show_storage(storage)
	else:
		Net.request_chest()

func show_storage(slots: Array) -> void:
	storage = slots
	_open_screen("chest", storage)

func using_storage() -> bool:
	return state == "bag" and bag.mode == "chest"

# ------------------------------------------------------------------ the Undercroft

func enter_dungeon() -> void:
	if story.index < GATE_STEP:
		hud.say("The dark between the stones is as solid as a wall. Not yet.")
		return
	var deepest := clampi(int(story.flags.get("deepest", 1)), 1, Dungeon.LAYERS)
	if deepest > 1:
		dialogue.ask("THE UNDERCROFT", "The stairs remember how far you got.", ["Start at floor 1", Lang.t("Return to floor %d") % deepest, "Not yet"],
			func(i):
				if i < 2:
					travel("floor:%d" % (1 if i == 0 else deepest)))
	else:
		travel("floor:1")

func descend() -> void:
	if not dungeon.open:
		hud.say("The seal holds. Its guardian still lives.")
		Audio.play("deny")
		return
	travel("down")

func leave_dungeon() -> void:
	travel("out")

## The whole party moves together; only the host decides.
func travel(what: String) -> void:
	if not Game.authority():
		Net.request_travel(what)
		return
	var layer := 0
	if what == "down":
		if not dungeon.open or dungeon.layer >= Dungeon.LAYERS:
			return
		layer = dungeon.layer + 1
	elif what.begins_with("floor:"):
		if dungeon.layer > 0 or story.index < GATE_STEP:
			return
		layer = clampi(int(what.substr(6)), 1, clampi(int(story.flags.get("deepest", 1)), 1, Dungeon.LAYERS))
	goto_floor(layer)
	Net.send_travel(layer)
	if layer > 0:
		story_event("layer", str(layer))
	save_game()

func goto_floor(layer: int, tell := true) -> void:
	if state == "bag":
		bag.close()
	spawner.reset()
	minimap.set_full(false)
	if layer <= 0:
		_leave_dungeon()
		var gate := gen.site("gate") + Vector3(0, 0, -2.0)
		_move_player(gate)
		chunks.update_focus(gate)
		chunks.build_now(9)
		return
	dungeon.generate(layer, seed_value)
	_set_underground(true)
	_move_player(dungeon.entry())
	if Game.authority():
		var theme: String = Dungeon.FLOORS[layer - 1]["guard"]
		dungeon.populate(theme in story.flags["cleared"])
	if tell:
		hud.title_card("THE UNDERCROFT", Lang.t("Floor %d of %d") % [layer, Dungeon.LAYERS])
		if Story.LAYER_TALK.has(layer) and not server:
			dialogue.open(Story.LAYER_TALK[layer])
	if layer == Dungeon.LAYERS and Game.authority():
		_ask_ending.call_deferred()

func _move_player(pos: Vector3) -> void:
	player.position = pos
	player.velocity = Vector3.ZERO
	player.knocked = Vector3.ZERO
	player.invulnerable = 1.5
	player.facing = Vector3(0, 0, 1) if pos.x > WorldGen.UNDER_X else rig.forward()

func _set_underground(on: bool) -> void:
	chunks.active = not on
	chunks.visible = not on
	camp.visible = not on
	structures.visible = not on
	leaves.visible = not on
	daynight.underground = on
	if on:
		daynight.cave_ambient = dungeon.ambient()
	daynight.apply()
	Audio.underground = on
	Audio.apply_volume()

func _leave_dungeon() -> void:
	if dungeon.layer > 0:
		dungeon.clear()
	_set_underground(false)

func _on_died() -> void:
	if dungeon.layer > 0:
		if not Net.active:
			goto_floor(dungeon.layer, false)
		player.respawn(dungeon.entry())
		hud.say("You wake at the foot of the stairs.")
		return
	var village := story.index > 6 and player.position.z < -70.0
	_prepare(gen.site("village") + Vector3(0, 0, 3) if village else START)
	hud.say("You wake in Harrow's Ford." if village else "You wake beside the camp.")

# ------------------------------------------------------------------ frame

func _build_edit_bar() -> void:
	edit_bar.theme = UIStyle.theme()
	edit_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	edit_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	edit_bar.offset_top = 126
	var hint := Label.new()
	hint.text = "Drag any button to move it   "
	edit_bar.add_child(hint)
	for spec in [["Reset", func(): Settings.set_value("hud_positions", {})], ["Done", _end_edit]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(130, 50)
		b.pressed.connect(spec[1])
		edit_bar.add_child(b)
	edit_bar.visible = false
	ui.add_child(edit_bar)

func _start_edit() -> void:
	var from := menus.mode
	menus.visible = false
	menus.mode = from
	touch.visible = true
	touch.editing = true
	hud.toast_time = 0.0
	touch.release_all()
	edit_bar.visible = true

func _end_edit() -> void:
	Settings.store()
	touch.editing = false
	touch.visible = false
	touch.release_all()
	edit_bar.visible = false
	menus.show_settings("title" if state == "title" else "pause")

func _on_dialogue_done() -> void:
	if state == "play":
		save_game()

func _bind_actions() -> void:
	var keys := {"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A], "right": [KEY_D],
		"jump": [KEY_SPACE], "crouch": [KEY_C], "sprint": [KEY_SHIFT], "reload": [KEY_R], "interact": [KEY_E],
		"melee": [KEY_F], "swap": [KEY_Q], "camera": [KEY_V], "pause": [KEY_ESCAPE], "fire": [KEY_J], "aim": [KEY_K],
		"bag": [KEY_TAB, KEY_I], "map": [KEY_M], "heal": [KEY_H], "chat": [KEY_ENTER, KEY_T]}
	var pad := {"jump": JOY_BUTTON_A, "crouch": JOY_BUTTON_B, "reload": JOY_BUTTON_X, "interact": JOY_BUTTON_Y,
		"melee": JOY_BUTTON_RIGHT_SHOULDER, "swap": JOY_BUTTON_LEFT_SHOULDER, "camera": JOY_BUTTON_BACK,
		"pause": JOY_BUTTON_START, "sprint": JOY_BUTTON_LEFT_STICK, "bag": JOY_BUTTON_DPAD_UP,
		"heal": JOY_BUTTON_DPAD_DOWN, "map": JOY_BUTTON_DPAD_LEFT}
	var axes := {"forward": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0], "left": [JOY_AXIS_LEFT_X, -1.0],
		"right": [JOY_AXIS_LEFT_X, 1.0], "fire": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "aim": [JOY_AXIS_TRIGGER_LEFT, 1.0],
		"look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
		"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0]}
	for a in ["forward", "back", "left", "right", "jump", "crouch", "sprint", "reload", "interact", "melee", "swap", "camera", "pause", "fire", "aim", "bag", "map", "heal", "chat", "look_left", "look_right", "look_up", "look_down"]:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.2)
		for k in keys.get(a, []):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		if pad.has(a):
			var b := InputEventJoypadButton.new()
			b.button_index = pad[a]
			InputMap.action_add_event(a, b)
		if axes.has(a):
			var m := InputEventJoypadMotion.new()
			m.axis = axes[a][0]
			m.axis_value = axes[a][1]
			InputMap.action_add_event(a, m)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9:
		player.input.slot = event.physical_keycode - KEY_1

## Keyboard and gamepad only overwrite intent while they are in use, so touch keeps working.
func _poll_devices(delta: float) -> void:
	var inp := player.input
	var v := Input.get_vector("left", "right", "back", "forward")
	if v != Vector2.ZERO:
		inp.move = v
		key_down["move"] = true
	elif key_down.get("move", false):
		inp.move = Vector2.ZERO
		key_down["move"] = false
	for a in ["fire", "aim", "sprint"]:
		if Input.is_action_just_pressed(a):
			inp.set(a, true)
			if a == "fire":
				inp.pressed = true
		elif Input.is_action_just_released(a):
			inp.set(a, false)
	for a in ["jump", "reload", "interact", "melee", "swap", "camera", "heal"]:
		if Input.is_action_just_pressed(a):
			inp.set(a, true)
	for pair in [["jump", "up"], ["crouch", "down"]]:
		if Input.is_action_just_pressed(pair[0]):
			inp.set(pair[1], true)
		elif Input.is_action_just_released(pair[0]):
			inp.set(pair[1], false)
	if Input.is_action_just_pressed("crouch"):
		inp.crouch = not inp.crouch
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	inp.look += look * delta * 2.6 * float(Settings.get_value("sensitivity"))
	if Settings.get_value("gyro") and (inp.aim or rig.first_person):
		var g := Input.get_gyroscope()
		if g.length() > 0.02:
			inp.look += Vector2(-g.y, -g.x) * delta * float(Settings.get_value("sensitivity"))

func _physics_process(delta: float) -> void:
	if state != "play" or server:
		return
	if chat.is_open:  # typing is not moving
		player.input.move = Vector2.ZERO
		player.input.fire = false
		player.input.up = false
		player.input.down = false
		player.input.consume()
	elif not dialogue.visible:
		_poll_devices(delta)
	else:
		player.input.move = Vector2.ZERO
		player.input.fire = false
		player.input.consume()
		if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump"):
			dialogue.advance()

func _process(delta: float) -> void:
	if not server and not chat.busy():
		if Input.is_action_just_pressed("chat") and state == "play":
			open_chat()
		elif Input.is_action_just_pressed("pause"):
			if state in ["play", "bag"]:
				pause()
			elif state == "pause":
				resume()
		elif Input.is_action_just_pressed("bag"):
			if state == "bag":
				bag.close()
			else:
				open_bag()
		elif Input.is_action_just_pressed("map") and state == "play":
			minimap.set_full(not minimap.full)
	_apply_freeze()
	if state == "title":
		orbit += delta * 0.05
		var a := sin(orbit) * 0.75
		rig.camera.global_position = Vector3(sin(a) * 12.5, 3.3, -6.0 + cos(a) * 12.5)
		rig.camera.look_at(Vector3(0, 1.9, -7.0))
		rig.camera.fov = 62.0
		return
	if server and not Net.remotes.is_empty():
		player.position = Net.remotes.values()[0].position
	hud.quiet = dialogue.visible
	var covered := dialogue.visible or chat.is_open
	if state == "play" and not server and touch.visible == covered:
		touch.visible = not covered
		touch.release_all()
	if dungeon.layer == 0:
		chunks.update_focus(player.position)
	leaves.position = player.position + Vector3(0, 4.5, 0)
	daynight.follow(rig.camera.global_position)
	touch.show_interact = player.focused != null
	for m in markers:
		m[1] -= delta
	markers = markers.filter(func(m): return m[1] > 0.0)
	if state == "play" or Net.active:
		played += delta
		autosave += delta
		if autosave > 30.0 and (player.grounded or server):
			autosave = 0.0
			save_game()
		slow_tick -= delta
		if slow_tick <= 0.0:
			slow_tick = 0.4
			_watch_world()

## A few things only need looking at a couple of times a second.
func _watch_world() -> void:
	var s := story.step()
	if s["type"] == "reach" and Game.authority() and dungeon.layer == 0:
		var c := gen.site(s["arg"])
		for t in Game.targets():
			if Vector2(t.position.x - c.x, t.position.z - c.z).length() < REACH.get(s["arg"], 20.0):
				story_event("reach", s["arg"])
				break
	for c in get_tree().get_nodes_in_group("creature"):
		if c.alive() and (c.state in ["chase", "attack"] or (c.puppet and c.anim == "attack")) and not c.def.get("timid", false) and c.global_position.distance_to(player.position) < 16.0:
			Audio.fighting = 5.0
			break

func _notification(what: int) -> void:
	if not is_node_ready() or server:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if state in ["play", "bag"]:
			pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if state == "bag":
			bag.close()
		elif state == "play":
			if chat.is_open:
				chat.close()
			elif minimap.full:
				minimap.set_full(false)
			else:
				pause()
		elif state == "pause":
			resume()
		elif menus.mode in ["settings_title", "slots", "multiplayer"]:
			Net.stop_search()
			menus.show_title()
		elif menus.mode == "lobby":
			to_title(false)
		elif menus.mode == "title":
			get_tree().quit()
