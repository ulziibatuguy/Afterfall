class_name Menus
extends Control
## Title, save slots, multiplayer, lobby, pause and settings screens.

signal new_game(slot: int, seed_value: int)
signal load_game(slot: int)
signal resume
signal quit_to_title
signal edit_hud
signal save_now
signal host_game(slot: int, seed_value: int)  # seed -1 loads the slot
signal join_game(address: String)
signal start_session
signal leave_session

var mode := "title"
var holder := CenterContainer.new()
var shade := ColorRect.new()
var lan_list: VBoxContainer
var lobby_label: Label
var status := ""
var refresh := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIStyle.theme()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.05, 0.03, 0.09, 0.42)
	add_child(shade)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(holder)

func _clear(width := 460.0) -> VBoxContainer:
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	lan_list = null
	lobby_label = null
	var panel := PanelContainer.new()
	holder.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size.x = width
	panel.add_child(v)
	visible = true
	return v

func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 46
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func():
		Audio.play("ui")
		if action.is_valid():
			action.call())
	parent.add_child(b)
	return b

func _label(parent: Control, text: String, font_size := 22, centre := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	if centre:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	parent.add_child(r)
	return r

func _field(parent: Control, placeholder: String, value := "", width := 190.0) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.text = value
	e.custom_minimum_size.x = width
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(e)
	return e

static func seed_from(text: String) -> int:
	var t := text.strip_edges()
	if t.is_valid_int():
		return absi(int(t))
	return absi(hash(t)) % 1000000 if t != "" else randi() % 1000000

static func slot_text(slot: int) -> String:
	var d := SaveSystem.read(SaveSystem.slot_path(slot))
	if d.is_empty():
		return "Slot %d  -  empty" % slot
	var chapter := "Dead Air"
	if d.has("story"):
		chapter = Story.STEPS[clampi(d["story"].get("index", 0), 0, Story.STEPS.size() - 1)]["ch"]
	var minutes := int(d.get("played", 0.0) / 60.0)
	return "Slot %d  -  %s  (%dh %02dm)" % [slot, chapter, minutes / 60, minutes % 60]

func show_title() -> void:
	mode = "title"
	var v := _clear()
	var logo := TextureRect.new()
	logo.texture = load("res://assets/icons/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(460, 92)
	v.add_child(logo)
	var latest := SaveSystem.latest()
	var cont := _button(v, "Continue", func(): load_game.emit(latest))
	cont.disabled = latest == 0
	_button(v, "New game", func(): show_slots(true))
	_button(v, "Load game", func(): show_slots(false)).disabled = latest == 0
	_button(v, "Multiplayer", show_multiplayer)
	_button(v, "Settings", func(): show_settings("title"))
	if status != "":
		var l := _label(v, status, 18)
		l.add_theme_color_override("font_color", Color(1.0, 0.7, 0.4))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var note := _label(v, "Version 0.2", 15)
	note.modulate.a = 0.6

func _looks(parent: Control, again: Callable) -> void:
	var looks := _row(parent)
	for name in ["mara", "jonas", "idris"]:
		var b := _button(looks, name.capitalize(), func():
			Settings.set_value("character", name)
			again.call())
		var sheet: Texture2D = load("res://assets/sprites/characters/%s/idle.png" % name)
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(20, 4, 88, 122)
		b.icon = at
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if Settings.get_value("character") == name:
			b.add_theme_stylebox_override("normal", UIStyle.box(Color(0.5, 0.3, 0.16), Color(1.0, 0.76, 0.4), 3, 10))

func show_slots(fresh: bool, seed_text := "") -> void:
	mode = "slots"
	var v := _clear(560)
	_label(v, "NEW GAME" if fresh else "LOAD GAME", 30)
	var seed_edit: LineEdit
	if fresh:
		seed_edit = _field(v, "World seed (leave empty for random)", seed_text)
		_looks(v, func(): show_slots(true, seed_edit.text))
	for slot in range(1, SaveSystem.SLOTS + 1):
		var used := not SaveSystem.read(SaveSystem.slot_path(slot)).is_empty()
		var b := _button(v, slot_text(slot), Callable())
		b.disabled = not fresh and not used
		b.pressed.connect(func():
			Audio.play("ui")
			if not fresh:
				load_game.emit(slot)
			elif used and not b.text.begins_with("Overwrite"):
				b.text = "Overwrite slot %d? Tap again" % slot
			else:
				new_game.emit(slot, seed_from(seed_edit.text)))
	_button(v, "Back", show_title)

func show_multiplayer() -> void:
	mode = "multiplayer"
	var v := _clear(620)
	_label(v, "MULTIPLAYER  (2-4 players)", 28)
	var info := _label(v, "Same Wi-Fi, or one phone's hotspot. Everyone needs this version.", 16)
	info.modulate.a = 0.75
	var name_row := _row(v)
	_label(name_row, "Your name", 20, false)
	var name_edit := _field(name_row, "Name", Net.my_name)
	name_edit.text_changed.connect(func(t): Net.set_name_text(t))
	_looks(v, show_multiplayer)
	var latest := SaveSystem.latest()
	var host := _row(v)
	var cont := _button(host, "Host my world", func(): host_game.emit(latest, -1))
	cont.disabled = latest == 0
	_button(host, "Host a new world", func(): host_game.emit(0, randi() % 1000000))
	var join := _row(v)
	var address := _field(join, "Host address, e.g. 192.168.1.5", Net.last_address)
	_button(join, "Join", func():
		if address.text.strip_edges() != "":
			join_game.emit(address.text.strip_edges())).size_flags_horizontal = Control.SIZE_SHRINK_END
	_label(v, "Games found nearby:", 17, false)
	lan_list = VBoxContainer.new()
	v.add_child(lan_list)
	if status != "":
		var l := _label(v, status, 18)
		l.add_theme_color_override("font_color", Color(1.0, 0.7, 0.4))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(v, "Back", func():
		Net.stop_search()
		show_title())
	Net.start_search()
	_fill_lan()

func _fill_lan() -> void:
	if lan_list == null:
		return
	var seen := []
	for c in lan_list.get_children():
		seen.append(c.get_meta("address", ""))
		if not Net.found.has(c.get_meta("address", "")):
			lan_list.remove_child(c)
			c.queue_free()
	for address in Net.found:
		if address in seen:
			continue
		var g: Dictionary = Net.found[address]
		var b := _button(lan_list, "Join %s  (%d/4)  %s" % [g["name"], g["players"], address], func(): join_game.emit(address))
		b.set_meta("address", address)

func show_lobby() -> void:
	mode = "lobby"
	var v := _clear(620)
	_label(v, "LOBBY", 30)
	if Net.hosting:
		_label(v, "Invite friends: they open Multiplayer and tap your game,\nor type this address:", 18)
		var a := _label(v, "  or  ".join(Net.addresses()) if not Net.addresses().is_empty() else "no network found - turn on Wi-Fi or hotspot", 26)
		a.add_theme_color_override("font_color", Color(1.0, 0.8, 0.45))
	lobby_label = _label(v, "", 22)
	if Net.hosting:
		_button(v, "Enter the world", func(): start_session.emit())
	else:
		_label(v, "Connected. Waiting for the host...", 18)
	_button(v, "Leave", func(): leave_session.emit())
	_fill_lobby()

func _fill_lobby() -> void:
	if lobby_label:
		lobby_label.text = "Players (%d/4):\n%s" % [Net.names.size(), "\n".join(Net.names.values())]

func _process(delta: float) -> void:
	refresh -= delta
	if refresh > 0.0 or not visible:
		return
	refresh = 0.5
	if mode == "multiplayer":
		_fill_lan()
	elif mode == "lobby":
		_fill_lobby()

func show_pause() -> void:
	mode = "pause"
	var v := _clear()
	_label(v, "PAUSED" if not Net.active else "MENU (the world keeps going)", 30)
	_button(v, "Resume", func(): resume.emit())
	if Net.active:
		var players := _label(v, "Players: " + ", ".join(Net.names.values()), 17)
		players.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if Net.hosting:
			_label(v, "Address: " + "  or  ".join(Net.addresses()), 17)
	if Game.authority():
		var save := _button(v, "Save game", Callable())
		save.pressed.connect(func():
			save_now.emit()
			save.text = "Saved")
	_button(v, "Settings", func(): show_settings("pause"))
	_button(v, "Leave the session" if Net.active else "Save and quit to title", func(): quit_to_title.emit())

func show_settings(from: String) -> void:
	mode = "settings_" + from
	var v := _clear()
	_label(v, "SETTINGS", 30)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	_choice(grid, "Graphics", "quality", [0, 1, 2, 3], func(i): return Settings.PRESETS[i]["name"])
	_choice(grid, "Frame cap", "fps", [30, 60, 120], func(i): return "%d FPS" % i)
	_choice(grid, "Look speed", "sensitivity", [0.5, 0.75, 1.0, 1.35, 1.75, 2.2], func(i): return "%d%%" % roundi(i * 100))
	_choice(grid, "Gyro aiming", "gyro", [false, true], func(i): return "On" if i else "Off")
	_choice(grid, "Vibration", "haptics", [false, true], func(i): return "On" if i else "Off")
	_choice(grid, "Button size", "hud_scale", [0.8, 0.9, 1.0, 1.15, 1.3], func(i): return "%d%%" % roundi(i * 100))
	_choice(grid, "Button opacity", "hud_opacity", [0.4, 0.55, 0.7, 0.85, 1.0], func(i): return "%d%%" % roundi(i * 100))
	_choice(grid, "Music", "music", [0.0, 0.3, 0.6, 1.0], func(i): return "%d%%" % roundi(i * 100))
	_choice(grid, "Sound", "sfx", [0.0, 0.3, 0.6, 0.9], func(i): return "%d%%" % roundi(i / 0.9 * 100))
	var row := _row(v)
	_button(row, "Move buttons", func(): edit_hud.emit())
	_button(row, "Back", func():
		if from == "title":
			show_title()
		else:
			show_pause())

func _choice(grid: GridContainer, title: String, key: String, options: Array, format: Callable) -> void:
	_label(grid, title, 20, false)
	var b := Button.new()
	b.custom_minimum_size = Vector2(200, 36)
	b.text = format.call(Settings.get_value(key))
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(func():
		var at := options.find(Settings.get_value(key))
		Settings.set_value(key, options[(at + 1) % options.size()])
		b.text = format.call(Settings.get_value(key))
		Audio.play("ui"))
	grid.add_child(b)
