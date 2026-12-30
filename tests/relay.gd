extends SceneTree
## The online link on its own: two or more RelayPeers through a real MQTT broker.
## Run with tests/relay.sh, which starts mosquitto with a test certificate.

var failures := 0
var passed := 0
var peers: Array = []       # every peer being polled
var broker := 0             # mosquitto's process id
var config := ""

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("  PASS  ", label)
	else:
		failures += 1
		print("  FAIL  ", label)

func wait_for(condition: Callable, seconds := 15.0) -> bool:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		for p in peers:
			p.poll()
		if condition.call():
			return true
		await process_frame
	return condition.call()

func start_broker() -> void:
	broker = OS.create_process("/usr/sbin/mosquitto", ["-c", config])

func make() -> RelayPeer:
	var p := RelayPeer.new()
	peers.append(p)
	return p

## Read everything that has arrived at a peer as [sender, bytes].
func drain(p: RelayPeer) -> Array:
	var out := []
	while p.get_available_packet_count() > 0:
		var from := p.get_packet_peer()
		out.append([from, p.get_packet()])
	return out

func send(p: RelayPeer, to: int, bytes: PackedByteArray, mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE) -> void:
	p.transfer_mode = mode
	p.set_target_peer(to)
	p.put_packet(bytes)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	config = args[args.find("--config") + 1]
	start_broker()
	await wait_for(func(): return false, 1.0)

	print("[relay]")
	var host := make()
	var joined := []
	var left := []
	host.peer_connected.connect(func(id): joined.append(id))
	host.peer_disconnected.connect(func(id): left.append(id))
	host.start_host(1)
	check(await wait_for(func(): return host.online, 30.0), "the host gets on the line over TLS")
	check(host.code[0] == "B", "when the first broker is down it moves to the next (code %s)" % RelayPeer.pretty(host.code))

	var sealed := host._seal(3, 1, "secret".to_utf8_buffer())
	check(host._unseal(sealed)[3].get_string_from_utf8() == "secret" and not "secret" in sealed.hex_encode().hex_decode().get_string_from_ascii(), "messages are scrambled")
	var bent := sealed.duplicate()
	bent[20] ^= 1
	check(host._unseal(bent).is_empty() and host._unseal(PackedByteArray([1, 2, 3])).is_empty(), "anything altered or foreign is ignored")

	var guest := make()
	var met := []
	guest.peer_connected.connect(func(id): met.append(id))
	guest.start_client(host.code)
	check(await wait_for(func(): return guest.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED), "a guest joins with the code")
	var gid := guest.get_unique_id()
	check(met == [1] and joined == [gid], "both sides hear about each other")

	var big := Crypto.new().generate_random_bytes(300000)
	send(host, gid, big)
	for i in 20:
		send(host, gid, PackedByteArray([i]))
	var got := []
	await wait_for(func():
		got.append_array(drain(guest))
		return got.size() >= 21)
	check(got.size() == 21 and got[0][1] == big and got[0][0] == 1, "a 300 KB world arrives whole")
	check(got.slice(1).map(func(m): return m[1][0]) == range(20), "messages keep their order")
	send(guest, 1, PackedByteArray([7, 7]))
	send(guest, 1, PackedByteArray([8]), MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)
	got = []
	await wait_for(func():
		got.append_array(drain(host))
		return got.size() >= 2)
	check(got.size() == 2 and got[0] == [gid, PackedByteArray([7, 7])] and got[1] == [gid, PackedByteArray([8])], "the guest's messages reach the host, both kinds")

	var third := make()
	third.start_client(host.code)
	check(await wait_for(func(): return third.fail_reason == "That game is full.") and third.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED, "a full game says so")
	peers.erase(third)

	guest.close()
	check(await wait_for(func(): return left == [gid]), "a guest who leaves is noticed at once")
	peers.erase(guest)

	var lost := make()
	lost.start_client(host.code.left(6) + ("2" if host.code[6] != "2" else "3"))
	check(await wait_for(func(): return "No game found" in lost.fail_reason, 30.0), "a wrong code finds no game")
	peers.erase(lost)

	# the broker restarts: the host comes back under the same code
	var room := host.code
	OS.kill(broker)
	check(await wait_for(func(): return not host.online), "the host notices the line dropped")
	start_broker()
	check(await wait_for(func(): return host.online, 30.0) and host.code == room, "and reconnects with the same code")
	var again := make()
	again.start_client(room)
	check(await wait_for(func(): return again.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED), "friends can still join with it")

	# a guest that vanishes without a word (phone off) is dropped after a while
	left.clear()
	var ghost := again.get_unique_id()
	peers.erase(again)
	var began := Time.get_ticks_msec()
	check(await wait_for(func(): return left == [ghost], 45.0), "a silent guest is dropped (after %d s)" % ((Time.get_ticks_msec() - began) / 1000))
	again.close()

	var last := make()
	last.start_client(room)
	await wait_for(func(): return last.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	host.close()
	check(await wait_for(func(): return last.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED) and last.fail_reason == "The host left the session.", "guests are told when the host leaves")
	peers.clear()

	OS.kill(broker)
	await wait_for(func(): return false, 0.5)
	var alone := make()
	var why := []
	alone.host_failed.connect(func(r): why.append(r))
	alone.start_host(3)
	check(await wait_for(func(): return not why.is_empty(), 30.0) and "internet" in why[0], "with no broker reachable it says to check the connection")

	print("\n%d passed, %d failed" % [passed, failures])
	quit(failures)
