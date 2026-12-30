class_name InventoryScreen
extends Control
## The bag: pack and hotbar slots, a 3x3 crafting table with a recipe book,
## shared storage and trading. Tap an item then tap a slot, or drag it.
## Hold a stack to take half.

signal closed
signal crafted(id: String, n: int)
signal threw(id: String, n: int)
signal chest_changed

const S := 66.0
const PANEL := Vector2(1180, 660)
const BASE := Color(0.76, 0.73, 0.70)
const LIGHT := Color(0.96, 0.94, 0.91)
const DARK := Color(0.27, 0.24, 0.26)
const SLOT := Color(0.53, 0.49, 0.50)
const TEXT := Color(0.16, 0.13, 0.16)
const ROW := 62.0

var player: Player
var inv: Inventory
var mode := "craft"  # craft, chest or trade
var grid: Array = []
var chest: Array = []
var trades: Array = []
var heading := ""
var cursor := {}
var chosen: Array = []  # [area, index] last touched
var order: Array = []   # recipe indices, craftable first
var pointer := Vector2.ZERO
var press_at := Vector2.ZERO
var press_hit: Array = []
var press_time := 0.0
var pressing := false
var picked_now := false
var held_long := false
var scroll := 0.0
var scrolling := false
var note := ""
var note_time := 0.0
var catalogue := false  # admin: every item, free, in place of the recipe book

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

func open(who: Player, new_mode := "craft", data: Array = [], title := "") -> void:
	player = who
	inv = who.inv
	mode = new_mode
	heading = title
	grid = []
	for i in 9:
		grid.append({})
	chest = data if mode == "chest" else []
	trades = data if mode == "trade" else []
	cursor = {}
	chosen = []
	scroll = 0.0
	pressing = false
	note_time = 0.0
	catalogue = catalogue and Game.admin and mode == "craft"
	_sort_recipes()
	visible = true
	queue_redraw()

func close() -> void:
	if not visible:
		return
	_put_back(cursor)
	cursor = {}
	for i in grid.size():
		_put_back(grid[i])
		grid[i] = {}
	visible = false
	closed.emit()

## Return a stack to the pack; what does not fit falls on the ground.
func _put_back(stack: Dictionary) -> void:
	if stack.is_empty():
		return
	var left := inv.add(stack["id"], stack["n"], stack)
	if left > 0:
		threw.emit(stack["id"], left)

func _can_craft(index: int) -> bool:
	return inv.has_all(Recipes.needs(index))

func _sort_recipes() -> void:
	var yes := []
	var no := []
	for i in Recipes.LIST.size():
		(yes if _can_craft(i) else no).append(i)
	order = yes + no

func say(t: String) -> void:
	note = Lang.t(t)
	note_time = 3.0

# ---------------------------------------------------------------- layout

func origin() -> Vector2:
	return ((size - PANEL) * 0.5).floor()

## Every item in the game, in the order the All items page shows them.
static func all_items() -> Array:
	return Items.WEAPONS.keys() + Items.ARMOR.keys() + Items.FOOD.keys() + Items.OTHER.keys()

func _toggle_rect() -> Rect2:
	return Rect2(origin() + Vector2(440, 10), Vector2(200, 48))

func _book_rect() -> Rect2:
	return Rect2(origin() + Vector2(662, 270), Vector2(496, 372))

## Every touchable rectangle as [rect, area, index].
func _hits() -> Array:
	var o := origin()
	var out := []
	out.append([Rect2(o + Vector2(PANEL.x - 66, 10), Vector2(56, 48)), "close", 0])
	for row in 3:
		for col in 9:
			out.append([Rect2(o + Vector2(24 + col * S, 336 + row * S), Vector2(S, S)), "inv", 9 + row * 9 + col])
	for col in 9:
		out.append([Rect2(o + Vector2(24 + col * S, 550), Vector2(S, S)), "inv", col])
	match mode:
		"craft":
			out.append([Rect2(o + Vector2(36, 134), Vector2(S, S)), "armor", 0])
			for i in 9:
				out.append([Rect2(o + Vector2(150 + (i % 3) * S, 70 + (i / 3) * S), Vector2(S, S)), "grid", i])
			out.append([Rect2(o + Vector2(440, 124), Vector2(90, 90)), "out", 0])
		"chest":
			for row in 3:
				for col in 9:
					out.append([Rect2(o + Vector2(24 + col * S, 80 + row * S), Vector2(S, S)), "chest", row * 9 + col])
	if mode == "craft" and Game.admin:
		out.append([_toggle_rect(), "all", 0])
		if catalogue:
			var ids := all_items()
			for k in ids.size():
				out.append([Rect2(o + Vector2(662 + (k % 8) * 62, 68 + (k / 8) * 62), Vector2(62, 62)), "give", k])
			return out
	var x := o.x + 662.0
	if mode != "trade":  # the trade list needs that whole column
		out.append([Rect2(x + 14, o.y + 196, 148, 50), "use", 0])
		out.append([Rect2(x + 174, o.y + 196, 148, 50), "half", 0])
		out.append([Rect2(x + 334, o.y + 196, 148, 50), "drop", 0])
	var book := _book_rect()
	if mode == "craft":
		for k in order.size():
			var r := Rect2(book.position + Vector2((k % 2) * 248, (k / 2) * ROW - scroll), Vector2(244, ROW - 4))
			if r.intersects(book):
				out.append([r.intersection(book), "recipe", order[k]])
	elif mode == "trade":
		for k in trades.size():
			var r := Rect2(book.position + Vector2(0, -200 + k * 56 - scroll), Vector2(496, 52))
			var area := Rect2(book.position + Vector2(0, -200), book.size + Vector2(0, 200))
			if r.intersects(area):
				out.append([r.intersection(area), "trade", k])
	return out

func _hit(p: Vector2) -> Array:
	for h in _hits():
		if h[0].has_point(p):
			return h
	return []

# ---------------------------------------------------------------- slots

func _peek(area: String, i: int) -> Dictionary:
	match area:
		"inv": return inv.slots[i]
		"grid": return grid[i]
		"chest": return chest[i]
		"armor": return {"id": inv.armor, "n": 1} if inv.armor != "" else {}
	return {}

func _put(area: String, i: int, v: Dictionary) -> void:
	match area:
		"inv": inv.slots[i] = v
		"grid": grid[i] = v
		"chest": chest[i] = v
		"armor": inv.armor = v.get("id", "")

func _is_slot(area: String) -> bool:
	return area in ["inv", "grid", "chest", "armor"]

func _changed(area: String) -> void:
	inv.changed.emit()
	if area == "chest":
		chest_changed.emit()

func _take(area: String, i: int) -> void:
	cursor = _peek(area, i).duplicate()
	_put(area, i, {})
	_changed(area)

func _place(area: String, i: int) -> void:
	if cursor.is_empty():
		return
	if area == "armor" and not Items.ARMOR.has(cursor["id"]):
		say("Only vests go there")
		return
	var there := _peek(area, i)
	if there.is_empty():
		_put(area, i, cursor)
		cursor = {}
	elif there["id"] == cursor["id"] and Items.stack_size(cursor["id"]) > 1 and there["n"] < Items.stack_size(cursor["id"]):
		var moved := mini(cursor["n"], Items.stack_size(cursor["id"]) - there["n"])
		there["n"] += moved
		cursor["n"] -= moved
		if cursor["n"] <= 0:
			cursor = {}
	else:
		_put(area, i, cursor)
		cursor = there.duplicate()
	chosen = [area, i]
	_changed(area)

func _split(area: String, i: int) -> void:
	var there := _peek(area, i)
	if cursor.is_empty() and not there.is_empty() and there.get("n", 1) > 1:
		var half := int(ceil(there["n"] / 2.0))
		cursor = {"id": there["id"], "n": half}
		there["n"] -= half
		_changed(area)

func _ids() -> Array:
	return grid.map(func(s): return s.get("id", ""))

func _room_for(id: String, n: int) -> bool:
	var cap := Items.stack_size(id)
	var room := 0
	for s in inv.slots:
		if s.is_empty():
			room += cap
		elif s["id"] == id and cap > 1:
			room += cap - s["n"]
	return room >= n

func _craft(many: bool) -> void:
	var made := 0
	var what := ""
	for attempt in (64 if many else 1):
		var index := Recipes.find(_ids())
		if index < 0:
			break
		var id: String = Recipes.LIST[index][0]
		var n: int = Recipes.LIST[index][1]
		if not _room_for(id, n):
			say("Your pack is full")
			break
		for i in 9:
			if not grid[i].is_empty():
				grid[i]["n"] -= 1
				if grid[i]["n"] <= 0:
					grid[i] = {}
		inv.add(id, n)
		made += n
		what = id
	if made > 0:
		Audio.play("craft")
		say(Lang.t("Crafted %d x %s") % [made, Items.title(what)])
		crafted.emit(what, made)

## Lay a recipe on the table from what is in the pack.
func _fill(index: int) -> void:
	var want := Recipes.layout(index)
	if _ids() != want:
		for i in 9:
			_put_back(grid[i])
			grid[i] = {}
	var need := Recipes.needs(index)
	for id in need:
		if inv.count(id) < need[id]:
			say(Lang.t("Need %d x %s for that") % [need[id] - inv.count(id), Items.title(id)])
			return
	for i in 9:
		if want[i] == "":
			continue
		inv.remove(want[i], 1)
		if grid[i].is_empty():
			grid[i] = {"id": want[i], "n": 1}
		else:
			grid[i]["n"] += 1
	Audio.play("ui", 1.2)

## Admin: put a full stack of anything in the pack.
func _give(id: String) -> void:
	var n := Items.stack_size(id)
	var extra := {}
	if Items.WEAPONS.has(id) and Items.WEAPONS[id].has("mag"):
		extra = {"mag": Items.WEAPONS[id]["mag"]}
	if inv.add(id, n, extra) >= n:
		say("Your pack is full")
		Audio.play("deny")
		return
	Audio.play("pickup")
	say(Lang.t("Got %s") % Items.title(id))

func _trade(k: int) -> void:
	var t: Array = trades[k]
	if inv.count(t[0]) < t[1]:
		say(Lang.t("You need %d x %s") % [t[1], Items.title(t[0])])
		Audio.play("deny")
		return
	if not _room_for(t[2], t[3]):
		say("Your pack is full")
		return
	inv.remove(t[0], t[1])
	inv.add(t[2], t[3])
	Audio.play("pickup")
	say(Lang.t("Bought %d x %s") % [t[3], Items.title(t[2])])

func _target() -> Dictionary:
	if not cursor.is_empty():
		return cursor
	if chosen.size() == 2:
		return _peek(chosen[0], chosen[1])
	return {}

func _button(name: String) -> void:
	var stack := _target()
	if stack.is_empty():
		return
	match name:
		"use":
			var from_hand := not cursor.is_empty()
			if not player.consume(stack):
				say("That is not something you can use")
			elif not from_hand and chosen.size() == 2:
				_changed(chosen[0])
		"half":
			if chosen.size() == 2 and cursor.is_empty():
				_split(chosen[0], chosen[1])
		"drop":
			threw.emit(stack["id"], stack["n"])
			if not cursor.is_empty():
				cursor = {}
			elif chosen.size() == 2:
				_put(chosen[0], chosen[1], {})
				_changed(chosen[0])
	inv.changed.emit()

# ---------------------------------------------------------------- touch

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pointer = event.position
		if event.pressed:
			_down(event.position)
		else:
			_up(event.position)
		accept_event()
	elif event is InputEventMouseMotion and pressing:
		pointer = event.position
		if (mode != "chest") and press_at.distance_to(pointer) > 12.0 and press_hit.size() == 3 and press_hit[1] in ["recipe", "trade"]:
			scrolling = true
		if scrolling:
			var rows := (order.size() + 1) / 2 if mode == "craft" else trades.size()
			var most := maxf(0.0, rows * (ROW if mode == "craft" else 56.0) - _book_rect().size.y - (200.0 if mode == "trade" else 0.0))
			scroll = clampf(scroll - event.relative.y, 0.0, most)

func _down(p: Vector2) -> void:
	pressing = true
	press_at = p
	press_time = 0.0
	scrolling = false
	held_long = false
	picked_now = false
	press_hit = _hit(p)
	if press_hit.is_empty():
		return
	var area: String = press_hit[1]
	var i: int = press_hit[2]
	if _is_slot(area):
		chosen = [area, i]
		if cursor.is_empty() and not _peek(area, i).is_empty():
			_take(area, i)
			picked_now = true
			Audio.play("ui", 1.4, 0.5)

func _up(p: Vector2) -> void:
	if not pressing:
		return
	pressing = false
	if scrolling:
		scrolling = false
		return
	var hit := _hit(p)
	if hit.is_empty():
		# dragged out of the panel: throw it away
		if not cursor.is_empty() and not Rect2(origin(), PANEL).has_point(p):
			threw.emit(cursor["id"], cursor["n"])
			cursor = {}
		return
	var area: String = hit[1]
	var i: int = hit[2]
	if _is_slot(area):
		var same: bool = press_hit.size() == 3 and press_hit[1] == area and press_hit[2] == i
		if picked_now and same:
			return  # a tap: the stack stays in hand
		if held_long and same:
			return
		if not cursor.is_empty():
			_place(area, i)
			Audio.play("ui", 1.1, 0.5)
		return
	if press_hit.size() != 3 or press_hit[1] != area or press_hit[2] != i:
		if area in ["use", "drop"] and not cursor.is_empty():
			_button(area)
		return
	match area:
		"close": close()
		"out":
			if not held_long:
				_craft(false)
		"recipe": _fill(i)
		"trade": _trade(i)
		"all":
			catalogue = not catalogue
			Audio.play("ui", 1.3)
		"give": _give(all_items()[i])
		"use", "half", "drop": _button(area)

func _process(delta: float) -> void:
	if not visible:
		return
	note_time -= delta
	if pressing and not held_long and not scrolling and press_hit.size() == 3 and press_at.distance_to(pointer) < 12.0:
		press_time += delta
		if press_time > 0.45:
			held_long = true
			var area: String = press_hit[1]
			if area == "out":
				_craft(true)
			elif picked_now and cursor.get("n", 0) > 1:
				# leave the smaller half behind
				var keep: int = cursor["n"] / 2
				_put(area, press_hit[2], {"id": cursor["id"], "n": keep})
				cursor["n"] -= keep
				picked_now = false
				_changed(area)
				Settings.vibrate(20)
	queue_redraw()

# ---------------------------------------------------------------- drawing

func _bevel(r: Rect2, base: Color, top: Color, bottom: Color, w := 3.0) -> void:
	draw_rect(r, base)
	draw_rect(Rect2(r.position, Vector2(r.size.x, w)), top)
	draw_rect(Rect2(r.position, Vector2(w, r.size.y)), top)
	draw_rect(Rect2(Vector2(r.position.x, r.end.y - w), Vector2(r.size.x, w)), bottom)
	draw_rect(Rect2(Vector2(r.end.x - w, r.position.y), Vector2(w, r.size.y)), bottom)

func _write(pos: Vector2, t: String, font_size: int, color := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(get_theme_default_font(), pos, Lang.t(t), align, width, font_size, color)

func _count(r: Rect2, t: String, font_size := 19) -> void:
	var font := get_theme_default_font()
	var at := Vector2(r.position.x, r.end.y - 7)
	draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 7, font_size, 5, Color(0.08, 0.05, 0.1))
	draw_string(font, at, t, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 7, font_size, Color(1, 0.98, 0.92))

func _slot_draw(r: Rect2, stack: Dictionary, lit := false, ghost := false) -> void:
	_bevel(r.grow(-2), SLOT.lightened(0.18) if lit else SLOT, DARK, LIGHT, 3.0)
	if stack.is_empty():
		return
	var inset := r.size.x * 0.1
	draw_texture_rect(Items.icon(stack["id"]), r.grow(-inset), false, Color(1, 1, 1, 0.45 if ghost else 1.0))
	if stack.get("n", 1) > 1:
		_count(r, str(stack["n"]))
	elif stack.has("mag"):
		_count(r, str(stack["mag"]), 15)

func _key(r: Rect2, t: String, on := true) -> void:
	var down := pressing and r.has_point(pointer) and r.has_point(press_at)
	_bevel(r, Color(0.62, 0.58, 0.58) if on else Color(0.55, 0.53, 0.53), DARK if down else LIGHT, LIGHT if down else DARK, 3.0)
	_write(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 8), t, 21, TEXT if on else Color(0.35, 0.32, 0.34), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.03, 0.07, 0.62))
	var o := origin()
	_bevel(Rect2(o - Vector2(4, 4), PANEL + Vector2(8, 8)), DARK, DARK, DARK)
	_bevel(Rect2(o, PANEL), BASE, LIGHT, Color(0.42, 0.38, 0.39), 5.0)
	var title: String = heading if heading != "" else {"craft": "Crafting", "chest": "Shared storage", "trade": "Trade"}[mode]
	_write(o + Vector2(24, 46), title, 30)
	_write(o + Vector2(24, 327), "Pack", 20)
	var hits := _hits()
	for h in hits:
		var r: Rect2 = h[0]
		var area: String = h[1]
		var i: int = h[2]
		if _is_slot(area):
			var lit: bool = chosen.size() == 2 and chosen[0] == area and chosen[1] == i
			_slot_draw(r, _peek(area, i), lit)
			if area == "inv" and i == inv.selected:
				draw_rect(r.grow(-1), Color(0.95, 0.66, 0.2), false, 3.0)
		elif area == "close":
			_key(r, "X")
	if mode == "craft":
		_write(o + Vector2(36, 126), "Armor", 17)
		_write(o + Vector2(150, 64), "Table", 17)
		var arrow := o + Vector2(362, 168)
		draw_rect(Rect2(arrow + Vector2(0, -8), Vector2(40, 16)), Color(0.45, 0.41, 0.43))
		draw_colored_polygon(PackedVector2Array([arrow + Vector2(36, -22), arrow + Vector2(64, 0), arrow + Vector2(36, 22)]), Color(0.45, 0.41, 0.43))
		var out := Rect2(o + Vector2(440, 124), Vector2(90, 90))
		var index := Recipes.find(_ids())
		_slot_draw(out, {"id": Recipes.LIST[index][0], "n": Recipes.LIST[index][1]} if index >= 0 else {})
		if index >= 0:
			draw_rect(out, Color(1.0, 0.8, 0.3), false, 3.0)
			_write(o + Vector2(355, 244), "Tap to craft, hold for all", 17, TEXT, HORIZONTAL_ALIGNMENT_CENTER, 260)
		elif not grid.all(func(s): return s.is_empty()):
			_write(o + Vector2(385, 244), "No such recipe", 17, TEXT, HORIZONTAL_ALIGNMENT_CENTER, 200)
	for h in hits:
		if h[1] == "all":
			_key(h[0], "Recipes" if catalogue else "All items")
		elif h[1] == "give":
			_slot_draw(h[0], {"id": all_items()[h[2]], "n": 1})
	if catalogue and mode == "craft":
		_footer(o)
		return
	# the item card (beside the pack when trading, where the table would be)
	var card := Rect2(o + (Vector2(24, 70) if mode == "trade" else Vector2(662, 64)), Vector2(496, 120))
	_bevel(card, Color(0.19, 0.16, 0.2), Color(0.08, 0.06, 0.09), Color(0.5, 0.45, 0.5))
	var stack := _target()
	if not stack.is_empty():
		draw_texture_rect(Items.icon(stack["id"]), Rect2(card.position + Vector2(12, 12), Vector2(64, 64)), false)
		_write(card.position + Vector2(88, 38), Items.title(stack["id"]), 24, Color(1.0, 0.82, 0.45))
		draw_multiline_string(get_theme_default_font(), card.position + Vector2(88, 66), Items.describe(stack["id"]), HORIZONTAL_ALIGNMENT_LEFT, 396, 18, 3, Color(0.93, 0.9, 0.86))
	else:
		var help := Lang.t("Tap an item to see what it does.") + "\n" + Lang.t("Tap then tap a slot, or drag. Hold to take half.")
		draw_multiline_string(get_theme_default_font(), card.position + Vector2(18, 32), help, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 36, 18, 4, Color(0.82, 0.78, 0.8))
	var usable: bool = not stack.is_empty() and (Items.FOOD.has(stack["id"]) or Items.ARMOR.has(stack["id"]))
	for h in hits:
		if h[1] == "use":
			_key(h[0], "Use", usable)
		elif h[1] == "half":
			_key(h[0], "Split", not stack.is_empty() and stack.get("n", 1) > 1)
		elif h[1] == "drop":
			_key(h[0], "Drop", not stack.is_empty())
	var book := _book_rect()
	if mode == "craft":
		_write(book.position + Vector2(0, -8), "Recipe book  (drag to scroll)", 18)
		for k in order.size():
			var r := Rect2(book.position + Vector2((k % 2) * 248, (k / 2) * ROW - scroll), Vector2(244, ROW - 4))
			if r.position.y < book.position.y - 4.0 or r.end.y > book.end.y + 4.0:
				continue
			var index: int = order[k]
			var can := _can_craft(index)
			_bevel(r, Color(0.68, 0.72, 0.55) if can else Color(0.66, 0.62, 0.62), LIGHT, DARK, 2.0)
			var id: String = Recipes.LIST[index][0]
			draw_texture_rect(Items.icon(id), Rect2(r.position + Vector2(5, 6), Vector2(46, 46)), false)
			if Recipes.LIST[index][1] > 1:
				_count(Rect2(r.position + Vector2(5, 6), Vector2(50, 50)), str(Recipes.LIST[index][1]), 16)
			_write(r.position + Vector2(56, 22), Items.title(id), 16, TEXT, HORIZONTAL_ALIGNMENT_LEFT, 184)
			var need := Recipes.needs(index)
			var x := 56.0
			for part in need:
				draw_texture_rect(Items.icon(part), Rect2(r.position + Vector2(x, 28), Vector2(26, 26)), false, Color(1, 1, 1, 1.0 if inv.count(part) >= need[part] else 0.4))
				_write(r.position + Vector2(x + 24, 50), str(need[part]), 15, TEXT if inv.count(part) >= need[part] else Color(0.6, 0.1, 0.1))
				x += 46.0
	elif mode == "trade":
		for h in hits:
			if h[1] != "trade":
				continue
			var t: Array = trades[h[2]]
			var r: Rect2 = h[0]
			if r.size.y < 50.0:
				continue
			var can: bool = inv.count(t[0]) >= t[1]
			_bevel(r, Color(0.68, 0.72, 0.55) if can else Color(0.66, 0.62, 0.62), LIGHT, DARK, 2.0)
			draw_texture_rect(Items.icon(t[0]), Rect2(r.position + Vector2(10, 4), Vector2(44, 44)), false)
			_write(r.position + Vector2(58, 33), "x%d" % t[1], 20)
			_write(r.position + Vector2(108, 33), ">", 22)
			draw_texture_rect(Items.icon(t[2]), Rect2(r.position + Vector2(138, 4), Vector2(44, 44)), false)
			_write(r.position + Vector2(190, 33), "%s x%d" % [Items.title(t[2]), t[3]], 20)
			_write(r.position + Vector2(390, 33), Lang.t("have %d") % inv.count(t[0]), 16)
	_footer(o)

## The message line and whatever is being carried, drawn over everything else.
func _footer(o: Vector2) -> void:
	if note_time > 0.0:
		var font := get_theme_default_font()
		draw_string_outline(font, o + Vector2(0, PANEL.y - 14), note, HORIZONTAL_ALIGNMENT_CENTER, 640, 21, 6, DARK)
		draw_string(font, o + Vector2(0, PANEL.y - 14), note, HORIZONTAL_ALIGNMENT_CENTER, 640, 21, Color(1, 0.92, 0.7))
	if not cursor.is_empty():
		var r := Rect2(pointer - Vector2(30, 46), Vector2(60, 60))
		draw_texture_rect(Items.icon(cursor["id"]), r, false)
		if cursor.get("n", 1) > 1:
			_count(r, str(cursor["n"]))
