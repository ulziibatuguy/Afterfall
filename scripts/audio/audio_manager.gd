extends Node
## Pooled one-shot effects plus looping ambience and score.

var streams := {}
var pool: Array[AudioStreamPlayer] = []
var next := 0
var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
var cave: AudioStreamPlayer
var battle: AudioStreamPlayer
var underground := false
var fighting := 0.0  # seconds of battle music left
var blend := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in ["shot", "reload", "empty", "swing", "hit", "can", "door", "crate", "hurt", "ui", "radio",
			"step_grass0", "step_grass1", "step_grass2", "step_wood0", "step_wood1", "step_wood2",
			"ambience", "music", "fire", "bow", "cast_fire", "cast_ice", "zap", "void", "boom", "growl", "die",
			"bark", "roar", "spit", "craft", "pickup", "heal", "quest", "deny", "cave", "battle"]:
		streams[n] = load("res://assets/audio/%s.wav" % n)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	music = _loop("music")
	ambience = _loop("ambience")
	cave = _loop("cave")
	battle = _loop("battle")
	Settings.changed.connect(apply_volume)
	apply_volume()

func looped(name: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = streams[name].duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate) - 1
	return s

func _loop(name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = looped(name)
	add_child(p)
	p.play()
	return p

func apply_volume() -> void:
	var m: float = Settings.get_value("music")
	var s: float = Settings.get_value("sfx")
	music.volume_db = linear_to_db(maxf(m * 0.55 * (1.0 - blend), 0.0001))
	battle.volume_db = linear_to_db(maxf(m * 0.6 * blend, 0.0001))
	ambience.volume_db = linear_to_db(maxf(s * 0.8 * (0.0 if underground else 1.0), 0.0001))
	cave.volume_db = linear_to_db(maxf(s * 0.8 * (1.0 if underground else 0.0), 0.0001))

func _process(delta: float) -> void:
	fighting -= delta
	var want := 1.0 if fighting > 0.0 else 0.0
	if not is_equal_approx(blend, want):
		blend = move_toward(blend, want, delta * 0.8)
		apply_volume()

func play(name: String, pitch := 1.0, gain := 1.0) -> void:
	var p := pool[next]
	next = (next + 1) % pool.size()
	p.stream = streams[name]
	p.pitch_scale = pitch
	p.volume_db = linear_to_db(maxf(Settings.get_value("sfx") * gain, 0.0001))
	p.play()
