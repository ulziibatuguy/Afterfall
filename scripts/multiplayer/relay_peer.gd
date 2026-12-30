class_name RelayPeer
extends MultiplayerPeerExtension
## Co-op between friends who are far apart. Both sides dial out to a free public
## MQTT broker, which passes their messages along, so no router setup is needed.
## To Godot it looks like any other multiplayer peer: host is 1, guests talk
## only to the host. Everything sent is scrambled with a key made from the room
## code. These brokers are meant for testing: they can be slow or go away.

signal ready_for_friends            # host: the room code now works
signal host_failed(reason: String)

const BROKERS := [["broker.emqx.io", 8883], ["broker.hivemq.com", 8883], ["test.mosquitto.org", 8886]]
const LETTERS := "ABC"              # the first letter of a code says which broker
const ALPHABET := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"  # nothing that looks like anything else
const LENGTH := 7

enum {JOIN = 1, WELCOME, RELIABLE, LOOSE, BYE, PING, FULL}

const DIAL_MS := 9000
const ANSWER_MS := 10000
const PING_MS := 3000
const LOST_MS := 30000

var code := ""
var fail_reason := ""
var online := false                 # the line to the broker is up

var _hosting := false
var _link: MqttLink
var _status := CONNECTION_DISCONNECTED
var _id := 0
var _max_guests := 3
var _peers := {}                    # id -> {heard, in_r, in_u, out_r, out_u}
var _queue := {}                    # id -> [reliable bytes, loose bytes] waiting to be sent
var _incoming: Array = []           # [sender, mode, bytes]
var _target := 0
var _mode := TRANSFER_MODE_RELIABLE
var _channel := 0
var _refusing := false
var _root := ""
var _key := PackedByteArray()
var _sign := PackedByteArray()
var _crypto := Crypto.new()
var _brokers: Array = []            # [host, port, secure, options]
var _broker := 0
var _announced := false
var _dialled := 0
var _retry_at := 0
var _asked_at := 0
var _online_since := 0
var _pinged := 0
var _polled := 0

## A room code from what someone typed, or "" if it is not one.
static func read_code(text: String) -> String:
	var t := text.to_upper().replace(" ", "").replace("-", "")
	if t.length() != LENGTH or not t[0] in LETTERS:
		return ""
	for i in range(1, LENGTH):
		if not t[i] in ALPHABET:
			return ""
	return t

static func pretty(room: String) -> String:
	return room.left(3) + "-" + room.substr(3)

func _init() -> void:
	for b in BROKERS:
		_brokers.append([b[0], b[1], true, null])
	# tests and people with their own broker: -- --relay=host:port[,host:port] [--relay-ca=file]
	# (put tls:// in front of a broker that wants encryption)
	var own := ""
	var ca := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relay="):
			own = a.trim_prefix("--relay=")
		elif a.begins_with("--relay-ca="):
			ca = a.trim_prefix("--relay-ca=")
	if own != "":
		var options: TLSOptions = null
		if ca != "":
			var cert := X509Certificate.new()
			if cert.load(ca) == OK:
				options = TLSOptions.client(cert)
		_brokers = []
		for one in own.split(","):
			var parts := one.trim_prefix("tls://").split(":")
			_brokers.append([parts[0], int(parts[1]), one.begins_with("tls://"), options])

func start_host(max_guests: int) -> void:
	_hosting = true
	_id = 1
	_max_guests = max_guests
	_status = CONNECTION_CONNECTED  # the host is its own server; the line comes up behind it
	_new_room()

func start_client(room: String) -> void:
	_hosting = false
	_id = generate_unique_id()
	_status = CONNECTION_CONNECTING
	code = room
	_broker = LETTERS.find(room[0])
	if _broker >= _brokers.size():
		_broker = 0
	_derive()
	_dial()

func guest_count() -> int:
	return _peers.size() if _hosting else 0

# ------------------------------------------------------------------ the line

func _new_room() -> void:
	var random := _crypto.generate_random_bytes(LENGTH - 1)
	code = LETTERS[_broker]
	for b in random:
		code += ALPHABET[b % ALPHABET.length()]
	_derive()
	_dial()

## Topic and keys from the code. The repeats make guessing codes slow.
func _derive() -> void:
	var m := ("afterfall:" + code).sha256_buffer()
	for i in 20000:
		m = m.hex_encode().sha256_buffer()
	var master := m.hex_encode()
	_root = "af3/" + ("topic:" + master).sha256_text().left(24)
	_key = ("key:" + master).sha256_buffer()
	_sign = ("sign:" + master).sha256_buffer()

func _dial() -> void:
	if _link:
		_link.close()
	online = false
	_retry_at = 0
	_dialled = Time.get_ticks_msec()
	var b: Array = _brokers[_broker]
	var topics: Array = [_root + "/h"] if _hosting else [_root + "/c/%d" % _id, _root + "/all"]
	_link = MqttLink.new()
	_link.open(b[0], b[1], b[2], b[3], topics, _root + ("/all" if _hosting else "/h"), _seal(BYE, 0, PackedByteArray()))

func _line_lost() -> void:
	var was := online
	online = false
	if _hosting:
		if _announced:
			# keep the same code and try again shortly
			_link.close()
			_link = null
			_retry_at = Time.get_ticks_msec() + 3000
		elif _broker + 1 < _brokers.size():
			_broker += 1
			_new_room()
		else:
			_fail("Could not reach the internet. Check your connection and try again.")
	elif was and _status == CONNECTION_CONNECTED:
		_fail("The connection to the host was lost.")
	else:
		_fail("Could not reach the internet. Check your connection and try again.")

func _fail(reason: String) -> void:
	fail_reason = reason
	if _link:
		_link.close()
		_link = null
	_peers.clear()
	_queue.clear()
	_incoming.clear()
	online = false
	if _hosting:
		host_failed.emit(reason)
	else:
		_status = CONNECTION_DISCONNECTED

# ------------------------------------------------------------------ packing

func _seal(type: int, seq: int, body: PackedByteArray) -> PackedByteArray:
	var plain := PackedByteArray()
	plain.resize(9)
	plain.encode_u8(0, type)
	plain.encode_u32(1, _id)
	plain.encode_u32(5, seq)
	plain.append_array(body)
	var pad := 16 - plain.size() % 16
	for i in pad:
		plain.append(pad)
	var iv := _crypto.generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, _key, iv)
	var out := iv.duplicate()
	out.append_array(aes.update(plain))
	aes.finish()
	out.append_array(_crypto.hmac_digest(HashingContext.HASH_SHA256, _sign, out).slice(0, 16))
	return out

## [type, sender, seq, body], or [] for anything not sealed with this room's key.
func _unseal(data: PackedByteArray) -> Array:
	if data.size() < 48 or data.size() % 16 != 0:
		return []
	var signed := data.slice(0, data.size() - 16)
	var tag := _crypto.hmac_digest(HashingContext.HASH_SHA256, _sign, signed).slice(0, 16)
	if not _crypto.constant_time_compare(tag, data.slice(data.size() - 16)):
		return []
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, _key, signed.slice(0, 16))
	var plain := aes.update(signed.slice(16))
	aes.finish()
	var pad := plain[plain.size() - 1]
	if pad < 1 or pad > 16 or plain.size() - pad < 9:
		return []
	return [plain.decode_u8(0), plain.decode_u32(1), plain.decode_u32(5), plain.slice(9, plain.size() - pad)]

func _topic_of(peer: int) -> String:
	return _root + ("/c/%d" % peer if _hosting else "/h")

func _tell(peer: int, type: int, seq := 0, body := PackedByteArray(), reliable := true) -> void:
	if _link:
		_link.publish(_topic_of(peer), _seal(type, seq, body), reliable)

func _send_queued() -> void:
	for peer in _queue.keys():
		if not _peers.has(peer):
			_queue.erase(peer)
			continue
		var p: Dictionary = _peers[peer]
		var q: Array = _queue[peer]
		if not online:
			q[1] = PackedByteArray()  # stale positions are not worth keeping
			continue
		if not q[0].is_empty():
			p["out_r"] += 1
			_tell(peer, RELIABLE, p["out_r"], q[0], true)
		if not q[1].is_empty():
			p["out_u"] += 1
			_tell(peer, LOOSE, p["out_u"], q[1], false)
		_queue.erase(peer)

func _meet(peer: int) -> void:
	_peers[peer] = {"heard": Time.get_ticks_msec(), "in_r": 0, "in_u": 0, "out_r": 0, "out_u": 0}

func _drop(peer: int, tell_godot := true) -> void:
	if not _peers.has(peer):
		return
	if not _hosting:
		_fail("The connection to the host was lost.")
		return
	_peers.erase(peer)
	_queue.erase(peer)
	_incoming = _incoming.filter(func(m): return m[0] != peer)
	if tell_godot:
		peer_disconnected.emit(peer)

func _receive(data: PackedByteArray) -> void:
	var m := _unseal(data)
	if m.is_empty():
		return
	var type: int = m[0]
	var from: int = m[1]
	if from == _id or (not _hosting and from != 1):
		return
	if _hosting and type == JOIN and from > 1:
		if _peers.has(from):
			_tell(from, WELCOME)
		elif _refusing or _peers.size() >= _max_guests:
			_tell(from, FULL)
		else:
			_meet(from)
			_tell(from, WELCOME)
			peer_connected.emit(from)
		return
	if not _hosting and _status == CONNECTION_CONNECTING:
		if type == WELCOME:
			_meet(1)
			_status = CONNECTION_CONNECTED
			peer_connected.emit(1)
		elif type == FULL:
			_fail("That game is full.")
		return
	if not _peers.has(from):
		return
	var p: Dictionary = _peers[from]
	p["heard"] = Time.get_ticks_msec()
	match type:
		BYE:
			if _hosting:
				_drop(from)
			else:
				_fail("The host left the session.")
		RELIABLE:
			if m[2] <= p["in_r"]:
				return
			if m[2] != p["in_r"] + 1:
				_drop(from)  # something was lost on the way: the game cannot carry on in step
				return
			p["in_r"] = m[2]
			_unpack(from, TRANSFER_MODE_RELIABLE, m[3])
		LOOSE:
			if m[2] <= p["in_u"]:
				return
			p["in_u"] = m[2]
			_unpack(from, TRANSFER_MODE_UNRELIABLE_ORDERED, m[3])

func _unpack(from: int, mode: int, body: PackedByteArray) -> void:
	var at := 0
	while at + 4 <= body.size():
		var length := body.decode_u32(at)
		at += 4
		if length > body.size() - at:
			return
		_incoming.append([from, mode, body.slice(at, at + length)])
		at += length

# ------------------------------------------------------------------ Godot's side

func _poll() -> void:
	var now := Time.get_ticks_msec()
	if now - _polled > 4000:
		# the game was asleep (another app was in front): do not count that against anyone
		for p in _peers.values():
			p["heard"] = now
		_dialled = now
		_online_since = now
	_polled = now
	if _link == null:
		if _hosting and _retry_at > 0 and now >= _retry_at:
			_dial()
		return
	_send_queued()
	_link.poll()
	if _link.state == MqttLink.UP and not online:
		online = true
		_online_since = now
		_asked_at = 0
		if _hosting and not _announced:
			_announced = true
			ready_for_friends.emit()
	for m in _link.messages:
		_receive(m[1])
		if _link == null:
			return
	_link.messages.clear()
	if _link.state == MqttLink.DOWN or (not online and now - _dialled > DIAL_MS):
		_line_lost()
		return
	if not online:
		return
	if not _hosting and _status == CONNECTION_CONNECTING:
		if now - _online_since > ANSWER_MS:
			_fail("No game found with that code. Is the host's game open?")
		elif now - _asked_at > 1500:
			_asked_at = now
			_tell(1, JOIN)
		return
	if now - _pinged > PING_MS:
		_pinged = now
		for peer in _peers:
			_tell(peer, PING, 0, PackedByteArray(), false)
	for peer in _peers.keys():
		if _peers.has(peer) and now - _peers[peer]["heard"] > LOST_MS:
			_drop(peer)

func _close() -> void:
	if _link:
		_send_queued()
		for peer in _peers:
			_tell(peer, BYE)
		_link.close()
		_link = null
	_peers.clear()
	_queue.clear()
	_incoming.clear()
	online = false
	_retry_at = 0
	_status = CONNECTION_DISCONNECTED

func _disconnect_peer(peer: int, force: bool) -> void:
	if _peers.has(peer):
		_send_queued()
		_tell(peer, BYE)
		_drop(peer, not force)

func _put_packet_script(buffer: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	var reliable := _mode == TRANSFER_MODE_RELIABLE
	if not reliable and _link and _link.backlog() > 32768:
		return OK  # a slow line: skip this update rather than fall further behind
	for peer in _peers:
		if (_target > 0 and peer != _target) or (_target < 0 and peer == -_target):
			continue
		if not _queue.has(peer):
			_queue[peer] = [PackedByteArray(), PackedByteArray()]
		var box: int = 0 if reliable else 1
		var bytes: PackedByteArray = _queue[peer][box]
		var at := bytes.size()
		bytes.resize(at + 4)
		bytes.encode_u32(at, buffer.size())
		bytes.append_array(buffer)
		_queue[peer][box] = bytes
	return OK

func _get_packet_script() -> PackedByteArray:
	return PackedByteArray() if _incoming.is_empty() else _incoming.pop_front()[2]

func _get_available_packet_count() -> int:
	return _incoming.size()

func _get_packet_peer() -> int:
	return 0 if _incoming.is_empty() else _incoming[0][0]

func _get_packet_mode() -> MultiplayerPeer.TransferMode:
	return TRANSFER_MODE_RELIABLE if _incoming.is_empty() else _incoming[0][1]

func _get_packet_channel() -> int:
	return 0

func _get_max_packet_size() -> int:
	return 1 << 20

func _get_connection_status() -> MultiplayerPeer.ConnectionStatus:
	return _status

func _get_unique_id() -> int:
	return _id

func _is_server() -> bool:
	return _hosting

func _is_server_relay_supported() -> bool:
	return true

func _set_target_peer(peer: int) -> void:
	_target = peer

func _set_transfer_mode(mode: MultiplayerPeer.TransferMode) -> void:
	_mode = mode

func _get_transfer_mode() -> MultiplayerPeer.TransferMode:
	return _mode

func _set_transfer_channel(channel: int) -> void:
	_channel = channel

func _get_transfer_channel() -> int:
	return _channel

func _set_refuse_new_connections(refuse: bool) -> void:
	_refusing = refuse

func _is_refusing_new_connections() -> bool:
	return _refusing
