class_name Hud
extends Control
## Bars, hotbar, objective, crosshair, messages, boss health and the first-person hands.

const SLOT := 58.0
const CREAM := Color(0.96, 0.91, 0.8)
const AMBER := Color(0.93, 0.68, 0.34)
const INK := Color(0.05, 0.03, 0.08, 0.92)

var player: Player
var toast := ""
var toast_time := 0.0
var banner := ""
var banner_sub := ""
var banner_time := 0.0
var feed: Array = []  # [id, count, seconds]
var quiet := false  # hides prompts while dialogue is up
var name_time := 0.0
var last_held := ""
var views := {}
var hands := TextureRect.new()
var atlas := AtlasTexture.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hands.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hands.stretch_mode = TextureRect.STRETCH_SCALE
	hands.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hands.texture = atlas
	hands.show_behind_parent = true
	add_child(hands)

func say(t: String) -> void:
	toast = Lang.t(t)
	toast_time = 3.5

func title_card(t: String, sub := "") -> void:
	banner = Lang.t(t)
	banner_sub = Lang.t(sub)
	banner_time = 4.0

func collected(id: String, n: int) -> void:
	for f in feed:
		if f[0] == id:
			f[1] += n
			f[2] = 3.0
			return
	feed.append([id, n, 3.0])
	if feed.size() > 5:
		feed.pop_front()

func slot_rect(i: int) -> Rect2:
	var width := SLOT * Inventory.HOTBAR
	return Rect2(Vector2((size.x - width) * 0.5 + i * SLOT, size.y - SLOT - 10.0), Vector2(SLOT, SLOT))

func slot_at(p: Vector2) -> int:
	for i in Inventory.HOTBAR:
		if slot_rect(i).has_point(p):
			return i
	return -1

func _process(delta: float) -> void:
	toast_time -= delta
	banner_time -= delta
	name_time -= delta
	for f in feed:
		f[2] -= delta
	feed = feed.filter(func(f): return f[2] > 0.0)
	if player:
		var held: String = player.inv.held().get("id", "")
		if held != last_held:
			last_held = held
			name_time = 2.0
	_update_hands()
	queue_redraw()

func _view(name: String) -> Texture2D:
	if not views.has(name):
		views[name] = load("res://assets/sprites/viewmodel/%s.png" % name)
	return views[name]

func _update_hands() -> void:
	var id := player.shown_weapon() if player else ""
	hands.visible = player != null and player.rig.first_person and player.health > 0.0 and id != ""
	if not hands.visible:
		return
	var w: Dictionary = Items.WEAPONS[id]
	var sheet := id
	var frame := 0
	var s := 3.6
	var offset := Vector2(60.0, 0.0)
	var turn := 0.0
	var progress := clampf(1.0 - player.action_time / maxf(player.sprite.duration(player.action), 0.05), 0.0, 1.0) if player.action in ["melee", "cast", "shoot"] else 0.0
	if w["type"] == "melee":
		var total := clampf(w["delay"], 0.3, player.sprite.duration("melee"))
		var t := clampf(1.0 - player.action_time / total, 0.0, 1.0) if player.action == "melee" else -1.0
		if id == "hatchet":
			frame = clampi(int(t * 6.0), 0, 5) if t >= 0.0 else 0
		elif t >= 0.0:
			# wind up to the right, sweep across, settle
			if t < 0.3:
				turn = lerpf(0.0, 0.5, t / 0.3)
				offset += Vector2(lerpf(0, 90, t / 0.3), lerpf(0, -30, t / 0.3))
			else:
				var k := ease((t - 0.3) / 0.7, 0.4)
				turn = lerpf(0.5, -1.15, k) if k < 0.75 else lerpf(-0.82, 0.0, (k - 0.75) * 4.0)
				offset += Vector2(lerpf(90, -330, sin(k * PI)), lerpf(-30, 110, sin(k * PI)))
	elif w["type"] == "magic":
		s = 2.7  # staffs are long; drawn smaller and to the side so they don't block the view
		offset.x = 230.0
		if player.action == "cast":
			var k := sin(progress * PI)
			offset += Vector2(-110, -55) * k
			turn = -0.28 * k
	else:
		var centred := lerpf(60.0, -70.0, player.rig.aim_blend)
		offset.x = centred
		var reloading := player.weapon.reloading > 0.0
		if id == "pistol":
			if reloading:
				sheet = "pistol_reload"
				frame = clampi(int((1.0 - player.weapon.reloading / w["reload"]) * 8.0), 0, 7)
			elif player.action == "shoot":
				sheet = "pistol_shoot"
				frame = clampi(int(progress * 4.0), 0, 3)
			else:
				sheet = "pistol_idle"
		else:
			if reloading:
				var k := sin(clampf(1.0 - player.weapon.reloading / w["reload"], 0.0, 1.0) * PI)
				offset += Vector2(20, 130) * k
				turn = 0.35 * k
			elif player.action == "shoot":
				var k := 1.0 - progress
				offset += Vector2(8, 34) * k
				turn = 0.05 * k
	atlas.atlas = _view(sheet)
	atlas.region = Rect2(frame * 240, 0, 240, 160)
	var bob := Vector2(sin(player.rig.bob), absf(cos(player.rig.bob))) * 9.0 * clampf(player.velocity.length() / 4.0, 0.0, 1.0)
	hands.size = Vector2(240, 160) * s
	hands.pivot_offset = hands.size * Vector2(0.6, 0.95)
	hands.rotation = turn
	hands.position = Vector2(size.x * 0.5 - hands.size.x * 0.5, size.y - hands.size.y + 14.0) + (offset + bob).round()
	var night: bool = Game.main.daynight.is_night() and not Game.main.dungeon.layer > 0
	hands.modulate = Color(0.62, 0.66, 0.9) if night else Color.WHITE

func _text(pos: Vector2, t: String, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var font := get_theme_default_font()
	t = Lang.t(t)
	draw_string_outline(font, pos, t, align, width, font_size, 6, Color(INK, color.a))
	draw_string(font, pos, t, align, width, font_size, color)

func _wrapped(pos: Vector2, t: String, font_size: int, color: Color, width: float) -> void:
	var font := get_theme_default_font()
	t = Lang.t(t)
	draw_multiline_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, 4, 6, INK)
	draw_multiline_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, 4, color)

func _bar(pos: Vector2, icon: String, value: float, color: Color, width := 190.0) -> void:
	draw_texture_rect(Items.icon(icon), Rect2(pos + Vector2(-4, -5), Vector2(26, 26)), false)
	var at := pos + Vector2(28, 0)
	draw_rect(Rect2(at - Vector2(3, 3), Vector2(width + 6, 20)), Color(0.06, 0.04, 0.08, 0.78))
	draw_rect(Rect2(at, Vector2(width * clampf(value, 0, 100) / 100.0, 14)), color)
	draw_rect(Rect2(at, Vector2(width * clampf(value, 0, 100) / 100.0, 4)), color.lightened(0.35))
	for i in range(1, 10):
		draw_rect(Rect2(at + Vector2(width * i / 10.0, 0), Vector2(2, 14)), Color(0.06, 0.04, 0.08, 0.55))

func _slot(r: Rect2, stack: Dictionary, selected: bool) -> void:
	draw_rect(r.grow(-2), Color(0.09, 0.07, 0.11, 0.72))
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 3)), Color(0, 0, 0, 0.45))
	draw_rect(r.grow(-2), AMBER if selected else Color(0.55, 0.5, 0.55, 0.75), false, 4.0 if selected else 2.0)
	if stack.is_empty():
		return
	draw_texture_rect(Items.icon(stack["id"]), Rect2(r.position + Vector2(5, 5), r.size - Vector2(10, 10)), false)
	var label := ""
	if stack.has("mag"):
		label = str(stack["mag"])
	elif stack["n"] > 1:
		label = str(stack["n"])
	if label != "":
		_text(r.position + Vector2(0, r.size.y - 7), label, 17, CREAM, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 7)

func _boss() -> Creature:
	for c in get_tree().get_nodes_in_group("creature"):
		if c.alive() and c.def.get("boss", false) and c.global_position.distance_to(player.position) < 30.0:
			return c
	var d: Dungeon = Game.main.dungeon
	if d.layer > 0 and d.guardian and is_instance_valid(d.guardian) and d.guardian.alive() and d.guardian.global_position.distance_to(player.position) < 20.0:
		return d.guardian
	return null

func _draw() -> void:
	if player == null:
		return
	var main := Game.main
	var w := player.weapon
	var inv := player.inv
	# vital signs
	var x := 24.0
	_bar(Vector2(x, 24), "medkit", player.health, Color(0.82, 0.24, 0.25))
	_bar(Vector2(x, 48), "meat_cooked", player.hunger, Color(0.82, 0.52, 0.2))
	_bar(Vector2(x, 72), "water", player.thirst, Color(0.28, 0.55, 0.86))
	_bar(Vector2(x, 96), "feather", player.stamina, Color(0.55, 0.55, 0.3) if player.exhausted else Color(0.82, 0.76, 0.3))
	_bar(Vector2(x, 120), "mana_tonic", player.mana, Color(0.6, 0.36, 0.86))
	_text(Vector2(x + 232, 36), str(ceili(player.health)), 18, CREAM)
	if inv.armor != "":
		draw_texture_rect(Items.icon(inv.armor), Rect2(Vector2(x + 262, 16), Vector2(28, 28)), false)
	if Game.admin:
		_text(Vector2(x + 232, 62), "ADMIN", 18, Color(1.0, 0.45, 0.85))
	# the current objective
	var step: Dictionary = main.story.step()
	_text(Vector2(x, 168), (Lang.t("FLOOR %d / %d") % [main.dungeon.layer, Dungeon.LAYERS]) if main.dungeon.layer > 0 else Lang.t(step["ch"]).to_upper(), 16, AMBER)
	_wrapped(Vector2(x, 192), main.story.objective(inv), 19, CREAM, 360.0)
	var y := 262.0
	for f in feed:
		var a := clampf(f[2], 0.0, 1.0)
		draw_texture_rect(Items.icon(f[0]), Rect2(Vector2(x, y - 20), Vector2(28, 28)), false, Color(1, 1, 1, a))
		_text(Vector2(x + 34, y), "+%d %s" % [f[1], Items.title(f[0])], 17, Color(CREAM, a))
		y += 30.0
	# friends
	var fy := 300.0 + feed.size() * 30.0
	for r in Net.remotes.values():
		_text(Vector2(x, fy), r.pname + ("  " + Lang.t("DOWN") if r.downed else ""), 17, Color(0.5, 0.92, 1.0) if not r.downed else Color(1.0, 0.5, 0.45))
		draw_rect(Rect2(Vector2(x, fy + 6), Vector2(104, 8)), INK)
		draw_rect(Rect2(Vector2(x + 2, fy + 8), Vector2(r.health, 4)), Color(0.82, 0.24, 0.25))
		fy += 34.0
	# clock under the map
	var clock: String = main.daynight.clock_text() if main.dungeon.layer == 0 else "below"
	_text(Vector2(size.x - 210, 230), Lang.t(clock) + ("  " + Lang.t("rain") if main.daynight.rain > 0.3 and main.dungeon.layer == 0 else ""), 16, Color(CREAM, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, 188)
	# hotbar
	for i in Inventory.HOTBAR:
		_slot(slot_rect(i), inv.slots[i], i == inv.selected)
	var bar_left := slot_rect(0).position
	var bar_right := slot_rect(Inventory.HOTBAR - 1).end
	var held: Dictionary = inv.held()
	if name_time > 0.0 and not held.is_empty():
		_text(Vector2(bar_left.x, bar_left.y - 14), Items.title(held["id"]), 20, Color(CREAM, clampf(name_time, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, bar_right.x - bar_left.x)
	if w.uses_ammo():
		var t := Lang.t("RELOADING") if w.reloading > 0.0 else "%d / %d" % [w.mag(), w.reserve()]
		_text(Vector2(bar_right.x - 200, bar_left.y - 40), t, 30, CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 196)
	elif w.kind() == "magic":
		_text(Vector2(bar_right.x - 200, bar_left.y - 40), Lang.t("%d mana") % w.def()["mana"], 24, Color(0.82, 0.68, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, 196)
	# crosshair
	var c := size * 0.5
	if player.health > 0.0 and w.kind() in ["gun", "bow"]:
		var gap: float = lerpf(11.0, 5.0, player.rig.aim_blend) + float(w.def()["spread"]) * 90.0
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * gap, c + d * (gap + 7.0), INK, 4.0)
			draw_line(c + d * gap, c + d * (gap + 7.0), CREAM, 2.0)
	else:
		draw_circle(c, 4.0, INK)
		draw_circle(c, 2.5, Color(0.82, 0.68, 1.0) if w.kind() == "magic" else CREAM)
	if player.focused and not quiet:
		_text(Vector2(c.x - 300, c.y + 74), player.focused.prompt, 22, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 600)
	var boss := _boss()
	if boss:
		var bw := 420.0
		var at := Vector2(c.x - bw * 0.5, 40)
		var title: String = Lang.t(boss.def["name"]) if boss.def.get("boss", false) else Lang.t("Floor guardian: %s") % Lang.t(boss.def["name"])
		_text(Vector2(at.x, at.y - 10), title, 22, Color(1.0, 0.75, 0.85), HORIZONTAL_ALIGNMENT_CENTER, bw)
		draw_rect(Rect2(at - Vector2(3, 3), Vector2(bw + 6, 20)), INK)
		draw_rect(Rect2(at, Vector2(bw * clampf(boss.hp / boss.max_hp, 0.0, 1.0), 14)), Color(0.75, 0.16, 0.45))
		draw_rect(Rect2(at, Vector2(bw * clampf(boss.hp / boss.max_hp, 0.0, 1.0), 4)), Color(1.0, 0.45, 0.7))
	if toast_time > 0.0:
		_text(Vector2(c.x - 440, 118), toast, 23, Color(1, 0.94, 0.8, clampf(toast_time, 0.0, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, 880)
	if banner_time > 0.0:
		var a := clampf(minf(banner_time, (4.0 - banner_time) * 2.0), 0.0, 1.0)
		_text(Vector2(c.x - 500, c.y - 150), banner, 46, Color(AMBER, a), HORIZONTAL_ALIGNMENT_CENTER, 1000)
		if banner_sub != "":
			_text(Vector2(c.x - 500, c.y - 114), banner_sub, 21, Color(CREAM, a), HORIZONTAL_ALIGNMENT_CENTER, 1000)
	if player.downed:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.0, 0.02, 0.45))
		_text(Vector2(c.x - 300, c.y - 70), "DOWNED", 52, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 600)
		_text(Vector2(c.x - 300, c.y - 30), Lang.t("A friend has %d seconds to revive you") % ceili(player.bleed), 22, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 600)
	elif player.health <= 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.0, 0.02, 0.4))
		_text(Vector2(c.x - 300, c.y - 80), "YOU FELL", 56, CREAM, HORIZONTAL_ALIGNMENT_CENTER, 600)
	elif player.since_damage < 0.5:
		var a := (0.5 - player.since_damage) * 0.8
		for i in 4:
			var inset := i * 18.0
			draw_rect(Rect2(Vector2.ONE * (inset + 9.0), size - Vector2.ONE * (inset * 2.0 + 18.0)), Color(0.75, 0.05, 0.08, a * (1.0 - i * 0.24)), false, 18.0)
	elif player.health < 25.0:
		var pulse := 0.25 + 0.15 * sin(Time.get_ticks_msec() / 160.0)
		draw_rect(Rect2(Vector2.ONE * 9.0, size - Vector2.ONE * 18.0), Color(0.75, 0.05, 0.08, pulse), false, 18.0)
