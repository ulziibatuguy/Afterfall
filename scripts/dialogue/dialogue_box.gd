class_name DialogueBox
extends PanelContainer
## Typewriter dialogue; tap once to finish the line, again to continue.
## It can also put a question with a few answers.

signal finished

var lines: Array = []
var index := 0
var shown := 0.0
var speaker := Label.new()
var text := Label.new()
var hint := Label.new()
var choices := VBoxContainer.new()
var asking := false

func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_fit()
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	add_child(v)
	speaker.add_theme_color_override("font_color", Color(0.95, 0.66, 0.3))
	v.add_child(speaker)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 25)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(text)
	v.add_child(choices)
	hint.text = "tap to continue"
	hint.modulate.a = 0.5
	hint.add_theme_font_size_override("font_size", 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint)
	gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: advance())

## Show lines of [speaker, words]. Lines that arrive mid-conversation join the end.
func open(entries: Array) -> void:
	if entries.is_empty():
		return
	if visible and not asking:
		lines.append_array(entries)
		return
	_close_choices()
	lines = entries.duplicate()
	index = 0
	visible = true
	_show_line()

func ask(who: String, question: String, options: Array, answer: Callable) -> void:
	_close_choices()
	lines = []
	index = 0
	asking = true
	visible = true
	hint.visible = false
	speaker.text = Lang.t(who)
	text.text = Lang.t(question)
	text.visible_characters = -1
	for i in options.size():
		var b := Button.new()
		b.text = Lang.t(options[i])
		b.custom_minimum_size.y = 46
		b.pressed.connect(func():
			Audio.play("ui")
			_close_choices()
			visible = false
			answer.call(i)
			if not visible:
				finished.emit())
		choices.add_child(b)

func _close_choices() -> void:
	asking = false
	hint.visible = true
	for c in choices.get_children():
		choices.remove_child(c)
		c.queue_free()
	_fit.call_deferred()  # shrink back once the answers are gone

## A wide strip along the bottom; it grows upward when there are answers to pick from.
func _fit() -> void:
	offset_left = 150
	offset_right = -150
	offset_top = -215
	offset_bottom = -30

func _show_line() -> void:
	speaker.text = Lang.t(lines[index][0])
	text.text = Lang.t(lines[index][1])
	text.visible_characters = 0
	shown = 0.0

func close() -> void:
	_close_choices()
	lines = []
	visible = false

func advance() -> void:
	if not visible or asking:
		return
	if text.visible_characters >= 0 and text.visible_characters < text.text.length():
		shown = text.text.length()
		text.visible_characters = -1
		return
	index += 1
	if index >= lines.size():
		visible = false
		finished.emit()
	else:
		_show_line()

func _process(delta: float) -> void:
	if visible and text.visible_characters >= 0:
		shown += delta * 45.0
		text.visible_characters = int(shown) if shown < text.text.length() else -1
