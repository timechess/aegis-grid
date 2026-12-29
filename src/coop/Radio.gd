extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")

# Every member keeps a direct pair of channels to the other room members.
# Only the captain commits state. No new ICE negotiation is needed at handoff.
const Routes := preload("Routes.gd")
const Beacon := preload("Beacon.gd")
const OPEN := WebRTCDataChannel.STATE_OPEN
const AUTO_PORT := 0
const FIRST_USER_PORT := 1024
const SIGNAL_MS := 18000
const RETRY_MS := 5000
const Wire := preload("Wire.gd")
const MAX_EVENT := Wire.MAX_EVENT
const MAX_VIEW := Wire.MAX_VIEW
var service: Beacon
var protocol := Routes.PROTOCOL
var socket: WebSocketPeer
var links := {}
var names := {}
var id := 0
var captain := 0
var label := ""
var token := ""
var nonce := ""
var creating := false
var address := ""
var invite := ""
var port := 0
var candidates := PackedStringArray()
var ice := []
var error := ""
var until := 0
var announced := false
var retry_at := 0
var retry_listen_at := 0
var retired := {}
var released := {}
var locked := false
var events: Array[Array] = []
var frames := {}
var promoted := false
var moving := {}

static func addresses() -> PackedStringArray:
	var local := PackedStringArray()
	var virtual := PackedStringArray()
	var link_local := PackedStringArray()
	var others := PackedStringArray()
	for net in IP.get_local_interfaces():
		var title := (str(net.name)+" "+str(net.friendly)).to_lower()
		var adapter := false
		for tag: String in ["virtual","docker","vmnet","veth","vethernet","vbox","hyper-v","vpn","wsl","tun","tailscale"]:
			if tag in title: adapter = true
		for ip: String in net.addresses:
			if not usable_address(ip) or ip.begins_with("127."): continue
			if ip.begins_with("169.254."):
				if ip not in link_local: link_local.append(ip)
				continue
			if ip in local or ip in others or ip in virtual: continue
			var lan := ip.begins_with("10.") or ip.begins_with("192.168.") or (ip.begins_with("172.") and ip.get_slice(".",1).to_int() in range(16,32))
			if adapter: virtual.append(ip)
			elif lan: local.append(ip)
			else: others.append(ip)
	local.append_array(others)
	local.append_array(virtual)
	if local.is_empty(): local.append_array(link_local)
	if local.is_empty(): local.append("127.0.0.1")
	return local

static func valid_host(ip: String) -> bool:
	if ip.count(".")!=3 or not ip.is_valid_ip_address() or ":" in ip: return false
	for field in ip.split("."):
		if str(field.to_int())!=field: return false
	var first := ip.get_slice(".",0).to_int()
	return first>0 and first<224

# A disconnected Windows adapter can still have a tentative 169.254 address.
# A local bind tells it apart from a working link-local LAN without sending data.
static func usable_address(ip: String) -> bool:
	if not valid_host(ip): return false
	if not ip.begins_with("169.254."): return true
	var peer := PacketPeerUDP.new()
	var usable := peer.bind(0,ip)==OK
	peer.close()
	return usable

static func parse_port(field: String) -> int:
	var value := field.strip_edges()
	if value.is_empty() or value.length()>5 or not value.is_valid_int() or value[0] in ["+","-"]: return 0
	var number := value.to_int()
	return number if number>=FIRST_USER_PORT and number<=65535 else 0

static func online_url() -> String:
	var cfg := ConfigFile.new()
	var url := OS.get_environment("AEGIS_SIGNAL_URL").strip_edges()
	if url.is_empty() and cfg.load("user://squad.cfg")==OK:
		url = str(cfg.get_value("network","signal","")).strip_edges()
	if url.begins_with("wss://") or url.begins_with("ws://127.0.0.1:") or url.begins_with("ws://localhost:"): return url
	return ""

func _load_ice() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://squad.cfg")!=OK: return
	var stun := str(cfg.get_value("network","stun",""))
	if stun.begins_with("stun:"): ice.append({"urls":[stun]})
	var turn := str(cfg.get_value("network","turn",""))
	if turn.begins_with("turn:") or turn.begins_with("turns:"):
		ice.append({"urls":[turn],"username":str(cfg.get_value("network","username","")),
			"credential":str(cfg.get_value("network","credential",""))})

static func lan_url(endpoint: String) -> String:
	var parts := endpoint.split(":")
	if parts.size()!=2 or not valid_host(parts[0]): return ""
	var target := parse_port(parts[1])
	return "ws://%s:%d"%[parts[0],target] if target else ""

func _listen(requested: int,migrating := false) -> bool:
	service = Beacon.new()
	if service.listen(requested,protocol,Routes.CAPACITY,token,"0.0.0.0")!=OK:
		# The outgoing captain may still hold this port on a shared PC.
		if not migrating or service.listen(AUTO_PORT,protocol,Routes.CAPACITY,token,"0.0.0.0")!=OK:
			service = null
			if not locked: error = "listen"
			return false
	port = service.server.get_local_port()
	candidates = addresses()
	invite = "%s:%d"%[candidates[0],port]
	address = "ws://127.0.0.1:%d"%port
	return true

func relocate(order: Array, now: int) -> void:
	if lan_url(invite).is_empty(): return # Independent short-code service.
	# The mesh survives a LAN handoff. Retire just the old signal socket
	# and wait for the new captain to send a separate ticket to each seat.
	for k: int in order:
		if links.has(k): links[k].offline = false
	if socket:
		socket.close()
		socket = null
	address = ""
	retry_at = 0
	retry_listen_at = 0
	until = 0 if locked else now+SIGNAL_MS
	if id!=captain or (locked and order.size()<2): return
	var former := invite.get_slice(":",0)
	var old_port := parse_port(invite.get_slice(":",1))
	token = Crypto.new().generate_random_bytes(6).hex_encode().to_upper()
	if not _listen(old_port,true):
		# A busy listener must not terminate an otherwise live flight.
		if locked: retry_listen_at = now+RETRY_MS
		return
	var subnet := former.get_slice(".",0)+"."+former.get_slice(".",1)+"."
	for i in candidates.size():
		if candidates[i].begins_with(subnet):
			invite = "%s:%d"%[candidates[i],port]
			break
	moving = service.adopt(id,order,now,locked)
	nonce = moving[id]
	_connect(now)

func follow(endpoint: String, key: String, now: int) -> void:
	if not promoted or captain==id or not address.is_empty() or nonce==key or lan_url(endpoint).is_empty(): return
	if key.length()!=32 or not key.is_valid_hex_number(false): return
	invite = endpoint
	token = ""
	nonce = key
	address = lan_url(endpoint)
	_connect(now)

func open(callsign: String, endpoint: String, online: bool, now: int, listen_port := AUTO_PORT) -> void:
	if OS.has_feature("web") or not ClassDB.class_exists("WebRTCPeerConnectionExtension"):
		error = "unsupported"
		return
	nonce = Crypto.new().generate_random_bytes(16).hex_encode()
	label = callsign.strip_edges().left(12)
	if label.is_empty(): label = Lex.line("default_pilot",Lex.english)
	creating = endpoint.is_empty()
	if creating:
		token = Crypto.new().generate_random_bytes(6).hex_encode().to_upper()
		if online:
			address = online_url()
			invite = "AG9-"+token
		elif listen_port!=AUTO_PORT and (listen_port<FIRST_USER_PORT or listen_port>65535):
			error = "invalid"
			return
		elif not _listen(listen_port): return
	else:
		invite = endpoint.strip_edges()
		address = lan_url(invite)
		if address.is_empty():
			# Only the standalone relay harness uses private rendezvous.
			if not invite.begins_with("AG9-") or invite.length()!=16 or not invite.substr(4).is_valid_hex_number(false):
				error = "invalid"
				return
			token = invite.substr(4)
			online = true
			address = online_url()
	if address.is_empty():
		error = "setup"
		return
	if online: _load_ice()
	_connect(now)

func _connect(now: int) -> void:
	socket = WebSocketPeer.new()
	socket.heartbeat_interval = 5.0
	announced = false
	if locked: until = now+Beacon.HANDSHAKE_MS
	elif not until: until = now+SIGNAL_MS
	# Keep the normal greeting on reconnect. A LAN-only route makes
	# a missing reservation fail closed on a listener that reuses a port.
	var path := Beacon.RESUME_PATH if id and token.is_empty() else ""
	if socket.connect_to_url(address+path)!=OK:
		_disconnected(now,"network")

func _disconnected(now: int,reason: String) -> void:
	socket = null
	if locked: until = 0
	# An adopted seat is reserved until its first welcome. A later
	# disconnect from an open lobby releases it and must be reported.
	if locked or (promoted and until and reason=="network"):
		retry_at = now+RETRY_MS
	elif not error:
		error = reason

func _signal(msg: Array) -> void:
	if socket and socket.get_ready_state()==WebSocketPeer.STATE_OPEN: socket.send_text(JSON.stringify(msg))

func seal() -> void:
	locked = true
	_signal(["lock"])

func _new_peer(k: int, name_: String, now: int, retry := false) -> void:
	if k==id or k<1 or k>Routes.CAPACITY: return
	# A lobby retry must fit inside the original join deadline.
	var since: int = links[k].since if retry and not locked else now
	names[k] = name_.left(12)
	if links.has(k):
		_drop(k)
	var pc := WebRTCPeerConnection.new()
	if pc.initialize({"iceServers":ice})!=OK:
		error = "unsupported"
		return
	pc.session_description_created.connect(_description.bind(k))
	pc.ice_candidate_created.connect(_candidate.bind(k))
	var control := pc.create_data_channel("events",{"negotiated":true,"id":1,"ordered":true})
	var view := pc.create_data_channel("view",{"negotiated":true,"id":2,"ordered":false,"maxRetransmits":0})
	if not control or not view:
		pc.close()
		error = "unsupported"
		return
	links[k] = {"pc":pc,"control":control,"view":view,"pending":[],"described":false,
		"since":since,"heard":now,"open":false,"offline":false,"retried":retry}
	if id<k and pc.create_offer()!=OK: error = "network"

func _description(kind: String, sdp: String, k: int) -> void:
	if not links.has(k): return
	if links[k].pc.set_local_description(kind,sdp)==OK: _signal(["signal",k,[kind,sdp]])

func _candidate(mid: String, index: int, line: String, k: int) -> void:
	if links.has(k): _signal(["signal",k,["ice",mid,index,line]])

func repair(k: int, now: int) -> void:
	if not links.has(k) or not socket or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN: return
	if not locked and (id>=k or links[k].open or links[k].retried): return
	if now-links[k].heard<RETRY_MS or now-links[k].since<RETRY_MS: return
	# On a one-way outage the offerer may still hear our heartbeats.
	# Ask it to rebuild the pair over signaling. Only it can send an offer.
	if id>k:
		if now<links[k].get("ask_after",0): return
		links[k]["ask_after"] = now+RETRY_MS
		_signal(["signal",k,["repair",id]])
		return
	_restart(k,now)

func _restart(k: int, now: int) -> void:
	_signal(["signal",k,["retry",id]])
	_new_peer(k,names[k],now,true)

func _receive_ice(k: int, msg: Array, now: int) -> void:
	if not links.has(k) or msg.size()<2: return
	if msg[0]=="repair":
		if locked and id<k and not retired.has(k) and now-links[k].since>=RETRY_MS:
			_restart(k,now)
		return
	if msg[0]=="retry" and k<id and now-links[k].since>=RETRY_MS/2:
		if locked or not links[k].retried: _new_peer(k,names[k],now,true)
		return
	var l: Dictionary = links[k]
	var pc: WebRTCPeerConnection = l.pc
	if msg[0]=="ice":
		if msg.size()!=4 or not msg[1] is String or not msg[2] is float or not msg[3] is String or l.pending.size()>=96: return
		l.pending.append(msg)
	elif msg[0] in ["offer","answer"] and msg[1] is String and not l.described:
		if pc.set_remote_description(msg[0],msg[1])!=OK: return
		l.described = true
	if l.described:
		for a: Array in l.pending: pc.add_ice_candidate(a[1],int(a[2]),a[3])
		l.pending.clear()

func _peer_joined(k: int, callsign: String, now: int) -> void:
	# A pilot can join before or after our own welcome. Reuse the mesh
	# only for a surviving seat, never for a new occupant of the same id.
	if locked and (links.has(k) or retired.has(k)): return
	if promoted and links.has(k) and not retired.has(k) and not links[k].offline: return
	retired.erase(k)
	_new_peer(k,callsign,now)

func _read(msg: Array, now: int) -> void:
	if msg.is_empty(): return
	match msg[0]:
		"welcome":
			if msg.size()!=4 or not msg[1] is float or not msg[2] is float or not msg[3] is Dictionary: return
			if id and id!=int(msg[1]): return
			until = 0
			id = int(msg[1])
			if not locked: captain = int(msg[2])
			for key: String in msg[3]: _peer_joined(int(key),str(msg[3][key]),now)
		"peer":
			if msg.size()!=3 or not msg[1] is float or not msg[2] is String: return
			_peer_joined(int(msg[1]),msg[2],now)
		"signal":
			if msg.size()==3 and msg[1] is float and msg[2] is Array: _receive_ice(int(msg[1]),msg[2],now)
		"error":
			if msg.size()==2 and not locked: error = str(msg[1])
		"offline":
			if msg.size()!=2 or not msg[1] is float: return
			var k := int(msg[1])
			if not locked and id==captain:
				# A lobby listener frees the number immediately. A new peer
				# can take it in this very poll, before Party sees the change.
				released[k] = true
				_drop(k)
				return
			# A lobby move closes the old WebSockets before all peers have
			# processed their handoff. Never tear down a live data path here.
			if links.has(k): links[k].offline = true
			if retired.has(k) or (not locked and not connected(k)): _drop(k)

func _drop(k: int) -> void:
	if not links.has(k): return
	var l: Dictionary = links[k]
	links.erase(k)
	l.pc.close()

func connected(k: int) -> bool:
	return links.has(k) and links[k].open

func all_connected() -> bool:
	if not locked and until: return false
	for k: int in links:
		if not connected(k): return false
	return true

# Do not build a spectator frame when every receiver is still draining
# the previous one. The reliable input channel has its own queue.
func writable(k: int, picture := false) -> WebRTCDataChannel:
	if not connected(k): return null
	var link: Dictionary = links[k]
	# A native channel can report OPEN for one poll after its peer has
	# disconnected. Let the existing retry queue handle that interval.
	if link.pc.get_connection_state()!=WebRTCPeerConnection.STATE_CONNECTED: return null
	var channel: WebRTCDataChannel = link.view if picture else link.control
	if channel.get_ready_state()!=OPEN: return null
	if picture and channel.get_buffered_amount()>MAX_VIEW: return null
	return channel

func send(k: int, packet: PackedByteArray, picture := false) -> bool:
	if packet.is_empty() or packet.size()>(MAX_VIEW if picture else MAX_EVENT): return false
	var channel := writable(k,picture)
	return channel!=null and channel.put_packet(packet)==OK

func _poll_peer(k: int, now: int) -> void:
	var l: Dictionary = links[k]
	var pc: WebRTCPeerConnection = l.pc
	pc.poll()
	var ctrl: WebRTCDataChannel = l.control
	var view: WebRTCDataChannel = l.view
	l.open = pc.get_connection_state()==WebRTCPeerConnection.STATE_CONNECTED and ctrl.get_ready_state()==OPEN and view.get_ready_state()==OPEN
	if not l.open:
		if retired.has(k) or (not locked and l.offline):
			_drop(k)
			return
		if not locked and now-l.since>SIGNAL_MS:
			_drop(k)
			if k==captain: error = "timeout"
		elif not locked and now-l.since>=RETRY_MS:
			repair(k,now)
		return
	for i in mini(128,ctrl.get_available_packet_count()):
		var event := ctrl.get_packet()
		if event.is_empty() or event.size()>MAX_EVENT: continue
		l.heard = now
		events.append([k,event])
	for i in mini(16,view.get_available_packet_count()):
		var data := view.get_packet()
		if data.is_empty() or data.size()>MAX_VIEW: continue
		# A low render rate may deliver several anchors in one poll. Keep a
		# bounded list so the viewer can still recover intermediate controls.
		if not frames.has(k): frames[k] = []
		var samples: Array = frames[k]
		if samples.size()>=8: samples.pop_front()
		samples.append(data)

func poll(now: int) -> void:
	if error!="": return
	if service: service.poll(now)
	if not socket and retry_at>0 and now>=retry_at:
		retry_at = 0
		_connect(now)
	if socket:
		socket.poll()
		if socket.get_ready_state()==WebSocketPeer.STATE_OPEN:
			if not announced:
				announced = true
				_signal(["hello",protocol,token,creating and id==0,label,nonce])
			for i in mini(64,socket.get_available_packet_count()):
				var msg: Variant = JSON.parse_string(socket.get_packet().get_string_from_utf8())
				if msg is Array: _read(msg,now)
		elif socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
			var reason := socket.get_close_reason()
			if socket.get_close_code()!=1008 or reason not in ["closed","invalid","in_use","version","missing"]:
				reason = "network"
			_disconnected(now,reason)
	if until and now>=until and not error:
		# A half-open signaling connection must not consume the whole grace
		# period. Leave working WebRTC channels alone during the retry.
		if not locked: error = "timeout"
		elif socket:
			socket.close()
			_disconnected(now,"network")
	for k: int in links.keys(): _poll_peer(k,now)

func stop_signaling() -> void:
	address = ""
	until = 0
	retry_at = 0
	retry_listen_at = 0
	moving.clear()
	if socket:
		_signal(["bye"])
		socket.poll()
		socket.close()
		socket = null
	if service:
		service.stop()
		service = null

func close() -> void:
	stop_signaling()
	for k: int in links.keys(): _drop(k)
	events.clear()
	frames.clear()
