class_name Projectile
extends Node3D
## Arrows, nails, flares, spells and monster spit. Friendly ones hit creatures,
## hostile ones hit players. Only the authority's hostile shots do damage.

const LOOKS := {
	"arrow": [Color(0.8, 0.7, 0.5), Vector3(0.035, 0.035, 0.6), Color(0, 0, 0, 0), 0.0],
	"nail": [Color(0.85, 0.88, 0.95), Vector3(0.025, 0.025, 0.3), Color(0, 0, 0, 0), 0.0],
	"flare": [Color(1.0, 0.8, 0.4), Vector3(0.1, 0.1, 0.2), Color(1.0, 0.35, 0.2, 0.9), 1.3],
	"fire": [Color(1.0, 0.85, 0.4), Vector3(0.18, 0.18, 0.18), Color(1.0, 0.45, 0.1, 0.95), 1.7],
	"frost": [Color(0.8, 0.96, 1.0), Vector3(0.06, 0.06, 0.45), Color(0.35, 0.75, 1.0, 0.8), 0.8],
	"void": [Color(0.08, 0.0, 0.14), Vector3(0.36, 0.36, 0.36), Color(0.65, 0.25, 1.0, 0.95), 2.2],
	"wave": [Color(1.0, 0.95, 0.6), Vector3(1.5, 0.05, 0.12), Color(1.0, 0.82, 0.3, 0.85), 1.5],
	"acid": [Color(0.7, 1.0, 0.3), Vector3(0.14, 0.14, 0.14), Color(0.5, 0.95, 0.2, 0.85), 0.9],
	"hex": [Color(1.0, 0.8, 0.95), Vector3(0.16, 0.16, 0.16), Color(1.0, 0.25, 0.75, 0.95), 1.3],
	"bullet": [Color(1.0, 0.85, 0.5), Vector3(0.03, 0.03, 0.5), Color(1.0, 0.6, 0.2, 0.5), 0.35],
}

var kind := "arrow"
var velocity := Vector3.ZERO
var damage := 10.0
var friendly := true
var life := 2.5
var blast := 0.0
var burn := 0.0
var slow := 0.0
var pierce := false
var harmless := false  # a teammate's shot, shown for effect only
var hit_ids := {}
var trail := 0.0

static func fire(k: String, from: Vector3, vel: Vector3, dmg: float, is_friendly := true, opts := {}) -> Projectile:
	var p := Projectile.new()
	p.kind = k
	p.velocity = vel
	p.damage = dmg
	p.friendly = is_friendly
	for key in opts:
		p.set(key, opts[key])
	Game.entities.add_child(p)
	p.global_position = from
	return p

func _ready() -> void:
	var look: Array = LOOKS[kind]
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = look[1]
	mesh.material = Fx.flat(look[0], kind == "wave")
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if look[3] > 0.0:
		add_child(Fx.glow(look[2], look[3]))
		if kind in ["fire", "void", "flare"] and Settings.get_value("quality") > 0:
			var l := OmniLight3D.new()
			l.light_color = look[2]
			l.light_energy = 1.6
			l.omni_range = 5.0
			add_child(l)
	if velocity.length() > 0.1 and absf(velocity.normalized().y) < 0.99:
		basis = Basis.looking_at(velocity.normalized())

func _physics_process(delta: float) -> void:
	life -= delta
	var from := global_position
	var to := from + velocity * delta
	if kind in ["arrow", "nail"]:
		velocity.y -= 3.5 * delta
	trail -= delta
	if trail <= 0.0 and LOOKS[kind][3] > 0.0:
		trail = 0.04
		var c: Color = LOOKS[kind][2]
		Fx.burst(from, c, 3, 0.5, 0.05 if kind != "void" else 0.09, 0.4, 0.35, true)
	if kind == "void":
		_pull(delta)
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | (2 | 8 if friendly else 0))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		var body: Object = hit.collider
		if friendly and body is Creature:
			_strike(body, hit.position)
			if not pierce:
				return
		else:
			if friendly and body.has_meta("target") and not harmless:
				body.get_meta("target").hit(velocity.normalized())
			_end(hit.position)
			return
	if not friendly:
		for t in Game.targets():
			var chest: Vector3 = t.global_position + Vector3(0, 1.0, 0)
			if Geometry3D.get_closest_point_to_segment(chest, from, to).distance_to(chest) < 0.65:
				if Game.authority():
					Game.damage(t, damage, from)
				_end(chest)
				return
	elif kind == "wave":  # the sunblade's arc is wide
		for c in get_tree().get_nodes_in_group("creature"):
			if c.alive() and not hit_ids.has(c.get_instance_id()) and c.global_position.distance_to(global_position - Vector3(0, 0.8, 0)) < 1.6 + c.radius:
				_strike(c, c.global_position + Vector3(0, 1, 0))
	global_position = to
	if to.y < Game.ground(to.x, to.z) or life <= 0.0:
		_end(to)

func _pull(delta: float) -> void:
	for c in get_tree().get_nodes_in_group("creature"):
		if not c.alive() or c.def.get("boss", false):
			continue
		var to: Vector3 = global_position - c.global_position
		to.y = 0.0
		if to.length() < 4.5:
			c.shove(to.normalized() * 7.0 * delta)
			if not harmless and not hit_ids.has(c.get_instance_id()):
				hit_ids[c.get_instance_id()] = 0.0
			if not harmless:
				hit_ids[c.get_instance_id()] -= delta
				if hit_ids[c.get_instance_id()] <= 0.0:
					hit_ids[c.get_instance_id()] = 0.35
					c.hit(damage * 0.6, to.normalized(), {"magic": true})

func _strike(c: Creature, at: Vector3) -> void:
	if not c.alive() or (pierce and hit_ids.has(c.get_instance_id())):
		return
	hit_ids[c.get_instance_id()] = 0.0
	var magic := kind in ["fire", "frost", "void", "wave"]
	if not harmless and blast <= 0.0:
		c.hit(damage, velocity.normalized(), {"magic": magic, "burn": burn, "slow": slow, "holy": kind == "wave"})
	Fx.burst(at, LOOKS[kind][0] if magic else Color(0.7, 0.12, 0.14), 8, 2.5)
	if not pierce:
		_end(at)

func _end(at: Vector3) -> void:
	if is_queued_for_deletion():
		return
	queue_free()
	if blast > 0.0:
		Fx.explosion(at, blast, LOOKS[kind][2])
		if not harmless:
			for c in get_tree().get_nodes_in_group("creature"):
				var d: float = (c.global_position + Vector3(0, c.height * 0.5, 0)).distance_to(at) - c.radius
				if c.alive() and d < blast:
					c.hit(damage * clampf(1.2 - d / blast, 0.4, 1.0), (c.global_position - at).normalized(), {"magic": kind == "fire", "burn": burn})
	elif kind in ["frost", "void", "hex", "acid", "fire", "wave"]:
		Fx.pop(at, LOOKS[kind][2], 1.2)
		Fx.burst(at, LOOKS[kind][0], 9, 2.2)
	else:
		Fx.burst(at, Color(0.6, 0.45, 0.3), 5, 1.4, 0.035)
