class_name Fx
extends RefCounted
## Short-lived visual effects. Everything frees itself.

static var glow_tex: GradientTexture2D
static var mats := {}

static func radial() -> GradientTexture2D:
	if glow_tex == null:
		glow_tex = GradientTexture2D.new()
		glow_tex.width = 64
		glow_tex.height = 64
		glow_tex.fill = GradientTexture2D.FILL_RADIAL
		glow_tex.fill_from = Vector2(0.5, 0.5)
		glow_tex.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)])
		glow_tex.gradient = g
	return glow_tex

static func flat(color: Color, additive := false) -> StandardMaterial3D:
	var key := "%s %s" % [color, additive]
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if additive or color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if additive:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mats[key] = m
	return mats[key]

static func _place(node: Node3D, at: Vector3, life: float) -> void:
	Game.entities.add_child(node)
	node.global_position = at
	if life > 0.0:
		Game.entities.get_tree().create_timer(life).timeout.connect(node.queue_free)

## A soft additive billboard; this is what gives magic and fire their bloom.
static func glow(color: Color, size: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.albedo_texture = radial()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.disable_receive_shadows = true
	q.material = m
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func pop(at: Vector3, color: Color, size: float, life := 0.25) -> void:
	var g := glow(color, size)
	_place(g, at, life + 0.05)
	var t := g.create_tween().set_parallel()
	t.tween_property(g, "scale", Vector3.ONE * 1.8, life)
	t.tween_property(g.mesh.material, "albedo_color:a", 0.0, life)

static func burst(at: Vector3, color: Color, count := 12, speed := 2.6, size := 0.05, gravity := -7.0, life := 0.45, additive := false) -> void:
	var p := CPUParticles3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size
	mesh.material = flat(color, additive)
	p.mesh = mesh
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = life
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place(p, at, life + 0.3)
	p.emitting = true

static func light(at: Vector3, color: Color, energy: float, reach: float, life: float) -> void:
	if Settings.get_value("quality") == 0:
		return
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	_place(l, at, life + 0.05)
	l.create_tween().tween_property(l, "light_energy", 0.0, life)

static func beam(from: Vector3, to: Vector3, color: Color, width: float, life: float) -> void:
	var d := from.distance_to(to)
	if d < 0.1:
		return
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, width, d)
	mesh.material = flat(color, true)
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place(mi, (from + to) * 0.5, life)
	mi.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	mi.create_tween().tween_property(mi, "scale", Vector3(0.1, 0.1, 1.0), life)

static func tracer(from: Vector3, to: Vector3) -> void:
	var dir := (to - from).normalized()
	beam(from + dir * 0.8, to, Color(1.0, 0.85, 0.45, 0.8), 0.018, 0.07)

static func lightning(a: Vector3, b: Vector3, color := Color(0.75, 0.65, 1.0)) -> void:
	var prev := a
	for i in range(1, 7):
		var p := a.lerp(b, i / 6.0)
		if i < 6:
			p += Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
		beam(prev, p, color, 0.05, 0.18)
		beam(prev, p, Color(1, 1, 1), 0.015, 0.14)
		prev = p
	pop(b, Color(color, 0.9), 1.6, 0.2)

static func explosion(at: Vector3, radius: float, color := Color(1.0, 0.55, 0.15)) -> void:
	# a blast in your face would white out the screen, so near ones flash less
	var near := 1.0
	if Game.rig:
		near = clampf(Game.rig.camera.global_position.distance_to(at) / (radius * 4.0), 0.25, 1.0)
	pop(at, Color(1.0, 0.95, 0.8, 0.8 * near), radius * 0.8, 0.14)
	pop(at, Color(color, 0.85 * near), radius * 1.5, 0.35)
	burst(at, color, 28, radius * 3.0, 0.11, -3.0, 0.55, true)
	burst(at, Color(1.0, 0.9, 0.4), 16, radius * 4.0, 0.05, -9.0, 0.7, true)
	burst(at + Vector3(0, 0.3, 0), Color(0.16, 0.13, 0.16), 14, radius, 0.2, 1.2, 0.9)
	light(at + Vector3(0, 0.5, 0), color, 2.6 * near + 0.4, radius * 3.5, 0.45)
	ring(Vector3(at.x, Game.ground(at.x, at.z) + 0.06, at.z), radius, Color(color, 0.7), 0.35, true)
	Game.add_shake(0.22, at)
	Audio.play("boom", randf_range(0.85, 1.15), 0.8)

## A flat ring on the ground: shockwaves, and warnings before boss attacks.
static func ring(at: Vector3, radius: float, color: Color, life: float, grow := false) -> void:
	var mi := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.12
	mesh.outer_radius = radius
	mesh.rings = 40
	mesh.ring_segments = 4
	var m := flat(color, true).duplicate()
	mesh.material = m
	mi.mesh = mesh
	mi.scale = Vector3(0.2 if grow else 1.0, 0.15, 0.2 if grow else 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place(mi, at, life + 0.05)
	var t := mi.create_tween().set_parallel()
	if grow:
		t.tween_property(mi, "scale", Vector3(1.0, 0.15, 1.0), life)
		t.tween_property(m, "albedo_color:a", 0.0, life)
	else:
		t.tween_property(m, "albedo_color:a", 1.0, life * 0.9).from(0.15)

static func number(at: Vector3, amount: float, color := Color(1.0, 0.95, 0.8)) -> void:
	var l := Label3D.new()
	l.text = str(int(round(amount)))
	l.modulate = color
	l.outline_modulate = Color(0.08, 0.04, 0.1)
	l.font_size = 40
	l.outline_size = 12
	l.pixel_size = 0.0055
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	_place(l, at + Vector3(randf_range(-0.25, 0.25), 0, 0), 0.75)
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "position:y", l.position.y + 0.7, 0.7)
	t.tween_property(l, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)

## A bright crescent in front of a swing.
static func slash(at: Vector3, yaw: float, color: Color, reach: float) -> void:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var steps := 10
	for i in steps:
		var a0 := -1.1 + 2.2 * i / steps
		var a1 := -1.1 + 2.2 * (i + 1) / steps
		var k0 := sin(PI * (i + 0.001) / steps)
		var k1 := sin(PI * (i + 1.0) / steps)
		var o0 := Vector3(sin(a0), 0.18 * sin(a0), -cos(a0)) * reach
		var o1 := Vector3(sin(a1), 0.18 * sin(a1), -cos(a1)) * reach
		var i0 := o0 * (1.0 - 0.3 * k0)
		var i1 := o1 * (1.0 - 0.3 * k1)
		for p in [o0, o1, i1, o0, i1, i0]:
			verts.append(p)
			colors.append(Color(color, color.a if p == o0 or p == o1 else 0.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place(mi, at, 0.2)
	var t := mi.create_tween().set_parallel()
	t.tween_property(m, "albedo_color:a", 0.0, 0.18)
	t.tween_property(mi, "rotation:y", yaw - 0.6, 0.18)
