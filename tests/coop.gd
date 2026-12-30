extends Node
## Two-process co-op test: one host, one guest, talking over the loopback network,
## or through an MQTT broker when started with --relay=host:port.
## Run both at once with tests/coop.sh. Markers in a shared folder keep them in step.

var game: Node
var p: Player
var role := "host"
var dir := ""
var failures := 0
var passed := 0
var online := false          # playing by room code through a relay
var invite := "127.0.0.1"    # what the guest types to join

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("  PASS  [%s] %s" % [role, label])
	else:
		failures += 1
		print("  FAIL  [%s] %s" % [role, label])

func wait_for(condition: Callable, seconds := 12.0) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		if condition.call():
			return true
		if game and is_instance_valid(p):
			if game.dialogue.visible and not game.dialogue.asking:
				game.dialogue.advance()
		await get_tree().process_frame
	return condition.call()

func pause_for(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func mark(name: String, data: Variant = true) -> void:
	var f := FileAccess.open(dir + "/" + name + ".tmp", FileAccess.WRITE)
	f.store_var(data)
	f.close()
	DirAccess.rename_absolute(dir + "/" + name + ".tmp", dir + "/" + name)

func await_mark(name: String, seconds := 25.0) -> Variant:
	if not await wait_for(func(): return FileAccess.file_exists(dir + "/" + name), seconds):
		check(false, "the other side never reached '%s'" % name)
		finish()
		await pause_for(60.0)
	return FileAccess.open(dir + "/" + name, FileAccess.READ).get_var()

func finish() -> void:
	print("  [%s] %d passed, %d failed" % [role, passed, failures])
	get_tree().quit(failures)

func face(target: Vector3) -> void:
	var d := target - p.position
	game.rig.yaw = atan2(-d.x, -d.z)
	var eye: Vector3 = p.position + Vector3(0, 1.6, 0)
	var to: Vector3 = target + Vector3(0, 1.0, 0) - eye
	game.rig.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	p.facing = Vector3(d.x, 0, d.z).normalized()

func tp(pos: Vector3) -> void:
	p.position = Vector3(pos.x, game.gen.height(pos.x, pos.z), pos.z)
	p.velocity = Vector3.ZERO

func by_net_id(id: int) -> Creature:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.net_id == id and c.alive():
			return c
	return null

func said(who: String, words: String) -> bool:
	return game.chat.log_lines.any(func(l): return l[0] == who and l[1] == words)

func friend() -> RemotePlayer:
	return Net.remotes.values()[0] if not Net.remotes.is_empty() else null

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[args.find("--role") + 1]
	dir = args[args.find("--dir") + 1]
	online = Array(args).any(func(a): return a.begins_with("--relay="))
	RenderingServer.render_loop_enabled = false
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	p = game.player
	await pause_for(0.5)
	Net.my_name = "Hana" if role == "host" else "Gus"
	if role == "host":
		await _host()
	else:
		await _guest()
	finish()

# ------------------------------------------------------------------ host

func _host() -> void:
	game.host_session(1, 1987, online)
	check(Net.active and Net.hosting and game.menus.mode == "lobby", "hosting opens a lobby")
	if online:
		check(await wait_for(func(): return Net.relay.online), "the room code goes live on the relay")
		check(RelayPeer.read_code(RelayPeer.pretty(Net.relay.code)) == Net.relay.code, "and reads back from how it is shown (%s)" % RelayPeer.pretty(Net.relay.code))
		invite = RelayPeer.pretty(Net.relay.code)
	mark("lobby", invite)
	check(await wait_for(func(): return Net.names.size() == 2, 45.0), "the guest shows up in the lobby")
	game.begin_session()
	mark("started")
	await await_mark("joined")
	check(await wait_for(func(): return friend() != null and friend().heard), "the host sees the guest in the world")
	p.invulnerable = 999.0
	var home: Vector3 = Vector3(40, 0, 30)

	# movement
	tp(home)
	mark("host_moved", p.position)
	var theirs: Vector3 = await await_mark("guest_moved")
	check(await wait_for(func(): return friend().position.distance_to(theirs) < 1.0), "the guest's movement reaches the host")

	# chat
	check(await wait_for(func(): return said("Gus", "hi from Gus")), "the guest's message reaches the host")
	game.say_in_chat("hello Gus")
	mark("replied")
	await await_mark("chat_done")
	check(not said("Gus", "/admin ulzii") and not Game.admin, "a guest's command stays on the guest's phone")

	# guest shoots a monster that lives on the host
	game.spawner.reset()
	var dummy: Creature = game.spawner.spawn("brute", theirs + Vector3(0, 0, -5))
	dummy.max_hp = 5000.0
	dummy.hp = 5000.0
	dummy.def = dummy.def.duplicate()
	for k in ["speed", "run", "dmg", "sight"]:
		dummy.def[k] = 0
	mark("dummy", dummy.net_id)
	check(await wait_for(func(): return dummy.hp < 5000.0), "a guest's shots hurt the host's monsters")
	await await_mark("shot_done")

	# a monster hunts the guest
	dummy.queue_free()
	await pause_for(0.3)
	var hunter: Creature = game.spawner.spawn("wolf", theirs + Vector3(0, 0, -3))
	hunter.max_hp = 5000.0
	hunter.hp = 5000.0
	mark("hunter", hunter.net_id)
	await await_mark("bitten")
	hunter.queue_free()

	# loot: the host drops something next to the guest
	var drop: Pickup = Pickup.drop("medkit", 2, theirs + Vector3(4, 0, 0), 0, 1.0)
	mark("drop", [drop.net_id, theirs + Vector3(4, 0, 0)])
	await await_mark("picked")
	var still: WeakRef = weakref(drop)
	check(await wait_for(func(): return still.get_ref() == null), "a drop the guest takes disappears for the host")

	# story
	var at: int = game.story.index
	game.camp.radio_used.emit()
	check(await wait_for(func(): return game.story.index == at + 1), "the host advances the story")
	mark("story", game.story.index)
	await await_mark("story_seen")
	var crate_count: int = await await_mark("guest_crate")
	check(crate_count == 1 and await wait_for(func(): return 0 in game.story.flags["crates"]), "a crate the guest opens counts for the host")

	var asked: String = await await_mark("guest_job")
	check(await wait_for(func(): return game.story.side.has(asked)), "a side job the guest takes is the party's job")

	# trees, storage, gifts
	var felled: String = await await_mark("felled")
	check(await wait_for(func(): return game.chunks.harvested.has(felled)), "a bush or tree the guest uses up is gone for the host")
	await await_mark("stored", 30.0)
	check(await wait_for(func(): return game.storage.any(func(s): return s.get("id", "") == "crystal")), "shared storage keeps what the guest put in")
	p.inv.selected = 0
	var before := p.inv.count("stew")
	mark("give_me")
	check(await wait_for(func(): return p.inv.count("stew") == before + 3), "a friend can hand over items")

	# down and revive
	p.invulnerable = 999.0
	tp(theirs + Vector3(0.0, 0, 1.2))
	mark("near", p.position)
	await await_mark("ready_down")
	Net.send_hurt(friend().peer, 500.0, p.position)
	check(await wait_for(func(): return friend().downed), "a guest who loses all health goes down, not dead")
	await pause_for(0.3)
	face(friend().position)
	friend().use.interact(p)
	await await_mark("revived")
	check(await wait_for(func(): return not friend().downed and friend().health > 0.0), "and can be revived")

	# the Undercroft together
	game.story.index = 32
	game.story.count = 0
	game._sync()
	await pause_for(0.3)
	game.travel("floor:1")
	check(game.dungeon.layer == 1, "the host goes down")
	mark("floor1")
	await await_mark("down_there")
	for c in get_tree().get_nodes_in_group("creature"):
		if c != game.dungeon.guardian:
			c.queue_free()
	var boss: Creature = game.dungeon.guardian
	boss.hit(999999.0, Vector3.FORWARD, {"magic": true})
	check(await wait_for(func(): return game.dungeon.open), "the guardian falls")
	mark("unsealed")
	await await_mark("saw_unsealed")
	game.travel("out")

	# leaving and coming back
	var pack: int = await await_mark("leaving")
	check(await wait_for(func(): return Net.remotes.is_empty() and Net.names.size() == 1), "a guest who leaves is removed")
	check(game.guests.get("Gus", {}).has("inv"), "the host keeps the guest's pack")
	mark("gone")
	await await_mark("back")
	check(await wait_for(func(): return friend() != null and friend().heard), "the guest can reconnect")
	await await_mark("done")
	game.save_game()
	var saved := SaveSystem.read(SaveSystem.slot_path(game.slot))
	check(saved.get("guests", {}).has("Gus"), "the guest's progress is in the host's save")
	game.to_title()
	mark("closed")

# ------------------------------------------------------------------ guest

func _guest() -> void:
	invite = await await_mark("lobby")
	if online:
		var wrong := [""]
		Net.failed.connect(func(reason): wrong[0] = reason, CONNECT_ONE_SHOT)
		game.join_session(invite.left(-1) + ("2" if invite.right(1) != "2" else "3"))
		check(await wait_for(func(): return wrong[0] != "", 25.0) and "No game found" in wrong[0], "a wrong code says so")
		await pause_for(0.5)
	if online:
		game.join_session(invite.left(-2))
		check(not Net.active and "room code" in game.menus.status, "a half-typed code is pointed out")
	game.join_session(invite)
	check(await wait_for(func(): return Net.names.size() == 2), "joining reaches the lobby")
	await await_mark("started")
	check(await wait_for(func(): return game.state == "play"), "the guest is let into the world")
	check(game.seed_value == 1987, "with the host's seed")
	p.invulnerable = 999.0
	mark("joined")
	var host_at: Vector3 = await await_mark("host_moved")
	check(await wait_for(func(): return friend() != null and friend().position.distance_to(host_at) < 1.0), "the host's movement reaches the guest")
	tp(host_at + Vector3(3, 0, 0))
	mark("guest_moved", p.position)

	game.say_in_chat("hi from Gus")
	await await_mark("replied")
	check(await wait_for(func(): return said("Hana", "hello Gus")), "the host's reply reaches the guest")
	game.say_in_chat("/admin ulzii")
	check(Game.admin, "a guest can use the code too")
	game.say_in_chat("/admin ulzii")
	await pause_for(0.5)
	mark("chat_done")

	var id: int = await await_mark("dummy")
	check(await wait_for(func(): return by_net_id(id) != null), "the host's monster appears for the guest")
	var puppet := by_net_id(id)
	game.rig.first_person = true
	face(puppet.position)
	p.weapon.cooldown = 0.0
	await pause_for(0.3)
	p.input.aim = true
	await pause_for(0.3)
	for i in 3:
		face(puppet.position)
		p.input.fire = true
		p.input.pressed = true
		await pause_for(0.5)
		p.input.fire = false
		await pause_for(0.2)
	p.input.aim = false
	game.rig.first_person = false
	check(await wait_for(func(): return is_instance_valid(puppet) and puppet.hp < 5000.0), "and its health bar follows the host")
	mark("shot_done")

	var hunter: int = await await_mark("hunter")
	p.invulnerable = 0.0
	p.health = 100.0
	check(await wait_for(func(): return p.health < 100.0, 20.0), "a host monster can attack the guest")
	p.invulnerable = 999.0
	p.health = 100.0
	check(by_net_id(hunter) != null and by_net_id(hunter).position.distance_to(p.position) < 8.0, "the guest sees it close in")
	mark("bitten")

	var drop: Array = await await_mark("drop")
	check(await wait_for(func(): return get_tree().get_nodes_in_group("pickup").any(func(n): return n.net_id == drop[0])), "host loot appears for the guest")
	var kits := p.inv.count("medkit")
	tp(drop[1])
	check(await wait_for(func(): return p.inv.count("medkit") == kits + 2), "the guest can pick it up")
	mark("picked")

	var index: int = await await_mark("story")
	check(await wait_for(func(): return game.story.index == index), "story progress reaches the guest")
	mark("story_seen")
	game.camp.open_crate(0, true)
	check(await wait_for(func(): return 0 in game.story.flags["crates"]), "the guest can open a supply crate")
	mark("guest_crate", game.story.flags["crates"].size())
	game.story_event("side_accept", "wolves")
	mark("guest_job", "wolves")
	check(await wait_for(func(): return game.story.side.has("wolves")), "the guest can take a side job")

	var target := {}
	for list in game.chunks.resources.values():
		for e in list:
			if target.is_empty():
				target = e
	var key: String = target["key"]
	game.chunks.deplete(target)
	mark("felled", key)

	p.inv.add("crystal", 2)
	game.open_storage()
	check(await wait_for(func(): return game.state == "bag" and game.bag.mode == "chest"), "the guest can open the shared storage")
	for i in Inventory.SIZE:
		if p.inv.slots[i].get("id", "") == "crystal":
			game.bag._take("inv", i)
			game.bag._place("chest", 3)
			break
	game.bag.close()
	mark("stored")

	await await_mark("give_me")
	p.inv.selected = 0
	p.inv.slots[0] = {"id": "stew", "n": 3}
	friend().use.interact(p)
	check(p.inv.slots[0].is_empty(), "the gift leaves the guest's pack")

	var near: Vector3 = await await_mark("near")
	p.invulnerable = 0.0
	mark("ready_down")
	check(await wait_for(func(): return p.downed), "at zero health the guest is down")
	check(await wait_for(func(): return not p.downed and p.health > 0.0), "the host can pick the guest up")
	p.invulnerable = 999.0
	mark("revived")

	await await_mark("floor1")
	check(await wait_for(func(): return game.dungeon.layer == 1 and p.position.x > 5000.0), "the party travels to the Undercroft together")
	check(await wait_for(func(): return get_tree().get_nodes_in_group("creature").size() > 3), "the guest sees the floor's monsters")
	mark("down_there")
	await await_mark("unsealed")
	check(await wait_for(func(): return game.dungeon.open), "the guest's stairs unseal too")
	mark("saw_unsealed")
	check(await wait_for(func(): return game.dungeon.layer == 0), "and comes back up with the host")

	p.inv.add("katana")
	await pause_for(4.6)  # the pack is sent to the host every few seconds
	mark("leaving", p.inv.count("katana"))
	game.to_title()
	await await_mark("gone")
	await pause_for(0.5)
	game.join_session(invite)
	check(await wait_for(func(): return game.state == "play"), "rejoining goes straight back into the world")
	check(p.inv.count("katana") == 1, "with the same pack")
	mark("back")
	await pause_for(1.5)
	mark("done")
	await await_mark("closed")
	check(await wait_for(func(): return game.state == "title"), "when the host quits the guest returns to the title")
