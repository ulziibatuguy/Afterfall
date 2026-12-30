class_name MqttLink
extends RefCounted
## Just enough MQTT 3.1.1 for the online relay: connect, subscribe, publish and
## keep the line alive, over TCP or TLS. Call poll() every frame.

enum {DIALING, SECURING, GREETING, UP, DOWN}

const KEEPALIVE := 120      # seconds: a phone may sleep the game while its owner sends the code
const PING_MS := 15000
const SILENCE_MS := 45000
const BIGGEST := 2 * 1024 * 1024

var state := DOWN
var messages: Array = []    # [topic, payload]

var _tcp: StreamPeerTCP
var _tls: StreamPeerTLS
var _stream: StreamPeer
var _host := ""
var _secure := true
var _options: TLSOptions
var _rx := PackedByteArray()
var _tx := PackedByteArray()
var _topics: Array = []
var _will_topic := ""
var _will := PackedByteArray()
var _next_id := 0
var _ping_at := 0
var _heard := 0

## Dial a broker. It is ready once `state` reads UP (connected and subscribed).
func open(host: String, port: int, secure: bool, options: TLSOptions, topics: Array, will_topic: String, will: PackedByteArray) -> bool:
	_host = host
	_secure = secure
	_options = options
	_topics = topics
	_will_topic = will_topic
	_will = will
	_tcp = StreamPeerTCP.new()
	if _tcp.connect_to_host(host, port) != OK:
		state = DOWN
		return false
	state = DIALING
	return true

## Bytes still waiting to leave the device.
func backlog() -> int:
	return _tx.size()

func publish(topic: String, payload: PackedByteArray, reliable: bool) -> void:
	if state != UP:
		return
	var body := _string(topic)
	if reliable:
		body.append_array(_id())
	body.append_array(payload)
	_packet(0x32 if reliable else 0x30, body)

func close() -> void:
	if state == UP:
		# leaving unread data behind would reset the line and could lose the goodbye
		for i in 64:
			if _tls:
				_tls.poll()
			if _stream.get_available_bytes() <= 0:
				break
			_read()
		messages.clear()
		_packet(0xE0, PackedByteArray())  # a polite goodbye, so no last will is sent
		_flush()
	if _tls:
		_tls.disconnect_from_stream()
	if _tcp:
		_tcp.disconnect_from_host()
	state = DOWN

func poll() -> void:
	if state == DOWN:
		return
	_tcp.poll()
	var line := _tcp.get_status()
	if line == StreamPeerTCP.STATUS_CONNECTING:
		return
	if line != StreamPeerTCP.STATUS_CONNECTED:
		state = DOWN
		return
	if state == DIALING:
		if _secure:
			_tls = StreamPeerTLS.new()
			if _tls.connect_to_stream(_tcp, _host, _options) != OK:
				state = DOWN
				return
			state = SECURING
		else:
			_stream = _tcp
			_greet()
	if _secure:
		_tls.poll()
		var tls := _tls.get_status()
		if tls == StreamPeerTLS.STATUS_HANDSHAKING:
			return
		if tls != StreamPeerTLS.STATUS_CONNECTED:
			state = DOWN
			return
		if state == SECURING:
			_stream = _tls
			_greet()
	_read()
	if state == DOWN:
		return
	var now := Time.get_ticks_msec()
	if state == UP:
		if now - _ping_at > PING_MS:
			_ping_at = now
			_packet(0xC0, PackedByteArray())
		if now - _heard > SILENCE_MS:
			state = DOWN
			return
	_flush()

# ------------------------------------------------------------------ inside

func _greet() -> void:
	state = GREETING
	_heard = Time.get_ticks_msec()
	var body := _string("MQTT")
	body.append(4)                              # protocol level
	body.append(0x02 | (0x04 if _will_topic != "" else 0))  # clean session, last will
	body.append(KEEPALIVE >> 8)
	body.append(KEEPALIVE & 255)
	body.append_array(_string("af" + Crypto.new().generate_random_bytes(10).hex_encode()))
	if _will_topic != "":
		body.append_array(_string(_will_topic))
		body.append(_will.size() >> 8)
		body.append(_will.size() & 255)
		body.append_array(_will)
	_packet(0x10, body)

func _flush() -> void:
	if _tx.is_empty() or _stream == null:
		return
	var sent := _stream.put_partial_data(_tx)
	if sent[0] != OK:
		state = DOWN
		return
	_tx = _tx.slice(sent[1])

func _read() -> void:
	var waiting := _stream.get_available_bytes()
	while waiting > 0:
		var got := _stream.get_partial_data(mini(waiting, 65536))
		if got[0] != OK or got[1].is_empty():
			break
		_rx.append_array(got[1])
		_heard = Time.get_ticks_msec()
		waiting = _stream.get_available_bytes()
	var at := 0
	while state != DOWN and _rx.size() - at >= 2:
		var length := 0
		var shift := 0
		var head := 1
		var complete := false
		while at + head < _rx.size() and head <= 4:
			var b := _rx[at + head]
			length |= (b & 127) << shift
			shift += 7
			head += 1
			if b < 128:
				complete = true
				break
		if length > BIGGEST or (not complete and head > 4):
			state = DOWN
			return
		if not complete or _rx.size() - at < head + length:
			break
		_handle(_rx[at], _rx.slice(at + head, at + head + length))
		at += head + length
	if at > 0:
		_rx = _rx.slice(at)

func _handle(first: int, body: PackedByteArray) -> void:
	match first >> 4:
		2:  # CONNACK
			if body.size() < 2 or body[1] != 0:
				state = DOWN
				return
			var ask := _id()
			for topic in _topics:
				ask.append_array(_string(topic))
				ask.append(1)
			_packet(0x82, ask)
		9:  # SUBACK
			if body.slice(2).has(0x80):
				state = DOWN
			else:
				state = UP
				_ping_at = Time.get_ticks_msec()
		3:  # PUBLISH
			if body.size() < 2:
				return
			var length := (body[0] << 8) | body[1]
			var at := 2 + length
			if (first >> 1) & 3 > 0:
				_packet(0x40, body.slice(at, at + 2))  # got it
				at += 2
			if at <= body.size():
				messages.append([body.slice(2, 2 + length).get_string_from_utf8(), body.slice(at)])

func _id() -> PackedByteArray:
	_next_id = _next_id % 65535 + 1
	return PackedByteArray([_next_id >> 8, _next_id & 255])

func _string(t: String) -> PackedByteArray:
	var text := t.to_utf8_buffer()
	var out := PackedByteArray([text.size() >> 8, text.size() & 255])
	out.append_array(text)
	return out

func _packet(first: int, body: PackedByteArray) -> void:
	_tx.append(first)
	var length := body.size()
	while true:
		var b := length & 127
		length >>= 7
		_tx.append(b | (128 if length > 0 else 0))
		if length == 0:
			break
	_tx.append_array(body)
