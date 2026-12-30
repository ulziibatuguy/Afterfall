class_name RemotePlayer
extends Node3D
## Another person in the party, drawn from what their device reports.

var peer := 0
var pname := "Friend"
var look := "mara"
var health := 100.0
var downed := false
var crouching := false
var anim := "idle"
var weapon := ""
var net_pos := Vector3.ZERO
var facing := Vector3(0, 0, 1)
var heard := false  # has sent a position yet
var sprite := CharacterSprite.new()
var tag := Label3D.new()
var use := Interactable.new()

func _ready() -> void:
	add_child(sprite)
	sprite.setup(look)
	tag.text = pname
	tag.position = Vector3(0, 2.1, 0)
	tag.pixel_size = 0.004
	tag.font_size = 40
	tag.outline_size = 12
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(0.6, 0.94, 1.0)
	add_child(tag)
	use.position = Vector3(0, 1.0, 0)
	use.action = _used
	add_child(use)
	visible = false

func alive() -> bool:
	return heard and health > 0.0 and not downed

## [position, facing angle, animation, weapon, health, downed, look, crouching]
func apply(d: Array) -> void:
	net_pos = d[0]
	if not heard or position.distance_to(net_pos) > 12.0:
		position = net_pos
	heard = true
	visible = true
	facing = Vector3(sin(d[1]), 0, cos(d[1]))
	anim = d[2]
	weapon = d[3]
	health = d[4]
	downed = d[5]
	if d[6] != look:
		look = d[6]
		var held := sprite.weapon
		sprite.setup(look)
		sprite.weapon = ""
		sprite.set_weapon(held)
	crouching = d[7]

func _used(player: Player) -> void:
	if downed:
		Net.send_revive(peer)
		Game.say(Lang.t("You help %s back up") % pname)
		return
	var held: Dictionary = player.inv.held()
	if held.is_empty():
		return
	Net.send_give(peer, held)
	Game.say(Lang.t("Gave %d x %s to %s") % [held["n"], Items.title(held["id"]), pname])
	player.inv.slots[player.inv.selected] = {}
	player.inv.changed.emit()

func _process(delta: float) -> void:
	position = position.lerp(net_pos, minf(1.0, delta * 12.0))
	if Game.rig == null or not heard:
		return
	sprite.set_weapon(weapon)
	sprite.play(anim)
	sprite.advance(delta, facing, Game.rig.camera.global_basis)
	tag.text = pname + ("  -  " + Lang.t("DOWN") if downed else "")
	var held: Dictionary = Game.player.inv.held() if Game.player else {}
	use.enabled = downed or (not held.is_empty() and health > 0.0)
	use.prompt = Lang.t("Revive %s") % pname if downed else (Lang.t("Give %s to %s") % [Items.title(held["id"]), pname] if use.enabled else "")
