class_name DayNight
extends Node3D
## Sun, moon, sky colour, fog and passing rain. Also owns the environment.

const LENGTH := 960.0  # seconds for a full day

var time := 0.30  # 0 midnight, 0.25 sunrise, 0.5 noon, 0.75 sunset
var sun := DirectionalLight3D.new()
var env := Environment.new()
var sky_material := ShaderMaterial.new()
var sun_dir := Vector3(0, 1, 0)
var rain := 0.0  # 0..1
var rain_left := 0.0
var rain_wait := 260.0
var drops := CPUParticles3D.new()
var cave_ambient := Color(0.4, 0.4, 0.55)
var underground := false

func _ready() -> void:
	var sky := Sky.new()
	sky_material.shader = preload("res://shaders/sky.gdshader")
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sky_affect = 0.0
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.92
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_opacity = 0.75
	sun.shadow_bias = 0.06
	add_child(sun)
	var q := QuadMesh.new()
	q.size = Vector2(0.015, 0.55)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.8, 1.0, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	drops.mesh = q
	drops.amount = 420
	drops.lifetime = 0.7
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(12, 0.5, 12)
	drops.direction = Vector3(0.12, -1, 0.05)
	drops.spread = 2.0
	drops.gravity = Vector3.ZERO
	drops.initial_velocity_min = 13.0
	drops.initial_velocity_max = 16.0
	drops.local_coords = false
	drops.emitting = false
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)
	apply()

func is_night() -> bool:
	return sun_elevation() < 0.04

func sun_elevation() -> float:
	return -cos(time * TAU)

func clock_text() -> String:
	var minutes := int(time * 24.0 * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60 / 10 * 10]

func set_quality(q: int) -> void:
	sun.shadow_enabled = q >= 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q >= 2 else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = [30.0, 34.0, 46.0, 62.0][q]
	env.glow_enabled = q >= 2
	drops.amount = [120, 260, 420, 600][q]

func _process(delta: float) -> void:
	time = fposmod(time + delta / LENGTH, 1.0)
	rain_wait -= delta
	rain_left -= delta
	if rain_wait <= 0.0:
		rain_wait = randf_range(300.0, 520.0)
		rain_left = randf_range(50.0, 110.0)
	rain = move_toward(rain, 1.0 if rain_left > 0.0 else 0.0, delta * 0.12)
	apply()

func apply() -> void:
	var e := sun_elevation()
	var day := smoothstep(-0.12, 0.28, e)
	var dusk := (1.0 - smoothstep(0.05, 0.5, absf(e))) * smoothstep(-0.2, 0.0, e)
	# the sun swings from east to west, leaning south
	var a := (time - 0.25) * TAU
	sun_dir = Vector3(cos(a) * -0.8, maxf(sin(a), 0.0) * 0.75 + 0.12, -0.6).normalized()
	if day < 0.35:  # moonlight
		sun_dir = Vector3(0.35, 0.8, 0.45).normalized()
	sky_material.set_shader_parameter("under", 1.0 if underground else 0.0)
	if underground:
		env.ambient_light_color = cave_ambient
		env.ambient_light_energy = 0.75
		env.fog_light_color = Color(0.02, 0.015, 0.04)
		env.fog_depth_begin = 10.0
		env.fog_depth_end = 34.0
		sun.light_energy = 0.0
		sun.visible = false
		drops.emitting = false
		return
	sun.visible = true
	sun.look_at_from_position(Vector3.ZERO, -sun_dir, Vector3.UP)
	var light := Color(0.45, 0.56, 0.9).lerp(Color(1.0, 0.88, 0.68), day).lerp(Color(1.0, 0.55, 0.3), dusk * 0.85)
	sun.light_color = light
	sun.light_energy = lerpf(0.46, 1.2, day) * (1.0 - rain * 0.5)
	env.ambient_light_color = Color(0.25, 0.3, 0.55).lerp(Color(0.55, 0.6, 0.82), day).lerp(Color(0.7, 0.48, 0.55), dusk * 0.6)
	env.ambient_light_energy = lerpf(0.72, 0.62, day)
	var fog := Color(0.07, 0.09, 0.18).lerp(Color(0.72, 0.68, 0.7), day).lerp(Color(0.9, 0.55, 0.42), dusk * 0.7)
	env.fog_light_color = fog.lerp(Color(0.32, 0.36, 0.44), rain * 0.7 * day)
	env.fog_depth_begin = lerpf(18.0, 8.0, rain)
	env.fog_depth_end = lerpf(78.0, 52.0, rain)
	sky_material.set_shader_parameter("sun_dir", sun_dir)
	sky_material.set_shader_parameter("day", day)
	sky_material.set_shader_parameter("dusk", dusk)
	sky_material.set_shader_parameter("overcast", rain)
	drops.emitting = rain > 0.05
	drops.speed_scale = 1.0

## Keep the rain over whoever is watching.
func follow(pos: Vector3) -> void:
	drops.position = pos + Vector3(0, 7.0, 0)
