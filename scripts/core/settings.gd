extends Node
## Player preferences, persisted to user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"
const PRESETS := [
	{"name": "Low", "scale": 0.6, "shadows": false, "radius": 1, "density": 0.3, "shadow_size": 1024},
	{"name": "Medium", "scale": 0.75, "shadows": true, "radius": 2, "density": 0.6, "shadow_size": 1024},
	{"name": "High", "scale": 1.0, "shadows": true, "radius": 2, "density": 1.0, "shadow_size": 2048},
	{"name": "Ultra", "scale": 1.0, "shadows": true, "radius": 3, "density": 1.4, "shadow_size": 4096},
]

var values := {
	"quality": 2, "fps": 60, "sensitivity": 1.0, "gyro": false, "haptics": true,
	"hud_scale": 1.0, "hud_opacity": 0.85, "hud_positions": {},
	"music": 0.6, "sfx": 0.9, "character": "mara",
	"name": "", "last_address": "", "language": "",
}

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k in values:
			var v = cfg.get_value("prefs", k, values[k])
			if typeof(v) == typeof(values[k]):
				values[k] = v

func get_value(key: String):
	return values[key]

func set_value(key: String, v) -> void:
	values[key] = v
	store()
	changed.emit()

func preset() -> Dictionary:
	return PRESETS[clampi(values["quality"], 0, PRESETS.size() - 1)]

func store() -> void:
	var cfg := ConfigFile.new()
	for k in values:
		cfg.set_value("prefs", k, values[k])
	cfg.save(PATH)

func vibrate(ms: int) -> void:
	if values["haptics"]:
		Input.vibrate_handheld(ms)
