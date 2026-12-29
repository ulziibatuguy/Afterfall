class_name SunFlare
extends Control
## Glare and lens ghosts when the camera looks toward an unobstructed sun,
## plus a soft vignette that frames the picture.

var strength := 0.0
var at := Vector2.ZERO
var check := 0.0
var clear_view := false
var vignette := ColorRect.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec2 p = (UV - 0.5) * vec2(1.15, 1.0);\n\tCOLOR = vec4(0.04, 0.02, 0.08, smoothstep(0.34, 0.78, length(p)) * 0.5);\n}\n"
	var m := ShaderMaterial.new()
	m.shader = shader
	vignette.material = m
	add_child(vignette)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive

func _process(delta: float) -> void:
	var main := Game.main
	if main == null or not visible:
		return
	var want := 0.0
	var dn: DayNight = main.daynight
	var cam := Game.rig.camera
	if not dn.underground and not dn.is_night():
		var target := cam.global_position + dn.sun_dir * 300.0
		if not cam.is_position_behind(target):
			at = cam.unproject_position(target)
			# screen coordinates of the 3D view match this control's canvas
			var margin := size * 0.2
			if Rect2(-margin, size + margin * 2.0).has_point(at):
				check -= delta
				if check <= 0.0:
					check = 0.08
					clear_view = _sees_sun(cam.global_position, dn.sun_dir)
				if clear_view:
					var off := (at - size * 0.5) / size.y
					want = clampf(1.25 - off.length(), 0.0, 1.0) * (1.0 - dn.rain)
	strength = move_toward(strength, want, delta * 3.0)
	queue_redraw()

func _sees_sun(from: Vector3, dir: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 90.0, 1)
	if not Game.rig.camera.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return false
	for i in range(1, 12):
		var p := from + dir * (i * 4.0)
		if p.y < Game.ground(p.x, p.z):
			return false
	return true

func _disc(at_pos: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(Fx.radial(), Rect2(at_pos - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)

func _draw() -> void:
	if strength <= 0.01:
		return
	var warm := Color(1.0, 0.8, 0.45)
	_disc(at, size.y * 0.55, Color(warm, 0.26 * strength))
	_disc(at, size.y * 0.17, Color(1.0, 0.92, 0.7, 0.55 * strength))
	var streak := Vector2(size.y * 0.5, 2.0)
	draw_rect(Rect2(at - streak, streak * 2.0), Color(warm, 0.12 * strength))
	draw_rect(Rect2(at - streak * Vector2(0.5, 2.2), streak * Vector2(1.0, 4.4)), Color(warm, 0.08 * strength))
	var through := size * 0.5 - at
	for g in [[0.55, 26.0, Color(0.5, 0.8, 1.0)], [0.95, 14.0, Color(1.0, 0.6, 0.8)], [1.35, 48.0, Color(0.6, 1.0, 0.7)], [1.75, 20.0, Color(1.0, 0.85, 0.5)]]:
		_disc(at + through * g[0], g[1], Color(g[2], 0.2 * strength))
