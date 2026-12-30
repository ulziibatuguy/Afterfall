extends Node
## Autoload: co-op for two to four players, on the same network (ENet) or far
## apart over the internet (RelayPeer). The host decides monsters, loot and the
## story; each device moves its own character.

const PORT := 24565
const BEACON := 24566
const MAX_PLAYERS := 4
const MAGIC := "AFTERFALL3"
const HOSTILE_SHOTS := ["acid", "bullet", "hex"]

signal connected            # a client has been let into the world
signal failed(reason: String)
signal ended(reason: String)

var active := false
var relay: RelayPeer       # set while playing over the internet
var hosting := false
var dedicated := false
var started := false        # the host is in the world
var remotes := {}           # peer -> RemotePlayer
var names := {}             # peer -> name, this device included
var looks := {}
var my_name := "Survivor"
var last_address := ""
var found := {}             # address -> {name, players, age}
var chest_user := 0
var beacon: PacketPeerUDP
var listener: PacketPeerUDP
var state_time := 0.0
var world_time := 0.0
var beacon_time := 0.0
var guest_time := 0.0
var welcomed := {}          # peers that have the world

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	my_name = Settings.get_value("name")
	if my_name == "":
		my_name = "Survivor%d" % (randi() % 900 + 100)
	last_address = Settings.get_value("last_address")
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func():
		var reason: String = relay.fail_reason if relay else "Could not reach that address. Same Wi-Fi? Host in the world?"
		leave()
		failed.emit(reason))
	multiplayer.server_disconnected.connect(func():
		var reason: String = relay.fail_reason if relay and relay.fail_reason != "" else "The host left the session."
		leave()
		ended.emit(reason))

func set_name_text(t: String) -> void:
	my_name = t.strip_edges().left(16)
	if my_name != "":
		Settings.set_value("name", my_name)

## Private IPv4 addresses friends can type in.
func addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		var p := a.split(".")
		if p.size() != 4:
			continue
		var second := int(p[1])
		if a.begins_with("192.168.") or a.begins_with("10.") or (p[0] == "172" and second >= 16 and second < 32):
			out.append(a)
	return out

func host(port := PORT) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, MAX_PLAYERS if dedicated else MAX_PLAYERS - 1) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	hosting = true
	if not dedicated:
		names[1] = my_name if my_name != "" else "Host"
	beacon = PacketPeerUDP.new()
	beacon.set_broadcast_enabled(true)
	beacon_time = 0.0
	return true

## Host for friends far away: they join with the room code.
func host_online() -> void:
	leave()
	relay = RelayPeer.new()
	relay.host_failed.connect(func(reason: String): _relay_gave_up.call_deferred(reason))
	relay.start_host(MAX_PLAYERS - 1)
	multiplayer.multiplayer_peer = relay
	active = true
	hosting = true
	names[1] = my_name if my_name != "" else "Host"

func _relay_gave_up(reason: String) -> void:
	leave()
	failed.emit(reason)

## `address` is a room code from an internet host, or a LAN address.
func join(address: String, port := PORT) -> bool:
	leave()
	var room := RelayPeer.read_code(address)
	if room != "":
		relay = RelayPeer.new()
		relay.start_client(room)
		multiplayer.multiplayer_peer = relay
		active = true
		hosting = false
		last_address = RelayPeer.pretty(room)
		Settings.set_value("last_address", last_address)
		return true
	if not address.contains(".") and address != "localhost":
		return false  # neither a room code nor an address
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	active = true
	hosting = false
	last_address = address
	Settings.set_value("last_address", address)
	return true

func leave() -> void:
	stop_search()
	if beacon:
		beacon.close()
		beacon = null
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	relay = null
	active = false
	hosting = false
	started = false
	chest_user = 0
	for r in remotes.values():
		if is_instance_valid(r):
			r.queue_free()
	remotes.clear()
	names.clear()
	looks.clear()
	welcomed.clear()

func start_search() -> void:
	if listener:
		return
	found.clear()
	listener = PacketPeerUDP.new()
	listener.set_broadcast_enabled(true)
	if listener.bind(BEACON) != OK:
		listener = null

func stop_search() -> void:
	if listener:
		listener.close()
		listener = null

func _on_connected() -> void:
	names[multiplayer.get_unique_id()] = my_name
	hello.rpc_id(1, MAGIC, my_name, Settings.get_value("character"))

func _on_peer_left(peer: int) -> void:
	if not hosting:
		_drop_remote(peer)
		return
	if names.has(peer):
		Game.say(Lang.t("%s left") % names[peer])
	if chest_user == peer:
		chest_user = 0
	welcomed.erase(peer)
	_drop_remote(peer)
	names.erase(peer)
	roster.rpc(names, looks)

func _drop_remote(peer: int) -> void:
	if remotes.has(peer):
		if is_instance_valid(remotes[peer]):
			remotes[peer].queue_free()
		remotes.erase(peer)

func _add_remote(peer: int) -> void:
	if remotes.has(peer) or Game.entities == null:
		return
	var r := RemotePlayer.new()
	r.peer = peer
	r.pname = names.get(peer, "Friend")
	r.look = looks.get(peer, "mara")
	Game.main.add_child(r)
	remotes[peer] = r

# ------------------------------------------------------------------ joining

@rpc("any_peer", "call_remote", "reliable")
func hello(magic: String, who: String, look: String) -> void:
	if not hosting:
		return
	var peer := multiplayer.get_remote_sender_id()
	if magic != MAGIC:
		multiplayer.multiplayer_peer.disconnect_peer(peer)
		return
	var unique := who.strip_edges().left(16)
	if unique == "":
		unique = "Friend"
	while unique in names.values():
		unique += "+"
	names[peer] = unique
	looks[peer] = look if look in ["mara", "jonas", "idris"] else "mara"
	if not dedicated:
		looks[1] = Settings.get_value("character")
	_add_remote(peer)
	roster.rpc(names, looks)
	Game.say(Lang.t("%s joined") % unique)
	Audio.play("quest", 1.3)
	if started:
		let_in(peer)

## Hand a player the current world.
func let_in(peer: int) -> void:
	welcomed[peer] = true
	welcome.rpc_id(peer, Game.main.session_state(names.get(peer, "")))

## The host pressed "Enter the world" (or was already in it).
func begin() -> void:
	started = true
	for peer in names:
		if peer != 1 and not welcomed.has(peer):
			let_in(peer)

@rpc("authority", "call_remote", "reliable")
func roster(new_names: Dictionary, new_looks: Dictionary) -> void:
	var me := multiplayer.get_unique_id()
	names = new_names
	looks = new_looks
	for peer in remotes.keys():
		if not names.has(peer):
			_drop_remote(peer)
	for peer in names:
		if peer != me:
			_add_remote(peer)

@rpc("authority", "call_remote", "reliable")
func welcome(state: Dictionary) -> void:
	started = true
	Game.main.join_world(state)
	for peer in names:
		if peer != multiplayer.get_unique_id():
			_add_remote(peer)
	connected.emit()

# ------------------------------------------------------------------ every frame

func _process(delta: float) -> void:
	_search(delta)
	if not active:
		return
	if hosting and beacon:
		beacon_time -= delta
		if beacon_time <= 0.0:
			beacon_time = 1.0
			var text := "%s|%s|%d" % [MAGIC, my_name.replace("|", ""), names.size()]
			beacon.set_dest_address("255.255.255.255", BEACON)
			beacon.put_packet(text.to_utf8_buffer())
	if not started or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var main := Game.main
	state_time -= delta
	if state_time <= 0.0 and not dedicated and main.state != "title":
		state_time = 1.0 / (8.0 if relay else 15.0)  # go easy on a shared internet relay
		var p := Game.player
		pstate.rpc([p.position, atan2(p.facing.x, p.facing.z), p.sprite.current, p.shown_weapon(), p.health, p.downed, Settings.get_value("character"), p.crouching])
	if hosting:
		world_time -= delta
		if world_time <= 0.0:
			world_time = 0.2 if relay else 0.1
			for peer in welcomed:
				var at: Vector3 = remotes[peer].position if remotes.has(peer) else Vector3.ZERO
				world.rpc_id(peer, main.creature_snapshot(at), main.daynight.time, main.daynight.rain)
	else:
		guest_time -= delta
		if guest_time <= 0.0:
			guest_time = 4.0
			guest_save.rpc_id(1, main.guest_state())

func _search(delta: float) -> void:
	if listener == null:
		return
	while listener.get_available_packet_count() > 0:
		var text := listener.get_packet().get_string_from_utf8().split("|")
		var from := listener.get_packet_ip()
		if text.size() == 3 and text[0] == MAGIC and from != "":
			found[from] = {"name": text[1].left(20), "players": int(text[2]), "age": 0.0}
	for a in found.keys():
		found[a]["age"] += delta
		if found[a]["age"] > 4.0:
			found.erase(a)

# ------------------------------------------------------------------ messages

@rpc("any_peer", "call_remote", "unreliable_ordered")
func pstate(data: Array) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if remotes.has(peer) and data.size() == 8:
		remotes[peer].apply(data)

@rpc("authority", "call_remote", "unreliable_ordered")
func world(creatures: Array, time: float, rain: float) -> void:
	if Game.main.state == "title":
		return
	Game.main.apply_creatures(creatures)
	Game.main.daynight.time = time
	Game.main.daynight.rain = rain

func send_hit(net_id: int, amount: float, dir: Vector3, opts: Dictionary) -> void:
	if active and not hosting:
		hit.rpc_id(1, net_id, amount, dir, opts)

@rpc("any_peer", "call_remote", "reliable")
func hit(net_id: int, amount: float, dir: Vector3, opts: Dictionary) -> void:
	if not hosting:
		return
	for c in get_tree().get_nodes_in_group("creature"):
		if c.net_id == net_id and c.alive():
			c.last_hit_by = multiplayer.get_remote_sender_id()
			c.hit(clampf(amount, 0.0, 600.0), dir, opts)
			return

func send_hurt(peer: int, amount: float, from: Vector3) -> void:
	if hosting:
		hurt.rpc_id(peer, amount, from)

@rpc("authority", "call_remote", "reliable")
func hurt(amount: float, from: Vector3) -> void:
	Game.player.hurt(amount, from)

func send_shot(kind: String, from: Vector3, vel: Vector3) -> void:
	if active and started:
		shot.rpc(kind, from, vel)

## Other people's projectiles are only for show: damage is counted where they were fired.
@rpc("any_peer", "call_remote", "unreliable")
func shot(kind: String, from: Vector3, vel: Vector3) -> void:
	if Game.main.state != "title":
		Projectile.fire(kind, from, vel, 0.0, not kind in HOSTILE_SHOTS, {"harmless": true})

func send_drop(p: Pickup) -> void:
	if hosting:
		for peer in welcomed:
			drop.rpc_id(peer, p.net_id, p.id, p.n, p.global_position)

@rpc("authority", "call_remote", "reliable")
func drop(net_id: int, id: String, n: int, at: Vector3) -> void:
	if Game.main.state != "title" and Items.exists(id):
		Pickup.drop(id, n, at, net_id)

func send_drop_gone(net_id: int) -> void:
	if hosting:
		drop_gone.rpc(net_id)

@rpc("authority", "call_remote", "reliable")
func drop_gone(net_id: int) -> void:
	for p in get_tree().get_nodes_in_group("pickup"):
		if p.net_id == net_id:
			p.queue_free()

func request_pickup(net_id: int) -> void:
	if active and not hosting:
		pickup_request.rpc_id(1, net_id)

@rpc("any_peer", "call_remote", "reliable")
func pickup_request(net_id: int) -> void:
	if not hosting:
		return
	for p in get_tree().get_nodes_in_group("pickup"):
		if p.net_id == net_id and not p.is_queued_for_deletion():
			grant.rpc_id(multiplayer.get_remote_sender_id(), p.id, p.n)
			p.queue_free()
			drop_gone.rpc(net_id)
			return

@rpc("authority", "call_remote", "reliable")
func grant(id: String, n: int) -> void:
	Game.main.receive(id, n)

func send_throw(id: String, n: int, at: Vector3) -> void:
	if active and not hosting:
		throw_item.rpc_id(1, id, n, at)

@rpc("any_peer", "call_remote", "reliable")
func throw_item(id: String, n: int, at: Vector3) -> void:
	if hosting and Items.exists(id):
		Pickup.drop(id, n, at, 0, 1.5)

func send_harvest(key: String) -> void:
	if active and started:
		harvest.rpc(key)

@rpc("any_peer", "call_remote", "reliable")
func harvest(key: String) -> void:
	Game.main.chunks.remote_deplete(key)

func send_event(event: String, arg: String, n: int) -> void:
	if active and not hosting:
		story_request.rpc_id(1, event, arg, n)

@rpc("any_peer", "call_remote", "reliable")
func story_request(event: String, arg: String, n: int) -> void:
	if hosting:
		Game.main.remote_event(event, arg, n)

func send_story(data: Dictionary, lines: Array, gifts: Array) -> void:
	if hosting:
		for peer in welcomed:
			story_update.rpc_id(peer, data, lines, gifts)

@rpc("authority", "call_remote", "reliable")
func story_update(data: Dictionary, lines: Array, gifts: Array) -> void:
	Game.main.apply_story(data, lines, gifts)

func send_chat(words: String) -> void:
	if active and started:
		chat_say.rpc(words)

@rpc("any_peer", "call_remote", "reliable")
func chat_say(words: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if Game.main.state != "title" and not dedicated:
		Game.main.chat.add(names.get(peer, "Friend"), words)
		Audio.play("ui", 1.5, 0.6)

func send_announce(text: String) -> void:
	if hosting:
		notice.rpc(text)

@rpc("authority", "call_remote", "reliable")
func notice(text: String) -> void:
	Game.say(text)

func request_travel(what: String) -> void:
	if active and not hosting:
		travel_request.rpc_id(1, what)

@rpc("any_peer", "call_remote", "reliable")
func travel_request(what: String) -> void:
	if hosting:
		Game.main.travel(what)

func send_travel(layer: int) -> void:
	if hosting:
		for peer in welcomed:
			travel.rpc_id(peer, layer)

@rpc("authority", "call_remote", "reliable")
func travel(layer: int) -> void:
	Game.main.goto_floor(layer)

func send_unlock() -> void:
	if hosting and started:
		unlocked.rpc()

@rpc("authority", "call_remote", "reliable")
func unlocked() -> void:
	Game.main.dungeon.unlock()

func request_chest() -> void:
	chest_open.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func chest_open() -> void:
	if not hosting:
		return
	var peer := multiplayer.get_remote_sender_id()
	if (chest_user != 0 and chest_user != peer) or Game.main.using_storage():
		notice.rpc_id(peer, "Someone else is using the storage")
		return
	chest_user = peer
	chest_data.rpc_id(peer, Game.main.storage)

@rpc("authority", "call_remote", "reliable")
func chest_data(slots: Array) -> void:
	Game.main.show_storage(slots)

func send_chest(slots: Array) -> void:
	if active and not hosting:
		chest_update.rpc_id(1, slots)

@rpc("any_peer", "call_remote", "reliable")
func chest_update(slots: Array) -> void:
	if hosting and multiplayer.get_remote_sender_id() == chest_user and slots.size() == Game.main.storage.size():
		for i in slots.size():
			Game.main.storage[i] = slots[i]

func send_chest_close() -> void:
	if active and not hosting:
		chest_close.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func chest_close() -> void:
	if multiplayer.get_remote_sender_id() == chest_user:
		chest_user = 0

func send_give(peer: int, stack: Dictionary) -> void:
	given.rpc_id(peer, stack)

@rpc("any_peer", "call_remote", "reliable")
func given(stack: Dictionary) -> void:
	var from: String = names.get(multiplayer.get_remote_sender_id(), Lang.t("A friend"))
	if Items.exists(stack.get("id", "")):
		Game.say(Lang.t("%s gave you %d x %s") % [from, stack["n"], Items.title(stack["id"])])
		Game.main.receive(stack["id"], stack["n"], stack)

func send_revive(peer: int) -> void:
	revived.rpc_id(peer)

@rpc("any_peer", "call_remote", "reliable")
func revived() -> void:
	Game.player.revive()

## A guest's pack is kept in the host's save, so rejoining gives it back.
@rpc("any_peer", "call_remote", "reliable")
func guest_save(data: Dictionary) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if hosting and names.has(peer) and welcomed.has(peer):
		Game.main.guests[names[peer]] = data
