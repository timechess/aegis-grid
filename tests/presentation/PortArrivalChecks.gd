extends SceneTree

# Run headless or with the renderer. Keep profiles in memory and step just
# the presentation clock, independently of the host machine's frame rate.
const Game := preload("res://src/app/Game.gd")
const Driver := preload("BridgeDriver.gd")
const Party := preload("res://src/coop/Party.gd")
const Run := Game.Run
const S := Run.Strategy
var lab := Game.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("PortArrival "+label)

func click(at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	for down: bool in [true,false]:
		event.pressed = down
		lab.flow.handle(event)

func parked() -> void:
	var d := lab.flow.dock
	var a := d.arrival
	var pos := a.BERTH+(a.size-a.FRAME)*0.5
	check(not a.visible and not a.is_processing(),"arrival released input")
	check(d.ship.position.is_equal_approx(pos) and d.ship.scale.is_equal_approx(a.PARKED) and is_zero_approx(d.ship.rotation),"no transform retained on the fitted hull")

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
	click(b.TOGGLE.get_center()+b.offset)
	check(b.details and not b.selecting,"inspect excluded modules")
	click(b.CTA.get_center()+b.offset)
	check(b.selecting and not b.details and not r.strategy,"selector follows the detailed view")
	var p := b.plans
	var ids := S.candidates([])
	for j in ids.size():
		var point := p.cell(ids[j]).get_center()
		click(point+b.offset)
		check(p.focus==ids[j] and p.serial(ids[j])=="%02d"%(j+1) and not r.strategy,"selectable position %d"%j)
	Driver.key(lab,KEY_ESCAPE)
	check(b.visible and not b.selecting and r.bans==draw,"review preserves draw")
	Driver.key(lab,KEY_ENTER)
	Driver.key(lab,KEY_RIGHT)
	check(b.selecting and p.focus==ids[0],"wrap across live strategies")
	Driver.key(lab,KEY_DOWN)
	check(p.focus==ids[p.GRID_COLS],"row navigation")
	click(p.cell(S.BARRIER).get_center()+b.offset)
	click(p.OK.get_center()+b.offset)
	var a := d.arrival
	check(d.visible and not b.visible and r.wave==1 and r.strategy==S.BARRIER and r.defense==S.limit(S.BARRIER),"commit strategy exactly once")
	check(a.visible!=reduced and a.wave==r.wave and a.funds==r.p.funds and a.hull==d.ship,"arrival uses credited funds and real ship")
	var mooring := a.BERTH+(a.size-a.FRAME)*0.5
	if reduced:
		check(not a.is_processing() and d.ship.position.is_equal_approx(mooring),"reduced motion keeps the ship still")
	else:
		check(a.is_processing() and d.ship.position.y>mooring.y and is_zero_approx(d.ship.rotation),"new hull on a vertical lift")
		Driver.key(lab,KEY_SPACE)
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
			check(r.wave==15 and not a.visible and f.approach.visible,"only the dedicated final approach")
			f.approach.finish()
			break
		a.set_process(false)
		check(a.visible and a.wave==r.wave and a.funds==r.p.funds and not d.drafting,"credited return after wave %d"%(r.wave-1))
		check(d.ship.rotation>0 and d.ship.position.x<a.BERTH.x+(a.size.x-a.FRAME.x)/2,"return enters from the flight line")
		a._process(a.duration*0.52)
		check(d.ship.position.is_equal_approx(a.ALIGN+(a.size-a.FRAME)*0.5),"clamp before seating")
		if stage==1: click(d.PortFX.ACTION.get_center()+d.offset)
		else: a._process(a.duration)
		parked()
		check(d.visible and not f.bridge.departing,"skip never presses launch")
	f.title()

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
	for turn in 4:
		if room.strategy_turn()==1: break
		check(act(room,room.strategy_turn(),"pass"),"advance the queue")
	crew.serial = room.s.seq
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
		Driver.key(lab,KEY_SPACE)
		parked()
		check(not room.s.pilots[1].ready,"skip does not toggle team readiness")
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
	if not failures: return_to_port()
	if not failures: opening(Run.Mode.AUTO,true)
	lab.flow.title()
	lab.steady = false
	if not failures: team()
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	print("PortArrival checks: ",checks," failures: ",failures)
	quit(int(failures!=0))
