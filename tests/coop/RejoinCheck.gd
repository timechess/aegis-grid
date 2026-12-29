extends "res://tests/coop/LocalPeers.gd"

# Two real LAN peers. First drop only the captain's outbound data, so only
# the answerer can detect silence. Then interrupt both transports mid-revive.
const Party := preload("res://src/coop/Party.gd")
const Room := Party.Room
const P := Room.Share.P

class Link extends "res://src/coop/Radio.gd":
	var muted: WebRTCPeerConnection

	func send(k: int, packet: PackedByteArray, picture := false) -> bool:
		if muted and links.has(k) and links[k].pc==muted: return true
		return super.send(k,packet,picture)

var captain := Party.new()
var peer := Party.new()
var link := Link.new()
var started := 0
var at := 0
var step := 0
var old_seq := 0
var old_turn := 0
var old_remaining := 0
var old_hp := 0
var observed_pause := false
var done := false

func _initialize() -> void:
	Engine.max_fps = 120
	started = Time.get_ticks_msec()
	captain.radio = link
	local_peer(link)
	local_peer(peer.radio)
	captain.open("North")
	peer.open("South","127.0.0.1:%d"%link.port)

func finish(problem := "") -> void:
	if done: return
	done = true
	captain.close()
	peer.close()
	if problem.is_empty():
		print("PASS one-way repair, original share turn, sealed reconnect, frozen revive, single respawn")
		quit()
	else:
		printerr("Rejoin failure ",step," ",problem)
		quit(1)

func together(stage: String) -> bool:
	for party: Party in [captain,peer]:
		if not party.joined() or party.paused or party.room.s.stage!=stage or party.room.s.order!=[1,2]: return false
	return peer.room.s.rev==captain.room.s.rev

func _process(_delta: float) -> bool:
	if done: return false
	at = Time.get_ticks_msec()
	for party: Party in [captain,peer]:
		party.pump(at)
		select_strategy(party)
		if party.problem!="":
			finish(party.problem)
			return false
	if at-started>35000:
		finish("timeout")
		return false
	var room := captain.room
	match step:
		0:
			if together("lobby") and captain.ready_links() and peer.ready_links():
				captain.action("ready",[true])
				peer.action("ready",[true])
				step += 1
		1:
			if room.ready() and captain.action("start"): step += 1
		2:
			if together("dock"):
				# Advance past the first fourteen flights, not the handshake.
				room.s.wave = 14
				room._port()
				room.due -= Room.Rules.APPROACH_MS
				room._commit()
				captain._broadcast(true)
				step += 1
		3:
			if together("dock") and peer.room.s.wave==15:
				captain.action("ready",[true])
				peer.action("ready",[true])
				step += 1
		4:
			if together("share"):
				captain.action("share_offer",[{P.REPAIR:[3,62]}])
				peer.action("share_offer",[{P.REPAIR:[2,121]}])
				step += 1
		5:
			if together("share") and room.s.draft.offers.size()==2:
				old_seq = room.s.seq
				old_turn = room.current_pick()
				link.muted = link.links[2].pc
				step += 1
		6:
			if peer.paused: observed_pause = true
			if observed_pause and together("share") and link.links[2].pc!=link.muted:
				if peer.room.s.seq!=old_seq or peer.room.current_pick()!=old_turn or peer.room.s.draft.offers.size()!=2:
					finish("lost pick state")
				else: step += 1
		7:
			if together("share") and room.current_pick() and peer.pending.is_empty():
				var actor := captain if room.current_pick()==1 else peer
				if not actor.action("share",[P.REPAIR]): finish("pick")
			elif together("boss"):
				if room.s.core.support!={P.REPAIR:[3,121]} or room.s.crew!=2:
					finish("lost shared ranks")
				else:
					peer.action("combat",[[],true,0,0,{}])
					step += 1
		8:
			if together("boss") and room.revive_left(2)>0:
				old_remaining = room.revive_left(2)
				old_hp = room.s.core.hp
				old_seq = room.s.seq
				peer.radio.socket.close()
				link.links[2].pc.close()
				step += 1
		9:
			if captain.paused and peer.paused: step += 1
		10:
			if together("boss") and link.connected(2) and peer.radio.connected(1):
				if absi(room.revive_left(2)-old_remaining)>900 or room.s.seq!=old_seq or room.s.core.hp!=old_hp:
					finish("reconnect spent battle time or relaunched")
				elif peer.self_id!=2 or peer.room.s.core.support!={P.REPAIR:[3,121]}:
					finish("seat or protocol changed")
				else:
					room.due -= room.revive_left(2)-100
					step += 1
		11:
			if together("boss") and peer.room.playing(2):
				if peer.room.s.pilots[2].get("returns",0)!=1 or peer.room.s.seq!=old_seq: finish("duplicate return")
				else: finish()
	return false
