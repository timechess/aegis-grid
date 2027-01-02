extends "res://tests/fixtures/TestSuite.gd"

const Console := preload("res://tests/presentation/BridgeDriver.gd")
# Exercise real transitions including an on-disk reload. Speed up only the
# final kill of each group; the campaign and presentation loops still own
# the next fight, all awards and each checkpoint.
const Lab := preload("res://src/app/Game.gd")
const Session := preload("res://src/app/CampaignSession.gd")
const ModePanel := preload("res://src/ui/ModePanel.gd")
const Mode := Lab.Run.Mode
const S := Lab.Run.Survival
const V := Lab.Run.Voyage
const Z := Vector2.ZERO
const X := Vector2.RIGHT
var lab := Lab.new()
var flow: Lab.Flow
var folder := ""

func reopen() -> void:
	flow.title()
	flow.session = Session.new()
	flow.session.flow = flow
	flow.session.open(folder)
	check(flow.session.warning().is_empty(),"all four profiles load")

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	lab._input(e)

func click(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.pressed = true
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	lab._input(e)
	e.pressed = false
	lab._input(e)

func receipt() -> void:
	const Stacks := preload("res://src/campaign/StackReport.gd")
	var r := Lab.Run.new()
	r.run_id = "receipt"
	r.fleet_rng.seed = 4321
	r.stock_rng.seed = 1234
	r.set_bans([1,4,5,8,10,11,14])
	r.enter()
	r.slots[0] = r.card(1,true)
	r.slots[1] = r.card(3,false)
	r.slots[2] = r.card(65,false)
	r.rebuild()
	r.p.grant(0,998,true)
	r._obtain(16,false)
	r.leave()
	var first := Stacks.new(r)
	check(first.combat==0 and first.launch==6 and r.p.layers[14]==3 and first.modules.is_empty(),"exclude port purchases and separate departure stacks")
	lab.campaign = r
	flow.launch(r.voyage)
	flow.gate.finish()
	r.award(1,7)
	r.award(65)
	var info := Stacks.new(r)
	check(info.combat==11 and info.factions.size()==3 and info.modules.size()==2,"count both printed recipients once and clamp at 999")
	check(info.factions[0].id==3 and info.factions[2].total==999 and info.factions[2].amount==1,"stable sort and applied amounts")
	check(info.modules[0].amount==10 and info.modules[0].total==1 and info.modules[1].total==6,"one trigger can earn multiple stacks")
	sink()
	check(r.last_loss>0 and flow.last_report.combat==11 and not flow.last_report.discarded,"breach preserves earned stacks")
	debrief()
	flow.gate.finish()
	check(flow.dock.visible and r.wave==2 and r.p.layers[0]==999,"advance after breach with capped stacks")
	flow.dock.arrival.finish()
	flow.dock.execute("launch")
	flow.gate.finish()
	check(not lab.duel.finished and not flow.last_report and Stacks.new(r).combat==0,"next wave has its own report")
	var earned := r.p.layers[3]+5
	r.award(65)
	flow.selected = 1
	for i in 6:
		if lab.duel.finished: break
		group()
	debrief()
	check(flow.dock.visible and r.wave==3 and r.p.layers[3]==earned and r.p.layers[0]==999,"clear goes straight to the next port with the actual earnings")
	var report := flow.last_report
	check(report and report.combat==10 and report.wave==2,"no double counting after breach")
	check(flow.dock.has_receipt() and not flow.dock.modal_open() and flow.dock.shop_open,"receipt stays closed until requested")
	flow.dock.arrival.finish()
	flow.dock.execute("receipt")
	check(flow.dock.dialog.kind==flow.dock.Kind.REPORT and report.modules.size()==1,"open both sets of gains in the port")
	key(KEY_ESCAPE)
	check(not flow.dock.modal_open() and flow.last_report==report and r.wave==3,"closing the receipt never advances a wave")
	var snapshot := report.record()
	var copy := Stacks.new(null)
	check(copy.load_record(snapshot,3) and copy.combat==10 and copy.record()==snapshot,"round-trip only the immutable receipt")
	snapshot.modules[0][0] = -1
	check(not copy.load_record(snapshot,3) and not copy.load_record(report.record(),6),"ignore invalid or stale receipt without touching the run")
	flow.dock.execute("launch")
	flow.gate.finish()
	for i in 6:
		if lab.duel.finished: break
		group()
	debrief()
	var empty := flow.last_report
	check(lab.menu and flow.dock.visible and r.wave==4 and empty and empty.wave==3 and not empty.combat,"an empty combat history also goes straight to port")
	reopen()
	flow.session.resume()
	check(flow.dock.visible and lab.campaign.wave==4 and lab.campaign.p.layers[3]==earned,"save and resume advances only one wave")
	check(flow.dock.has_receipt() and flow.last_report.record()==empty.record(),"previous report survives an on-disk reload")
	flow.title()

func group() -> void:
	Console.passage(lab)
	var d := lab.sector
	if d.voyage.mode==Mode.SURVIVAL and not d.boss:
		var batch := d.wave
		var count := d.waves[batch].length()
		check(d.units.is_empty() and d.relief!=null,"expedition opens outside the arena")
		var opening := maxi(d.intro,Lab.Sector.Light.FLIGHT)
		for tick in range(1,opening+(count-1)*Lab.Sector.Relay.GAP+1):
			lab.advance(Z,X,false,Z)
			if not d.relief and tick<opening: break
			if tick==opening-Lab.Sector.Light.FLIGHT+1:
				var lead := d.relief.flights[0].entering[0]
				check(not d.inside_arena(lead.p,0),"first expedition hull starts offscreen")
			if tick>=opening and (tick-opening)%Lab.Sector.Relay.GAP==0:
				check(d.wave==batch and d.escorts()==1+(tick-opening)/Lab.Sector.Relay.GAP,"expedition hulls land one at a time")
		check(not d.relief and not d.finished,"last landing precedes settlement")
	preload("res://tests/fixtures/BuildFixture.gd").clear_stream(d)
	d.intro = 0
	if d.boss: d.boss.phase = d.boss.thresholds.size()+1
	for u: Lab.Sector.Unit in d.units.duplicate():
		if d._main(u) and u.hp>0: d.kill(u)
	lab.advance(Z,X,false,Z)

func debrief() -> void:
	for j in 181:
		if lab.menu or not lab.duel.finished: break
		lab._process(1.0/60)
	Console.passage(lab)

func sink() -> void:
	Console.passage(lab)
	var d := lab.sector
	d.intro = 0
	d.protected_ticks = 0
	d.hurt(5000,d.Kind.FIELD,X)
	lab.advance(Z,X,false,Z)

func routes() -> void:
	var panel := flow.bridge.panel
	check(Console.path(lab,["solo"]) and panel.page=="solo" and panel.chosen==0,"launch only reaches mode selection")
	Console.choose(lab,"m3")
	check(flow.session.prompt=="build" and panel.page=="mission" and panel.trial_count()==0,"an uncleared trial explains the prerequisite without prompting for flight school")
	key(KEY_ENTER)
	key(KEY_DOWN)
	key(KEY_2)
	key(KEY_SPACE)
	check(not lab.campaign and flow.session.profile(Mode.RUSH).progress.is_empty(),"without a clear no input starts a stock trial")
	key(KEY_ESCAPE)
	Console.settle(lab)
	check(panel.page=="solo" and panel.chosen==3 and not lab.preferences.tutorial_seen,"cancel returns to trials without acknowledging")
	key(KEY_UP)
	panel.act("records")
	check(flow.records.visible and flow.records.mode==Mode.AUTO,"independent autopilot run log")
	key(KEY_ESCAPE)
	check(panel.page=="solo" and panel.chosen==2,"leave log with the same mode selected")
	Console.choose(lab,"m2")
	key(KEY_3)
	key(KEY_5)
	check(panel.stops()==3 and panel.page=="mission" and panel.category==V.HARD and not lab.campaign,"number keys only highlight a valid difficulty")
	key(KEY_ESCAPE)
	Console.settle(lab)
	check(panel.page=="solo" and panel.chosen==2 and flow.session.prompt.is_empty(),"cancel new voyage")
	key(KEY_ESCAPE)
	Console.settle(lab)
	check(lab.menu and panel.page=="home" and panel.menu()[panel.chosen][2]=="solo" and panel.history.is_empty(),
			"one back from the chart returns to the solo contact on the bridge")

func voyage() -> void:
	var normal := Lab.Run.new()
	normal.roll_bans()
	normal.choose_strategy(1)
	normal.wave = 13
	normal.enter()
	normal.run_id = "fourteenth"
	check(flow.session.archive.remember(normal,"dock"),"seed manual campaign")
	Console.solo(lab,Mode.AUTO)
	check(flow.session.prompt=="difficulty","AUTO skips the flight lesson")
	key(KEY_3)
	key(KEY_ENTER)
	check(lab.campaign.mode==Mode.AUTO and flow.bans.visible and not lab.preferences.tutorial_seen,"same shop, independent onboarding")
	key(KEY_ENTER)
	check(flow.bans.selecting and lab.campaign.defense==0 and lab.campaign.defense_limit()==0,"defense is unassigned before selection")
	key(KEY_ENTER)
	flow.dock.arrival.finish()
	check(flow.dock.visible and not lab.pilot,"human port")
	flow.dock.execute("launch")
	check(not flow.bridge.departing and not flow.dock.visible,"no repeated bridge departure")
	check(lab.tick==0 and lab.campaign.pilot_ticks==0,"simulation starts with a fresh clock")
	check(lab.pilot!=null and lab.current_plan.mode==Mode.AUTO,"autopilot at launch")
	var start := lab.campaign.run_id
	check(lab.campaign.strategy==1 and lab.campaign.defense==29 and lab.campaign.rescues==0,"start with a full defense line")
	lab.campaign.pilot_ticks = 659
	lab.pilot.rhythm.sample(659)
	var since := lab.pilot.rhythm.start
	lab.campaign.pilot_since = since
	sink()
	check(lab.campaign.defense==26 and lab.campaign.last_loss==3 and not lab.campaign.redeem(),"lose the first hull plus both reserves")
	reopen()
	Console.solo(lab,Mode.AUTO)
	Console.choose(lab,"resume")
	check(flow.dock.visible and lab.campaign.run_id==start and lab.campaign.pilot_ticks==659 and lab.campaign.pilot_since==since and lab.campaign.defense==26 and lab.campaign.wave==2,"return to the next dock once")
	flow.dock.arrival.finish()
	flow.dock.execute("launch")
	reopen()
	flow.session.resume(Mode.AUTO)
	check(lab.pilot!=null and lab.campaign.defense==26 and lab.tick==0,"reopen the flight without another penalty")
	group()
	group()
	check(lab.duel.finished and flow.session.profile(Mode.AUTO).progress.stop=="won","AUTO finishes a wave")
	flow.post_battle()
	check(flow.dock.visible and not lab.pilot and lab.campaign.wave==3 and lab.campaign.defense==26,"clear for no cost")
	Console.passage(lab)
	flow.dock.execute("launch")
	group()
	if lab.sector.stream:
		for tick in 200:
			if lab.sector.escorts()>0: break
			lab.sector.stream.step(lab.sector)
	lab.sector.kill(lab.sector.units[0])
	lab.tick = lab.campaign.clock_origin+120*60-1
	lab.advance(Z,X,false,Z)
	check(lab.campaign.timed_out and lab.duel.finished,"timed out in the last group")
	lab.feedback.finish_delay = 0
	lab._process(.01)
	check(flow.dock.visible and lab.campaign.wave==4 and lab.campaign.defense==24,"only two active hulls remain")
	Console.passage(lab)
	flow.dock.execute("launch")
	check(not lab.campaign.timed_out and lab.campaign.clock_left(0)==180000,"boss clock starts with escorts")
	sink()
	lab.feedback.finish_delay = 0
	lab._process(.01)
	check(lab.campaign.defense==14 and lab.campaign.wave==5 and not flow.dock.drafting,"boss wave costs ten even in the escort phase, without loot")
	var run := lab.campaign
	run.wave = 14
	run.enter()
	for n in range(1,7):
		if n not in run.blocked:
			run.slots[0] = run.card(n,true)
			break
	run.rebuild()
	Console.passage(lab)
	flow.dock.execute("launch")
	group()
	group()
	var cue := flow.wave_cue
	check(lab.duel.finished and cue.auto_clear and cue.visible and lab.feedback.finish_delay>0,"actual auto finale holds the receipt")
	key(KEY_ENTER)
	check(not lab.menu and not flow.dock.visible,"Enter cannot skip the final impact")
	cue._process(lab.feedback.finish_delay+0.01)
	lab._process(lab.feedback.finish_delay+0.01)
	check(not cue.visible and flow.voyage_complete() and not flow.dock.visible,"the last cue leads to the final result")
	reopen()

func survival() -> void:
	Console.solo(lab,Mode.SURVIVAL)
	Console.confirm(lab)
	Console.passage(lab)
	var r := lab.campaign
	r.stock_rng.seed = 0 # Three open factions for the first pick.
	r.fleet_rng.seed = 20261226 # Reproduce the landing counts across saves and retries.
	check(r.survival!=null and not lab.pilot and not flow.dock.visible,"no dock on first wave")
	group()
	check(not lab.duel.finished and r.survival.choices.is_empty(),"no pick on batch change")
	group()
	debrief()
	var cards := r.survival.choices.duplicate(true)
	check(flow.modes.visible and cards.size()==3,"one reward per wave, no campaign score")
	var stock := r.stock_rng.state
	var labels := flow.modes.descriptions.duplicate()
	Lab.L.english = not Lab.L.english
	flow.modes.advance(flow.clock)
	check(labels!=flow.modes.descriptions and flow.modes.descriptions[0]==ModePanel.description(r,cards[0]),
		"translate the current supply without waiting for another animation frame")
	Lab.L.english = not Lab.L.english
	flow.modes.advance(flow.clock)
	key(KEY_RIGHT)
	key(KEY_ESCAPE)
	check(flow.builds.visible and flow.builds.factions.is_empty(),"inspect the empty starting ship")
	key(KEY_ESCAPE)
	check(flow.modes.page==flow.modes.REWARD and flow.modes.selected==1 and r.stock_rng.state==stock and r.survival.choices==cards,"leave inspection without spending or rerolling")
	key(KEY_ESCAPE)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(not flow.modes.visible and lab.menu,"save and return from the roster")
	reopen()
	Console.solo(lab,Mode.SURVIVAL)
	Console.choose(lab,"resume")
	r = lab.campaign
	check(flow.modes.visible and r.survival.choices==cards and r.stock_rng.state==stock,"restore the same three choices")
	check(flow.modes.descriptions==labels,"reopen the supply with the original language and values")
	key(KEY_1)
	check(r.p.active(cards[0].id) and S.wave(r)==2 and not lab.tap,"a single action launches the new ship")
	Console.passage(lab)
	flow.wave_cue.enter(r.voyage,false)
	key(KEY_ESCAPE)
	check(not flow.wave_cue.visible,"a paused ship obscures no loadout entries with an arrival cue")
	check(lab.halted and flow.builds.visible and flow.builds.factions==[cards[0].id] and r.p.layers[cards[0].id]==0,"pause shows zero-stack pacts")
	key(KEY_ESCAPE)
	check(not lab.halted and r.stock_rng.state==stock,"resume from the roster without changing the draw")
	sink()
	debrief()
	check(flow.modes.visible and r.rescues==2,"no automatic rescue")
	key(KEY_R)
	check(r.rescues==2 and flow.modes.visible and flow.modes.page==flow.modes.RESULT,"R leaves rescue selection to the result prompt")
	key(KEY_ENTER)
	check(r.rescues==1 and S.wave(r)==2 and not lab.duel.finished and r.p.active(cards[0].id),"retry keeps the pick")
	var formation := r.voyage.groups.duplicate()
	sink()
	debrief()
	key(KEY_ESCAPE)
	reopen()
	check(Console.solo(lab,Mode.SURVIVAL) and Console.choose(lab,"resume") and flow.session.prompt=="rescue",
		"reopen an expedition loss at the rescue prompt")
	check(Console.choose(lab,"second") and lab.menu and flow.session.profile(Mode.SURVIVAL).progress.rescues==1,
		"backing out does not spend the last rescue")
	check(Console.solo(lab,Mode.SURVIVAL) and Console.choose(lab,"resume") and Console.choose(lab,"first"),
		"accept the pending rescue from the bridge")
	r = lab.campaign
	if not r: return
	check(not r.rescues and r.voyage.groups==formation and r.p.active(cards[0].id) and not flow.dock.visible,
		"the second rescue keeps the same encounter and reward without a port visit")
	check(flow.session.profile(Mode.SURVIVAL).progress.stop=="battle" and not flow.session.profile(Mode.SURVIVAL).progress.rescues,
		"the consumed rescue is committed before the next fight")
	for wave in range(2,20):
		var sector := lab.sector
		if wave<=10: r.stock_rng.seed = 6 # Exercise the full rack using combat modules.
		check(S.wave(r)==wave and not lab.pilot and not flow.dock.visible,"continued flight %d"%wave)
		for i in sector.waves.size(): group()
		debrief()
		check(flow.modes.visible and r.survival.choices.size()==3 and r.survival.cleared(r)==wave,"stop at every reward %d"%wave)
		if wave==19:
			check(r.survival.bosses(r)==5,"first post-campaign boss")
			flow.modes.choose(flow.modes.actions.find(&"retire"))
			break
		if wave<=9:
			var pick := r.survival.choices[2]
			key(KEY_3)
			check(r.has(pick.id),"auto fit a combat module")
		elif wave==10:
			var gear := r.slots.duplicate(true)
			key(KEY_3)
			check(flow.modes.page==flow.modes.SWAP and r.slots==gear,"full rack requires a choice")
			key(KEY_ESCAPE)
			check(r.slots==gear and flow.modes.page==flow.modes.REWARD,"back does not spend the card")
			check(flow.modes.descriptions[2]==ModePanel.description(r,r.survival.choices[2]),"back restores the pending module description")
			var id: int = r.survival.choices[2].id
			key(KEY_3)
			key(KEY_8)
			check(r.has(id) and S.wave(r)==11,"eighth slot can be traded")
		else: flow.modes.choose(flow.modes.actions.find(&"skip"))
	reopen()
	var saved := flow.session.profile(Mode.SURVIVAL)
	check(saved.progress.is_empty() and saved.records.size()==1 and saved.records[0].cleared==19,"bank a survival run")
	Console.path(lab,["solo"])
	key(KEY_DOWN)
	flow.bridge.panel.act("records")
	key(KEY_RIGHT)
	key(KEY_TAB)
	check(flow.records.visible and flow.records.mode==Mode.SURVIVAL and flow.records.section==1 and flow.records.current().build.slots==r.slots.slice(0,8),"inspect the final loadout without a campaign score tab")
	key(KEY_ESCAPE)
	flow.title()

func _trial_frame(name_: String) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless": return
	flow.gate.finish()
	flow.wave_cue.finish()
	if flow.records.visible:
		flow.records.settling = 1.
		flow.records.queue_redraw()
	await capture_frame("ace-"+name_)
	if name_=="record":
		check(not flow.records.hits["panel 3"].intersects(flow.records.BACK),"the modifiers tab is clear of the back link")
	save_frame("ace-"+name_+"-sm",Vector2i(1120,630))

func rush() -> void:
	var source: Dictionary = flow.session.profile(Mode.AUTO).records[0].duplicate(true)
	Console.solo(lab,Mode.RUSH)
	check(flow.session.prompt=="build" and flow.session.trial_builds.size()==1,"one recorded autopilot clear")
	Console.confirm(lab)
	check(not lab.campaign and flow.session.trial_lock==source.run_id,"one activation locks the clear but leaves the flight untouched")
	Console.confirm(lab)
	check(flow.contracts.visible and not lab.campaign,"matching a clear only opens contract selection")
	key(KEY_ESCAPE)
	check(not flow.contracts.visible and not lab.campaign and flow.session.trial_lock=="","back to the original build dial")
	Console.confirm(lab)
	Console.confirm(lab)
	key(KEY_SPACE)
	key(KEY_ENTER)
	Console.passage(lab)
	check(flow.session.profile(Mode.RUSH).progress.is_empty(),"no opener checkpoint")
	# The trial now uses the same read-only manifest as other fitted ships.
	var manifest := flow.builds
	var origin := flow.position
	flow.position += flow.get_local_mouse_position()-manifest.button(1).get_center()
	key(KEY_ESCAPE)
	flow._process(0)
	check(lab.halted and manifest.visible and manifest.choice==0 and manifest.run==lab.campaign,"pausing over Exit shows the imported fit and defaults to Resume")
	var opener := lab.campaign
	key(KEY_R)
	check(lab.campaign==opener and lab.halted and manifest.visible,"pause cannot retry a trial")
	key(KEY_TAB)
	check(manifest.choice==2,"settings remains reachable from the paused trial")
	key(KEY_ENTER)
	key(KEY_RIGHT)
	check(flow.settings.visible and manifest.choice==0,"settings owns the horizontal keys without changing Resume")
	key(KEY_ESCAPE)
	check(lab.halted and not flow.settings.visible and manifest.choice==0,"leaving settings restores Resume")
	key(KEY_ENTER)
	check(not lab.halted and lab.campaign==opener,"resume the same fight after leaving pause settings")
	flow.position = origin
	lab._lost_focus()
	flow._process(0)
	check(lab.halted and manifest.visible and manifest.choice==0,"a focus loss also defaults to Resume")
	var hover := InputEventMouseMotion.new()
	hover.position = manifest.button(1).get_center()
	lab._input(hover)
	check(manifest.choice==1,"moving over Exit after the pause selects it")
	key(KEY_LEFT)
	flow._process(0)
	check(manifest.choice==0,"keyboard can retake focus with the pointer over Exit")
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(manifest.confirm_abandon and lab.halted and lab.campaign==opener,"mid-fight exit requires a second press")
	key(KEY_ENTER)
	check(lab.menu and not lab.campaign and flow.session.profile(Mode.RUSH).progress.is_empty(),"abandoning forfeits the fight")
	reopen()
	Console.solo(lab,Mode.RUSH)
	check(flow.session.prompt=="build" and flow.session.profile(Mode.RUSH).progress.is_empty(),"no mid-fight resume after restart")
	Console.confirm(lab)
	Console.confirm(lab)
	flow.contracts.choose("tier toll 2")
	flow.contracts.choose("tier embargo 1")
	key(KEY_SPACE)
	key(KEY_ENTER)
	Console.passage(lab)
	var run := lab.campaign
	var first := run.rush.order.duplicate()
	check(run.rush.risk==3 and run.rush.contracts=={"toll":2,"embargo":1},"launch exact selected tiers")
	key(KEY_ESCAPE)
	await _trial_frame("pause")
	key(KEY_SPACE)
	check(flow.contracts.visible and flow.contracts.readonly and lab.halted,"paused contract list")
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	check(not lab.halted and not flow.contracts.visible and lab.campaign==run,"readonly preview cannot launch or alter a trial")
	var visited := []
	var armor := 100.0
	for i in 8:
		var d := lab.sector
		var boss := d.boss
		check(d.units.size()>=1 and d.waves.size()==1 and d.boss.regalia.enabled,"one final boss and no escort wave")
		check(run.slots.slice(0,8)==source.build.slots and run.at(0)>0 and run.owns_slot(0) and run.quality(run.at(0))==2 and run.p.lock_layers and not lab.pilot,"the same archived elite module stays active under manual control")
		if i<7:
			check(boss.core.k not in visited,"unique boss in a circuit")
			visited.append(boss.core.k)
		else: check(run.rush.circuit()==2 and is_equal_approx(d.voyage.hull_scale,V.HULL_CURVE[15]*V.wave_strength(V.NORMAL,15)*1.30),"second circuit")
		check(is_equal_approx(d.voyage.hit_scale,V.HIT_CURVE[15]*V.wave_damage(V.NORMAL,15)*(1+0.10*i)),"damage follows wins across saves and shuffles")
		check(d.armor==armor and d.intro==72,"no armor refill")
		var state := [d.shield,d.charge,d.pulse,d.protected_ticks,d.safe_ticks,lab.ship.fuel,lab.ship.energy,lab.ship.boost_cd,lab.ship.fire_cd]
		for tick in 72: lab.advance(Vector2.UP,Vector2.DOWN,true,X,true)
		check(lab.tick==0 and d.intro==0 and state==[d.shield,d.charge,d.pulse,d.protected_ticks,d.safe_ticks,lab.ship.fuel,lab.ship.energy,lab.ship.boost_cd,lab.ship.fire_cd],"presentation freezes combat time")
		if i==7: break
		d.armor = 16.685
		d.shield = 6
		d.safe_ticks = 0
		boss.interrupt(d,25,boss.core.p)
		check(is_equal_approx(d.shield,17) and d.armor==16.685,"stagger recovers shield, never armor")
		lab.ship.fuel = 26.5
		lab.ship.energy = 39
		lab.ship.fire_cd = 8
		lab.ship.boost_cd = 6
		d.pulse = 141
		group()
		armor = d.armor
		debrief()
		var modes := flow.modes
		var saved := flow.session.profile(Mode.RUSH)
		check(modes.visible and modes.page==modes.INTERVAL and run.rush.cleared==i+1 and saved.progress.get("stop")=="interval","a decision after each kill")
		if i==6:
			await _trial_frame("clear")
			key(KEY_TAB)
			check(flow.contracts.visible and flow.contracts.readonly and flow.contracts.selected==run.rush.contracts,"victory opens the earned tiers")
			key(KEY_ESCAPE)
		if i in [0,6]:
			var order := run.rush.order.duplicate()
			var resources := run.transition.duplicate(true)
			var next := run.voyage.boss_key
			var stream := run.fleet_rng.state
			key(KEY_2)
			reopen()
			Console.solo(lab,Mode.RUSH)
			check(ModePanel.progress_marks(flow.session.profile(Mode.RUSH).progress)==Vector2i(i+1,first.size()),
				"the dial shows each win through the end of a full circuit")
			if not Console.choose(lab,"resume"):
				check(false,"missing break on disk")
				return
			run = lab.campaign
			check(run and run.rush.order==order and run.voyage.boss_key==next and run.fleet_rng.state==stream and run.transition==resources,"resume exactly the same opponent and resources")
		else: key(KEY_ENTER)
		var readback := Session.new()
		readback.open(folder)
		var archive := readback.profile(Mode.RUSH)
		check(not modes.visible and archive.progress.is_empty() and not archive.resume(),"continuing consumes the break on disk")
		check(run.rush.risk==3 and run.rush.contracts=={"toll":2,"embargo":1},"tier selection survives the handover")
		check(archive.trial_collection.size()==(2 if i==6 else 0),"only completing a circuit awards stamps")
		if i==6:
			check(run.rush.circuit()==2 and archive.records.size()==1 and archive.best_risk==3 and not archive.trial_collection.has("toll/1"),"one row and exact stamps at seven wins")
		check(lab.ship.energy==run.transition.energy*100 and lab.duel.pulse==140 and lab.ship.fire_cd==7 and lab.ship.boost_cd==5 and lab.duel.protected_ticks==17,"precise handover")
		check(lab.duel.armor==16.685 and lab.ship.fuel==run.transition.fuel and lab.duel.shield==run.transition.shield,"no resource top-up")
	sink()
	debrief()
	var score := flow.session.profile(Mode.RUSH).records.duplicate(true)
	check(flow.modes.visible and score[0].cleared==7 and score[0].previous[0].order==visited,"seven wins survive the next shuffle")
	key(KEY_2)
	key(KEY_R)
	check(flow.modes.visible and flow.modes.actions==[&"title"],"no retry or practice command on defeat")
	await _trial_frame("defeat")
	var details := flow.modes.TRIAL_MARK
	click(details+(flow.modes.size-flow.modes.VIEW)*.5)
	check(flow.contracts.visible and flow.contracts.readonly and flow.contracts.selected==run.rush.contracts,"open the complete list using the defeat report icon")
	key(KEY_ESCAPE)
	check(flow.modes.visible and flow.modes.actions==[&"title"],"closing the list leaves the run finished")
	key(KEY_ENTER)
	reopen()
	check(flow.session.profile(Mode.RUSH).records==score and flow.session.profile(Mode.RUSH).progress.is_empty(),"defeat cannot be replayed")
	check(score[0].trial_clear and score[0].build==run.rush.loadout and score[0].risk==3 and score[0].contracts==run.rush.contracts and score[0].has("cleared_at"),"clear keeps its own build, grade, tiers and date")
	check(flow.session.profile(Mode.AUTO).records[0]==source,"trial never modifies the original victory")
	flow.begin_rush(run.rush.loadout)
	sink()
	debrief()
	reopen()
	Console.path(lab,["solo"])
	for i in 3: key(KEY_DOWN)
	flow.bridge.panel.act("records")
	key(KEY_DOWN)
	key(KEY_TAB)
	check(flow.records.section==1,"trial record exposes archived modules")
	await _trial_frame("loadout")
	key(KEY_TAB)
	check(flow.records.section==2,"trial record exposes archived stacks")
	await _trial_frame("stacks")
	key(KEY_ENTER)
	check(flow.contracts.visible and flow.contracts.readonly and flow.contracts.selected==run.rush.contracts,"read recorded contracts")
	await _trial_frame("picked")
	key(KEY_ESCAPE)
	key(KEY_TAB)
	key(KEY_PAGEUP)
	key(KEY_PAGEDOWN)
	await _trial_frame("record")
	var reports := flow.records.list()
	check(flow.records.visible and reports.size()==2 and flow.records.current().cleared==7 and flow.records.page==1 and reports[0].best[V.NORMAL]==7,"a new loss leaves the previous streak accessible")
	key(KEY_ESCAPE)
	flow.title()

func bounty_turns() -> void:
	var crew := flow.coop
	crew.lab = lab
	crew.party = crew.Party.new()
	crew.party.self_id = 1
	var room := crew.party.room
	room.create("draft",1,"North",42)
	room.add(2,"South")
	room.s.wave = 4
	room._draft("module")
	crew._transition()
	check(not crew.bounty_cue.visible,"no bounty reminder for module picks")
	room._draft("bounty")
	room.s.draft.turns.assign([1,2])
	crew._transition()
	check(crew.bounty_cue.visible and crew.bounty_cue.mouse_filter==Control.MOUSE_FILTER_IGNORE,"first bounty seat sees a nonblocking reminder")
	check(lab.audio.cues.ui_bounty.get_length()>0.5,"bounty chime loaded")
	crew.execute("pick 0")
	check(not crew.bounty_cue.visible and crew.preview==0 and not crew.pick_sent,"first input previews immediately without confirming")
	room.s.draft.turns = [2,1]
	room._advance_pick("bounty")
	crew._transition()
	check(not crew.bounty_cue.visible,"no reminder for another seat")
	room.s.draft.cursor = 1
	room._advance_pick("bounty")
	crew._transition()
	check(crew.bounty_cue.visible,"later bounty seat also gets the reminder")
	crew.bounty_cue._process(1.21)
	check(not crew.bounty_cue.visible and room.remaining()==20000,"reminder expires independently of room time")
	room.s.draft.cursor = 2
	room._advance_pick("bounty")
	crew._transition()
	check(not crew.bounty_cue.visible,"no reminder during the final reveal")
	crew.party = null
	crew.serial = -1

func wave_titles() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var cue := flow.wave_cue
	flow.bridge.request("mission",Mode.STANDARD)
	Console.settle(lab)
	var initial := flow.bridge.panel.category
	key(KEY_5)
	check(flow.bridge.panel.stops()==3 and flow.bridge.panel.category==initial,"retired shortcuts ignored")
	key(KEY_3)
	check(flow.bridge.panel.category==V.HARD,"hard is the top level")
	flow.title()
	for mode: int in [Mode.STANDARD,Mode.AUTO]:
		cue.enter(V.new(15,rng,"R",null,0,0,{},V.HARD,mode),mode==Mode.AUTO)
		check(cue.label=="最终决战" and cue.detail.contains("15"),"final campaign launch retains the wave")
		var span := cue.clear_field("航程完成",true,false,V.new(15,rng,"R",null,0,0,{},V.HARD,mode))
		check(cue.auto_clear==(mode==Mode.AUTO) and cue.clearing and cue.visible,"auto finale only")
		cue._process(span-0.2)
		check(cue.visible and cue.age>0,"cue precedes the result")
		cue._process(0.21)
		check(not cue.visible and not cue.auto_clear,"handoff to results")
	cue.enter(V.new(15,rng,"R",null,0,0,{},V.HARD,Mode.SURVIVAL),false)
	check(cue.label!="最终决战","expedition continues after wave fifteen")
	cue.finish()

func _ready() -> void:
	folder = "user://modes-test-"+Crypto.new().generate_random_bytes(10).hex_encode()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	add_child(lab)
	# Closing pause settings reapplies these preferences during the trial.
	lab.preferences.muted = true
	lab.preferences.music_off = true
	lab.preview_mix(lab.preferences)
	lab.set_process(false)
	lab.set_physics_process(false)
	flow = lab.flow
	lab.preferences.tutorial_seen = false
	flow.session.open(folder)
	bounty_turns()
	wave_titles()
	routes()
	voyage()
	survival()
	await rush()
	check(flow.session.profile(Mode.AUTO).progress.is_empty() and flow.session.profile(Mode.AUTO).records.size()==1 and flow.session.profile(Mode.STANDARD).progress.wave==14,"auto closes independently of manual and survival checkpoints")
	Console.solo(lab)
	Console.choose(lab,"resume")
	check(flow.dock.visible and lab.campaign.run_id=="fourteenth" and not lab.pilot,"resume manual wave fourteen")
	flow.title()
	receipt()
	var names := PackedStringArray()
	for kind: int in Mode.values():
		for i in 2: names.append(flow.session.profile(kind).path(i))
	await lab.audio.shutdown()
	lab.queue_free()
	await get_tree().process_frame
	for path in names:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	finish_suite()
