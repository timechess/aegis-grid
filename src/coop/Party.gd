extends RefCounted

const Room := preload("Room.gd")
const Brief := preload("FittingBrief.gd")
const Wire := preload("Wire.gd")
const Radio := preload("Radio.gd")
const HEARTBEAT := 650
const INPUT_RETRY := 100
const MAX_PENDING := 96
const LOST := 4000
const GRACE := 30000
const EMOTE_COUNT := 18
const EMOTE_MS := 2950
const EMOTE_GAP := 520
var room := Room.new()
var radio := Radio.new()
var self_id := 0
var sent := 0
var unsent: Array[int] = []
var retry_state_at := 0
var last_state := -HEARTBEAT
var batch_rev := -1
var batch_hp := 0
var publish_at := 0
var next_volley := 0
var serial := 0
var last_beat := 0
var paused := 0
var missing := 0
var rejoin_left := 0
var viewers := {}
var dock_viewers := {}
var dock_inbox := []
var dock_sent := {}
var fittings := {}
var fittings_sent := {}
var emotes := {}
var watching := 0
var last_watch := -1
var pending := {}
var _frozen_inputs: Array[Array] = []
var retry_input_at := 0
var first_unsent := 0
var closing := 0
var _redirected_exit := false
var closed := false
var now := 0
var handshake := 0
var problem := ""
var automatic := false

func open(label: String, invite := "", online := false, listen_port := Radio.AUTO_PORT,auto_flight := false) -> void:
	automatic = auto_flight
	radio.protocol = Room.Rules.AUTO_PROTOCOL if automatic else Room.Rules.PROTOCOL
	now = Time.get_ticks_msec()
	handshake = now+Radio.SIGNAL_MS
	radio.open(label,invite,online,now,listen_port)
	problem = radio.error

func joined() -> bool:
	return not room.s.is_empty() and room.s.pilots.has(self_id)

func captain() -> bool:
	return joined() and room.s.host==self_id

func _send(id: int, event: Array) -> bool:
	var packet := Wire.pack(event)
	return not packet.is_empty() and radio.send(id,packet)

# Regular hits share one clock across the room. Send just ahead of a
# publication boundary so several lanes normally fit in one update. Damage
# remains in Sector until action() succeeds, including while reconnecting.
func volley_due(damage: int, at: int) -> bool:
	if damage<=0: return false
	if room.s.stage!="boss" or room.remaining()<=Room.DAMAGE_MS or damage>=room.shell_left(): return true
	if not next_volley:
		next_volley = now+posmod(room.remaining()-Room.SEND_LEAD_MS,Room.DAMAGE_MS)
	return at>=next_volley

func _apply(id: int, seq: int, n: int, kind: String, data: Array) -> bool:
	var previous: int = room.s.core.get("hp",0)
	var phase: int = room.s.core.get("phase",0)
	var only_hits: bool = room.s.rev==sent or room.s.rev==batch_rev
	if not room.apply(id,seq,n,kind,data): return false
	# A guard kill, death, phase break, departure or result is always sent
	# immediately, including any hits that were waiting for this batch.
	if only_hits and room.remaining()>Room.DAMAGE_MS and kind=="combat" and room.s.stage=="boss" and data[0].is_empty() and not data[1] and data[4].is_empty() and phase==room.s.core.phase:
		if batch_rev!=room.s.rev-1:
			publish_at = now+room.remaining()%Room.DAMAGE_MS
			batch_hp = previous
		batch_rev = room.s.rev
	return true

func holding_damage() -> bool:
	return batch_rev==room.s.rev and now<publish_at and not paused and not closing

# Local arbitration can happen several times in one window. Do not show
# those intermediate totals on the captain's own HUD or spectator strip.
func published_hp() -> int:
	return batch_hp if holding_damage() else room.s.core.hp

func _clear_pause() -> void:
	paused = 0
	missing = 0
	rejoin_left = 0
	if not _frozen_inputs.is_empty(): _apply_frozen()

# A brief outage can end before a guest receives the freeze notification.
# Keep its in-flight commands in arrival order so a later cumulative ACK
# cannot skip a kill. Each seat has the same bound as its sending queue.
func _defer_input(id: int, msg: Array) -> void:
	if not room.s.pilots.has(id) or msg[3]!=room.s.seq or msg[4]<=room.s.pilots[id].ack: return
	var count := 0
	for item: Array in _frozen_inputs:
		if item[0]!=id: continue
		if item[1][4]==msg[4]: return
		count += 1
	if count<MAX_PENDING: _frozen_inputs.append([id,msg])

func _leave_seat(id: int) -> void:
	if not _frozen_inputs.is_empty():
		# A relay pilot can have killed the owner's last bounty ship
		# before the withdrawal removes it, even on captain handoff.
		var relay_target: bool = room.s.stage=="relay" and room.count(id)>0
		_apply_frozen(room.s.pilot if relay_target else id)
	room.leave(id)

func _apply_frozen(through_pilot := 0) -> void:
	# Commit through the last command from the affected pilot. Skipping
	# earlier volleys from other seats would give the wrong pilot a shell break.
	var through := _frozen_inputs.size()
	if through_pilot:
		while through>0 and _frozen_inputs[through-1][0]!=through_pilot:
			through -= 1
		if not through: return
	for i in through:
		var item := _frozen_inputs[i]
		var id: int = item[0]
		var msg: Array = item[1]
		if msg[2]==room.s.term: _apply(id,msg[3],msg[4],msg[5],msg[6])
	_frozen_inputs = _frozen_inputs.slice(through)

func _broadcast(force := false) -> void:
	if room.s.is_empty() or (not force and sent==room.s.rev): return
	if not force and holding_damage(): return
	# A withdrawal can end a frozen room, including during captain handoff.
	if room.s.stage=="end":
		_clear_pause()
		# Keep the existing data channels for the result and leave acks.
		radio.stop_signaling()
	# A fresh snapshot supersedes any older failed write. A slow peer
	# must not make everyone else receive the same snapshot every frame.
	unsent.clear()
	for k: int in room.s.order:
		if k!=self_id: unsent.append(k)
	sent = room.s.rev
	last_state = now
	batch_rev = -1
	_deliver()

func _deliver() -> void:
	if unsent.is_empty(): return
	retry_state_at = now+INPUT_RETRY
	# A departing captain has already removed their own seat. Only the
	# departing guest sends "leave"; the captain sends the new term.
	var guest := closing and joined()
	# Do not let leave overtake the final relay or boss update. After a
	# handoff the first redirect can also arrive before the new term.
	if guest and (retry_input_at or _redirected_exit):
		_resend(0 if _redirected_exit else first_unsent)
		if retry_input_at: return
	var packet := Wire.pack(["leave"] if guest else ["state",room.s,room.remaining(),missing,rejoin_left])
	if packet.is_empty(): return
	for k: int in unsent.duplicate():
		# On simultaneous exits this message can arrive before the
		# preceding handoff on a different channel. Wait for its receipt.
		if radio.send(k,packet) and not _redirected_exit: unsent.erase(k)

func ready_links() -> bool:
	return joined() and radio.moving.is_empty() and radio.all_connected() and radio.links.size()+1==room.s.pilots.size()

func action(kind: String, data: Array = []) -> bool:
	if not joined() or paused or closing: return false
	var s := room.s
	if kind=="ready" and room.port_locked(): return false
	if s.stage=="lobby" and kind in ["start","ready"] and not ready_links(): return false
	serial += 1
	if captain():
		if not _apply(self_id,s.seq,serial,kind,data): return false
		if kind=="start": radio.seal()
		_broadcast()
		return true
	if pending.size()>=MAX_PENDING: return false
	var event := ["input",s.id,s.term,s.seq,serial,kind,data.duplicate(true)]
	var packet := Wire.pack(event)
	if packet.is_empty(): return false
	pending[serial] = event
	# WebRTC orders accepted writes only. A later serial must not overtake
	# a rejected write because the captain acknowledges cumulatively.
	if not retry_input_at and not radio.send(s.host,packet):
		_retry_from(serial)
	return true

func _retry_from(n: int) -> void:
	first_unsent = n
	retry_input_at = now+INPUT_RETRY if n else 0

# A local queue stall only affects the tail. After a reconnect or handoff
# replay every unacknowledged command against the new captain's snapshot.
func _resend(first := 0) -> void:
	_retry_from(0)
	for n: int in pending.keys():
		if n<first: continue
		var msg: Array = pending[n]
		if n<=room.s.pilots[self_id].ack or msg[3]!=room.s.seq:
			pending.erase(n)
			continue
		msg[2] = room.s.term
		if captain():
			room.apply(self_id,msg[3],n,msg[5],msg[6])
			pending.erase(n)
		elif not _send(room.s.host,msg):
			_retry_from(n)
			break

func _change_captain() -> void:
	radio.captain = room.s.host
	radio.promoted = true
	if not closing and room.s.stage!="end": radio.relocate(room.s.order,now)

func _state(k: int, msg: Array) -> void:
	if msg.size()!=5 or not msg[1] is Dictionary or not msg[2] is int or not msg[3] is int or not msg[4] is int: return
	var next: Dictionary = msg[1]
	var recovery: bool = msg[0]=="recovery"
	if recovery and (not paused or closing or not joined() or missing!=room.s.host or not _silent(missing)): return
	if not Room.readable(next,self_id) or next.get("auto",false)!=automatic: return
	var handoff := false
	if room.s.is_empty():
		if k!=radio.captain or k!=next.host or next.stage!="lobby": return
	else:
		if next.id!=room.s.id or next.rev<room.s.rev or next.seq<room.s.seq: return
		if recovery:
			# A peer can relay a newer publication from this same captain.
			# It cannot transfer authority, unfreeze play or reset the timer.
			if k==self_id or k==missing or not room.s.pilots.has(k) or not next.pilots.has(k): return
			if next.rev==room.s.rev or next.term!=room.s.term or next.host!=missing: return
		else:
			if k!=room.s.host: return
			handoff = next.term==room.s.term+1 and not next.pilots.has(k)
			if not handoff and (next.term!=room.s.term or next.host!=k): return
	var was_paused := paused!=0
	if not room.s.is_empty():
		for member: int in room.s.order:
			if member not in next.order:
				if next.stage!="lobby" or member==k: radio.retired[member] = true
				_forget_seat(member)
	var left := clampi(msg[2],0,Room.LONGEST_MS)
	# A delayed heartbeat cannot reopen a closed shop. Pausing the room
	# moves the deadline, but does not roll the last second back.
	if (recovery or room.port_locked()) and next.seq==room.s.seq: left = mini(left,room.remaining())
	room.restore(next,left,now)
	if room.s.stage!="lobby": radio.locked = true
	if room.s.stage=="end": radio.stop_signaling()
	if next.stage=="end" or (not recovery and not msg[3]):
		_clear_pause()
	elif not recovery:
		missing = msg[3]
		rejoin_left = msg[4]
		paused = now
	if handoff:
		_send(k,["handoff",next.term])
		_change_captain()
		if closing:
			_redirected_exit = true
			if captain() and not pending.is_empty(): _resend()
			_depart()
			return
	if pending.is_empty(): return
	for n: int in pending.keys():
		if n<=next.pilots[self_id].ack or pending[n][3]!=next.seq: pending.erase(n)
	if pending.is_empty(): _retry_from(0)
	elif not paused and (handoff or was_paused): _resend()

# Reactions travel directly between seats. They never take a command
# number, advance a stage, or get replayed with a captain's snapshot.
func _emote(id: int, frame: int) -> bool:
	if not joined() or closing or closed or problem!="" or not room.s.pilots.has(id): return false
	if frame<0 or frame>=EMOTE_COUNT: return false
	# A late packet can arrive just ahead of the next allowed send.
	var gap := EMOTE_GAP if id==self_id else EMOTE_GAP/2
	if emotes.has(id) and now-emotes[id].at<gap: return false
	emotes[id] = {"frame":frame,"at":now}
	return true

func emote(frame: int) -> bool:
	if not _emote(self_id,frame): return false
	var packet := Wire.pack(["emote",room.s.id,frame])
	for k: int in room.s.order:
		if k!=self_id: radio.send(k,packet)
	return true

func _message(k: int, msg: Array) -> void:
	if msg.is_empty(): return
	match msg[0]:
		"emote":
			if msg.size()==3 and k!=self_id and msg[1] is String and msg[2] is int and joined() and msg[1]==room.s.id:
				_emote(k,msg[2])
		"watch":
			if msg.size()==3 and msg[1] is int and msg[2] is int:
				viewers[k] = msg[1]
				if msg[1]==self_id and msg[2]>=0 and joined() and room.s.stage=="dock" and msg[2]==room.s.seq and room.s.pilots.has(k) and room.s.pilots[k].life==0:
					if not dock_viewers.has(k) or dock_viewers[k].seq!=msg[2]:
						dock_viewers[k] = {"seq":msg[2],"quotes":false}
						dock_sent.erase(k)
				else:
					dock_viewers.erase(k)
					dock_sent.erase(k)
		"watch_market":
			# A capability is never a subscription. Older viewers accept
			# exactly the original number of fields in a dock snapshot.
			if msg.size()==2 and msg[1] is int and dock_viewers.has(k) and dock_viewers[k].seq==msg[1]:
				dock_viewers[k].quotes = true
		"fittings":
			if not joined() or room.s.stage!="dock" or not room.s.pilots.has(k) or k==self_id: return
			if msg.size()!=4 or not msg[1] is String or msg[1]!=room.s.id or not msg[2] is int or msg[2]!=room.s.seq: return
			if Brief.valid(msg[3]): fittings[k] = [msg[2],msg[3]]
		"dock_view":
			if not joined() or room.s.stage!="dock" or watching!=k or room.s.pilots[self_id].life!=0: return
			if not room.s.pilots.has(k) or room.s.pilots[k].life<=0: return
			if msg.size()==3 and msg[1] is int and msg[1]==room.s.seq and msg[2] is Array and dock_inbox.size()<8:
				dock_inbox.append([k,msg[2]])
		"state","recovery": _state(k,msg)
		"catch_up":
			# A final result still travels over the existing data channels.
			if not joined() or captain() or k==self_id or k==room.s.host or not room.s.pilots.has(k): return
			if msg.size()==4 and msg[1]==room.s.id and msg[2]==room.s.term and msg[3] is int and msg[3]<room.s.rev:
				_send(k,["recovery",room.s,room.remaining(),0,0])
		"relocate":
			if joined() and k==room.s.host and room.s.stage!="end" and msg.size()==4 and msg[1]==room.s.term and msg[2] is String and msg[3] is String:
				radio.follow(msg[2],msg[3],now)
		"input":
			if not captain() or msg.size()!=7: return
			if msg[1]!=room.s.id or msg[2]!=room.s.term or not msg[3] is int or not msg[4] is int or not msg[5] is String or not msg[6] is Array: return
			if msg[5]=="start": return
			if paused: _defer_input(k,msg)
			else: _apply(k,msg[3],msg[4],msg[5],msg[6])
		"leave":
			if captain() and room.s.pilots.has(k):
				radio.retired[k] = true
				_forget_seat(k)
				_leave_seat(k)
				_send(k,["bye"])
		"bye":
			if closing and joined() and k==room.s.host: close()
		"handoff":
			if not closing or joined() or msg.size()!=2 or msg[1]!=room.s.term: return
			if _redirected_exit: unsent.erase(k)
			if unsent.is_empty() and (_redirected_exit or k==room.s.host): closing = mini(closing,now+120)

func _transfer_invites() -> void:
	if radio.retry_listen_at and now>=radio.retry_listen_at: radio.relocate(room.s.order,now)
	if not radio.moving.is_empty() and radio.service.rooms.has(radio.token):
		var lobby: Dictionary = radio.service.rooms[radio.token]
		for k: int in radio.moving.keys():
			if k not in room.s.order:
				lobby.resumes.erase(radio.moving[k])
				radio.moving.erase(k)
			elif lobby.peers.has(k): radio.moving.erase(k)
			elif k!=self_id and now-last_beat>=HEARTBEAT:
				_send(k,["relocate",room.s.term,radio.invite,radio.moving[k]])

func _lobby() -> void:
	if not captain():
		if not radio.links.has(room.s.host): problem = "closed"
		# Roster and signaling can arrive in either order. Keep a channel
		# across handoff until both agree that its owner has left.
		for k: int in radio.links.keys():
			if radio.links[k].offline and not room.s.pilots.has(k): radio._drop(k)
		return
	for k: int in room.s.order.duplicate():
		if k==self_id or (radio.links.has(k) and not radio.released.has(k)): continue
		room.leave(k)
		_forget_seat(k)
	radio.released.clear()
	for k: int in radio.links:
		if room.s.pilots.has(k) or radio.retired.has(k) or not radio.connected(k): continue
		room.add(k,radio.names[k])

func _silent(k: int) -> bool:
	return k!=self_id and (not radio.connected(k) or now-radio.links[k].heard>LOST)

func _connection() -> void:
	var s := room.s
	var lost := 0
	for k: int in s.order:
		if _silent(k): radio.repair(k,now)
	if captain():
		for k: int in s.order:
			if _silent(k):
				lost = k
				break
	elif _silent(s.host): lost = s.host
	else: return # The captain's snapshot alone can lift a remote freeze.
	if not lost:
		if paused:
			_clear_pause()
			# A guest promoted during the freeze is now responsible for
			# acknowledging their own inputs before publishing the thaw.
			if not pending.is_empty(): _resend()
			_broadcast(true)
		return
	if paused==0 or missing!=lost:
		paused = now
		missing = lost
	rejoin_left = maxi(0,paused+GRACE-now)
	# A captain can disconnect halfway through a broadcast. Before electing
	# a replacement, recover the last acknowledged choices, deaths or result.
	if lost==s.host and (paused==now or now-last_beat>=HEARTBEAT):
		for k: int in s.order:
			if k!=self_id and k!=lost and not _silent(k):
				_send(k,["catch_up",s.id,s.term,s.rev])
	if rejoin_left==0:
		# Full mesh is already live between survivors. Seat order breaks ties.
		var was_captain: bool = lost==s.host
		radio.retired[lost] = true
		radio._drop(lost)
		_forget_seat(lost)
		_leave_seat(lost)
		_clear_pause()
		if was_captain: _change_captain()
		_resend()

func _forget_seat(id: int) -> void:
	emotes.erase(id)
	viewers.erase(id)
	dock_viewers.erase(id)
	dock_sent.erase(id)
	fittings.erase(id)
	fittings_sent.erase(id)

func fitting_of(id: int) -> Array:
	if not joined() or room.s.stage!="dock" or not room.s.pilots.has(id): return []
	if not fittings.has(id) or fittings[id][0]!=room.s.seq: return []
	return fittings[id][1]

# Spectator market subscriptions remain restricted to eliminated pilots.
# A changed fitting is sent at the transaction boundary. A slow heartbeat
# also catches clients which joined the dock a few frames later.
func publish_fittings(run: Brief.Run) -> void:
	if not joined() or room.s.stage!="dock" or paused or not run: return
	if room.s.pilots[self_id].life>0 and run.wave!=room.s.wave: return
	var event := ["fittings",room.s.id,room.s.seq,Brief.capture(run)]
	for id: int in room.s.order:
		if id==self_id: continue
		var last: Array = fittings_sent.get(id,[])
		if last and last[0]==event and now-last[1]<2000: continue
		if _send(id,event): fittings_sent[id] = [event,now]

# Reliable, atomic shop results. Re-send after a subscription or reconnection.
func publish_dock(snapshot: Array, quotes: Array) -> void:
	var detailed := snapshot+[quotes]
	for id: int in dock_viewers:
		var viewer: Dictionary = dock_viewers[id]
		if viewer.seq!=room.s.seq or not room.s.pilots.has(id) or room.s.pilots[id].life!=0: continue
		var payload := detailed if viewer.quotes else snapshot
		if dock_sent.has(id) and dock_sent[id][0]==payload and now-dock_sent[id][1]<2000: continue
		if _send(id,["dock_view",room.s.seq,payload]): dock_sent[id] = [payload,now]

func _pulse() -> void:
	var heartbeat := now-last_beat>=HEARTBEAT
	if not heartbeat and watching==last_watch: return
	if heartbeat: last_beat = now
	last_watch = watching
	var epoch: int = room.s.seq if joined() and room.s.stage=="dock" else -1
	for k: int in radio.links:
		if radio.retired.has(k): continue
		_send(k,["watch",watching,epoch])
		if epoch>=0 and k==watching: _send(k,["watch_market",epoch])
	if heartbeat and captain() and not holding_damage() and now-last_state>=HEARTBEAT: _broadcast(true)

func pump(at: int) -> void:
	if closed or problem!="": return
	var elapsed := maxi(0,at-now)
	var frozen := paused!=0
	# Move the previous deadline before consuming packets. The frame that
	# reconnects or transfers the room is still part of the grace period.
	if frozen and room.due: room.due += elapsed
	now = at
	radio.poll(now)
	if radio.error!="" and not closing:
		problem = radio.error
		return
	if self_id==0 and radio.id:
		self_id = radio.id
		if radio.creating:
			room.create(Crypto.new().generate_random_bytes(8).hex_encode(),self_id,radio.label,randi(),automatic)
	room.now = now
	for item in radio.events:
		_message(item[0],Wire.unpack(item[1]))
		if closed: return
	radio.events.clear()
	if closing:
		if now>=closing: close()
		elif now>=retry_state_at: _deliver()
		return
	if not joined():
		if now>=handshake: problem = "timeout"
		return
	if room.s.stage=="lobby":
		_lobby()
	elif room.s.stage!="end":
		_connection()
		if not frozen and paused and room.due: room.due += elapsed
		if captain() and not paused: room.step(now)
	if retry_input_at and now>=retry_input_at and not paused: _resend(first_unsent)
	if emotes:
		for id: int in emotes.keys():
			if not room.s.pilots.has(id) or now-emotes[id].at>=EMOTE_MS: emotes.erase(id)
	if captain():
		if room.s.stage!="end": _transfer_invites()
		# Guests replay unacknowledged input when a freeze ends. Publish
		# its start even if the link recovers before the next heartbeat.
		_broadcast(not frozen and paused!=0)
		if not unsent.is_empty() and now>=retry_state_at and not holding_damage(): _deliver()
	_pulse()

func leave() -> void:
	if closing or closed: return
	_depart()

func _depart() -> void:
	if not joined() or room.s.order.size()<=1:
		close()
		return
	closing = now+1200
	if captain():
		_leave_seat(self_id)
		# The old listener may still report departures while we owe the
		# next captain a retry. Those seats are no longer ours to release.
		radio.captain = room.s.host
		radio._signal(["host",room.s.host])
		_broadcast(true)
	else:
		unsent.assign([room.s.host])
		_deliver()

func close() -> void:
	unsent.clear()
	pending.clear()
	_frozen_inputs.clear()
	_retry_from(0)
	emotes.clear()
	radio.close()
	closed = true
