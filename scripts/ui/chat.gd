class_name Chat
extends Control
## Messages between friends, and the box you type in. Words that start with "/"
## are commands: they are handled on this device and never sent to anyone.

signal submitted(text: String)
signal closed

const LIMIT := 120
const QUICK := ["Help me!", "Come here!", "Follow me", "Thank you!"]

var is_open := false
var closed_frame := -10
var log_lines: Array = []  # [name, text, seconds left]
var panel := PanelContainer.new()
var entry := LineEdit.new()
var send_button := Button.new()
var close_button := Button.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIStyle.theme()
	# the box sits at the top so the phone's keyboard does not cover it
	panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -430
	panel.offset_right = 430
	panel.offset_top = 14
	panel.visible = false
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	entry.placeholder_text = "Write a message"
	entry.max_length = LIMIT
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.custom_minimum_size = Vector2(0, 56)
	entry.context_menu_enabled = false
	entry.keep_editing_on_text_submit = true
	entry.text_submitted.connect(func(_t): _send())
	entry.gui_input.connect(_on_key)
	row.add_child(entry)
	send_button.text = "Send"
	send_button.custom_minimum_size = Vector2(130, 56)
	send_button.pressed.connect(_send)
	row.add_child(send_button)
	close_button.text = "Close"
	close_button.custom_minimum_size = Vector2(120, 56)
	close_button.pressed.connect(close)
	row.add_child(close_button)
	var quick := HBoxContainer.new()
	quick.add_theme_constant_override("separation", 10)
	col.add_child(quick)
	for words in QUICK:
		var b := Button.new()
		b.text = words
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 48)
		b.pressed.connect(func():
			submitted.emit(tr(words))
			close())
		quick.add_child(b)

func open(prefill := "") -> void:
	is_open = true
	panel.visible = true
	entry.text = prefill
	entry.caret_column = prefill.length()
	entry.grab_focus()
	if entry.has_method("edit"):
		entry.edit()

func close() -> void:
	if not is_open:
		return
	is_open = false
	closed_frame = Engine.get_process_frames()
	panel.visible = false
	entry.release_focus()
	DisplayServer.virtual_keyboard_hide()
	closed.emit()

func clear() -> void:
	log_lines.clear()

## Show a line in the log. An empty name is a note from the game itself.
func add(who: String, words: String) -> void:
	var clean := words.replace("\n", " ").strip_edges().left(LIMIT)
	if clean == "":
		return
	log_lines.append([who.left(20), clean, 10.0])
	if log_lines.size() > 8:
		log_lines.pop_front()

func _send() -> void:
	var words := entry.text.strip_edges()
	entry.text = ""
	if words != "":
		submitted.emit(words)
	close()

func _on_key(event: InputEvent) -> void:
	if is_open and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		close()
		entry.accept_event()

## Open now, or shut this very frame: the key that closed it must not act again.
func busy() -> bool:
	return is_open or Engine.get_process_frames() - closed_frame < 2

func _process(delta: float) -> void:
	for line in log_lines:
		line[2] -= delta
	queue_redraw()

func _draw() -> void:
	var main = Game.main
	if main and (main.bag.visible or main.menus.visible or main.minimap.full):
		return
	var font := get_theme_default_font()
	var y := size.y * 0.56
	for i in range(log_lines.size() - 1, -1, -1):
		var line: Array = log_lines[i]
		var fade: float = 1.0 if is_open else clampf(line[2], 0.0, 1.0)
		if fade <= 0.0:
			continue
		var text: String = line[1] if line[0] == "" else "%s: %s" % [line[0], line[1]]
		var tall := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, 440, 20).y
		y -= tall + 8.0
		if y < 190.0:
			break
		draw_rect(Rect2(16, y - 2, 456, tall + 6), Color(0.05, 0.03, 0.08, 0.6 * fade))
		var colour := Color(1.0, 0.86, 0.45, fade) if line[0] == "" else Color(0.96, 0.92, 0.84, fade)
		draw_multiline_string(font, Vector2(24, y + font.get_ascent(20)), text, HORIZONTAL_ALIGNMENT_LEFT, 440, 20, -1, colour)
