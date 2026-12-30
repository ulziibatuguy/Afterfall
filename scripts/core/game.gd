extends Node
## Autoload: the few things every system needs to reach.

var main: Node3D
var player: Player
var rig: CameraRig
var entities: Node3D  # creatures, pickups, projectiles and effects live here
var shake := 0.0
var admin := false  # the secret chat command: unhurt, flying, every item

func ground(x: float, z: float) -> float:
	return main.gen.height(x, z)

func say(text: String) -> void:
	if main:
		main.hud.say(text)

func underground() -> bool:
	return player != null and player.position.x > 5000.0

## Everyone a monster can go after.
func targets() -> Array:
	var out := []
	if player and player.health > 0.0 and not player.downed and not Net.dedicated and player.process_mode != Node.PROCESS_MODE_DISABLED:
		out.append(player)
	for r in Net.remotes.values():
		if r.alive():
			out.append(r)
	return out

## True when this device decides what monsters, loot and the story do.
func authority() -> bool:
	return not Net.active or Net.hosting

func damage(target: Node, amount: float, from: Vector3) -> void:
	if target == player:
		player.hurt(amount, from)
	elif target is RemotePlayer:
		Net.send_hurt(target.peer, amount, from)

func add_shake(amount: float, at: Vector3 = Vector3.INF) -> void:
	if at != Vector3.INF and player:
		amount *= clampf(1.0 - (at.distance_to(player.position) - 3.0) / 20.0, 0.0, 1.0)
	shake = minf(0.5, shake + amount)
