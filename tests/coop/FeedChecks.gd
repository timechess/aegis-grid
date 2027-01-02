extends "res://tests/fixtures/TestSuite.gd"

# Exercise the real rendering samples, including subassemblies and casts
# that appear well after the start of each encounter.
const Game := preload("res://src/app/Game.gd")
const Live := preload("res://src/coop/LiveView.gd")
const Radio := preload("res://src/coop/Radio.gd")
const Rules := Radio.Routes
const Voyage := Game.Sector.Voyage
const Z := Vector2.ZERO
var lab := Game.new()
var view := Live.new()
var maximum := 0
var frames := 0
var graphical := false

class SoundProbe extends Node:
	var played := []
	var source_pos := Vector2.ZERO

	func cue(kind: String) -> void:
		played.append(kind)

	func trick(kind: String, chain: int) -> void:
		played.append([kind,chain])

func impact_sounds() -> void:
	var probe := SoundProbe.new()
	view.audio = probe
	view.reset(2)
	var frame := Live.Frame.new()
	for kind: String in ["hit","slam","slam"]:
		var flash := Live.Feedback.Flash.new(kind)
		flash.life = 0.33
		flash.age = 0.1 if frame.flashes.size()==2 else 0.09
		frame.flashes[flash.get_instance_id()] = flash
	check(view._events(frame),"a new flash requests a wave refresh")
	check(not view._events(frame),"no second refresh for an already displayed flash")
	check(probe.played==["hit",["slam",1]],"one fresh ram uses the trick bank, no late or repeated audio")
	frame.beams = [{"kind":93,"first":false,"life":13,"end":13},
		{"kind":93,"first":true,"life":13,"end":13},
		{"kind":97,"radius":0,"life":36,"end":36},
		{"kind":97,"radius":165,"life":17,"end":53}]
	view._events(frame)
	view._events(frame)
	check(probe.played.slice(2)==[["ember_ray",1],["nova_arm",1]],"silent interception and no repeated or early discharge")
	view.play_tick = 37
	view._events(frame)
	check(probe.played.size()==5 and probe.played.back()==["nova_burst",1],"one delayed nova cue")
	frame.beams.clear()
	for id: int in [85,99,99,99,126]:
		frame.beams.append({"kind":id,"life":16,"end":53})
	view._events(frame)
	view._events(frame)
	check(probe.played.slice(5)==[["frost_ray",1],["trio_ray",1],["star_lance",1]],"one cue per beam weapon, including a simultaneous chord")
	frame.beams = [{"kind":148,"life":30,"end":67},{"kind":104,"life":36,"end":73,"slots":1}]
	view._events(frame)
	view._events(frame)
	view.play_tick += 15
	frame.beams.append({"kind":104,"life":36,"end":88,"slots":2})
	view._events(frame)
	check(probe.played.slice(8)==[["keel_hammer",1],["etch_seal",1],["etch_press",1]],"hammer and stamp sounds follow their own ticks once")
	frame.beams = [{"kind":75,"life":24,"end":76},{"kind":91,"life":48,"end":100,"first":true}]
	view._events(frame)
	view._events(frame)
	check(probe.played.slice(11)==[["medal_lock",1],["bow_shear",1]],"simultaneous ram cues play once")
	var z := frame.sector.zone("phase_K",null,0,Vector2.LEFT*740,Vector2.RIGHT*740,85,24,14)
	frame.zones[1] = z
	z.rail_cue = "climax_K"
	z.voice_at = Vector2(132,67)
	z.age = 23
	view._strikes(frame)
	z.age = 26
	view._strikes(frame)
	view._strikes(frame)
	check(probe.played.count("climax_K")==1 and probe.source_pos==z.voice_at,"sound once when a sample skips across the downbeat")
	z.age = 32
	view.seen.clear()
	view._strikes(frame)
	check(probe.played.count("climax_K")==1,"joining later cannot replay the final accent")
	frame.beams.clear()
	frame.flashes.clear()
	probe.played.clear()
	view.play_tick = 61
	frame.panel[Live.Frame.DisplayState.STAR] = 144
	frame.accents = {"dial_brake":56,"steam_bank":55,"star_load":61,"tide_recall":62}
	view._events(frame)
	view._events(frame)
	check(probe.played==[["dial_brake",1],["star_load",3]],"no duplicate, early or stale events in a sparse anchor")
	view.play_tick = 62
	view._events(frame)
	check(probe.played.size()==3 and probe.played.back()==["tide_recall",1],"deferred water accent at its own tick")
	view.reset(3)
	check(view.seen.is_empty(),"pilot switch clears event stamps")
	view.audio = null
	probe.free()

func sky_warning() -> void:
	var flight := Game.Sector.new()
	flight.armor = 34.9 # The rounded readout can already be 35.
	flight.hit_fx = 17
	flight.armor_struck = true
	view.steady = true
	view.sync_flight_materials(flight,flight,125)
	var status: Vector3 = view.sky.get_shader_parameter("status")
	check(is_equal_approx(status.x,-0.44) and is_equal_approx(status.z,0.32),"steady armor warning")
	check(is_equal_approx(view.hull.skin.get_shader_parameter("alarm"),status.z),"hull and background agree")
	view.steady = false
	view.sync_flight_materials(flight,null,126)
	status = view.sky.get_shader_parameter("status")
	check(status.x==0.0 and status.z==0.0 and view.hull.skin.get_shader_parameter("alarm")==0.0,"no warning during collapse")

func sample(key: String, epoch: int) -> void:
	var source := lab.sector
	var stamp := roundi(lab.tick*1000.0/60.0)
	var frame := Live.capture(lab,epoch,stamp)
	maximum = maxi(maximum,frame.size())
	check(not frame.is_empty() and frame.size()<=Radio.MAX_VIEW,"frame size "+key)
	var now := stamp+7000
	var viewport := get_viewport().get_visible_rect().size
	var first := view.latest==null
	if first: check(not view.accept(frame,epoch+1,now,viewport),"old battle dropped before any baseline")
	var received := view.accept(frame,epoch,now,viewport)
	check(received,"sample %s step %d"%[key,lab.tick])
	if not received: return
	frames += 1
	if first: check(not view.accept(frame,epoch,now,viewport),"duplicate dropped")
	view.set_process(false)
	view.present(now)
	if first:
		var arena := source.arena_size
		check(view.sector.arena_size.is_equal_approx(arena),"spectator receives full arena "+key)
		view.viewport_size = Vector2(1280,1024)
		var fit := minf(1280./arena.x,1024./arena.y)
		check(view.scale.is_equal_approx(Vector2.ONE*fit),"spectator sees both edges on a narrow display "+key)
		view.viewport_size = viewport
	if graphical and first:
		lab._sky()
		var local: Vector4 = lab.sky.get_shader_parameter("encounter")
		var remote: Vector4 = view.sky.get_shader_parameter("encounter")
		check(local.is_equal_approx(remote),"same flight and spectator backdrop "+key)
	var d := view.latest.sector
	var impact := impact_issue()
	check(impact.is_empty(),"%s step %d %s"%[key,lab.tick,impact])
	check(source!=d and d.units.size()==source.units.size(),"independent ships")
	check(d.active.size()==source.active.size() and d.zones.size()==source.zones.size(),"live hazards")
	if source.boss and not d.boss:
		check(false,"missing boss "+key)
	elif d.boss:
		check(d.boss.phase==source.boss.phase and d.boss.action==source.boss.action,"boss pose "+key)
		check(d.boss.regalia.enabled and d.boss.regalia.left==source.boss.regalia.left,"final phase "+key)
		match key:
			"D": check(d.boss.joints.size()==10 and d.boss.spine==source.boss.spine,"dragon joints")
			"A": check(d.boss.jaws.size()==source.boss.jaws.size(),"crab pincers")
			"R": check(d.boss.pegs.size()==source.boss.pegs.size(),"lyre pegs")
			"Y": check((d.boss.twin==null)==(source.boss.twin==null),"moth twin")
	else:
		var inbound := source.relief.flights.size() if source.relief else 0
		check(inbound==(d.relief.flights.size() if d.relief else 0),"personal approaches visible in spectator feed")
		if inbound and d.relief:
			for i in mini(inbound,d.relief.flights.size()):
				var lead := source.relief.flights[i].entering[0]
				var copy := d.relief.flights[i].entering[0]
				check(lead.fleet_id==copy.fleet_id and lead.p==copy.p and lead.prize==copy.prize,"personal flight and bounty in sync")
		if source.wave==1 and not source.relief:
			check(d.units.any(func(u: Game.Sector.Unit) -> bool: return u.prize==3),"bounty markers")

func hear_passage(key: String, phase: int, beat: int, epoch: int) -> void:
	var f := Live.Frame.new()
	if not f.decode(Live.Wire.unpack(Live.capture(lab,epoch,42000),true),epoch):
		check(false,"cannot replay "+key)
		return
	var probe := SoundProbe.new()
	view.audio = probe
	# The four-tick sampling period can skip attacks. Render each sample
	# twice to also exercise a display faster than the physics clock.
	for tick in range(2,beat+5,Live.PERIOD):
		for z: Game.Sector.Zone in f.zones.values(): z.age = tick
		view._strikes(f)
		view._strikes(f)
	check(probe.played.count("rise_"+key)==1 and probe.played.count("climax_"+key)==1,key+" hear both ends once")
	match key:
		"K": check(probe.played==["rise_K","flyby","flyby_bank","flyby_dive","climax_K"],"hear every pass in order")
		"J": check(probe.played.count("lantern_jet")==2,"two bubble pickups")
		"D": check(probe.played.count("dragon_draw")==1,"one intake before the flame")
		"O": check(probe.played.count("escapement")==(6 if phase==3 else 3),"every hammer once")
	view.audio = null
	probe.free()

func phase_samples(key: String, epoch: int) -> void:
	var d := lab.sector
	var b := d.boss
	for phase in range(2,b.titles.size()+1):
		b.phase = phase-1
		b.core.hp = floori(b.thresholds[phase-2]*b.core.cap)
		b.change_phase(d)
		var label := key+str(phase)
		var beat := b.phase_field.windup
		for step in range(1,beat+1):
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
			if step%19!=2 and step!=beat: continue
			sample(key,epoch)
			if _report.failures>0: return
			var snap := view.latest
			check(snap.sector.boss.phase_field!=null,label+" downbeat lost")
			for original: Game.Sector.Zone in d.zones:
				var copy: Game.Sector.Zone = snap.zones.get(original.get_instance_id())
				if not copy:
					check(false,label+" lost hazard "+original.tag)
					return
				check(copy.flight==original.flight and copy.passage==original.passage and copy.carried==original.carried
					and copy.age==original.age and copy.a==original.a and copy.b==original.b
					and copy.slide==original.slide and is_equal_approx(copy.spin,original.spin) and copy.pivot==original.pivot,
					label+" pose "+original.tag)
				check(copy.rail_cue==original.rail_cue and copy.voice_position().is_equal_approx(original.voice_position()),
					label+" positional strike "+original.tag)
			if step==2: hear_passage(key,phase,beat,epoch)
			if step==2 and key=="K":
				var packet := Live.Wire.unpack(Live.capture(lab,epoch,42000),true)
				var zone: Array = packet[Live.Frame.Field.ZONES][0]
				zone[14][6] = "unknown"
				check(not Live.Frame.new().decode(packet,epoch),"reject an unrecognised area sound")
				zone[14][6] = "echo_flyby"
				check(not Live.Frame.new().decode(packet,epoch),"only a plucked string has an echo variant")
				zone[14][6] = "echo_pluck_e4"
				check(Live.Frame.new().decode(packet,epoch),"accept a quiet answering note")
				zone.resize(14)
				check(Live.Frame.new().decode(packet,epoch),"accept an old stationary area")
				var legacy := packet.duplicate(true)
				var retired := zone.duplicate()
				retired[0] = "choir"
				retired[1] = 2
				retired[10] = true
				retired[13] = -1
				legacy[Live.Frame.Field.ZONES].push_front(retired)
				var mixed := Live.Frame.new()
				check(mixed.decode(legacy,epoch) and not mixed.zones.has(-1) and mixed.zones.has(zone[13]),"ignore retired wave while preserving valid zones")
				var invalid := packet.duplicate(true)
				invalid[Live.Frame.Field.ZONES].append(zone)
				check(not Live.Frame.new().decode(invalid,epoch),"zone ids must identify one area")
				invalid = packet.duplicate(true)
				invalid[Live.Frame.Field.UNITS][0][4][0] = null
				check(not Live.Frame.new().decode(invalid,epoch),"a unit needs a position")
				invalid = packet.duplicate(true)
				invalid[Live.Frame.Field.BOSS][0][0] = null
				check(not Live.Frame.new().decode(invalid,epoch),"the encounter phase cannot be omitted")
			if graphical: await RenderingServer.frame_post_draw

func impact_issue() -> String:
	if view.latest.flashes.size()!=lab.feedback.events.size(): return "missing or duplicate visual impact"
	for event in lab.feedback.events:
		var replica: Live.Feedback.Flash = view.latest.flashes.get(event.get_instance_id())
		if not replica or replica.kind!=event.kind or replica.origin.distance_to(event.origin)>=0.19:
			return "impact %s expected %s, got %s"%[event.kind,event.origin,replica.origin if replica else null]
		if replica.encounter!=event.encounter or replica.anchors!=event.anchors: return "boss break pose"
	return ""

# Separate epochs, controller pulses, shield contacts, curved volleys,
# wrap-around, reordering, duplicates and a two-datagram burst loss.
func network_flight() -> void:
	view.reset(1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1034
	var hp := Rules.boss_hp("K",15,2)
	var lane := {"seat":1,"groups":["K"],"hull":1.0,"hit":1.0,
		"basis":Rules.boss_hp("K",15,1),"cap":hp,"extra":0,"bounty":0}
	lab.flow.launch(Voyage.new(15,rng,"K",null,0,0,lane))
	lab.waiting = false
	var d := lab.sector
	var viewport := Vector2(1920,1080)
	var transit := []
	var track := {}
	var last := -1.0
	var dropped := 0
	var stale := 0
	var fast := 0
	var rounds := 0
	var maximum_error := 0.0
	var total_error := 0.0
	var worst_lag := 0
	var total_bytes := 0
	var sent := 0
	var count := 0
	var previous_ship := Vector2.ZERO
	var active_bullets := 0
	var crossings := 0
	var clock_fault := -1
	var peak_buffer := 0
	var longest_wake := 0.0
	var detached := -1
	var missing_rounds := -1
	for i in 720:
		d.protected_ticks = 100
		var look := Vector2.from_angle(0.29+0.014*i)
		var drive := Vector2(-1 if i%144<64 else 1,-1)
		var push := look if i%76==8 else Z
		lab.advance(drive,look,i%37<23,push,i%76<14)
		lab.feedback.advance_fx(1.0/60,lab.ship.pos)
		var at := roundi(i*1000.0/60)
		track[lab.tick] = lab.ship.pos
		if i%Live.PERIOD==0:
			var slot := int(i/float(Live.PERIOD))
			var packet := Live.capture(lab,501,1000+at)
			maximum = maxi(maximum,packet.size())
			check(not packet.is_empty() and packet.size()<=Radio.MAX_VIEW,"deliverable view at tick %d"%lab.tick)
			if slot%11==7 or slot in [32,33]:
				dropped += 1
			else:
				var wait := 28+(13*slot)%32
				if slot%31==10: wait += 105
				transit.append([at+wait,packet])
				if slot%19==9: transit.append([at+wait+16,packet])
				sent += 1
				total_bytes += packet.size()
		for msg: Array in transit.duplicate():
			if msg[0]>at: continue
			transit.erase(msg)
			var prior := view.number
			if not view.accept(msg[1],501,at+8000,viewport):
				stale += 1
				check(view.number==prior,"stale packet changed timeline")
			else:
				view.set_process(false)
				check(view.number>prior,"accepted a duplicate")
		if not view.visible: continue
		view.present(at+8000)
		var pos := view.play_tick
		if clock_fault<0 and not (pos>=last and pos<=view.number): clock_fault = i
		peak_buffer = maxi(peak_buffer,view.frames.size())
		if pos!=last and view.ship.pos!=previous_ship: fast += 1
		if last>0 and previous_ship.distance_to(view.ship.pos)>500: crossings += 1
		previous_ship = view.ship.pos
		if view.wake.samples>1:
			var head := view.wake.head
			var before := posmod(head-1,view.wake.MAX_POINTS)
			var link := view.wake.paths[0][head]-view.wake.paths[0][before]
			var period := lab.Tuning.flight_span(view.sector.arena_size)
			longest_wake = maxf(longest_wake,(link-(link/period).round()*period).length())
		last = pos
		var k := floori(pos)
		var p: Vector2 = track[k]
		var q: Vector2 = track.get(k+1,p)
		var delta := q-p
		var span := lab.Tuning.flight_span(d.arena_size)
		delta -= (delta/span).round()*span
		var distance := view.ship.pos-(p+delta*(pos-k))
		distance -= (distance/span).round()*span
		maximum_error = maxf(maximum_error,distance.length())
		total_error += distance.length()
		worst_lag = maxi(worst_lag,lab.tick-k)
		count += 1
		if detached<0 and view.hull.position!=view.ship.pos: detached = i
		var visible_rounds := 0
		var rect := Rect2(-view.background.size/2,view.background.size).grow(110)
		for shot in view.sector.active:
			if shot.kind==d.Kind.FIELD or shot.radius==35: continue
			if shot.radius>12 or rect.has_point(shot.pos): visible_rounds += 1
		if missing_rounds<0 and view.incoming.multimesh.visible_instance_count!=visible_rounds: missing_rounds = i
		rounds = maxi(rounds,visible_rounds)
		for bullet: Dictionary in view.span.shots.values():
			if pos>=bullet.start and pos<bullet.stop: active_bullets += 1
	print("Flight 720 ticks, samples ",sent," lost ",dropped," stale ",stale," motion ",fast,
		" wraps ",crossings," replayed ",view.replayed," lag ticks ",worst_lag," threats ",rounds," shots ",active_bullets,
		" position mean/max %.4f / %.4f"%( [total_error/count,maximum_error] )," bytes ",total_bytes)
	check(clock_fault<0,"spectator clock out of bounds at tick %d"%clock_fault)
	check(peak_buffer<=Live.BUFFER,"jitter buffer reached %d"%peak_buffer)
	check(longest_wake<150,"wake crossed arena, longest link %f"%longest_wake)
	check(detached<0,"hull and controls disagree at tick %d"%detached)
	check(missing_rounds<0,"missing enemy bullet layer at tick %d"%missing_rounds)
	check(view.replayed>620 and fast>610 and stale>=8,"insufficient input reconstruction")
	check(crossings>0 and rounds>1 and active_bullets>0 and view.wake.samples>1,"incomplete flight layers")
	check(worst_lag<=18 and total_error/count<1 and maximum_error<12,"excessive spectator drift")
	# Do not invent motion or damage during a stall. Catch up from one new
	# anchor, then clear every layer when a different defender takes over.
	view.present(25000)
	var frozen := view.ship.pos
	view.present(27000)
	check(view.ship.pos==frozen and view.play_tick==view.number,"prediction after stall")
	check(view.accept(Live.capture(lab,501,21000),501,28000,viewport),"failed to resume")
	check(view.play_tick==lab.tick and view.frames.size()==1,"stale trail after stall")
	view.reset(3)
	check(not view.visible and view.incoming.multimesh.visible_instance_count==0 and view.frames.is_empty() and view.feedback.events.is_empty(),"pilot switch left old geometry")

func warning_anchor() -> void:
	const Sight := preload("res://src/render/AttackSight.gd")
	var saved := lab.sector
	var d := Game.Sector.new()
	d.arena_size = saved.arena_size
	d.setup(Voyage.new(3,RandomNumberGenerator.new()))
	d.units.clear()
	lab.sector = d
	lab.duel = d
	var tender := d.make("H",Z,100)
	var gun := d.make("L",Vector2(340,160),110)
	var orb := d.attachment("orb",Vector2(233,80),gun,false)
	gun.link = orb
	var shepherd := d.make("r",Vector2(125,352),230)
	var buoy := d.attachment("buoy",Vector2(253,90),shepherd)
	buoy.solid = false
	tender.cd = -242
	d.voyage.difficulty = Voyage.NORMAL
	tender.age = d.interval(178)-42
	for linked: bool in [false,true]:
		tender.link = gun if linked else null
		shepherd.link = gun if linked else null
		var frame := Live.Frame.new()
		var ok := frame.decode(Live.Wire.unpack(Live.capture(lab,706,22600),true),706)
		check(ok,"decode telegraph anchor")
		if not ok: continue
		var copy := frame.sector
		check(Sight.delay(copy,copy.units[0])==(-1 if linked else 17),"repair and self-defence match the pilot")
		check(copy.units[1].link==copy.units[2] and not copy.units[2].owner,"independent orbital lens keeps its gun link")
		check(copy.units[4].owner==copy.units[3],"relay keeps its shepherd")
		check(copy.units[3].link==(copy.units[1] if linked else null),"pictured support route matches live target")
		check(tender.cd==-242,"capturing a timer cannot alter pilot state")
	lab.sector = saved
	lab.duel = saved

func inbound_anchor() -> void:
	const Front := preload("res://src/coop/Front.gd")
	const Span := preload("res://src/coop/ViewSpan.gd")
	var front := Front.new()
	var lane := {"seat":3,"groups":["SC","HT"],"hull":2.0,"hit":1.0,"basis":0,"cap":0,"extra":0,"bounty":0}
	lab.flow.launch(Voyage.new(9,RandomNumberGenerator.new(),"",null,0,0,lane))
	var d := lab.sector
	var state := {"seq":732,"field":[],"ships":{},"wounds":{}}
	for i in 10:
		state.field.append(100+i)
		state.ships[100+i] = {"owner":1,"k":"gMESNvBLsT"[i],"prize":3 if i==0 else 0}
	front.enter(d,lab.ship,state)
	var anchor: Live.Frame
	var middle := Vector2.ZERO
	var max_size := 0
	view.reset(3)
	for step in range(1,271):
		d.protected_ticks = 120
		lab.advance(Z,Vector2.RIGHT,false,Z)
		if step==40: middle = d.relief.flights[0].entering[0].p
		if step%6: continue
		var packed := Live.capture(lab,state.seq,1000+step*17,front.tally(d,state))
		max_size = maxi(max_size,packed.size())
		check(view.accept(packed,state.seq,6000+step*17,Vector2(1280,720)),"relay frame accepted")
		view.set_process(false)
		view.present(6000+step*17)
		var data := Live.Wire.unpack(packed,true)
		var decoded := Live.Frame.new()
		check(decoded.decode(data,state.seq) and decoded.tally==PackedByteArray([10,0,0,0]),"all remaining enemies in the tally")
		var copy := decoded.sector
		check(copy.escorts()==d.escorts() and copy.escorts()<=Rules.LIMIT,"observer counts actual combatants")
		if not d.relief.flights.is_empty():
			check(copy.relief and copy.relief.flights.size()==d.relief.flights.size(),"all arrivals reached the viewer")
			if not copy.relief: return
			for j in copy.relief.flights.size():
				var observed := copy.relief.flights[j]
				var real := d.relief.flights[j]
				check(observed.state()==real.state() and observed.marker==real.marker,"same lane and progress")
				check(observed.entering.size()==real.entering.size(),"visible props stay with their hull")
				for i in observed.entering.size():
					var a := observed.entering[i]
					var b := real.entering[i]
					check(a.p==b.p and a.prev==b.prev and a.face==b.face and a.prize==b.prize,"live approach pose")
		if step==36: anchor = decoded
		if step==42:
			var span := Span.new(anchor,decoded)
			span.sample(4.0/6)
			check(anchor.sector.relief.flights[0].entering[0].p==middle,"exact bank between independent samples")
			span.sample(4.0/6)
			check(anchor.sector.relief.flights[0].entering[0].p==middle,"resampling a flight does not run its clock twice")
			var row: Array = data[26][0]
			for invalid: Variant in [[0,-1,1],[0,1,54],[8,0,0],[0,0],null]:
				row[3] = invalid
				check(not Live.Frame.new().decode(data,state.seq),"reject invalid relay route")
			row[3] = [0,0,42]
			row[1] = "K"
			check(not Live.Frame.new().decode(data,state.seq),"no inbound boss in relay")
			row[1] = "g"
			data[26].append(row)
			check(not Live.Frame.new().decode(data,state.seq),"no duplicate inbound ID")
	check(max_size<=Radio.MAX_VIEW and d.escorts()==8 and not view.latest.sector.relief,"all eight delivered without ghost approaches")
	maximum = maxi(maximum,max_size)
	view.reset(4)
	check(not view.sector.relief and not view.span,"handoff clears pilot-specific states")

func enter_after_volley() -> void:
	var ui := lab.flow.coop
	var fx := Game.ModuleFX.new(lab,Game.Run.new())
	lab.fx = fx
	fx.now = lab.tick
	fx.sound_ticks.dial_brake = lab.tick
	fx.hull.wedge_end = lab.tick+10
	fx.hull.blocks = 1
	fx.hull.anchor_until = lab.tick+15
	fx.exhaust.rings.append({"pos":Z,"end":lab.tick+12,"left":3})
	fx.flight.bubbles.append({"pos":Z,"expires":lab.tick+32})
	fx.flight.owed = 3
	fx.flight.due = lab.tick
	fx.flight.receipts = 1
	var hp := lab.duel.shield+lab.duel.armor
	lab.ship.shot = true
	lab.hull.flash_muzzles()
	fx.glow(Z,Vector2.RIGHT*260,"ffffff",24,20,52)
	fx.rays.back().merge({"slots":1,"threads":10,"contacts":[Z]})
	fx.glow(Z,Vector2.LEFT,"ffffff",5,16,71,12) # damage already dealt
	fx.glow(Z,Vector2.UP,"ffffff",5,13,100)
	for kind: int in [91,96,100]:
		fx.glow(Z,Vector2.DOWN*100,"ffffff",5,12,kind,42)
		fx.rays.back().cuts = []
		fx.rays.back().contacts = []
	var lane := Live.Frame.new()
	check(lane.decode(Live.Wire.unpack(Live.capture(lab,ui.state.seq-1,1100),true),ui.state.seq-1),"last lane frame")
	ui._resume()
	check(fx.flight.batch==lab.sector.batch_id and fx.flight.bubbles.is_empty() and fx.hull.wedge_end<=lab.tick,
		"relay entry retires lane attachments before the first new physics step")
	check(fx.flight.owed==3 and lab.duel.shield+lab.duel.armor==hp,"entry does not collect or forgive a deferred hit")
	check(fx.rays.size()==3 and fx.rays.all(func(ray: Dictionary) -> bool: return ray.damage==42),
		"handoff keeps only attacks with pending hits")
	var first := Live.Frame.new()
	var packet := Live.capture(lab,ui.state.seq,1200)
	check(first.decode(Live.Wire.unpack(packet,true),ui.state.seq),"first relay frame after the lane's last volley")
	check(first.accents.is_empty() and not first.craft.shot and first.lights.back()==0,"no old gun flash or sound on entry")
	check(first.beams.size()==3 and first.beams.all(func(ray: Dictionary) -> bool: return ray.kind in [91,96,100]),
		"the first relay packet cannot replay a lane volley, shield, tether, orbit or bubble")
	var probe := SoundProbe.new()
	view.audio = probe
	for frame: Live.Frame in [lane,first]:
		view.reset(1)
		view.play_tick = frame.tick
		view._events(frame)
	check(probe.played.count(["bow_shear",1])==1,"a carried bow wave sounds only in its original lane")
	view.reset(0)
	view.audio = null
	probe.free()
	lab.fx = null

func relay_exit() -> void:
	var ui := lab.flow.coop
	ui.lab = lab
	ui.party = ui.Party.new()
	ui.party.self_id = 1
	var room := ui.party.room
	room.create("relay",1,"A",731)
	room.add(2,"B")
	room.add(3,"C")
	var s := room.s
	for id: int in s.order:
		s.pilots[id].strategy = id
		s.pilots[id].life = room.Plans.limit(id)
	room._port()
	room._launch()
	# Two pilots clear their own lanes. The third runs out of time.
	for id: int in [1,2]:
		var kills: Array = s.ships.keys().filter(func(uid: int) -> bool: return s.ships[uid].owner==id)
		check(room._combat(id,[kills,false,0,0,{}]),"pilot clears lane before relay")
	room.step(room.due)
	room.step(room.due)
	lab.flow.launch(Voyage.new(s.wave,room.rng,"",null,0,0,s.lanes[1]))
	var d := lab.sector
	# Changing fields keeps the pilot's drift total. Consumed drifts must
	# not create free flames on the first tick in the relief lane.
	var pact := lab.ship.pacts
	pact.pieces[Game.Model.Pacts.FLAME] = 6
	lab.ship.drift_count = 3
	enter_after_volley()
	lab.trail.advance(lab.ship,d,lab.tick+1)
	check(lab.trail.flame_ticks==0 and lab.trail.segments.is_empty(),
			"taking over a field does not replay a previous drift")
	lab.ship.drift_count += 1
	lab.trail.advance(lab.ship,d,lab.tick+2)
	check(lab.trail.flame_ticks==39 and lab.trail.segments.size()==1,
			"the first real drift still creates one new flame jet")
	lab.trail.clear()
	lab.ship.drift_count = 0
	pact.pieces[Game.Model.Pacts.FLAME] = 0
	for tick in range(1,Game.Sector.Light.FLIGHT+1):
		d.begin(lab.ship,tick,false)
		d.resolve(lab.ship,lab.ship.pos)
	ui.front.last_update = -200
	ui.combat_step()
	var lead := d.units[0]
	var hp := lead.hp
	d.apply_damage(lead,7)
	d.begin(lab.ship,Game.Sector.Light.FLIGHT+1,false)
	d.resolve(lab.ship,lab.ship.pos)
	ui.combat_step()
	var latest := ui.Front.hulls(d)
	var inbound := d.relief.flights[0].state()
	check(lead.hp<hp and s.wounds[lead.fleet_id][0]==hp,"ordinary relay updates still batch nonlethal hits")
	ui.leave()
	check(s.host==2 and s.pilot==2 and s.wounds==latest,"voluntary relay exit preserves the last hit and inbound progress")
	ui.front.enter(d,lab.ship,s)
	check(d.units[0].hp==lead.hp and d.relief.flights[0].state()==inbound,"next pilot inherits both the wound and arrival clock")
	ui.party.close()
	ui.party = null

func watch_choice() -> void:
	var ui := lab.flow.coop
	ui.lab = lab
	ui.party = ui.Party.new()
	ui.party.self_id = 1
	ui.party.room.create("watch",1,"A",732)
	ui.party.room.add(2,"B")
	var s := ui.state
	s.pilot = 2
	s.pilots[1].status = "down"
	s.pilots[2].life = 1
	for stage: String in ["battle","boss","relay"]:
		s.stage = stage
		s.pilots[2].status = "relay" if stage=="relay" else "fly"
		ui.observer = false
		s.pilots[1].life = 1
		ui._spectate()
		check(ui.party.watching==(0 if stage=="battle" else 2),"automatic follow for a surviving pilot in "+stage)
		s.pilots[1].life = 0
		ui._spectate()
		check(ui.party.watching==0 and ui.live.subject==0,"no hidden subscription before choosing to watch "+stage)
		ui.execute("watch")
		ui._spectate()
		check(ui.party.watching==2 and ui.live.subject==2,"spectate selected in "+stage)
	s.stage = "report"
	ui.tail_epoch = s.seq
	ui.tail_until = ui.clock+1
	ui._spectate()
	check(ui.party.watching==2,"keep the final relay sample through the report transition")
	ui.tail_epoch = -1
	ui.observer = false
	ui._spectate()
	ui.party.close()
	ui.party = null

func projectile_history() -> void:
	const Log := Live.Frame.FlightLog
	const Shots := Live.Frame.Ordnance
	var logbook := Log.new()
	var projectile := Log.PlayerShot.new()
	projectile.velocity = Vector2.RIGHT
	projectile.stamp = {"hot":true,"rail":true}
	logbook.launch(projectile,19)
	projectile.stamp.white_core = true
	var shots := Shots.shots(logbook,19)
	var index := {}
	check(Shots.restore_shots(shots,19,index) and index[1].info.has_all(["white_core","hot","rail"]),"white core preserves other casing flags")
	logbook.retire(projectile,20)
	projectile.stamp = {}
	projectile.pos = Vector2(30,40)
	logbook.launch(projectile,21)
	index.clear()
	shots = Shots.shots(logbook,21)
	check(Shots.restore_shots(shots,21,index) and index.size()==2
		and index[1].stop==20 and index[1].info.has("hot") and not index[2].info.has("hot")
		and index[2].p==projectile.pos,"new launches do not change the history of a pooled shot")
	var earlier := Live.Frame.new()
	earlier.tick = 21
	earlier.shots = index
	var later := Live.Frame.new()
	later.tick = 41
	var original_stop: int = index[2].stop
	var gap := Live.Span.new(earlier,later)
	check(gap.shots[2].stop==later.tick and earlier.shots[2].stop==original_stop,
		"clipping a missing round is local to one playback interval")
	logbook.clear()
	for i in Log.MAX_RETIRED+1:
		logbook.launch(projectile,22)
		logbook.retire(projectile,22)
	for i in Log.MAX_FLYING+1: logbook.launch(Log.PlayerShot.new(),22)
	index.clear()
	shots = Shots.shots(logbook,22)
	check(shots.size()==Shots.SHOT*Shots.MAX_SHOTS and Shots.restore_shots(shots,22,index),"bounded shot history fits the wire decoder")
	check(logbook.projectiles(22+Log.HISTORY+1).size()==Log.MAX_FLYING,"retired rounds age out of the replay window")

func launch_lane() -> void:
	var lane := {"seat":1,"groups":["SS"],"hull":1.0,"hit":1.0,"basis":0,"cap":0,"extra":0,"bounty":0}
	lab.flow.launch(Voyage.new(1,RandomNumberGenerator.new(),"",null,0,0,lane))
	lab.tick = 20

func stream_restart() -> void:
	launch_lane()
	var viewport := Vector2(1280,720)
	var probe := SoundProbe.new()
	view.reset(1)
	view.audio = probe
	lab.fx = Game.ModuleFX.new(lab,Game.Run.new())
	lab.fx.now = lab.tick
	lab.fx.sound_ticks.dial_brake = lab.tick
	lab.feedback.receive("nova",Z,Vector2.LEFT,lab.tick,lab.ship.tune,false)
	lab.sector.armor = 20
	lab.sector.hit_fx = 17
	lab.sector.armor_struck = true
	lab.rings.fuel_pulse = 0.75
	lab.rings.armor_pulse = 0.6
	lab.rings.reduced = true
	var counts := PackedByteArray([1,0,0,0])
	check(view.accept(Live.capture(lab,711,1000,counts),711,3000,viewport),"first anchor before the pause")
	view.set_process(false)
	check(lab.rings.alert==0 and view.rings.alert==0.75 and is_equal_approx(view.rings.armor_drain,0.6),
			"the sender's reduced motion preference does not overwrite the spectator's warnings")
	lab.rings.reduced = false
	check(probe.played==[["dial_brake",1],"nova"],"one module and one impact sound")
	view.steady = true
	check(view.feedback.events[0].reduced and view.sky.get_shader_parameter("wave_a")==Vector4.ZERO,
			"an observed impact softens while the sender clock is held")
	var status: Vector3 = view.sky.get_shader_parameter("status")
	check(is_equal_approx(status.x,-0.44) and is_equal_approx(status.z,0.32) and is_equal_approx(view.hull.skin.get_shader_parameter("alarm"),0.32),
			"steady mode softens a held armor hit and fixes both low-hull alarms")
	check(view.rings.alert==0 and view.rings.armor_drain==1,"a steady viewer suppresses the pilot's warning pulses")
	view.steady = false
	status = view.sky.get_shader_parameter("status")
	check(is_equal_approx(status.x,-1) and view.rings.alert==0.75 and is_equal_approx(view.rings.armor_drain,0.6),
			"leaving steady mode restores the same pose without another packet")
	view.finishing = true
	lab.tick += 4
	lab.feedback.advance_fx(4.0/60,Z)
	var late := Live.capture(lab,711,1700,counts)
	check(view.accept(late,711,3700,viewport),"same sender resumes on a fresh anchor")
	view.set_process(false)
	check(view.finishing and view.frames.size()==1,"a late anchor retains the report tail")
	check(probe.played.size()==2 and view.feedback.events.size()==1,"restore a recent impact without replaying its sound")
	lab.tick += 1
	counts[0] = 0
	var final_hit := Live.capture(lab,711,1700,counts)
	check(view.accept(final_hit,711,3701,viewport),"successive urgent kills can share a millisecond")
	view.present(3900)
	check(view.span.a.tally==counts and view.play_tick==lab.tick,"same-millisecond final tally is displayed")
	check(not view.accept(final_hit,711,3901,viewport) and not view.accept(late,711,3901,viewport),"replayed ticks still rejected")
	lab.tick += 1
	check(not view.accept(Live.capture(lab,711,1699),711,3902,viewport),"reject a time reversal even on a newer tick")
	view.reset(2)
	check(not view.finishing and view.seen.is_empty(),"changing pilots starts a new event history")
	view.audio = null
	probe.free()
	lab.fx = null

func wake_sampling() -> void:
	launch_lane()
	var viewport := Vector2(1280,720)
	lab.hull.flash_muzzles()
	var first := Live.capture(lab,712,1000)
	lab.hull._process(0.06)
	lab.tick += 4
	lab.hull.bank = 1.0
	lab.hull.scale = Vector2(0.95,1.05)
	lab.ship.pos += Vector2.RIGHT*20
	var next := Live.capture(lab,712,1080)
	var paths := []
	# Both displays receive the same two poses. One skips ticks 1 and 3.
	for dense: bool in [true,false]:
		view.reset(1)
		check(view.accept(first,712,3000,viewport) and view.hull._flash>0,"first anchor includes a live muzzle flash")
		view.set_process(false)
		view.hull._process(0.06)
		check(view.accept(next,712,3080,viewport),"banked flight samples")
		view.present(3080)
		check(view.hull._flash==0 and view.play_tick==view.span.a.tick,"buffering the next pose cannot replay an expired muzzle flash")
		var start := 3000+roundi(view.delay)
		if dense: view.present(start+20)
		view.present(start+40)
		view.present(start+50)
		check(view.wake.bank==view.hull.bank and view.wake.shape==view.hull.scale,"nozzles track the fractional hull pose")
		if dense: view.present(start+60)
		view.present(start+80)
		check(view.wake.samples==5,"include the last physical step before a new anchor")
		for lane in view.wake.LANES:
			var trail := view.wake.paths[lane].slice(1,view.wake.head+1)
			if dense: paths.append(trail)
			else: check(trail==paths[lane],"display cadence cannot move recorded exhaust lane %d"%lane)
	view.reset(0)

func wrapped_projectile() -> void:
	launch_lane()
	var run := Game.Run.new()
	run.slots[0] = run.card(100)
	run.rebuild()
	lab.fx = Game.ModuleFX.new(lab,run)
	var edge := lab.sector.half_size.x
	lab.emit_shot(Vector2(edge-40,0),Vector2.RIGHT*1920,Game.Round.BASIC,10,{"shield":true,"hot":true})
	var first := Live.Frame.new()
	var actual := []
	for step in 6:
		lab._advance_rounds(Z)
		var shot := lab.bullets[0]
		actual.append(shot.pos)
		var frame := Live.Frame.new()
		check(frame.decode(Live.Wire.unpack(Live.capture(lab,710,30000+step*16),true),710),"wrapped projectile snapshot")
		if step==0: first = frame
		var visible := []
		for row: Dictionary in frame.shots.values():
			if row.start<=lab.tick and row.stop>lab.tick:
				visible.append(row.p+row.v*((lab.tick-row.start+1)/60.0))
		check(visible.size()==1 and visible[0].distance_to(shot.pos)<0.1,"a late observer sees one shot on the correct side of the arena")
		if step==5:
			var span := Live.Span.new(first,frame)
			var segments := span.shots.values()
			check(segments.size()==2 and lab.flight_log.flying.size()==1 and actual[0].x>0 and actual[1].x<0
				and segments[0].stop==first.tick+1 and segments[1].start==first.tick+1 and segments[1].info.has("hot"),
				"the outgoing segment ends exactly when the return segment starts")
		lab.tick += 1
	lab.bullets[0].remaining = 1
	lab._advance_rounds(Z)
	check(lab.bullets.is_empty() and lab.flight_log.flying.is_empty() and lab.flight_log.expired.size()==2,
		"retiring a wrapped round leaves no live segment")
	var half := lab.sector.half_size
	for sign_y: int in [-1,1]:
		for extra: int in [0,1]:
			var start := Vector2(-half.x+19,sign_y*(half.y-15+extra))
			var speed := Vector2(-1200,sign_y*900)
			lab.emit_shot(start,speed,Game.Round.BASIC,10,{"shield":true})
			lab._advance_rounds(Z)
			var expected := Vector2(half.x-1,sign_y*(half.y if extra==0 else 1-half.y))
			check(lab.bullets.size()==1 and lab.bullets[0].pos.is_equal_approx(expected),
				"wrap only crossed axes at a corner, vertical sign %d overshoot %d"%[sign_y,extra])
			lab.clear_rounds()
			lab.tick += 1
	lab.fx = null
	lab.clear_rounds()

func sonic_anchor() -> void:
	var p := lab.ship.pacts
	var saved := p.pieces.duplicate()
	var layers := p.layers.duplicate()
	var ram := Game.Model.Pacts.RAM
	p.pieces[ram] = 6
	p.pieces[Game.Model.Pacts.HEAT] = 6
	p.layers[ram] = 240
	p.layers[Game.Model.Pacts.HEAT] = 177
	var frame := Live.Frame.new()
	var data := Live.Wire.unpack(Live.capture(lab,704,22100),true)
	check(frame.decode(data,704),"sonic view anchor")
	check(((frame.options>>Live.Frame.HEAT_SHIFT)&255)==177,"radiator growth survives simultaneous sonic wake")
	var code := frame.sonic_state()
	check((code&255)==241 and (code&Live.Sonic.MIXED)!=0 and (code&Live.Sonic.ADVANCED)!=0,"preserve sonic layers and mixed build across wire")
	p.pieces[ram] = 0
	check(Live.Sonic.state(p,true,0)==0,"boost without ram has no pressure front")
	p.pieces = saved
	p.layers = layers

func faction_anchor() -> void:
	var p := lab.ship.pacts
	for id in 6:
		p.pieces[id] = 6
		p.layers[id] = 240
	var d := lab.sector
	var unit := d.units[0]
	unit.etch.apply(Vector2.UP)
	unit.etch.contact(1)
	unit.scorch.times.assign([d.style.now-100,d.style.now-2])
	d.pulse = 1
	d.sustaining_time = true
	lab.factions.read(p,d.pulse,true,0,lab.tick)
	lab.factions.payment = lab.tick-5
	lab.feedback.clear()
	lab.feedback.receive("hit",unit.p,Vector2.UP,lab.tick,lab.ship.tune,true,false,true,7)
	d.explosions.clear()
	d.explosions.append({"p":unit.p,"r":unit.radius,"life":14,"axis":Vector2.LEFT,"etched":Vector2.UP})
	var packet := Live.capture(lab,705,22400)
	var data := Live.Wire.unpack(packet,true)
	var frame := Live.Frame.new()
	check(frame.decode(data,705),"six-faction capture")
	check(frame.sector.explosions[0].etched==Vector2.UP,"etched debris follows the original seam")
	view.reset(2)
	check(view.accept(packet,705,29400,Vector2(1280,720)),"late join into mixed effects")
	view.set_process(false)
	if graphical:
		await RenderingServer.frame_post_draw
		var fleet := view.fleet_art
		var light := fleet.lights[0]
		var center := fleet.to_global(view.feedback.events[0].origin)
		check(Vector2(light.x,light.y).is_equal_approx(center),"reflected light follows the spectator's translated arena")
		check(is_equal_approx(light.z*pow(83*view.scale.x,2),1.0),"reflection radius scales with the arena")
		view.finishing = true
		view.present(29480)
		await RenderingServer.frame_post_draw
		check(fleet.reflections.get_shader_parameter("count")==0,"a reflection expires on a frozen hull")
	var paint := view.factions
	check(paint.advanced==63 and paint.mixed and paint.sustaining and paint.free and paint.payment==lab.tick-5,"coincident overdrive, Fold and debt")
	var copy := frame.sector.units[0]
	check(copy.etch.stacks==unit.etch.stacks and copy.etch.pulse==6 and copy.etch.axis.dot(Vector2.UP)>0.99,"etch belongs to the hit component")
	check(copy.scorch.times==[frame.tick-100,frame.tick-2] and unit.scorch.times.size()==2,"both jet hits preserved without retiring local timers")
	check(frame.flashes.values()[0].facets==7,"crystal and echo share the hit")
	data[17][-1][9] = 255
	check(not Live.Frame.new().decode(data,705),"unknown marked component rejected")
	view.reset(3)
	check(not paint.mixed and paint.fold==0 and paint.chrono==0,"no old armour or echoes on spectator switch")

func relay_show() -> void:
	view.audio = lab.audio
	lab.fx = Game.ModuleFX.new(lab,Game.ModuleFX.Run.new())
	lab.fx.now = lab.tick
	for kind: int in [52,107,127]:
		lab.fx.rays.clear()
		lab.feedback.clear()
		if kind==52:
			for i in Live.EVENT_HISTORY: view.seen[i] = true
			lab.feedback.receive("nova",lab.ship.pos,Vector2.UP,lab.tick,lab.ship.tune,false)
		lab.fx.glow(lab.ship.pos,lab.ship.pos+Vector2.RIGHT*260,"ffffff",24,20,kind)
		lab.fx.rays.back().merge({"slots":1,"threads":10,"contacts":[lab.ship.pos],"first":kind!=52})
		var packet := Live.capture(lab,709,22500)
		check(view.accept(packet,709,29500,Vector2(1920,1080)),"relay show accepted")
		view.set_process(false)
		view.present(29501)
		if graphical: await RenderingServer.frame_post_draw
		var show_fx := view.clock_show
		if kind==52:
			check(view.seen.size()==Live.EVENT_HISTORY and not view.seen.has(0),"special events share the playback history limit")
			check(show_fx!=null and show_fx.active and show_fx.stage.full and not show_fx.hold_world(),"relay visual only")
			if show_fx:
				check(show_fx.stage.rays.size()==1,"single replay of pilot event")
				check(show_fx.veil.get_canvas_layer_node()==view.get_canvas_layer_node() and show_fx.veil.size==view.sector.arena_size,"time stop covers the viewed arena")
				var center: Vector2 = show_fx.post.get_shader_parameter("origin")
				var ship := view.hull.get_global_transform_with_canvas().origin
				check(center.is_equal_approx(get_viewport().get_final_transform()*ship),"relay time stop follows the observed ship")
				check_relay_tail(show_fx)
				check_interrupted_volley(show_fx,packet)
		else:
			check(view.latest.beams[0].first,"signature streamed on the triggering ray")
			check((not show_fx or not show_fx.active) and not lab.audio.music.clock_held,"only Chrono stops time")
		view.reset(4)
		check(not lab.audio.music.clock_held and (not show_fx or not show_fx.active),"release on relay handoff")
	var fx := lab.fx
	fx.r.slots[0] = fx.r.card(52,true)
	fx.r.rebuild()
	fx.pulse_age = 420
	fx.rays.clear()
	fx.heat.thunder_end = lab.tick+150
	fx.heat.thunder_at = lab.tick+5
	fx.heat.arc = lab.tick+40
	fx.flight.bubbles.append({"pos":Vector2(155,-2),"expires":lab.tick+175})
	fx.flight.bubble_until = lab.tick+100
	fx.flight.owed = 5
	fx.flight.due = lab.tick+100
	fx.hull.wedge_end = lab.tick+14
	fx.hull.blocks = 2
	fx.wheel_at = lab.tick-2
	fx.terminal.reserve = 40
	fx.terminal.frost = 60
	fx.r.progress["107:"] = 9.0
	fx.hull.tether = lab.ship.pos+Vector2(122,76)
	fx.hull.anchor_until = lab.tick+60
	fx.exhaust.rings.append({"pos":lab.ship.pos,"left":lab.tick-1,"end":lab.tick+90})
	check(view.accept(Live.capture(lab,710,22600),710,29600,Vector2(1920,1080)),"relay equipment anchor")
	view.set_process(false)
	if graphical: await RenderingServer.frame_post_draw
	check(view.clock_show.charging_remote and view.clock_show.stage.stored==7 and not view.clock_show.active,"seven stored beams do not fire during relay")
	check(view.fx.hull.blocks==2 and view.fx.flight.bubbles.size()==1 and view.fx.heat.thunder_at==lab.tick+5,"relay shield attachments")
	check(view.fx.flight.due==lab.tick+100 and view.fx.wheel_at==lab.tick-2,"relay ship timers")
	view.reset(5)
	check(not view.clock_show.charging_remote,"charge cleared on handoff")
	lab.fx = null
	view.audio = null

func check_relay_tail(show_fx: Live.ClockShow) -> void:
	var last := view.play_tick
	view.present(29700)
	check(show_fx.stage.clock==0 and view.feedback.contrast>0,"a network stall holds the observed impact")
	view.steady = true
	check(show_fx.stage.reduce and is_equal_approx(show_fx.post.get_shader_parameter("weak"),0.16),
			"a held volley responds to reduced flashes without a packet")
	view.steady = false
	check(not show_fx.stage.reduce and not show_fx.stage.rays[0].played and show_fx.stage.clock==0,
			"changing motion preferences cannot fire a held volley")
	if graphical:
		check(view.sky.get_shader_parameter("impact")>0,"last impact reached the spectator sky")
	view.finishing = true
	view.present(29900)
	check(show_fx.stage.rays[0].played,"the final volley fires after the last packet")
	view.present(30400)
	check(not lab.audio.music.clock_held and show_fx.released,"the last volley releases the music before handoff")
	check(view.feedback.events.is_empty() and view.play_tick==last,"only presentation advances after the final anchor")
	if graphical:
		check(view.sky.get_shader_parameter("impact")==0 and view.sky.get_shader_parameter("wave_a")==Vector4.ZERO,"impact and wave fade together")
	view.present(31000)
	check(not show_fx.active and not show_fx.veil.visible,"the final volley clears without another packet")

func check_interrupted_volley(show_fx: Live.ClockShow,packet: PackedByteArray) -> void:
	var viewport := Vector2(1920,1080)
	var start := lab.tick
	view.reset(3)
	check(view.accept(packet,709,32000,viewport),"a new battle starts its own full volley")
	view.set_process(false)
	var first := show_fx.stage.rays[0]
	lab.tick += 4
	lab.fx.now = lab.tick
	lab.fx.glow(lab.ship.pos,lab.ship.pos+Vector2.RIGHT*260,"ffffff",24,20,52)
	lab.fx.rays.back().merge({"slots":2,"threads":10,"contacts":[lab.ship.pos]})
	check(view.accept(Live.capture(lab,709,23200),709,32700,viewport),"second lance after a paused sender")
	view.set_process(false)
	check(show_fx.stage.full and show_fx.veil.visible and lab.audio.music.clock_held,
			"the second lance keeps the full clock treatment through a stream gap")
	check(show_fx.stage.rays.size()==2 and show_fx.stage.rays[0]==first and not first.played,
			"the held first lance survives without being launched twice")
	lab.tick += 45
	lab.fx.now = lab.tick
	lab.fx.rays.clear()
	check(view.accept(Live.capture(lab,709,24000),709,33500,viewport),"fresh anchor after the discharge")
	check(not show_fx.active and not lab.audio.music.clock_held,"an expired volley cannot hold a later stream")
	lab.tick = start
	lab.fx.now = start

func module_anchor() -> void:
	const M := Live.Frame.DisplayState
	const B := Live.Frame.Audio.Bank
	var r := Game.ModuleFX.Run.new()
	for i in 4: r.slots[i] = r.card([74,88,115,119][i],true)
	r.rebuild()
	lab.fx = Game.ModuleFX.new(lab,r)
	var f := lab.fx
	f.now = lab.tick
	f.guns.stars = 2
	f.guns.star_ticks = 17
	f.flight.owed = 16.
	f.flight.receipts = 1
	f.flight.due = lab.tick+114
	f.flight.sand = 9
	f.flight.sand_end = lab.tick+420
	var target := lab.sector.units[0]
	f.dials[target] = {"end":lab.tick+173,"bonus":.1}
	f.accent("glass_flip")
	f.accent("glass_flip")
	f.sound_ticks.star_load = lab.tick-5
	f.sound_ticks.wing_pair = lab.tick-6
	f.sound_ticks.steam_bank = lab.tick+1
	var path := Live.Frame.Trail.new()
	var wake := Live.Frame.Trail.Segment.new()
	wake.jet = true
	wake.track = 10
	wake.target = target
	path.segments.append(wake)
	var cloud := Live.Frame.Trail.Cloud.new()
	cloud.segment = wake
	cloud.velocity = Vector2.RIGHT*200
	path.clouds.append(cloud)
	var data := Live.Wire.unpack(Live.capture(lab,724,23100),true)
	data[13] = Live.Frame._trail(path,lab.sector.units)
	path.free()
	var frame := Live.Frame.new()
	check(frame.decode(data,724),"equipment anchor with an in-flight target")
	var marks := Live.Frame.HULL_FIELDS.size()
	var show := frame.panel
	check(M.MAXIMA.size()==M.SIZE and show.size()==M.SIZE and show[M.STAR]==113
			and show[M.SAND]==9 and show[M.SAND_LEFT]==140,"partial magazine and full seven-second hourglass")
	check(show[M.BILL_GRADE]==2 and show[M.BILL_LEVEL]==80,"two unpaid eight-point stubs after one clearance")
	check(frame.accents=={"glass_flip":lab.tick,"star_load":lab.tick-5},"sparse recent audio only, even for a muted pilot")
	check(frame.dials.size()==1 and frame.dials.get(frame.sector.units[0],{}).get("end",0)==lab.tick+173,"remaining vulnerability follows the sampled component")
	frame.show_trail(view.trail)
	check(view.trail.clouds.size()==1 and view.trail.clouds[0].segment.target==frame.sector.units[0]
			and view.trail.clouds[0].segment.track==10,"guided wake retains its own target and time left")
	var old := data.duplicate(true)
	old[13].pop_back()
	old[17].remove_at(marks)
	var legacy := Live.Frame.new()
	check(legacy.decode(old,724) and legacy.panel==M.blank() and legacy.accents.is_empty(),"frames without optional instruments still decode")
	for bytes: PackedByteArray in [PackedByteArray([0]),PackedByteArray([B.CLIPS.size(),0]),
			PackedByteArray([0,B.HISTORY]),PackedByteArray([0,1,0,2])]:
		var bad := data.duplicate(true)
		bad[17][marks][1] = bytes
		check(not Live.Frame.new().decode(bad,724),"bad accent age, code, duplicate or truncation")
	for bytes: PackedByteArray in [PackedByteArray([0,241]),PackedByteArray([0,0]),
			PackedByteArray([0,1,0,1]),PackedByteArray([255,2]),PackedByteArray([1])]:
		var bad := data.duplicate(true)
		bad[17][marks][2] = bytes
		check(not Live.Frame.new().decode(bad,724),"bad dial range or duration")
	for bytes: PackedByteArray in [PackedByteArray(),PackedByteArray([255]),PackedByteArray([255,1]),
			PackedByteArray([0,1]),PackedByteArray([1,0]),PackedByteArray([1,91])]:
		var bad := data.duplicate(true)
		bad[13][5] = bytes
		check(not Live.Frame.new().decode(bad,724),"invalid guided target or missing segment")
	var broken := data.duplicate(true)
	broken[17][marks][0][M.SAND] = 10
	check(not Live.Frame.new().decode(broken,724),"impossible number of sand grains")
	broken[17][marks][0] = M.blank().slice(1)
	check(not Live.Frame.new().decode(broken,724),"incomplete instruments")
	view.reset(2)
	view.audio = lab.audio
	view.fx.panel = show
	view.fx.dials = frame.dials.duplicate()
	view.latest = frame
	lab.audio.deadlines.steam_bank = 4321
	view.reset(2)
	check(view.fx.panel==M.blank() and view.fx.dials.is_empty() and view.trail.clouds.is_empty()
			and not lab.audio.deadlines.has("steam_bank"),"reanchoring the same seat cannot keep the old layer")
	view.audio = null
	f.reset_batch()
	check(f.dials.is_empty() and f.sound_ticks.is_empty(),"no transient state leaks into the next batch")
	lab.fx = null

func anchors() -> void:
	# A fresh anchor, without an earlier baseline, must restore upgraded
	# controls, the last leak counter and the detached boss part pose.
	lab.ship.tune.turn = 720.0
	lab.ship.tune.gimbal = not Game.Sector.Model.Tuning.BASE.gimbal
	var effect := Live.Feedback.Flash.new("collapse")
	effect.encounter = "D"
	effect.anchors.append(Vector2(140,210))
	effect.radius = 86
	effect.life = 1.18
	lab.feedback.clear()
	lab.feedback.events.append(effect)
	var counts := PackedByteArray([0,2,0,1])
	var data := Live.Wire.unpack(Live.capture(lab,702,22000,counts),true)
	var snap := Live.Frame.new()
	check(snap.decode(data,702),"independent view anchor")
	check(data.size()==27 and data[0]==702 and data[2]==22000,"retain the published frame layout")
	for column in data.size():
		var missing := data.duplicate()
		missing[column] = null
		check(not Live.Frame.new().decode(missing,702),"required frame column %d"%column)
	for field: int in [Live.Frame.Field.DUEL,Live.Frame.Field.SHIP]:
		var missing := data.duplicate(true)
		missing[field][0] = null
		check(not Live.Frame.new().decode(missing,702),"only tuning fields can omit a default in flight state")
	for value: Variant in [0.0,-1.0,20001.0,true]:
		var invalid := data.duplicate(true)
		invalid[Live.Frame.Field.TUNING][Live.Frame.MOTION.find("turn")] = value
		check(not Live.Frame.new().decode(invalid,702),"invalid turn override "+str(value))
	var trailing := data.duplicate(true)
	trailing[Live.Frame.Field.HULL].append(null)
	check(not Live.Frame.new().decode(trailing,702),"unexpected trailing instrument field")
	check(snap.tally==counts and snap.craft.tune.turn==720.0 and snap.craft.tune.gimbal==lab.ship.tune.gimbal,"restore per-seat counters and tuning")
	var pose: Live.Feedback.Flash = snap.flashes.get(effect.get_instance_id())
	check(pose!=null and pose.anchors==effect.anchors and pose.radius==86 and pose.encounter=="D","restore collapse")
	data[21][0][24] = 255
	check(not Live.Frame.new().decode(data,702),"unknown impact kind")
	data[21][0] = data[21][0].slice(2)
	check(not Live.Frame.new().decode(data,702),"truncated impact record")

func dock_packets() -> void:
	var port := preload("res://src/coop/PortView.gd").new()
	add_child(port)
	var sender := preload("res://src/coop/Party.gd").new()
	var run := port.Run.new()
	run.stock_rng.seed = 987
	run.roll_bans()
	run.enter()
	run.progress["7:"] = 1.0000001
	var sample := port.snapshot(run)
	var packet := sender.Wire.pack(["dock_view",5,sample])
	var decoded := sender.Wire.unpack(packet)
	check(port.valid(decoded[2]),"round trip dock fields")
	check(sample[13]==-1 and not sample[1][0][3],"retired dock fields keep their wire positions")
	var older := sample.duplicate(true)
	older[13] = 0
	older[1][0][3] = true
	older[1][0][4] = 21
	check(port.valid(older),"existing peers may still populate the unused shelf fields")
	var invalid := sample.duplicate(true)
	invalid[0][0][0] = 165
	check(not port.valid(invalid),"unknown plugin rejected")
	invalid = sample.duplicate(true)
	invalid[2] = [[0],1]
	check(not port.valid(invalid),"empty discovery card rejected")
	sender.room.create("test",1,"A",123)
	sender.room.add(2,"B")
	sender.self_id = 1
	sender.room.s.stage = "dock"
	for id: int in [1,2]:
		sender.room.s.pilots[id].strategy = id
		sender.room.s.pilots[id].life = sender.room.Plans.limit(id)
	sender.room.s.seq = 5
	sender.watching = 2
	sender._message(2,decoded)
	check(sender.dock_inbox.is_empty(),"living pilot cannot spectate dock")
	sender.room.s.pilots[1].life = 0
	sender._message(1,decoded)
	sender._message(2,["dock_view",4,sample])
	check(sender.dock_inbox.is_empty(),"unselected pilot or old wave rejected")
	sender._message(2,decoded)
	check(sender.dock_inbox.size()==1,"selected pilot accepted")
	port.accept(older,sender.room.s,2)
	check(port.r.offers==run.offers and not port.r.config.has(82),"legacy shelf data cannot reactivate a retired configuration")
	port.free()

class MarketPeer extends "res://src/coop/Party.gd":
	var messages := {}

	func _send(id: int, event: Array) -> bool:
		messages.get_or_add(id,[]).append(Wire.unpack(Wire.pack(event)))
		return true

func fitting_packets() -> void:
	var sender := MarketPeer.new()
	sender.self_id = 1
	sender.room.create("refit",1,"A",914)
	sender.room.add(2,"B")
	var state := sender.room.s
	state.stage = "dock"
	state.seq = 4
	state.wave = 3
	state.pilots[1].life = 24
	state.pilots[2].life = 27
	var viewer := MarketPeer.new()
	viewer.room = sender.room
	viewer.self_id = 2
	var run := Game.Run.new()
	run.cooperative = true
	run.set_bans([1,3,4,6,9,13,16])
	run.wave = 3
	run.slots[0] = run.card(46,true)
	run.slots[1] = run.card(107)
	run.slots[7] = run.card(72)
	run.slots[9] = run.card(28)
	run.p.layers[0] = 41
	run.p.layers[5] = 56
	run.rebuild()
	sender.publish_fittings(run)
	var packet: Array = sender.messages[2][0]
	viewer._message(1,packet)
	var sheet := viewer.fitting_of(1)
	check(sheet.size()==2 and sheet[0].size()==8 and sheet[0][0]==[46,true,run.tags(0),true],"only the eight fitted sockets, with rank and badges")
	check(sheet.size()==2 and sheet[1]==[[0,41,3,false],[7,0,2,false]],"active layers include zero and exclude dormant stacks")
	check(viewer.dock_inbox.is_empty() and sender.dock_viewers.is_empty() and not viewer.watching,"inspection is independent of market viewing")
	for bad: Array in [[4000,true,[],true],[1,4,[],false],[1,false,[19],false],[1,true,"",true]]:
		var malformed := packet.duplicate(true)
		malformed[3][0][0] = bad
		viewer._message(1,malformed)
		check(viewer.fitting_of(1)==sheet,"invalid module cannot replace an accepted fitting")
	for bad: Array in [[0,-4,3,false],[7,5,1,false],[6,1,10,false],[22,2,2,false]]:
		var malformed := packet.duplicate(true)
		malformed[3][1][0] = bad
		viewer._message(1,malformed)
		check(viewer.fitting_of(1)==sheet,"invalid stack cannot replace an accepted fitting")
	run.slots[9] = {}
	run.p.funds = 400
	sender.publish_fittings(run)
	check(sender.messages[2].size()==1,"private cargo or money changes do not publish a new fitting")
	run.slots[7] = {}
	run.rebuild()
	sender.publish_fittings(run)
	check(sender.messages[2].size()==2,"immediate update on a changed mount")
	viewer._message(1,sender.messages[2][1])
	check(viewer.fitting_of(1)[0][7].is_empty() and viewer.fitting_of(1)[1]==[[7,0,2,false]],"unequip removes the deactivated protocol")
	sender.now += 2200
	sender.publish_fittings(run)
	check(sender.messages[2].size()==3,"reconnect catches up without an inventory change")
	state.seq += 1
	viewer._message(1,packet)
	viewer._message(1,["fittings","other",state.seq,sheet])
	viewer._message(3,["fittings",state.id,state.seq,sheet])
	check(viewer.fitting_of(1).is_empty() and not viewer.fittings.has(3),"room and phase scope reject old or unknown pilots")
	viewer._forget_seat(1)
	check(viewer.fittings.is_empty(),"departing pilots leave no cached fitting")

func market_quotes() -> void:
	var port := preload("res://src/coop/PortView.gd").new()
	add_child(port)
	var run := Game.Run.new()
	run.choose_strategy(run.Strategy.TRADE)
	run.set_bans([1,2,5,8,9,10,14])
	run.stock_rng.seed = 404
	run.enter()
	run.p.funds = 100
	run.slots[0] = run.card(1,true)
	run.slots[6] = run.card(50)
	run.rebuild()
	for i in 4: run.replace_offer(i,[5,72,78,16][i])
	check(run.add_badge(0,run.P.ETCH) and run.use_strategy([0,0]),"exchange a badged elite for a shelf model")
	check(run.buy(1) and run.buy(2) and run.uses[50]==2,"use both purchase discounts")
	var seller := MarketPeer.new()
	seller.self_id = 1
	seller.room.create("market",1,"A",912)
	seller.room.add(2,"B")
	seller.room.add(3,"C")
	var state := seller.room.s
	state.stage = "dock"
	state.seq = 2
	state.bans = run.bans
	state.wave = run.wave
	state.pilots[1].strategy = run.strategy
	state.pilots[1].life = 2
	for id: int in [2,3]: state.pilots[id].life = 0
	var viewer := MarketPeer.new()
	viewer.self_id = 2
	viewer.room = seller.room
	viewer.watching = 1
	viewer.radio.links[1] = {}
	viewer._pulse()
	for msg: Array in viewer.messages[1]: seller._message(2,msg)
	seller._message(3,["watch",1,2])
	seller._message(3,["watch_market",1])
	var base := port.snapshot(run)
	seller.publish_dock(base,port.market_quotes(run))
	check(seller.messages[3]==[["dock_view",2,base]] and base.size()==17,"legacy viewers and stale capability requests keep the original shape")
	viewer._message(1,seller.messages[2][0])
	var full: Array = viewer.dock_inbox[0][1]
	port.accept(full,state,1)
	check(port.r.price(3)==run.price(3),"viewer sees the price after consuming both discounts")
	check(port.r.offer_elite(0) and port.r.offer_tags(0)==run.offer_tags(0),"viewer sees the traded rank and extra badge")
	for bad: Array in [[-1,true,[1]],[1,true,[999]],[3,1,[]],[2,false,null]]:
		var malformed := full.duplicate(true)
		malformed[-1][0] = bad
		check(not port.valid(malformed),"invalid public offer rejected "+str(bad))
	port.accept(base,state,1)
	check(not port.r.offer_elite(0) and run.P.ETCH not in port.r.offer_tags(0),"a legacy update clears prior trade details")
	seller._message(2,["watch",0,2])
	seller._message(2,["watch_market",2])
	check(not seller.dock_viewers.has(2),"requesting an extension never starts a subscription")
	port.free()

func drift_replay() -> void:
	var logbook := Live.Span.Logbook.new()
	var a := Live.Frame.new()
	var b := Live.Frame.new()
	var pilot := b.craft
	pilot.vel = Vector2.RIGHT*450
	var bend := Vector2.RIGHT.rotated(deg_to_rad(60))
	for t in 4:
		var aim := bend if t<2 else Vector2.DOWN
		var push := aim if t==0 else Z
		pilot.step(Z,aim,false,push)
		logbook.command(pilot,Z,aim,false,push,false,false,false,INF,false)
	b.controls = logbook.controls
	b.tick = 4
	var span := Live.Span.new(a,b)
	var observer := Live.Frame.Model.new()
	check(span.pilot(observer,1)==9 and observer.drift_ready,"spectator sees an immediate ordinary drift")
	check(span.pilot(observer,3)==7 and observer.drift_ready,"later steering cannot change the flare grade")
	check(span.pilot(observer,4)==6,"anchor retains the fading flare")
	check(b.controls.size()==4*logbook.STRIDE,"drift lights fit the existing input history")

func rebound_replay() -> void:
	for hit: int in [1,5,12]:
		var history := Live.Span.Logbook.new()
		var a := Live.Frame.new()
		var b := Live.Frame.new()
		b.tick = history.HISTORY
		a.sector.arena_size = Vector2(2240,1260)
		b.sector.arena_size = a.sector.arena_size
		a.craft.vel = Vector2(950,180)
		b.craft.vel = a.craft.vel
		var track := PackedVector2Array([Z])
		for step in range(1,b.tick+1):
			b.craft.step(Vector2.UP,Vector2.RIGHT,false,Z)
			history.command(b.craft,Vector2.UP,Vector2.RIGHT,false,Z,false,false,false,INF,false)
			if step==hit:
				# Contacts are resolved after recording input. A moving
				# surface changes the kick and consumes part of this step.
				b.craft.rebound_from_hull(Vector2.RIGHT,Vector2.RIGHT*310)
				b.craft.pos.x -= 9
			track.append(b.craft.pos)
		b.controls = history.controls
		var span := Live.Span.new(a,b)
		var observer := Live.Frame.Model.new()
		for step in track.size():
			span.pilot(observer,step)
			check(observer.pos.distance_to(track[step])<0.01,"spectator follows impact at %d, tick %d"%[hit,step])

func lost_input_replay() -> void:
	var observer := Live.Frame.Model.new()
	for gap: int in [4,12,16,24]:
		var history := Live.Span.Logbook.new()
		var a := Live.Frame.new()
		var b := Live.Frame.new()
		a.tick = 100
		b.tick = a.tick+gap
		a.craft.shot = true
		var known := [0]
		for step in range(1,gap+1):
			b.craft.shot = step in [2,gap-6,gap]
			history.command(b.craft,Z,Vector2.RIGHT,true,Z,false,false,false,INF,false)
			if b.craft.shot and gap-step<history.HISTORY: known.append(step)
		b.controls = history.controls
		var span := Live.Span.new(a,b)
		var observed := []
		for step in gap+1:
			span.pilot(observer,step)
			if observer.shot: observed.append(step)
		check(observed==known,"only recorded shots survive a %d-tick packet gap: %s"%[gap,observed])

func hunter_rounds() -> void:
	var source := Game.Sector.new()
	var viewer := Game.Sector.new()
	var b := source.spawn(Game.Sector.Kind.DIRECT,Z,Vector2(300,20),10,1,360)
	b.seeking = true
	b.wake = PackedVector2Array([Vector2(-10,0),Vector2(-5,0)])
	source.spawn(Game.Sector.Kind.DIRECT,Z,Vector2.RIGHT,10,1,360)
	var packet := Live.Frame.Ordnance.threats(source)
	check(packet.size()==2*Live.Frame.Ordnance.THREAT and Live.Frame.Ordnance.restore_threats(packet,viewer,{}),"fixed-width seeker sample")
	check(viewer.active.size()==2 and viewer.active[0].seeking and viewer.active[0].curve>0 and not viewer.active[1].seeking,"viewer distinguishes hunter fire from ordinary rounds")

func _ready() -> void:
	hunter_rounds()
	projectile_history()
	drift_replay()
	rebound_replay()
	lost_input_replay()
	dock_packets()
	fitting_packets()
	market_quotes()
	graphical = DisplayServer.get_name()!="headless"
	add_child(lab)
	lab.set_physics_process(false)
	lab.manual = false
	lab.audio.muted = true
	var overlay := CanvasLayer.new()
	overlay.layer = 11
	add_child(overlay)
	overlay.add_child(view)
	if graphical: sky_warning()
	impact_sounds()
	stream_restart()
	wake_sampling()
	wrapped_projectile()
	var rng := RandomNumberGenerator.new()
	rng.seed = 327
	var epoch := 0
	for key: String in ["","K","J","D","O","A","R","Y"]:
		epoch += 1
		view.reset(2)
		var hp := Rules.boss_hp(key,15,4) if key!="" else 0
		var lane := {"seat":2,"groups":[key] if hp else ["SV","HMLgEv"],"hull":2.0,"hit":1.0,
			"basis":Rules.boss_hp(key,15,1) if hp else 0,"cap":hp,"extra":2,"bounty":3}
		var plan := Voyage.new(15 if hp else 9,rng,key,null,0,0,lane)
		lab.flow.launch(plan)
		var d := lab.sector
		lab.waiting = false
		if d.boss:
			d.boss.phase = d.boss.titles.size()
			d.boss.core.hp = floori(d.boss.core.cap*0.26)
		else:
			lab.ship.pacts.pieces[Game.Model.Pacts.RAM] = 6
			lab.ship.pacts.layers[Game.Model.Pacts.RAM] = 240
			lab.ship.pacts.pieces[Game.Model.Pacts.HEAT] = 6
			lab.ship.pacts.layers[Game.Model.Pacts.HEAT] = 180
			lab.ship.energy = 4
			lab.ship.vel = Vector2(740,230)
		for step in 600:
			d.protected_ticks = 100
			if not hp and d.wave==0 and not d.relief:
				for u in d.units: d.kill(u)
			lab.advance(Z,Vector2.RIGHT,step%10<3,Z)
			if key=="D" and step==154: d.kill(d.boss.joints[1])
			# Stay within the 30-tick anchor window. Keep a sample immediately
			# after the detached joint as well as the regular cast samples.
			if step%24==1 or (key=="D" and step==157):
				sample(key,epoch)
				if graphical: await RenderingServer.frame_post_draw
			if _report.failures>8: break
		if _report.failures>8: break
		if d.boss: await phase_samples(key,epoch)
		elif not hp: check(d.wave==1 and not d.relief and d.escorts()==6,"both lane batches arrived")
	network_flight()
	anchors()
	warning_anchor()
	sonic_anchor()
	await faction_anchor()
	await relay_show()
	module_anchor()
	inbound_anchor()
	relay_exit()
	watch_choice()
	print("Feed frames ",frames," largest ",maximum," bytes")
	await lab.audio.shutdown()
	finish_suite()
