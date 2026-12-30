extends Node
## Visual check: visits the important places in the real game and saves screenshots.
## Run: godot --fixed-fps 60 res://tests/shots.tscn -- <output_dir> [names...]
## "ui" instead of names walks the menus and panels; add "mn" for Mongolian.

var game: Node
var p: Player
var out := "/tmp/shots"
var only := []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
		only = Array(args.slice(1))
	Settings.values["language"] = "mn" if "mn" in only else "en"
	TranslationServer.set_locale(Settings.values["language"])
	only.erase("mn")
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps; drawn only for shots
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	p = game.player
	await _run()
	get_tree().quit()

func frames(n: int) -> void:
	for i in n:
		p.invulnerable = 999.0
		await get_tree().process_frame

func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	await frames(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("%s  draws=%d" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	RenderingServer.render_loop_enabled = false

func clear() -> void:
	for i in 40:
		if game.dialogue.visible and not game.dialogue.asking:
			game.dialogue.advance()
		await get_tree().process_frame

func go(pos: Vector3, yaw: float, pitch := -0.18, fp := false) -> void:
	p.respawn(Vector3(pos.x, game.gen.height(pos.x, pos.z), pos.z))
	game.rig.yaw = yaw
	game.rig.pitch = pitch
	game.rig.first_person = fp
	p.facing = Vector3(-sin(yaw), 0, -cos(yaw))
	if game.dungeon.layer == 0:
		game.chunks.update_focus(p.position)
		game.chunks.build_now(49)
	await frames(90)
	await clear()

func look_at_point(from: Vector3, to: Vector3, pitch := -0.14, fp := false) -> void:
	await go(from, atan2(-(to.x - from.x), -(to.z - from.z)), pitch, fp)

func time(t: float, rain := 0.0) -> void:
	game.daynight.time = t
	game.daynight.rain = rain
	game.daynight.apply()

func equip(id: String) -> void:
	p.inv.slots[0] = {"id": id, "n": 1, "mag": 12}
	p.inv.selected = 0
	var w: Dictionary = Items.WEAPONS[id]
	if w.has("ammo"):
		p.inv.add(w["ammo"], 40)
	p.mana = 100.0
	p.weapon.cancel()
	p.inv.changed.emit()

func attack(hold := 3) -> void:
	p.weapon.cooldown = 0.0
	p.action = ""
	p.action_time = 0.0
	p.input.aim = true
	await frames(10)
	p.input.fire = true
	p.input.pressed = true
	await frames(hold)

func stop() -> void:
	p.input.fire = false
	p.input.aim = false
	await frames(40)

func monster(kind: String, at: Vector3, still := true) -> Creature:
	var c: Creature = game.spawner.spawn(kind, Vector3(at.x, game.gen.height(at.x, at.z), at.z))
	if still:
		c.def = c.def.duplicate()
		for k in ["speed", "run", "dmg", "sight"]:
			c.def[k] = 0
	c.facing = (p.position - c.position).normalized()
	return c

func want(n: String) -> bool:
	return only.is_empty() or only.any(func(o): return n.contains(o))

## Every screen with words on it.
func _ui() -> void:
	await frames(20)
	await shot("u01_title")
	game.menus.status = "No game found with that code. Is the host's game open?"
	game.menus.show_multiplayer()
	await frames(5)
	await shot("u02_multiplayer")
	game.menus.status = ""
	game.menus.show_settings("title")
	await frames(5)
	await shot("u03_settings")
	game.menus.show_slots(true)
	await frames(5)
	await shot("u04_slots")
	game.host_session(3, 7, true)
	for i in 600:
		if Net.relay == null or Net.relay.online:
			break
		await get_tree().process_frame
	await frames(40)
	await shot("u05_lobby")
	Net.leave()
	game.start_new(1, 1987)
	await frames(40)
	await shot("u06_start")
	await clear()
	await frames(30)
	game.chat.add("Бат", "Сайн уу, наашаа ир! Би хуучин хаалганы дэргэд байна.")
	game.run_command("/admin ulzii")
	game.hud.say("You need a pickaxe, crowbar or sledgehammer for stone")
	p.inv.add("log", 3)
	game.on_collected("log", 3)
	game.story.index = 24
	await frames(20)
	await shot("u07_hud")
	game.open_chat()
	await frames(10)
	await shot("u08_chat")
	game.chat.close()
	game.dialogue.open([["ILSE (RECORD)", "There are ten floors under the old gate, far south of the camp. I'm going to switch it off from inside."]])
	await frames(200)
	await shot("u09_talk")
	game.dialogue.close()
	game.story.index = 20
	game._npc_menu("bram", "Trade's open. Scrap is as good as money.")
	await frames(120)
	await shot("u10_choices")
	game.dialogue.close()
	await frames(5)
	for spec in [["pistol", 1], ["ember_staff", 1], ["bandage", 6], ["iron_vest", 1], ["log", 14], ["iron", 7], ["scrap", 33], ["cloth", 9], ["herb", 5], ["plank", 12], ["stick", 8]]:
		p.inv.add(spec[0], spec[1])
	game.open_bag()
	for i in Recipes.LIST.size():
		if Recipes.LIST[i][0] == "medkit":
			game.bag._fill(i)
			break
	game.bag.chosen = ["inv", 0]
	await frames(10)
	await shot("u11_bag")
	game.bag.say("That is not something you can use")
	game.bag.catalogue = true
	await frames(10)
	await shot("u12_all_items")
	game.bag.catalogue = false
	game.bag.close()
	game._open_screen("trade", Story.TRADES["bram"], Lang.t("Trade with %s") % Lang.t("Bram"))
	await frames(5)
	await shot("u13_trade")
	game.bag.close()
	game.show_storage(game.storage)
	await frames(5)
	await shot("u14_chest")
	game.bag.close()
	game.minimap.set_full(true)
	await frames(10)
	await shot("u15_map")
	game.minimap.set_full(false)
	game.hud.title_card("You're in", "Stay close. The host's story is everyone's.")
	await frames(40)
	await shot("u16_banner")
	game.pause()
	await frames(5)
	await shot("u17_pause")
	game.resume()
	p.downed = true
	p.bleed = 20.0
	await frames(3)
	await shot("u18_downed")
	p.downed = false

func _run() -> void:
	if "ui" in only:
		await _ui()
		return
	await frames(30)
	await shot("01_title")
	game.start_new(1, 1987)
	await frames(30)
	await clear()
	var gen: WorldGen = game.gen

	await go(Vector3(1.0, 0, -3.0), 0.25)
	await shot("02_camp")

	time(0.72)
	var sun: Vector3 = game.daynight.sun.global_basis.z
	await go(Vector3(6.0, 0, 6.0), atan2(-sun.x, -sun.z), 0.06, true)
	await shot("03_sun_glare")

	time(0.45)
	await go(Vector3(30.0, 0, 25.0), 0.6, -0.12)
	for spec in [["wolf", Vector3(-3, 0, -6)], ["boar", Vector3(0, 0, -7)], ["deer", Vector3(3.5, 0, -8)], ["hollow", Vector3(-1.5, 0, -10)], ["golem", Vector3(5, 0, -12)]]:
		var off: Vector3 = spec[1].rotated(Vector3.UP, 0.6)
		monster(spec[0], p.position + off)
	await frames(20)
	await shot("04_creatures")

	equip("ember_staff")
	await attack(16)
	await shot("05_magic_fire")
	await stop()
	equip("storm_staff")
	await attack(5)
	await shot("06_magic_storm")
	await stop()
	equip("frost_staff")
	game.rig.first_person = true
	await attack(14)
	await shot("07_magic_frost_fp")
	await stop()
	equip("assault_rifle")
	await attack(5)
	await shot("08_rifle_fp")
	await stop()
	equip("katana")
	game.rig.first_person = false
	await attack(7)
	await shot("09_katana")
	await stop()
	game.spawner.reset()

	var v: Vector3 = gen.site("village")
	await look_at_point(v + Vector3(3, 0, 30), v + Vector3(0, 0, -5), -0.2)
	await shot("10_village")
	var c: Vector3 = gen.site("city")
	await look_at_point(c + Vector3(2, 0, 52), c, -0.05)
	await shot("11_city")
	var f: Vector3 = gen.site("fort")
	await look_at_point(f + Vector3(34, 0, 18), f, -0.2)
	await shot("12_fort")
	var g: Vector3 = gen.site("gate")
	time(0.76)
	await look_at_point(g + Vector3(2, 0, -18), g + Vector3(0, 0, 3), -0.08)
	await shot("13_gate_dusk")

	time(0.45)
	var house := {}
	for x in range(-6, 6):
		for z in range(-6, 6):
			var h := gen.house(x, z)
			if house.is_empty() and not h.is_empty() and not h["ruined"]:
				house = h
	var at := Vector3(house["x"], 0, house["z"])
	var front := Vector3(0, 0, 1).rotated(Vector3.UP, house["turn"] * PI * 0.5)
	await look_at_point(at + front * 11.0 + front.cross(Vector3.UP) * 4.0, at, -0.12)
	await shot("14_house")

	time(0.0)
	await go(Vector3(0.5, 0, -1.0), 0.2, -0.14)
	await shot("15_night")
	time(0.45, 1.0)
	await go(Vector3(14.0, 0, 8.0), -0.5, -0.1)
	await frames(60)
	await shot("16_rain")
	time(0.45)

	game.minimap.set_full(true)
	await frames(10)
	await shot("17_map")
	game.minimap.set_full(false)

	p.inv.clear()
	for spec in [["pistol", 1], ["assault_rifle", 1], ["ember_staff", 1], ["katana", 1], ["hatchet", 1], ["bandage", 6], ["meat_cooked", 4], ["water", 3], ["iron_vest", 1], ["log", 14], ["iron", 7], ["scrap", 33], ["cloth", 9], ["herb", 5], ["crystal", 3], ["plank", 12], ["stick", 8], ["ammo_pistol", 60]]:
		p.inv.add(spec[0], spec[1])
	game.open_bag()
	for i in Recipes.LIST.size():
		if Recipes.LIST[i][0] == "iron_vest" or Recipes.LIST[i][0] == "medkit":
			game.bag._fill(i)
			break
	await frames(10)
	await shot("18_bag")
	game.bag.close()
	game._open_screen("trade", Story.TRADES["bram"], "Trade with Bram")
	await frames(5)
	await shot("19_trade")
	game.bag.close()

	game.story.index = 32
	game.story.flags["deepest"] = 10
	for spec in [[1, "20_floor1"], [4, "21_floor4"], [5, "22_floor5_boss"], [7, "23_floor7"], [10, "24_floor10_boss"]]:
		if not want(spec[1]):
			continue
		game.goto_floor(spec[0])
		await frames(60)
		await clear()
		var d: Dungeon = game.dungeon
		var boss: Creature = d.guardian
		if boss:
			for k in ["speed", "run", "dmg"]:
				boss.def = boss.def.duplicate()
				boss.def[k] = 0
			var room: Vector3 = d.world(d.rooms[d.rooms.size() - 1].get_center())
			var from: Vector3 = boss.position + (room - boss.position).normalized() * 0.1 + Vector3(0, 0, 8)
			if d.cell(d.grid(from).x, d.grid(from).y) != 1:
				from = boss.position + Vector3(0, 0, -8)
			if d.cell(d.grid(from).x, d.grid(from).y) != 1:
				from = boss.position + Vector3(8, 0, 0)
			await look_at_point(from, boss.position, -0.22)
		equip("ember_staff" if spec[0] < 7 else "storm_staff")
		await attack(12)
		await shot(spec[1])
		await stop()
	game.goto_floor(0)
