class_name Pickup
extends Node3D
## An item lying in the world. Walk over it to take it.

static var next_id := 1

var id := ""
var n := 1
var net_id := 0
var age := 0.0
var base_y := 0.0
var sprite := Sprite3D.new()
var arm_delay := 0.5
var waiting := 0.0  # a client has asked the host for this one

static func drop(item: String, count: int, at: Vector3, net := 0, delay := 0.5) -> Pickup:
	var p := Pickup.new()
	p.id = item
	p.n = count
	p.arm_delay = delay
	p.net_id = net
	if net == 0:
		p.net_id = next_id
		next_id += 1
	Game.entities.add_child(p)
	p.global_position = at
	p.base_y = at.y
	if net == 0:
		Net.send_drop(p)
	return p

func _ready() -> void:
	add_to_group("pickup")
	sprite.texture = Items.icon(id)
	sprite.pixel_size = 0.0115
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = false
	add_child(sprite)
	var g := Fx.glow(Color(1.0, 0.85, 0.5, 0.35), 0.9)
	add_child(g)

func _process(delta: float) -> void:
	age += delta
	waiting -= delta
	position.y = base_y + 0.42 + sin(age * 3.0) * 0.07
	var p := Game.player
	if p == null or age < arm_delay or waiting > 0.0 or p.health <= 0.0 or p.downed:
		return
	if Vector2(p.position.x - position.x, p.position.z - position.z).length() < 1.2:
		if Game.authority():
			var left := p.inv.add(id, n)
			if left < n:
				Game.main.on_collected(id, n - left)
				if left == 0:
					Net.send_drop_gone(net_id)
					queue_free()
				else:
					n = left
			else:
				waiting = 2.0
				Game.say("Your pack is full")
		else:
			waiting = 1.0
			Net.request_pickup(net_id)
