extends "res://tests/fixtures/TestSuite.gd"

const Game := preload("res://src/app/Game.gd")
const Party := preload("res://src/coop/Party.gd")
const Room := Party.Room
const Rules := Room.Rules
const Run := preload("res://src/campaign/DockRun.gd")
const V := Rules.Voyage
const Share := Room.Share
const P := Share.P
const Effects := preload("res://src/ui/PactEffects.gd")

func act(r: Room,id: int,op: String,payload := []) -> bool:
	return r.apply(id,r.s.seq,r.s.pilots[id].ack+1,op,payload)

func port(n: int,seed_: int,level := V.HARD) -> Room:
	var r := Room.new()
	r.create("link",1,"North",seed_,seed_%2==0)
	for id in range(2,n+1): check(r.add(id,"Wing %d"%id),"join")
	if level!=V.HARD: check(act(r,1,"difficulty",[level]),"choose difficulty")
	for id: int in r.active(): check(act(r,id,"ready",[true]),"ready")
	check(act(r,1,"start"),"start")
	for _i in n:
		var id := r.strategy_turn()
		check(act(r,id,"strategy",[[0,1,7,10,12][id]]),"strategy")
	r.s.wave = 14
	r._port()
	r.step(r.now+Rules.APPROACH_MS)
	check(Room.readable(r.s,1) and r.s.stage=="dock","real final market")
	return r

func depart(r: Room) -> void:
	for id: int in r.active(): check(act(r,id,"ready",[true]),"depart")
	check(r.s.stage=="share" and Room.readable(r.s,1) and r.remaining()==15000,"first deadline")

func round_trip(r: Room) -> Room:
	var msg := Party.Wire.unpack(Party.Wire.pack(["state",r.s,r.remaining(),0,0]))
	var recovered := Room.new()
	recovered.restore(msg[1],msg[2],r.now+2345)
	check(Room.readable(recovered.s,r.s.host) and recovered.s==r.s,"share survives room wire")
	return recovered

func turns() -> void:
	var leads := {}
	for i in range(1,13):
		var test := port(4,i)
		depart(test)
		leads[test.current_pick()] = true
		check(test.s.draft.turns.size()==4 and test.active().all(func(id: int) -> bool: return test.s.draft.turns.count(id)==1),"unique order")
	check(leads.size()>1,"pilot order changes with seed")
	for reverse: bool in [false,true]:
		var r := port(4,37)
		depart(r)
		var ids: Array = r.s.draft.turns
		var a: int = ids[0]
		var b: int = ids[1]
		var c: int = ids[2]
		var d: int = ids[3]
		var x := [3,99] if reverse else [2,125]
		var y := [2,125] if reverse else [3,99]
		var bank := {P.VOLLEY:x}
		var epoch: int = r.s.seq
		check(not act(r,a,"share",[P.VOLLEY]),"need sealed offer")
		for bad: Variant in [{P.HEAT:[6,125]},{P.SOLO:[2,0]},{P.VOLLEY:[1,5]},{P.WAVE:[9,1]},
				{P.AIM:[2,1000]},{P.REPAIR:[2,-1]},{P.FUEL:[2.0,80]},{P.COOL:[2]},"invalid"]:
			check(not act(r,a,"share_offer",[bad]),"malformed or non-minor offer")
		check(act(r,a,"share_offer",[bank]),"register once")
		bank[P.AIM] = [2,80]
		check(not r.s.draft.offers[a].has(P.AIM) and not act(r,a,"share_offer",[bank]),"offer sealed")
		check(act(r,b,"share_offer",[{P.VOLLEY:y}]),"next sealed")
		check(act(r,c,"share_offer",[{P.VOLLEY:[2,40],P.WAVE:[3,18]}]),"mixed offer")
		check(act(r,d,"share_offer",[{P.VOLLEY:[3,125],P.WAVE:[2,18]}]),"no improvements")
		check(not act(r,b,"share",[P.VOLLEY]) and not act(r,a,"share",[P.AIM]),"only current seat and actual options")
		check(not act(r,a,"share",[Share.PASS]),"cannot skip a contribution")
		r.step(r.now+14999)
		check(act(r,a,"share",[P.VOLLEY]) and r.current_pick()==b and r.remaining()==15000,"new budget")
		check(not r.apply(b,epoch,999,"share",[P.VOLLEY]),"stale confirmation")
		r = round_trip(r)
		check(act(r,b,"share",[P.VOLLEY]) and Share.combined(r.s.draft)=={P.VOLLEY:[3,125]},"independent maxima")
		check(not act(r,c,"share",[P.VOLLEY]) and not act(r,c,"share",[Share.PASS]),"alternative available")
		check(act(r,c,"share",[P.WAVE]),"another protocol")
		check(not act(r,d,"share",[P.VOLLEY]) and act(r,d,"share",[Share.PASS]),"all covered")
		check(r.current_pick()==0 and r.remaining()==Room.REVEAL_MS,"shared result before takeoff")
		var bad_state := r.s.duplicate(true)
		bad_state.draft.turns[1] = a
		check(not Room.readable(bad_state,a),"no duplicate seats")
		bad_state = r.s.duplicate(true)
		bad_state.draft.picks[b] = P.AIM
		check(not Room.readable(bad_state,b),"unknown contribution")
		r = round_trip(r)
		r.step(r.due)
		check(r.s.stage=="boss" and r.s.draft.is_empty(),"draft discarded at departure")
		check(r.s.core.support=={P.VOLLEY:[3,125],P.WAVE:[3,18]},"merged battle effects")
		bad_state = r.s.duplicate(true)
		bad_state.core.support[P.HEAT] = [3,100]
		check(not Room.readable(bad_state,c),"reject core faction over wire")
		bad_state = r.s.duplicate(true)
		bad_state.lanes[a].boss_hit = 9.5
		check(not Room.readable(bad_state,c),"damage verified against roster")
		var hp: int = r.s.core.cap
		r.leave(a)
		check(r.s.core.support[P.VOLLEY]==[3,125] and r.s.core.cap==hp and Room.readable(r.s,b),"locked after launch")

func deadlines() -> void:
	var r := port(3,46)
	r.step(r.due)
	check(r.s.stage=="share" and r.remaining()==15000,"port timeout starts sharing")
	var a := r.current_pick()
	check(act(r,a,"share_offer",[{P.LUCK:[3,901],P.REPAIR:[2,38]}]),"registered on dock timeout")
	r.now = r.due
	check(not act(r,a,"share",[P.LUCK]),"deadline closed before clock pump")
	r.step(r.now)
	check(r.s.draft.picks[a]==P.REPAIR and r.remaining()==15000,"timeout prefers combat")
	var b := r.current_pick()
	check(act(r,b,"share_offer",[{}]) and act(r,b,"share",[Share.PASS]),"explicit empty skip")
	var c := r.current_pick()
	r.step(r.due)
	check(r.s.draft.picks[c]==Share.PASS and not act(r,c,"share_offer",[{}]),"no catalog cannot block the room")
	r.step(r.due)
	check(r.s.core.support=={P.REPAIR:[2,38]} and Room.readable(r.s,a),"only valid choices committed")
	r = port(4,13)
	depart(r)
	a = r.current_pick()
	check(act(r,a,"share_offer",[{P.AIM:[2,60]}]) and act(r,a,"share",[P.AIM]),"register before departure")
	b = r.current_pick()
	check(act(r,b,"share_offer",[{P.AIM:[2,40]}]),"lower offer")
	r.step(r.now+6400)
	var seq: int = r.s.seq
	r.leave(a)
	check(r.current_pick()==b and r.remaining()==8600 and r.s.seq!=seq,"withdrawal preserves remaining time")
	check(not r.apply(b,seq,999,"share",[Share.PASS]) and act(r,b,"share",[P.AIM]),"withdrawn contribution removed")
	c = r.current_pick()
	r.leave(c)
	check(r.remaining()==15000 and r.current_pick()!=c and Room.readable(r.s,b),"current seat departs")
	r.leave(r.current_pick())
	check(r.s.stage=="boss" and r.s.crew==1 and r.s.core.support.is_empty(),"one survivor does not borrow a departed ship")
	var invalid := r.s.duplicate(true)
	invalid.core.support = {P.WAVE:[3,101]}
	check(not Room.readable(invalid,r.s.host),"one survivor cannot receive a contribution from a departed ship")
	r = port(4,29)
	depart(r)
	r.leave(1)
	check(r.s.host!=1 and r.s.stage=="share" and Room.readable(r.s,2),"new host can continue")
	r = round_trip(r)
	for _j in 3: r.step(r.due)
	r.step(r.due)
	check(r.s.crew==3 and r.s.core.cap==Rules.boss_hp(r.head(),15,3),"post-migration launch roster")

func effects() -> void:
	var ship := P.new()
	ship.pieces[P.HEAT] = 6
	ship.pieces[P.VOLLEY] = 3
	ship.pieces[P.REPAIR] = 2
	ship.pieces[P.SHARE] = 2
	ship.layers[P.VOLLEY] = 8
	ship.layers[P.REPAIR] = 110
	ship.layers[P.WAVE] = 999
	ship.compile_stats()
	var bank := Share.offer(ship)
	check(bank=={P.VOLLEY:[3,8],P.REPAIR:[2,110],P.SHARE:[2,0]},"no major or dormant offers")
	ship.team_support = {P.VOLLEY:[2,125],P.REPAIR:[3,24],P.WAVE:[3,12]}
	ship.compile_stats()
	check(ship.extra==4 and is_equal_approx(ship.armor_regen,0.3+110*0.055),"personal and shared maxima independently")
	check(ship.effect_layers(P.WAVE)==12 and ship.immune>0 and not ship.active(P.WAVE),"dormant bank not resurrected")
	check(bank==Share.offer(ship) and ship.layers[P.WAVE]==999 and not ship.advanced(P.REPAIR),"no phantom pieces or stack grants")
	var snapshot: P = ship.snapshot()
	snapshot.team_support[P.REPAIR][1] = 301
	check(ship.team_support[P.REPAIR][1]==24,"independent flight copy")
	for tag: int in P.MINORS:
		if tag not in P.COMBAT: continue
		for count: int in [2,3]:
			var personal := P.new()
			personal.pieces[tag] = count
			personal.layers[tag] = 135
			personal.compile_stats()
			var guest := P.new()
			guest.team_support = {tag:[count,135]}
			guest.compile_stats()
			check(guest.effect_advanced(tag)==personal.advanced(tag),"tier %d"%tag)
			check(Effects.describe(guest,tag)==Effects.describe(personal,tag),"shared protocol description %d"%tag)
			for key: String in ["armor","armor_regen","shield","shield_regen","immune","heat","no_heat","fuel","cost",
					"bonus","crit","rate","extra","trail","durability"]:
				check(guest.get(key)==personal.get(key),"shared %d %d %s"%[tag,count,key])
			check(guest.free_ignition(true)==personal.free_ignition(true) and guest.cooling_bonus()==personal.cooling_bonus(),"real combat effects")
	var redline := P.new()
	redline.pieces[P.HEAT] = 3
	redline.team_support = {P.COOL:[3,100]}
	redline.compile_stats()
	check(is_equal_approx(redline.cooling_bonus(),0.25) and is_equal_approx(redline.spark_ratio(),0.12),"shared cooling benefits the reactor without lending stacks to module 72")
	redline.pieces[P.COOL] = 2
	redline.layers[P.COOL] = 20
	redline.compile_stats()
	check(is_equal_approx(redline.cooling_bonus(),0.25) and is_equal_approx(redline.spark_ratio(),0.17),"module 72 keeps the pilot's active coolant stacks")
	var training := P.new()
	training.layers[P.SHARE] = 75
	check(training.gift_layers()==4,"unfitted training preview retains its own count")
	training.team_support = {P.SHARE:[2,25]}
	check(training.gift_layers()==2,"shared departure uses only active counts")
	var run := Run.new()
	run.cooperative = true
	run.p.pieces[P.HEAT] = 3
	run.p.team_support = {P.SHARE:[2,75],P.AIM:[2,51]}
	run.p.compile_stats()
	run.leave()
	check(run.p.layers[P.HEAT]==4 and run.p.layers[P.AIM]==0 and run.p.layers[P.SHARE]==0,"only equipped factions gain departure stacks")

func flying(n: int,level := V.HARD) -> Room:
	var r := port(n,46,level)
	depart(r)
	for _i in n: r.step(r.due)
	r.step(r.due)
	return r

func enemies(r: Room,id: int) -> Array:
	return r.s.ships.keys().filter(func(uid: int) -> bool: return r.s.ships[uid].owner==id)

func respawns() -> void:
	var r := flying(3)
	var seq: int = r.s.seq
	var life: int = r.s.pilots[1].life
	var first: int = enemies(r,1).front()
	check(act(r,1,"combat",[[first],true,0,0,{}]),"downed on approach")
	check(not r.playing(1) and r.revive_left(1)==30000 and r.count(1)==3,"remaining escorts retained")
	check(not act(r,1,"combat",[[],false,1,55,{}]),"no hits during wait")
	check(act(r,2,"combat",[enemies(r,2),false,1,75,{}]),"survivor keeps firing")
	var cap: int = r.s.core.cap
	var invalid := r.s.duplicate(true)
	invalid.pilots[1].revive_at = -500
	check(not Room.readable(invalid,1),"broken return timestamp")
	r.step(r.now+12500)
	r = round_trip(r)
	check(r.revive_left(1)==17500,"another clock preserves remaining wait")
	r.step(r.now+17499)
	check(not r.playing(1) and r.revive_left(1)==1,"no early revival")
	r.step(r.now+1)
	check(r.s.seq==seq and r.playing(1) and r.s.pilots[1].status=="fly" and r.s.pilots[1].returns==1,"only fallen seat returns")
	check(r.s.pilots[1].life==life and r.s.core.hp==cap-75 and r.count(1)==3 and not r.s.pilots[1].fallen,"no resource reset or entry bypass")
	check(act(r,1,"combat",[enemies(r,1),true,1,80,{}]),"second death, final volley counts")
	r.step(r.now+30000)
	check(r.playing(1) and r.s.pilots[1].status=="core" and r.s.pilots[1].returns==2 and r.s.pilots[1].damage==80,"second return keeps all previous damage")
	check(act(r,2,"combat",[[],true,1,0,{}]) and act(r,1,"combat",[[],true,1,0,{}]),"two pending returns")
	r.leave(3)
	check(r.s.stage=="end" and not r.s.win and not r.s.pilots[1].has("revive_at"),"last live player left")
	r = flying(2)
	check(act(r,1,"combat",[enemies(r,1),true,1,10,{}]) and act(r,2,"combat",[enemies(r,2),true,1,10,{}]),"simultaneous deaths")
	check(r.s.stage=="end" and not r.s.win and Room.readable(r.s,1),"no self-rescue after wipe")
	r = flying(2)
	check(act(r,1,"combat",[enemies(r,1),true,1,0,{}]),"awaiting return")
	for i in 5:
		if r.s.stage=="boss": check(act(r,2,"combat",[enemies(r,2),false,r.s.core.phase,r.s.core.cap,{}]),"survivor can finish")
	check(r.s.stage=="end" and r.s.win and not r.s.pilots[1].has("revive_at"),"victory cancels countdown")
	r = flying(2)
	r.step(r.due-22400)
	check(act(r,1,"combat",[[],true,0,0,{}]) and not r.revive_left(1),"no fictitious return after final timeout")
	r.step(r.due)
	check(r.s.stage=="end" and not r.s.win,"no overtime added")

func simultaneous_return() -> void:
	# Party stamps the new clock before processing the frame's messages.
	# The same timestamp must give the same outcome in either arrival order.
	for offset: int in [-1,0,7]:
		for departing: bool in [false,true]:
			for tick_first: bool in [false,true]:
				var r := flying(2)
				check(act(r,1,"combat",[[],true,0,0,{}]),"first death")
				var at := r.now+Room.REVIVE_MS+offset
				if tick_first: r.step(at)
				else: r.now = at
				if departing: r.leave(2)
				else: check(act(r,2,"combat",[[],true,0,0,{}]),"last survivor falls")
				r.step(at)
				var back := offset>=0
				check(r.playing(1)==back and r.s.pilots[1].get("returns",0)==int(back),"time decides whether the first pilot returns")
				check(r.s.stage==("boss" if back else "end") and Room.readable(r.s,1),"return before wipe on the same tick")

func multipliers() -> void:
	for n in range(1,5):
		for level in V.LEVELS.size():
			var r := port(maxi(2,n),28+level,level)
			depart(r)
			if n==1: r.leave(2)
			else:
				for _i in n: r.step(r.due)
				r.step(r.due)
			check(r.s.crew==n and Room.readable(r.s,1),"count only the pilots still present at launch")
			var lane: Dictionary = r.s.lanes[1].duplicate(true)
			for boss: String in Rules.Stats.BOSSES:
				var solo := V.new(15,r.rng,boss,null,0,0,{},level)
				lane.groups = [boss]
				lane.cap = Rules.boss_hp(boss,15,n,level)
				lane.basis = solo.hp(boss)
				var plan := V.new(15,r.rng,boss,null,0,0,lane,level)
				var field := Game.Sector.new()
				field.setup(plan)
				var hp: int = roundi(solo.hp(boss)*[0,1,2.5,4,8][n])
				var damage: float = solo.damage(boss)*[0,1,1.2,1.5,2][n]
				check(field.boss.core.cap==hp and field.boss.part_basis==solo.hp(boss),"shared boss HP and personal sockets")
				check(is_equal_approx(field.boss.core.attack,damage) and is_equal_approx(field.shot,damage),"spawned attack matches solo baseline")
				check(is_equal_approx(plan.damage("S"),solo.damage("S")*1.03),"ordinary attack unchanged")

func dial_icons() -> void:
	var dial := preload("res://src/coop/ShareDial.gd").new()
	dial.turn = 1
	check(not dial._advanced(P.VOLLEY,2) and dial._advanced(P.VOLLEY,3),"gold rim follows the piece threshold")
	check(not dial._advanced(P.PAY,3) and not dial._advanced(P.SHARE,3),"no gilding for one-tier protocols")
	for t: int in P.MINORS:
		dial.tags.append(t)
		for tag: int in dial.tags:
			dial.choose(tag)
			var bounds: Array[Rect2] = []
			for i in dial.tags.size():
				var id: int = dial.tags[i]
				var box: Rect2 = dial.zones["share %d"%id]
				var p := dial.ORIGIN+Vector2.from_angle(dial._angle(i))*dial.R
				check(box.has_point(p) and box.has_point(p+Vector2(0,dial._radius(id)+29)),"icon and number select the same protocol")
				for other in bounds:
					check(not box.intersects(other),"one pointer never selects two sockets")
				bounds.append(box)
	dial.free()

func interface() -> void:
	var lab := Game.new()
	add_child(lab)
	lab.set_physics_process(false)
	lab.set_process(false)
	lab.audio.muted = true
	var ui := lab.flow.coop
	ui.lab = lab
	ui.party = Party.new()
	ui.party.self_id = 1
	ui.show()
	ui.set_process(false)
	var r := port(4,15)
	ui.party.room = r
	ui.party.serial = r.s.pilots[1].ack
	lab.campaign = Run.new()
	lab.campaign.cooperative = true
	lab.campaign.wave = 15
	lab.campaign.p.pieces[P.VOLLEY] = 3
	lab.campaign.p.layers[P.VOLLEY] = 99
	lab.campaign.p.pieces[P.WAVE] = 2
	lab.campaign.p.layers[P.WAVE] = 15
	lab.campaign.p.compile_stats()
	depart(r)
	ui.party.serial = r.s.pilots[1].ack
	r.s.draft.turns = [2,1,3,4]
	ui._transition()
	var dial := ui.sharing
	check(dial.visible and not lab.flow.dock.visible and not dial.synced and not dial.can_confirm(),"await catalog")
	check(r.s.draft.offers[1]=={P.VOLLEY:[3,99],P.WAVE:[2,15]},"own active minors registered without action")
	check(act(r,2,"share_offer",[{P.VOLLEY:[2,125]}]),"register other seat")
	ui._share_panel()
	ui.execute("send_share")
	check(r.current_pick()==2 and not dial.can_confirm(),"observer cannot confirm")
	check(act(r,2,"share",[P.VOLLEY]),"other shares")
	ui._transition()
	check(dial.can_confirm() and dial.winners=={P.VOLLEY:[2,125]},"show merged choice")
	ui.execute("share %d"%P.WAVE)
	check(dial.selected==P.WAVE,"inspect a different protocol")
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_LEFT
	ui.handle(event)
	check(dial.selected==P.VOLLEY,"navigate the dial")
	await capture_frame("coop-final-merge")
	ui.party.paused = 100
	ui._share_panel()
	ui.handle(event)
	check(not dial.can_confirm() and ui.prompt=="reconnect","reconnect masks controls")
	ui.party.paused = 0
	ui._share_panel()
	event.keycode = KEY_ENTER
	ui.handle(event)
	check(r.current_pick()==3 and Share.combined(r.s.draft)=={P.VOLLEY:[3,125]},"confirm through real session")
	ui.handle(event)
	check(r.current_pick()==3,"no repeated input")
	ui._transition()
	check(act(r,3,"share_offer",[{}]) and act(r,3,"share",[Share.PASS]),"empty")
	check(act(r,4,"share_offer",[{P.WAVE:[3,129]}]) and act(r,4,"share",[P.WAVE]),"share defense")
	ui._transition()
	check(dial.visible and not dial.can_confirm(),"reveal is read only")
	r.step(r.due)
	ui._transition()
	check(not dial.visible and not lab.flow.dock.visible and lab.sector!=null,"battle resumes on existing HUD")
	check(lab.sector.pacts.extra==4 and lab.sector.pacts.immune>0,"live combat uses both shared tiers")
	check(lab.campaign.p.layers[P.VOLLEY]==99 and lab.campaign.p.layers[P.WAVE]==15,"no personal stack replacement")
	var panel := lab.flow.builds
	lab.flow.wave_cue.enter(lab.sector.voyage,false)
	event.keycode = KEY_ESCAPE
	lab.flow.handle(event)
	lab.set_halt(true)
	check(not lab.halted and not lab.waiting and not ui.party.paused,"local pause requests cannot freeze a shared boss")
	check(panel.visible and not lab.flow.wave_cue.visible and not lab.flow.gate.visible,"opening the manifest clears launch overlays")
	check(P.WAVE in panel.factions and P.VOLLEY in panel.factions and panel.p.effect_layers(P.VOLLEY)==125,"in-flight loadout includes shared stacks")
	check(panel.p.effect_advanced(P.WAVE) and panel.p.effect_layers(P.WAVE)==129 and panel.p.layers[P.WAVE]==15,"shared tier does not change the personal bank")
	lab.flow.handle(event)
	check(not panel.visible and not ui.hands_off() and not lab.halted,"Escape releases the manifest without pausing the shared boss")
	var field := lab.sector
	var remaining := r.remaining()
	var hp: int = r.s.core.hp
	var saved := lab.campaign.p.layers.duplicate()
	var craft := lab.ship
	craft.vel = Vector2.RIGHT*600
	craft.step(Vector2.ZERO,Vector2.UP,false,Vector2.UP)
	check(craft.drift_ready and craft.perfect_turn,"fatal drift in progress")
	var drift_count := craft.drift_count
	field.style.last_ram = field.style.now
	field.style.redirect = field.style.now+field.style.RETURN_WINDOW
	field.style.chain = 2
	field.style.waiting_dir = Vector2.RIGHT
	lab.fx.hull.anchor_until = lab.tick+88
	lab.fx.hull.ignition_point = craft.pos
	lab.fx.flight.cooldown[108] = lab.tick+120
	field.armor = 0
	field.shield = 0
	field.finished = true
	lab._finish_combat()
	ui.combat_step(true)
	ui._spectate()
	check(ui.local_done and ui.party.watching!=0 and r.revive_left(1)==30000,"real loss watches a surviving teammate")
	check(not ui.hands_off() and ui.party.watching==2,"spectate without a confirmation")
	event.keycode = KEY_RIGHT
	ui.handle(event)
	ui._spectate()
	check(ui.party.watching==3 and ui.live.subject==3,"pilot can cycle the surviving crew")
	ui.execute("switch 4")
	ui._spectate()
	check(ui.party.watching==4 and ui.live.subject==4,"click to follow another survivor")
	check(act(r,4,"combat",[[],true,0,0,{}]),"watched pilot falls")
	ui._spectate()
	check(ui.party.watching==2 and ui.live.subject==2,"automatically switch when the observed pilot falls")
	r.step(r.now+30000)
	ui._return_if_due()
	check(not ui.local_done and not ui.party.watching and not ui.live.visible and not lab.waiting,"return clears spectator view")
	check(field==lab.sector and field.armor==field.pacts.armor and field.shield==field.pacts.shield and field.protected_ticks>0,"full resources on the existing field")
	check(not field.finished and field.pacts.extra==4 and lab.campaign.p.layers==saved,"no repeat launch or stack loss")
	check(r.remaining()==remaining-30000 and r.s.core.hp==hp,"no new battle budget")
	check(not craft.drift_ready and not craft.perfect_turn and not craft.drift_left and craft.drift_count==drift_count,"return keeps drift history without emitting a trail")
	check(field.style.chain==0 and field.style.waiting_dir==Vector2.ZERO and field.style.begin(craft,Vector2.UP)==Vector2.UP,"first ignition belongs to the new flight")
	check(lab.fx.hull.anchor_until<0 and not lab.fx.hull.ignition_point.is_finite() and lab.fx.flight.cooldown[108]==lab.tick+120,"no tether crosses the respawn jump or refunds its cooldown")
	field.armor -= 1
	ui._return_if_due()
	check(field.armor==field.pacts.armor-1,"same snapshot cannot heal twice")

	# Resolving this ship's final build is local. Another pilot closing the
	# room must not answer the archive question or return us to the title.
	const Build := preload("res://tests/fixtures/BuildFixture.gd")
	var s := lab.flow.session
	for i in s.Archive.TRIAL_CAPACITY:
		var row := Build.victory(i%6)
		row.run_id = "crew-old-"+str(i)
		s.archive.records.append(row)
	s.collect_trial_builds()
	var library := s.profile(Run.Mode.RUSH)
	var prior := library.trial_slots.duplicate()
	lab.campaign.strategy = r.s.pilots[1].strategy
	for i in 5:
		if r.s.stage=="boss": check(act(r,2,"combat",[enemies(r,2),false,r.s.core.phase,r.s.core.cap,{}]),"teammate finishes the last boss")
	check(r.s.stage=="end" and r.s.win,"crew victory")
	ui._transition()
	var decision := lab.flow.clearance
	check(not lab.flow.clear_pending() and ui.defeating and s.incoming_trial.get("team",false),"crew reward waits for the finale")
	ui._finish_defeat()
	lab.flow._process(.05)
	check(decision.visible and ui.visible and not lab.flow.bridge.visible,"crew result asks for a local replacement")
	ui.party.closed = true
	ui._process(.05)
	check(ui.visible and decision.visible and library.trial_slots==prior,"closing the room does not choose for the pilot")
	event.keycode = KEY_ENTER
	lab._input(event)
	lab._input(event)
	for i in 4: lab.flow._process(.1)
	check(not decision.visible and library.trial_slots[0]=="crew-"+r.s.id and library.retired_trials.has(prior[0]),"one crew victory occupies exactly the selected slot")
	ui._process(.05)
	check(not ui.visible and not decision.visible and lab.flow.bridge.visible,"dismiss the closed room after the decision")
	await lab.audio.shutdown()

func _ready() -> void:
	turns()
	deadlines()
	respawns()
	simultaneous_return()
	effects()
	multipliers()
	dial_icons()
	await interface()
	finish_suite()
