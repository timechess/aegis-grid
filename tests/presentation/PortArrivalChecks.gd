extends "res://tests/fixtures/TestTree.gd"

# Run headless or with the renderer. Keep profiles in memory and step just
# the presentation clock, independently of the host machine's frame rate.
const Game := preload("res://src/app/Game.gd")
const Driver := preload("BridgeDriver.gd")
const Party := preload("res://src/coop/Party.gd")
const Run := Game.Run
const S := Run.Strategy
var lab := Game.new()

func _initialize() -> void:
	run.call_deferred()

func click(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	for down: bool in [true,false]:
		event.pressed = down
		lab.flow.handle(event)

func cancel_press(at: Vector2,repeat := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	event.double_click = repeat
	lab.flow.handle(event)
	if not repeat: event.position = Vector2(951,861)
	event.pressed = false
	lab.flow.handle(event)

func review() -> void:
	var b := lab.flow.bans
	var chart := b.chart
	var r := b.run
	var restrictions := r.bans.duplicate()
	check(chart.major.size()==3 and chart.silent.size()==3 and chart.secondary.size()==8 and chart.limited.size()==4,"separate core and partial restrictions")
	for t in Run.P.NAMES.size():
		var count := 0
		for n: int in Run.DATA:
			if t in r.available_tags(n): count += 1
		check(b.remaining[t]==count and chart.stock[t].size()==count,"surviving modules for protocol %d"%t)
		check(chart._point(b,chart.position[t])==t,"each projected protocol has its own hit area")
	var live := chart.major[0]
	click(chart.position[live]+b.offset)
	check(not b.details and chart.pinned==live,"lock the inventory of an open core")
	Driver.key(lab,KEY_DOWN)
	check(chart.pinned in chart.secondary,"moving down reaches the open secondary track")
	Driver.key(lab,KEY_UP)
	check(chart.pinned==live,"moving up returns to the nearest core")
	var cut := chart.silent[0]
	click(chart.position[cut]+b.offset)
	check(b.details and chart.pinned==cut and not b.remaining[cut],"restricted core opens its own column")
	Driver.key(lab,KEY_DOWN)
	check(chart.item==r.excluded[cut].front(),"inspect first restricted item")
	Driver.key(lab,KEY_UP)
	check(chart.item==r.excluded[cut].back(),"inspect last restricted item")
	Driver.key(lab,KEY_TAB)
	check(not b.details and not chart.item and chart.pinned<0,"leaving the list releases its focus")
	cancel_press(b.CTA.get_center()+b.offset)
	check(not b.selecting and r.bans==restrictions and not r.strategy,"releasing outside cannot advance")
	if not lab.steady:
		b._process(.1)
		b._process(.1)
		Driver.key(lab,KEY_TAB)
		b._process(.025)
		Driver.key(lab,KEY_TAB)
		check(not b.details and b.previous!=b.EXCLUSIONS,"a double switch never paints an unseen sheet at full intensity")
	else:
		check(b.previous<0 and not b.is_processing(),"steady mode has no lingering motion")

func parked() -> void:
	var d := lab.flow.dock
	var a := d.arrival
	var pos := a.BERTH+(a.size-a.FRAME)*0.5
	check(not a.visible and not a.is_processing(),"arrival released input")
	check(d.ship.position.is_equal_approx(pos) and d.ship.scale.is_equal_approx(a.PARKED) and is_equal_approx(d.ship.rotation,a.ATTITUDE),"the fitted projection settles at its anchor")

func opening(kind: int,reduced: bool) -> void:
	var f := lab.flow
	var b := f.bans
	var d := f.dock
	lab.steady = reduced
	check(Driver.solo(lab,kind) and f.session.prompt=="difficulty","bridge opens the correct solo route")
	Driver.confirm(lab)
	check(b.visible and not b.selecting and not d.visible and not f.bridge.departing,"manifest before departure")
	if not b.visible: return
	var r := lab.campaign
	var draw := r.bans.duplicate()
	check(r.mode==kind and draw.size()==7 and r.wave==0 and not r.strategy and not r.defense,"no early port or defense")
	var stock := 0
	for count in b.counts: stock += count
	check(stock==Run.DATA.size()-r.blocked.size(),"tier counts reflect this draw")
	review()
	click(b.TOGGLE.get_center()+b.offset)
	check(b.details and not b.selecting,"inspect excluded modules")
	click(b.CTA.get_center()+b.offset)
	check(b.selecting and not b.details and not r.strategy,"selector follows the detailed view")
	var p := b.plans
	cancel_press(p.OK.get_center()+b.offset,true)
	cancel_press(p.OK.get_center()+b.offset)
	check(b.selecting and not r.strategy and not r.wave,"the advancing double click and a cancelled click cannot commit the first strategy")
	var ids := p.ids.duplicate()
	var ordered := ids.duplicate()
	ordered.sort()
	check(ordered==S.candidates([]),"every current strategy appears exactly once")
	check(not p.PASS.intersects(p.OK) and not p.PASS.intersects(b.TOGGLE),"pass, inspect and confirm use separate targets")
	for i in ids.size():
		for j in range(i):
			check(not p.cell(ids[i]).intersects(p.cell(ids[j])),"curved strategy rows have unique click targets %d/%d"%[i,j])
	var look := InputEventMouseMotion.new()
	look.position = p.cell(S.REMOTE).get_center()+b.offset
	f.handle(look)
	if not reduced:
		b._process(.034)
		check(not p.preview and p.focus!=S.REMOTE,"crossing a contact cannot replace the locked strategy")
		b._process(.06)
	check(p.preview==S.REMOTE and p.focus!=S.REMOTE,"a settled pointer previews without committing")
	look.position = p.OK.get_center()+b.offset
	f.handle(look)
	check(not p.preview and p.focus==ids[0],"pointing at commit restores the locked strategy")
	for j in ids.size():
		var point := p.cell(ids[j]).get_center()
		check(p._point(point)==ids[j] and not p.cell(ids[j]).intersects(p.OK),"strategy hit area stays off the commit control")
		click(point+b.offset)
		check(p.focus==ids[j] and p.serial(ids[j])=="%02d"%(j+1) and not r.strategy,"selectable position %d"%j)
	Driver.key(lab,KEY_ESCAPE)
	check(b.visible and not b.selecting and r.bans==draw,"review preserves draw")
	Driver.key(lab,KEY_ENTER)
	Driver.key(lab,KEY_RIGHT)
	check(b.selecting and p.focus==p.groups[0][-2],"the lowest core wraps horizontally to the nearest active contact")
	Driver.key(lab,KEY_DOWN)
	check(p.focus==p.groups[0][-1],"last active strategy")
	Driver.key(lab,KEY_DOWN)
	check(p.focus==ids[0],"wrap within an arc")
	Driver.key(lab,KEY_RIGHT)
	check(p.focus==p.groups[1][0],"neighboring track follows the current bearing")
	Driver.key(lab,KEY_LEFT)
	check(p.focus==ids[1],"return to the closest contact on the longer arc")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.position = Vector2(1122,827)+b.offset
	wheel.pressed = true
	for j in ids.size():
		f.handle(wheel)
		check(p.focus==ids[posmod(-j,ids.size())] and not r.strategy,"wheel traverses every contact without committing")
	look.position = p.DEFENSE.get_center()+b.offset
	f.handle(look)
	check(p.comparing and p.focus==ids[1] and not r.strategy,"the defense readout compares the roster without changing selection")
	click(Vector2(p.MINOR_X,71)+b.offset)
	check(not b.selecting and not p.comparing and b.chart.pinned==b.chart.limited[0],"go straight from the header to a restricted protocol")
	Driver.key(lab,KEY_ENTER)
	check(b.selecting and p.focus==ids[1] and r.bans==draw,"reviewing a protocol preserves the draft")
	click(p.cell(S.BARRIER).get_center()+b.offset)
	click(p.OK.get_center()+b.offset)
	var a := d.arrival
	check(d.visible and not b.visible and r.wave==1 and r.strategy==S.BARRIER and r.defense==S.limit(S.BARRIER),"commit strategy exactly once")
	check(a.visible!=reduced and a.wave==r.wave and a.funds==r.p.funds and a.hull==d.ship,"arrival uses credited funds and real ship")
	var mooring := a.BERTH+(a.size-a.FRAME)*0.5
	if reduced:
		check(not a.is_processing() and d.ship.position.is_equal_approx(mooring),"reduced motion keeps the ship still")
	else:
		check(a.is_processing() and d.ship.position.y>mooring.y and d.ship.position.x<mooring.x and d.ship.scale.x>a.PARKED.x and a.coat==0.,"uncoated foreground flyby")
		a._process(1.27)
		d._process(1.27)
		check(a.u<0. and a.seat==0. and not d.sky.lens.visible and not a.drive,"the console has uncovered the original window before ignition")
		a._process(a.IGNITION+.2-a.elapsed)
		var bridge_flight := f.bridge.flight
		check(a.location.is_equal_approx(bridge_flight.centerline(.2)) and is_equal_approx(a.size_factor,bridge_flight.scale_at(.2)),"preserve the physical bridge flyby through ignition")
		a._process(1.5)
		d._process(a.elapsed-1.27)
		var flight_speed := a.speed
		var transit: Vector2 = d.sky.stage.material.get_shader_parameter("transit")
		var window: Vector2 = d.sky.stage.material.get_shader_parameter("centre")
		var radius: float = d.sky.stage.material.get_shader_parameter("zoom")*1048.
		check(a.coat==0. and (window-transit).y-radius>1080. and transit.length()>1000.,"clear the physical horizon before any part of the hull becomes holographic")
		a._process(.31)
		check(a.drive>.4 and a.coat>0. and a.coat<.3,"bow picks up the projection under full thrust")
		a._process(.6)
		check(a.speed>flight_speed and a.coat>.55 and a.coat<1. and a.seat==0.,"acceleration continues while the wings become holographic")
		Driver.interrupt(lab,d.Layout.LAUNCH.get_center()+d.offset)
		check(a.visible and not a.seat and d.visible,"the first approach owns all controls")
		Driver.passage(lab)
	parked()
	var cash := r.p.funds
	var offers := r.offers.duplicate()
	d.execute("bans")
	Driver.key(lab,KEY_ESCAPE)
	check(d.visible and not b.visible and not a.visible and r.p.funds==cash and r.offers==offers and r.wave==1,"review changes no transaction")
	f.title()
	f.session.resume(kind)
	check(d.visible and not a.visible and lab.campaign.offers==offers and lab.campaign.p.funds==cash and lab.campaign.wave==1,"resumed shop has no arrival or second allowance")

func return_to_port() -> void:
	var f := lab.flow
	var d := f.dock
	var a := d.arrival
	var r := lab.campaign
	r.stock_rng.seed = 70
	for stage: int in [1,4,8,14]:
		for jump in range(stage-r.wave): r.enter()
		if r.wave!=stage:
			check(false,"unable to set up wave %d"%stage)
			return
		if stage==1: f.rest()
		else:
			check(r.burden.offer(r),"create a real boss draft")
			f.show_ordeal(r)
			check(d.drafting and not a.visible and not f.approach.visible,"no approach during a draft")
			d.execute("claim 0")
			if r.pending.size(): d.execute("choice 0")
		if stage==14:
			check(r.wave==15 and a.visible and not f.approach.visible,"same projected arrival before the final wave")
		a.set_process(false)
		check(a.visible and a.wave==r.wave and a.funds==r.p.funds and not d.drafting,"credited return after wave %d"%(r.wave-1))
		check(d.ship.rotation>0 and d.ship.position.x<a.BERTH.x+(a.size.x-a.FRAME.x)/2,"return enters from the flight line")
		a._process(a.duration*0.64)
		check(a.coat>.0 and a.coat<1. and a.seat==0. and d.ship.position.y>a.BERTH.y+(a.size.y-a.FRAME.y)*.5,"sweep the moving hull before revealing controls")
		Driver.interrupt(lab,d.Layout.LAUNCH.get_center()+d.offset)
		check(a.visible and is_equal_approx(a.elapsed,a.duration*.64),"no input can move the return clock")
		Driver.passage(lab)
		parked()
		check(d.visible and not f.bridge.departing,"arrival input never presses launch")
	f.title()

func track_edges() -> void:
	var d := lab.flow.dock
	var a := d.arrival
	var run := lab.campaign
	for corner: Vector2 in [Vector2(.04,.06),Vector2(.92,.05),Vector2(.05,.94),Vector2(.96,.93)]:
		var from := Transform2D(corner.angle()*2.3,corner*d.size)
		a.begin(run,true,from,a.RETURN)
		check(a.duration>=3. and a.duration<=4. and a.cruise and d.ship.transform.is_equal_approx(from),"return starts on the last pose without teleporting")
		a._process(.26*a.duration)
		var start := d.ship.position
		var slow := a.speed
		a._process(.21*a.duration)
		var mid := d.ship.position
		check(a.speed>slow and a.coat==0. and a.drive>.4 and a.distance>1500. and start.distance_to(mid)>230.,"return reaches cruising speed before the sweep")
		a._process(.19*a.duration)
		check(a.coat>.2 and a.coat<.9 and a.drive>0. and a.seat==0.,"the projection sweeps the moving ship")
		a._process(.22*a.duration)
		var end := d.ship.position
		check(a.coat==1. and a.direction.is_equal_approx(a.COURSE) and (mid-start).normalized().dot(a.COURSE)>.9999 and (end-mid).normalized().dot(a.COURSE)>.9999,"one continuous heading from ignition through projection")
		a._process(a.duration)
		parked()

func act(room: Party.Room,seat: int,command: String,data := []) -> bool:
	return room.apply(seat,room.s.seq,room.s.pilots[seat].ack+1,command,data)

func team() -> void:
	# Use the real room and local captain, without opening any network port.
	var f := lab.flow
	var crew := f.coop
	var panel := f.bans
	var party := Party.new()
	var room := party.room
	room.create("port",1,"Rigel",119,false)
	for seat in range(2,5): room.add(seat,"Pilot %02d"%seat)
	for seat: int in room.s.order: check(act(room,seat,"ready",[true]),"ready")
	check(act(room,1,"start"),"team draft")
	party.self_id = 1
	party.serial = room.s.pilots[1].ack
	crew.lab = lab
	crew.party = party
	crew.serial = room.s.seq
	crew.show()
	f.bridge.cover()
	panel.open_team(room.s)
	var restrictions: Array = room.s.bans.duplicate()
	restrictions.sort()
	check(panel.visible and panel.team and panel.selecting and panel.run.bans==restrictions,"same bans shown in team draft")
	var previous := room.strategy_turn()
	if previous!=1:
		click(panel.plans.OK.get_center()+panel.offset)
		check(room.strategy_turn()==previous and not room.s.pilots[1].strategy,"cannot pick out of turn")
	if previous!=1: panel.view_pool()
	for turn in 4:
		if room.strategy_turn()==1: break
		check(act(room,room.strategy_turn(),"pass"),"advance the queue")
	crew.serial = room.s.seq
	panel.open_team(room.s)
	check(panel.selecting and panel.run.bans==restrictions,"the captain's turn reopens the same draft")
	click(panel.plans.PASS.get_center()+panel.offset)
	check(1 in room.s.draft.passed,"captain passes once")
	for turn in 3:
		check(act(room,room.strategy_turn(),"strategy",[turn+1]),"teammate selects")
	crew.serial = room.s.seq
	click(panel.plans.OK.get_center()+panel.offset)
	check(room.s.stage=="strategy" and not room.s.pilots[1].strategy,"taken strategy remains locked")
	click(panel.plans.cell(S.REMOTE).get_center()+panel.offset)
	click(panel.plans.OK.get_center()+panel.offset)
	check(room.s.stage=="dock" and room.s.pilots[1].strategy==S.REMOTE,"team commitment")
	if room.s.stage=="dock":
		crew.serial = room.s.seq
		crew._port()
		var a := f.dock.arrival
		check(a.visible and a.duration<a.DURATION and a.wave==1 and a.funds==lab.campaign.p.funds,"short team arrival")
		f.comms._process(0.)
		check(not f.comms.visible or f.comms.self_modulate.a==0.,"no radio button on the unprojected cockpit")
		Driver.interrupt(lab)
		check(a.visible and not crew.confirm_leave,"room arrival cannot be skipped or open a menu")
		Driver.passage(lab)
		parked()
		f.comms._process(0.)
		check(f.comms.visible and f.comms.self_modulate.a==1.,"radio available on the dock terminal")
		check(not room.s.pilots[1].ready,"arrival input does not toggle team readiness")
	f.dock.hide()
	crew.hide()
	crew.party = null

func run() -> void:
	seed(119)
	lab.preferences.muted = true
	lab.audio.muted = true
	lab.preferences.tutorial_seen = true
	root.add_child(lab)
	lab.set_physics_process(false)
	opening(Run.Mode.STANDARD,false)
	if not _report.failures: track_edges()
	if not _report.failures: return_to_port()
	if not _report.failures: opening(Run.Mode.AUTO,true)
	lab.flow.title()
	lab.steady = false
	if not _report.failures: team()
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	finish_suite()
