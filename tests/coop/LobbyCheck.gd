extends "res://tests/coop/LocalPeers.gd"

# A LAN invite embeds the listener's address. When the captain leaves in
# the lobby, the next captain must be able to admit a replacement pilot.
const Party := preload("res://src/coop/Party.gd")
var a := Party.new()
var b := Party.new()
var c := Party.new()
var voter := Party.new()
var replacement := Party.new()
var late := Party.new()
var stale := Party.Radio.new()
var interrupted := false
var observed_vote := false
var stage := 0
var start := 0
var code := ""
var wave_seq := 0
var term := 0
var left := 0

func _initialize() -> void:
	for member: Party in [a,b,c,voter,replacement]: local_peer(member.radio)
	start = Time.get_ticks_msec()
	a.open("A")
	a.radio.invite = "127.0.0.1:%d"%a.radio.port
	code = a.radio.invite
	b.open("B",code)

func finish(ok: bool) -> void:
	if ok: print("PASS LAN lobby migration, new occupant vote, sealed rejoin, repaired WebRTC, launch and departure")
	else:
		printerr("Lobby failure at ",stage)
		for p: Party in [a,b,c,voter,replacement]:
			print(p.radio.label," ",p.self_id," ",p.problem," ",p.room.s.get("order",[])," links ",p.radio.links.keys()," ready ",p.ready_links())
	for p: Party in [a,b,c,voter,replacement]: p.close()
	late.close()
	stale.close()
	quit(0 if ok else 1)

func survivors(at: String) -> bool:
	for p: Party in [c,replacement]:
		if not p.joined() or p.room.s.stage!=at or p.room.s.order!=[3,1] or p.room.s.host!=3 or p.room.s.term!=term: return false
	return true

func _process(_dt: float) -> bool:
	var now := Time.get_ticks_msec()
	for p: Party in [a,b,c,replacement]:
		if not p.radio.label.is_empty(): p.pump(now)
		select_strategy(p)
		if p.problem!="" or now-start>18000:
			finish(false)
			return false
	match stage:
		0:
			if b.joined():
				c.open("C",code)
				stage += 1
		1:
			if c.ready_links() and b.ready_links() and a.room.s.order.size()==3:
				a.leave()
				stage += 1
		2:
			# Drop the new socket before the first greeting. The old mesh
			# is healthy but can't make this seat ready on its own.
			if not interrupted and c.radio.promoted and c.radio.socket and not c.radio.announced:
				interrupted = true
				c.radio.socket.close()
			if c.radio.retry_at:
				if c.ready_links():
					finish(false)
					return false
				c.radio.retry_at = now
			if a.closed and b.captain() and b.ready_links() and c.ready_links() and b.radio.invite!=code and b.radio.invite==c.radio.invite:
				# A previous voyage at the same endpoint must never take a new seat.
				stale.id = 1
				stale.open("Former",b.radio.invite,false,now)
				stage += 1
		3:
			if voter.radio.label.is_empty():
				stale.poll(now)
				if not stale.error: return false
				if stale.error!="missing" or not interrupted:
					finish(false)
					return false
				stale.close()
				voter.open("Voter",b.radio.invite)
			if replacement.radio.label.is_empty():
				voter.pump(now)
				if not voter.problem:
					if voter.ready_links() and not voter.serial: voter.action("ready",[true])
					if not observed_vote and b.room.s.pilots.has(1) and b.room.s.pilots[1].ready:
						observed_vote = true
						voter.radio.socket.close()
				elif not observed_vote:
					finish(false)
					return false
				# Stay on the error screen with the old WebRTC channels open.
				elif not b.radio.service.rooms[b.radio.token].peers.has(1):
					replacement.open("D",b.radio.invite)
				return false
			if replacement.ready_links() and b.ready_links() and c.ready_links() and b.room.s.order==[2,3,1]:
				var seat: Dictionary = b.room.s.pilots[1]
				if voter.self_id!=1 or seat.name!="D" or seat.ready or seat.ack!=0:
					finish(false)
					return false
				for p: Party in [b,c,replacement]: p.action("ready",[true])
				stage += 1
		4:
			if b.room.ready() and b.action("start"): stage += 1
		5:
			if c.room.s.stage=="dock" and replacement.room.s.stage=="dock":
				if c.room.s.host!=2 or replacement.self_id!=1 or b.room.s.pilots[1].name!="D":
					finish(false)
					return false
				term = b.room.s.term+1
				wave_seq = b.room.s.seq
				b.leave()
				start = now
				stage += 1
		6:
			if b.closed and survivors("dock") and c.radio.service and c.radio.moving.is_empty():
				var room: Dictionary = c.radio.service.rooms.get(c.radio.token,{})
				if not room.get("locked",false) or room.peers.size()!=2 or replacement.radio.invite!=c.radio.invite:
					finish(false)
					return false
				late.open("Late",c.radio.invite)
				stage += 1
		7:
			late.pump(now)
			if late.problem!="":
				if late.problem!="closed":
					finish(false)
					return false
				late.close()
				replacement.radio.socket.close()
				start = now
				stage += 1
		8:
			var socket := replacement.radio.socket
			if socket and socket.get_ready_state()==WebSocketPeer.STATE_OPEN and c.radio.service.rooms[c.radio.token].peers.has(1):
				left = c.room.remaining()
				replacement.radio.links[3].pc.close()
				start = now
				stage += 1
		9:
			if c.paused and replacement.paused: stage += 1
		10:
			if not c.paused and not replacement.paused and c.radio.connected(1) and replacement.radio.connected(3):
				if not survivors("dock") or c.room.s.seq!=wave_seq or absi(c.room.remaining()-left)>500:
					finish(false)
					return false
				c.action("ready",[true])
				replacement.action("ready",[true])
				stage += 1
		11:
			if survivors("battle") and replacement.pending.is_empty():
				if c.room.s.seq!=wave_seq+1:
					finish(false)
					return false
				for id: int in c.room.s.order: c.room.s.pilots[id].life = 1
				c.room._resolve("breach")
				stage += 1
		12:
			if survivors("end"):
				if c.radio.service or replacement.radio.socket or replacement.radio.retry_at or not c.radio.connected(1):
					finish(false)
					return false
				c.leave()
				stage += 1
		13:
			if c.closed and replacement.captain():
				finish(replacement.radio.address.is_empty() and not replacement.radio.retry_at)
	return false
