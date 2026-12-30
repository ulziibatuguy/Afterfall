class_name Minimap
extends Control
## The round-up of what is nearby: top-right map that turns with the camera,
## and a full map when tapped.

const SIDE := 188.0
const RES := 96
const STEP := 1.5      # metres per map pixel
const PX := 2.1        # screen pixels per metre on the small map
const BIG_RES := 128
const BIG_STEP := 6.0

var full := false
var canvas := Control.new()
var overlay := Control.new()
var texture: ImageTexture
var centre := Vector2.INF     # world position the small map image is centred on
var pending: Image
var pending_centre := Vector2.ZERO
var pending_row := 0
var big_texture: ImageTexture
var big_centre := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -SIDE - 22.0
	offset_right = -22.0
	offset_top = 18.0
	offset_bottom = 18.0 + SIDE
	clip_contents = true
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_small)
	add_child(canvas)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.top_level = true
	overlay.visible = false
	overlay.draw.connect(_draw_big)
	add_child(overlay)

func reset() -> void:
	centre = Vector2.INF
	pending = null
	big_texture = null
	set_full(false)

func set_full(on: bool) -> void:
	full = on
	overlay.visible = on
	if on and Game.main.dungeon.layer == 0:
		big_centre = Vector2(Game.player.position.x, Game.player.position.z)
		var img := Image.create(BIG_RES, BIG_RES, false, Image.FORMAT_RGB8)
		for y in BIG_RES:
			for x in BIG_RES:
				img.set_pixel(x, y, _terrain(big_centre.x + (x - BIG_RES / 2) * BIG_STEP, big_centre.y + (y - BIG_RES / 2) * BIG_STEP))
		big_texture = ImageTexture.create_from_image(img)

func _terrain(x: float, z: float) -> Color:
	var gen: WorldGen = Game.main.gen
	var w := gen.ground_weights(x, z)
	var c := Color(0.33, 0.47, 0.24)
	c = c.lerp(Color(0.19, 0.31, 0.19), w.g)
	c = c.lerp(Color(0.56, 0.43, 0.27), w.r)
	c = c.lerp(Color(0.46, 0.43, 0.43), 1.0 - w.a)
	if w.b > 0.4:
		c = Color(0.24, 0.23, 0.29)
	var slope := gen.height(x + 2.0, z + 2.0) - gen.height(x - 2.0, z - 2.0)
	return c.lightened(clampf(slope * 0.12, 0.0, 0.25)) if slope > 0.0 else c.darkened(clampf(-slope * 0.12, 0.0, 0.25))

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or Game.player == null or Game.main.gen == null:
		return
	var here := Vector2(Game.player.position.x, Game.player.position.z)
	if Game.main.dungeon.layer == 0:
		if pending == null and (texture == null or centre.distance_to(here) > 7.0):
			pending = Image.create(RES, RES, false, Image.FORMAT_RGB8)
			pending_centre = here
			pending_row = 0
		if pending:
			# a few rows a frame, so redrawing the map never stutters
			var rows := RES if centre.distance_to(here) > 60.0 else 8
			for y in range(pending_row, mini(pending_row + rows, RES)):
				for x in RES:
					pending.set_pixel(x, y, _terrain(pending_centre.x + (x - RES / 2) * STEP, pending_centre.y + (y - RES / 2) * STEP))
			pending_row += rows
			if pending_row >= RES:
				texture = ImageTexture.create_from_image(pending)
				centre = pending_centre
				pending = null
	canvas.queue_redraw()
	if full:
		overlay.queue_redraw()

## Where the current objective is, as world positions.
func goals() -> Array:
	var main := Game.main
	var s: Dictionary = main.story.step()
	var out := []
	if main.dungeon.layer > 0:
		if s["type"] in ["layer", "boss", "ending"] and main.dungeon.stairs:
			out.append(main.dungeon.stairs.global_position)
		elif main.dungeon.guardian and is_instance_valid(main.dungeon.guardian) and main.dungeon.guardian.alive():
			out.append(main.dungeon.guardian.global_position)
		return out
	var gen: WorldGen = main.gen
	if s["type"] == "record":
		for id in ["truck", "tower", "hunters"]:
			if not "log_" + id in main.story.flags["records"]:
				out.append(gen.site(id))
		return out
	var mark: String = s.get("mark", "")
	if mark.begins_with("enc:"):
		out.append(main.spawner.anchor(mark.substr(4)))
		return out
	match mark:
		"radio": out.append(Vector3(1.4, 0, -11.0))
		"range": out.append(Vector3(-8.5, 0, -1.0))
		"village", "city", "fort", "gate": out.append(gen.site(mark))
		"antenna": out.append(gen.site("village") + Vector3(6.0, 0, 9.0))
		"armory": out.append(gen.site("fort") + Vector3(-11.0, 0, 0))
		"bram": out.append(gen.site("village") + Vector3(-7.0, 0, 4.0))
		"sena": out.append(gen.site("village") + Vector3(6.0, 0, -7.0))
	return out

func _marker(ci: Control, at: Vector2, color: Color, radius := 4.0) -> void:
	ci.draw_circle(at, radius + 1.5, Color(0.05, 0.03, 0.08, 0.9))
	ci.draw_circle(at, radius, color)

func _diamond(ci: Control, at: Vector2, color: Color, r := 7.0) -> void:
	var pts := PackedVector2Array([at + Vector2(0, -r - 2), at + Vector2(r + 2, 0), at + Vector2(0, r + 2), at + Vector2(-r - 2, 0)])
	ci.draw_colored_polygon(pts, Color(0.05, 0.03, 0.08))
	pts = PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
	ci.draw_colored_polygon(pts, color)

func _arrow(ci: Control, at: Vector2, angle: float, color: Color) -> void:
	var f := Vector2.from_angle(angle)
	var s := f.orthogonal()
	var pts := PackedVector2Array([at + f * 10.0, at - f * 6.0 + s * 7.0, at - f * 2.0, at - f * 6.0 - s * 7.0])
	ci.draw_colored_polygon(pts, color)
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(0.05, 0.03, 0.08), 1.5)

## Draws everything alive, using "to_map" to place world positions.
func _draw_actors(ci: Control, to_map: Callable, reach: float) -> void:
	var here := Game.player.position
	for c in get_tree().get_nodes_in_group("creature"):
		if not c.alive() or c.global_position.distance_to(here) > reach:
			continue
		var boss: bool = c.def.get("boss", false)
		var tame: bool = c.def.get("animal", false) and c.def.get("timid", false)
		var col := Color(1.0, 0.2, 0.75) if boss else (Color(0.85, 0.66, 0.42) if tame else Color(0.95, 0.24, 0.2))
		_marker(ci, to_map.call(c.global_position), col, 6.0 if boss else 3.0)
	for n in get_tree().get_nodes_in_group("npc"):
		if n.global_position.distance_to(here) < reach:
			_marker(ci, to_map.call(n.global_position), Color(1.0, 0.86, 0.3), 4.0)
	for p in get_tree().get_nodes_in_group("pickup"):
		if p.global_position.distance_to(here) < reach * 0.6:
			ci.draw_rect(Rect2(to_map.call(p.global_position) - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.95, 0.75))
	for r in Net.remotes.values():
		_marker(ci, to_map.call(r.position), Color(0.3, 0.9, 1.0) if not r.downed else Color(1.0, 0.4, 0.4), 5.0)

func _draw_small() -> void:
	if Game.player == null:
		return
	var mid := Vector2(SIDE, SIDE) * 0.5
	var here := Game.player.position
	var f := Game.rig.forward()
	var turn := -PI * 0.5 - atan2(f.z, f.x)
	var to_map := func(p: Vector3) -> Vector2:
		return mid + (Vector2(p.x - here.x, p.z - here.z) * PX).rotated(turn)
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(SIDE, SIDE)), Color(0.07, 0.06, 0.1, 0.92))
	var dungeon: Dungeon = Game.main.dungeon
	if dungeon.layer > 0:
		var cell := Dungeon.CELL * PX * 1.5
		canvas.draw_set_transform(mid, turn, Vector2.ONE)
		var g := (here - Dungeon.ORIGIN) / Dungeon.CELL
		for y in range(maxi(int(g.z) - 14, 0), mini(int(g.z) + 15, dungeon.size)):
			for x in range(maxi(int(g.x) - 14, 0), mini(int(g.x) + 15, dungeon.size)):
				if dungeon.cell(x, y) == 1 and dungeon.seen[y * dungeon.size + x] == 1:
					canvas.draw_rect(Rect2((Vector2(x, y) - Vector2(g.x, g.z) - Vector2(0.5, 0.5)) * cell, Vector2(cell, cell) + Vector2.ONE), Color(0.45, 0.4, 0.55))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		to_map = func(p: Vector3) -> Vector2:
			return mid + (Vector2(p.x - here.x, p.z - here.z) * PX * 1.5).rotated(turn)
	elif texture:
		canvas.draw_set_transform(mid, turn, Vector2.ONE * STEP * PX)
		var off := (centre - Vector2(here.x, here.z)) / STEP
		canvas.draw_texture(texture, off - Vector2(RES, RES) * 0.5)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_actors(canvas, to_map, 42.0)
	for event in Game.main.markers:
		_diamond(canvas, _clamped(to_map.call(event[0]), mid), Color(1.0, 0.35, 0.3), 5.0)
	for goal in goals():
		_diamond(canvas, _clamped(to_map.call(goal), mid), Color(1.0, 0.8, 0.2))
	_arrow(canvas, mid, atan2(Game.player.facing.z, Game.player.facing.x) + turn, Color(0.97, 0.97, 1.0))
	var north := mid + Vector2(0, -1).rotated(turn) * (SIDE * 0.5 - 13.0)
	north = north.clamp(Vector2(11, 11), Vector2(SIDE - 11, SIDE - 11))
	canvas.draw_string(get_theme_default_font(), north + Vector2(-5, 6), Lang.t("N"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.9, 0.7))
	canvas.draw_rect(Rect2(Vector2.ONE, Vector2(SIDE, SIDE) - Vector2(2, 2)), Color(0.05, 0.03, 0.08), false, 2.0)
	canvas.draw_rect(Rect2(Vector2(3, 3), Vector2(SIDE, SIDE) - Vector2(6, 6)), Color(0.84, 0.62, 0.34), false, 2.0)

func _clamped(p: Vector2, mid: Vector2) -> Vector2:
	var half := SIDE * 0.5 - 11.0
	var d := p - mid
	var m := maxf(absf(d.x), absf(d.y))
	return mid + d * (half / m) if m > half else p

func _draw_big() -> void:
	var view := get_viewport_rect().size
	overlay.draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.02, 0.06, 0.82))
	var side := minf(view.x, view.y) - 60.0
	var origin := (view - Vector2(side, side)) * 0.5
	var mid := origin + Vector2(side, side) * 0.5
	var font := get_theme_default_font()
	var dungeon: Dungeon = Game.main.dungeon
	var here := Game.player.position
	var to_map: Callable
	var reach := 120.0
	if dungeon.layer > 0:
		var cell := side / dungeon.size
		overlay.draw_rect(Rect2(origin, Vector2(side, side)), Color(0.08, 0.06, 0.12))
		for y in dungeon.size:
			for x in dungeon.size:
				if dungeon.cell(x, y) == 1 and dungeon.seen[y * dungeon.size + x] == 1:
					overlay.draw_rect(Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell) + Vector2.ONE), Color(0.45, 0.4, 0.55))
		to_map = func(p: Vector3) -> Vector2:
			return origin + (Vector2(p.x - Dungeon.ORIGIN.x, p.z - Dungeon.ORIGIN.z) / Dungeon.CELL + Vector2(0.5, 0.5)) * cell
	else:
		var span := BIG_RES * BIG_STEP
		var k := side / span
		if big_texture:
			overlay.draw_texture_rect(big_texture, Rect2(origin, Vector2(side, side)), false)
		to_map = func(p: Vector3) -> Vector2:
			return mid + (Vector2(p.x, p.z) - big_centre) * k
		reach = span * 0.5
		for id in WorldGen.SITES:
			var at: Vector2 = to_map.call(Game.main.gen.site(id))
			if not Rect2(origin, Vector2(side, side)).has_point(at):
				continue
			_marker(overlay, at, Color(0.93, 0.89, 0.8), 3.0)
			var title: String = {"camp": "Relay Nine", "village": "Harrow's Ford", "city": "Calder", "fort": "Fort Gannet", "gate": "The Old Gate",
				"truck": "Wrecked truck", "tower": "Lookout", "hunters": "Hunting camp", "shrine": "Shrine", "grave": "Graves"}[id]
			title = Lang.t(title)
			var wide := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var put := Vector2(clampf(at.x - wide * 0.5, origin.x + 4.0, origin.x + side - wide - 4.0), at.y - 9.0)
			overlay.draw_string_outline(font, put, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0.04, 0.03, 0.07))
			overlay.draw_string(font, put, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 0.93, 0.75))
	_draw_actors(overlay, to_map, reach)
	for goal in goals():
		var at: Vector2 = to_map.call(goal)
		_diamond(overlay, at.clamp(origin + Vector2(10, 10), origin + Vector2(side - 10, side - 10)), Color(1.0, 0.8, 0.2))
	_arrow(overlay, to_map.call(here), atan2(Game.player.facing.z, Game.player.facing.x), Color(1, 1, 1))
	overlay.draw_rect(Rect2(origin, Vector2(side, side)), Color(0.84, 0.62, 0.34), false, 3.0)
	overlay.draw_string(font, origin + Vector2(0, -8), Lang.t("MAP  -  tap to close"), HORIZONTAL_ALIGNMENT_CENTER, side, 20, Color(1, 0.92, 0.75))
