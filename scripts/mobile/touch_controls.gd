class_name TouchControls
extends Control
## Multitouch HUD: floating joystick, drag-to-look, and movable buttons.

signal pause_pressed
signal bag_pressed
signal chat_pressed
signal map_pressed
signal edit_finished

const BUTTONS := {
	# id: [corner, offset, radius]
	"fire": ["br", Vector2(-135, -190), 62.0], "aim": ["br", Vector2(-112, -345), 42.0],
	"reload": ["br", Vector2(-275, -235), 36.0], "jump": ["br", Vector2(-285, -112), 42.0],
	"crouch": ["br", Vector2(-160, -62), 36.0], "melee": ["br", Vector2(-250, -350), 36.0],
	"interact": ["br", Vector2(-400, -180), 44.0], "swap": ["br", Vector2(-70, -450), 34.0],
	"sprint": ["bl", Vector2(300, -250), 38.0], "camera": ["tr", Vector2(-256, 52), 32.0],
	"pause": ["tr", Vector2(-332, 52), 28.0], "bag": ["bc", Vector2(300, -40), 32.0],
	"chat": ["tr", Vector2(-404, 52), 28.0],
	"heal": ["bc", Vector2(-302, -40), 30.0],
}
const TOGGLES := ["aim", "crouch", "sprint"]
const STICK_RADIUS := 90.0

var input: PlayerInput
var hud: Hud
var minimap: Minimap
var icons := {}
var held := {}  # touch index -> button id, "stick" or "look"
var stick_origin := Vector2.ZERO
var stick := Vector2.ZERO
var toggled := {"aim": false, "crouch": false, "sprint": false}
var editing := false
var flying := false  # in admin flight the jump and crouch buttons are held, not tapped
var show_interact := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in BUTTONS:
		icons[id] = load("res://assets/icons/%s.png" % id)

func release_all() -> void:
	held.clear()
	stick = Vector2.ZERO
	for k in toggled:
		toggled[k] = false
	if input:
		input.move = Vector2.ZERO
		input.fire = false
		input.aim = false
		input.crouch = false
		input.sprint = false
		input.up = false
		input.down = false
		input.consume()

func insets() -> Vector4:
	# left, top, right, bottom padding for notches and rounded corners
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := DisplayServer.get_display_safe_area()
	if not OS.has_feature("mobile") or screen.x <= 0:
		return Vector4.ZERO
	var k := size.x / screen.x
	return Vector4(safe.position.x, safe.position.y, screen.x - safe.end.x, screen.y - safe.end.y) * k

func button_center(id: String) -> Vector2:
	var d: Array = BUTTONS[id]
	var saved: Dictionary = Settings.get_value("hud_positions")
	var off: Vector2 = saved.get(id, d[1])
	var k: float = Settings.get_value("hud_scale")
	var pad := insets()
	var corner: String = d[0]
	var base := Vector2(size.x - pad.z if corner.ends_with("r") else pad.x, size.y - pad.w if corner.begins_with("b") else pad.y)
	if corner == "bc":  # beside the hotbar
		base.x = size.x * 0.5
	return (base + off * k).clamp(Vector2(30, 30), size - Vector2(30, 30))

func button_radius(id: String) -> float:
	return float(BUTTONS[id][2]) * float(Settings.get_value("hud_scale"))

func button_at(p: Vector2) -> String:
	for id in BUTTONS:
		if id == "interact" and not show_interact and not editing:
			continue
		if p.distance_to(button_center(id)) <= button_radius(id) * 1.15:
			return id
	return ""

func _input(event: InputEvent) -> void:
	if not visible or input == null:
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = make_input_local(event).position
		if event.pressed:
			_press(event.index, p)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		var p: Vector2 = make_input_local(event).position
		var rel: Vector2 = make_input_local(event).relative
		_drag(event.index, p, rel)

func _press(index: int, p: Vector2) -> void:
	var id := button_at(p)
	if editing:
		if id != "":
			held[index] = id
		return
	if minimap and minimap.full:
		minimap.set_full(false)
		return
	if id == "" and hud:
		var s := hud.slot_at(p)
		if s >= 0:
			input.slot = s
			return
	if id == "" and minimap and minimap.get_global_rect().has_point(p):
		map_pressed.emit()
		return
	if id != "":
		held[index] = id
		Settings.vibrate(12)
		if id == "jump":
			input.up = true
		elif id == "crouch":
			input.down = true
			if flying:
				return
		if id in TOGGLES:
			toggled[id] = not toggled[id]
		elif id == "pause":
			pause_pressed.emit()
			return
		elif id == "bag":
			bag_pressed.emit()
			return
		elif id == "chat":
			chat_pressed.emit()
			return
		elif id == "fire":
			input.fire = true
			input.pressed = true
		else:
			input.set(id, true)
		if id == "crouch":
			toggled["sprint"] = false
		elif id == "sprint":
			toggled["crouch"] = false
		_apply_toggles()
	elif p.x < size.x * 0.42 and p.y > size.y * 0.3 and not "stick" in held.values():
		held[index] = "stick"
		stick_origin = p
		stick = Vector2.ZERO
	else:
		held[index] = "look"

func _apply_toggles() -> void:
	input.aim = toggled["aim"]
	input.crouch = toggled["crouch"]
	input.sprint = toggled["sprint"]

func _release(index: int) -> void:
	var id: String = held.get(index, "")
	held.erase(index)
	if id == "stick":
		stick = Vector2.ZERO
		input.move = Vector2.ZERO
	elif id == "fire":
		input.fire = false
	elif id == "jump":
		input.up = false
	elif id == "crouch":
		input.down = false
	elif editing and id != "":
		Settings.store()

func _drag(index: int, p: Vector2, rel: Vector2) -> void:
	var id: String = held.get(index, "")
	if editing:
		if BUTTONS.has(id):
			var saved: Dictionary = Settings.get_value("hud_positions")
			var current: Vector2 = saved.get(id, BUTTONS[id][1])
			saved[id] = current + rel / float(Settings.get_value("hud_scale"))
		return
	if id == "stick":
		stick = ((p - stick_origin) / (STICK_RADIUS * float(Settings.get_value("hud_scale")))).limit_length(1.0)
		input.move = Vector2(stick.x, -stick.y) if stick.length() > 0.12 else Vector2.ZERO
	elif id == "look" or id == "fire" or id == "aim":
		var s: float = 0.0042 * float(Settings.get_value("sensitivity")) * (0.55 if input.aim else 1.0)
		input.look += rel * s

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var alpha: float = Settings.get_value("hud_opacity")
	var k: float = Settings.get_value("hud_scale")
	var pad := insets()
	var centre := stick_origin if "stick" in held.values() else Vector2(pad.x + 180 * k, size.y - pad.w - 170 * k)
	draw_circle(centre, STICK_RADIUS * k, Color(0.07, 0.05, 0.09, 0.32 * alpha))
	draw_arc(centre, STICK_RADIUS * k, 0, TAU, 40, Color(0.96, 0.9, 0.78, 0.55 * alpha), 2.0)
	draw_circle(centre + stick * STICK_RADIUS * k, 36 * k, Color(0.96, 0.86, 0.66, 0.6 * alpha))
	for id in BUTTONS:
		if id == "interact" and not show_interact and not editing:
			continue
		var c := button_center(id)
		var r := button_radius(id)
		var on: bool = id in held.values() or toggled.get(id, false)
		draw_circle(c, r, Color(0.85, 0.52, 0.22, 0.75 * alpha) if on else Color(0.07, 0.05, 0.09, 0.48 * alpha))
		draw_arc(c, r, 0, TAU, 40, Color(0.96, 0.9, 0.78, (0.9 if editing or id == "interact" else 0.55) * alpha), 2.0)
		var s := floorf(r * 1.25 / 32.0 * 2.0) * 16.0
		draw_texture_rect(icons[id], Rect2((c - Vector2(s, s) * 0.5).round(), Vector2(s, s)), false, Color(1, 1, 1, alpha))
