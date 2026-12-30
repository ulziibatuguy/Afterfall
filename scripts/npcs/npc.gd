class_name Npc
extends Node3D
## A person who stands somewhere, turns to you and talks.

const NAMES := {"bram": "Bram", "sena": "Sena", "rook": "Rook"}

var who := "bram"
var sprite := CharacterSprite.new()
var facing := Vector3(0, 0, 1)
var mark := Label3D.new()
var tag := Label3D.new()

static func make(id: String, at: Vector3) -> Npc:
	var n := Npc.new()
	n.who = id
	n.position = at
	return n

func _ready() -> void:
	add_to_group("npc")
	add_child(sprite)
	sprite.setup(who, ["idle"])
	var use := Interactable.new()
	use.prompt = "Talk to " + NAMES[who]
	use.position = Vector3(0, 1.0, 0)
	use.action = func(_p): Game.main.talk(who)
	add_child(use)
	tag.text = Lang.t(NAMES[who])
	tag.position = Vector3(0, 2.05, 0)
	tag.pixel_size = 0.004
	tag.font_size = 40
	tag.outline_size = 12
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(1.0, 0.92, 0.7)
	add_child(tag)
	mark.text = "!"
	mark.position = Vector3(0, 2.45, 0)
	mark.pixel_size = 0.006
	mark.font_size = 72
	mark.outline_size = 18
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.modulate = Color(1.0, 0.78, 0.2)
	add_child(mark)

func _process(delta: float) -> void:
	if Game.player == null or global_position.distance_to(Game.player.position) > 45.0:
		return
	var to := Game.player.position - global_position
	to.y = 0.0
	if to.length() < 8.0:
		facing = to.normalized()
	sprite.advance(delta, facing, Game.rig.camera.global_basis)
	var s: Dictionary = Game.main.story.step()
	mark.visible = s["type"] == "talk" and s["arg"] == who

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and tag.is_inside_tree():
		tag.text = Lang.t(NAMES[who])
