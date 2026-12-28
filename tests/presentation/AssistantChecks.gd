extends "res://tests/fixtures/TestTree.gd"

const Game := preload("res://src/app/Game.gd")
const Driver := preload("BridgeDriver.gd")
const Build := preload("res://tests/fixtures/BuildFixture.gd")
const Ann := preload("res://src/audio/FlightAssistant.gd")
const Run := Game.Run
const FontSet := preload("res://src/ui/bridge/Type.gd")
var lab := Game.new()
var flow: Game.Flow
var ann: Ann

func _initialize() -> void:
	call_deferred("play")

func catalog(use_ash := false) -> void:
	var clips := Ann.AshBank if use_ash else Ann.Bank
	var english := Ann.AshEnglish if use_ash else Ann.English
	var chinese := Ann.AshChinese if use_ash else Ann.Chinese
	var speaker := "Ash" if use_ash else "Ann"
	var han := RegEx.create_from_string("[一-龥]")
	var missing := ""
	var shared := 0
	var stories := 0
	check(clips.size()==338 and english.size()==338 and chinese.size()==338,speaker+" complete voice and caption catalogs")
	for id: String in Ann.Bank:
		check(clips.has(id),speaker+" covers "+id)
	for id: String in clips:
		if not english.has(id) or not chinese.has(id):
			check(false,"missing caption key "+id)
			continue
		var item: Dictionary = clips[id]
		var en: Array = english[id]
		var zh: Array = chinese[id]
		if id.begins_with("ann2_hot_lock_"):
			var lock_window := preload("res://src/flight/FlightModel.gd").LOCK_STEPS/60.
			check(item.length+.1+.15<=lock_window,speaker+" can finish a warning before the guns unlock")
		check(en.size()==zh.size() and en.size()==item.get("cuts",[]).size()+1,speaker+" matching caption cuts "+id)
		var at := 0.
		for t: float in item.get("cuts",[]):
			check(t>at+.45 and t<item.length,"spoken pause "+id)
			at=t
		for phrase: String in en:
			check(not phrase.is_empty() and not han.search(phrase),"English speech caption "+id)
		for phrase: String in zh+en:
			check(not phrase.is_empty() and FontSet.body().get_string_size(phrase,0,-1,29).x<=1133.,"fits without shrinking "+id)
			for ch in phrase:
				var cp := ch.unicode_at(0)
				if cp>32 and not FontSet.MEDIUM.has_char(cp) and not FontSet.FALLBACK.has_char(cp) and ch not in missing: missing+=ch
		var path := Ann.file(id,use_ash)
		check(path.begins_with("res://assets/audio/ash/" if use_ash else "res://assets/audio/ann/"),speaker+" owns the recording "+id)
		var stream := load(path) as AudioStream
		check(stream!=null and absf(stream.get_length()-item.length)<.12,speaker+" decodable complete line "+id)
		check(stream!=null and not stream.has_loop(),"non-looping voice "+id)
		if "_sys_" in id:
			shared += 1
			check(clips.has(id.replace("_sys_","_warm_")),"paired call "+id)
		elif not clips.has(id.replace("_warm_","_sys_")):
			stories += 1
			check(id.get_slice("_warm_",0) in ["window","console","catalog","dock"],"warm-only line is a story "+id)
	check(missing=="","missing subtitle characters "+missing)
	check(shared==115 and stories==108,"115 paired calls and 108 new warm stories")
	check(ann.output.bus==&"Voice" and AudioServer.get_bus_send(AudioServer.get_bus_index("Voice"))==&"Master","separate voice route")

func advance(duration: float) -> void:
	while duration>.00001:
		var dt := minf(duration,.05)
		duration -= dt
		ann.advance(dt)

func silence() -> void:
	ann.reset_channel()
	advance(Ann.HARD_GAP+.1)

func admission() -> void:
	flow.bridge.present(true)
	Driver.settle(lab,85)
	check(not ann.enabled and ann.active=="" and not lab.preferences.met_ann,"no speech or saved identity before answering")
	Driver.key(lab,KEY_2)
	Driver.settle(lab,42)
	advance(.55)
	check(ann.active=="first_link_warm_1" and lab.preferences.met_ann,"first feed welcomes the pilot")
	check(ann.visible and ann.caption==Ann.Chinese[ann.active][0],"Chinese captions on opening")
	advance(2.1)
	check(ann.line_index==1,"subtitle follows the next sentence")
	# A more urgent line is also dropped during speech, with no queued replay.
	check(not ann.reserve("m_loss",1,Ann.OUTCOME,"result",0.,4.) and ann.next=="","cannot talk over any active line")
	advance(6.)
	check(ann.active=="" and ann.quiet_until>ann.timer,"silence starts at completion")
	var boundary := ann.quiet_until
	advance(boundary-ann.timer-.001)
	for rank in range(Ann.IDLE,Ann.OUTCOME+1):
		check(not ann.reserve("coop",1,rank,"crew",10.,30.),"no priority or delay bypasses global gap")
	advance(.01)
	check(ann.next=="" and ann.active=="" and ann.available(),"discarded events stay discarded")
	check(ann.reserve("window",1,Ann.IDLE,"window",0.,1.),"fresh request after full gap")
	advance(.2)
	check(ann.active=="window_warm_1","window observation")
	var cursor := ann.played
	ann._focus(false)
	advance(30.)
	check(ann.active=="window_warm_1" and ann.played==cursor,"loss of cockpit focus holds the story")
	ann._focus(true)
	advance(.1)
	check(ann.active=="window_warm_1" and ann.played>cursor,"cockpit focus resumes the sentence")
	ann.select_voice(false)
	check(not ann.available(),"switching context does not reset the cooldown")
	ann.idle = Ann.IDLE_DELAY-.02
	advance(.05)
	check(ann.idle==Ann.IDLE_DELAY and ann.next=="","a blocked story waits for the channel")
	advance(ann.quiet_until-ann.timer-.01)
	check(ann.active=="" and ann.next=="","the entire hard gap still applies")
	advance(.1)
	check(ann.last_was_idle and ann.active!="" and "_sys_" in ann.active,"a fresh dwell starts another system observation")
	ann.dismiss_idle()
	ann.mix(Ann.HARD_GAP+.1) # A fresh launch has no previous cockpit story.
	flow.bridge.cover()
	Game.L.english = true
	flow.bridge.present(true,true)
	Driver.settle(lab,5)
	Driver.key(lab,KEY_1)
	advance(.6)
	check(ann.active.begins_with("link_sys_") and ann.caption==Ann.English[ann.active][0],"relaunch asks and switches to English")
	ann.reset_channel()
	check(not ann.reserve("m_shield",1,Ann.CAUTION,"shield",0.,1.),"interrupted line also starts a full gap")
	flow.title()
	advance(9.)
	check(ann.active=="" and ann.next=="","ordinary return has no second greeting")
	var elapsed := ann.idle
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(50,50)
	lab._input(motion)
	Driver.key(lab,KEY_DOWN)
	var click := InputEventMouseButton.new()
	click.position = motion.position
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	lab._input(click)
	click.pressed = false
	lab._input(click)
	check(elapsed>0. and ann.idle==elapsed and ann._where()=="home","input on the same screen preserves dwell time")
	lab.preferences.captions_off = true
	advance(.1)
	check(ann.reserve("console",1,Ann.IDLE,"home",0.,1.),"audio-only call")
	advance(.1)
	check(ann.active!="" and not ann.visible,"captions can be turned off")
	lab.preferences.captions_off = false
	silence()
	lab.preferences.levels[3]=0
	lab.preview_mix(lab.preferences)
	advance(.2)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Voice")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Effects")),"voice fader leaves combat intact")
	check(ann.reserve("console",2,Ann.IDLE,"home",0.,1.),"captions without audio")
	advance(.1)
	check(not ann.audible_start and ann.visible,"muting voice leaves captions")
	flow.bridge.panel.page = "settings"
	advance(.25)
	check(ann.visible and ann.active=="console_sys_2","settings preserves a captions-only line")
	Game.L.english = false
	advance(.05)
	check(ann.line_index==0 and ann.caption==Ann.Chinese["console_sys_2"][0],"language updates within a playing sentence")
	lab.preferences.captions_off = true
	advance(.05)
	check(ann.active=="" and not ann.visible,"no ghost line when both channels are off")
	lab.preferences.captions_off = false
	flow.bridge.panel.page = "home"
	lab.preferences.levels[3]=90
	lab.preview_mix(lab.preferences)
	lab.preferences.english=false
	Game.L.english=false
	silence()

func ash_admission() -> void:
	check(lab.preferences.met_ann and not lab.preferences.met_ash,"meeting Ann does not skip Ash's introduction")
	flow.bridge.cover()
	flow.bridge.present(true,true)
	Driver.settle(lab,5)
	Driver.key(lab,KEY_2)
	Driver.settle(lab)
	advance(.6)
	check(not ann.ash and ann.warm and ann.active.begins_with("link_warm_"),"Ann welcomes the returning pilot")
	var panel := flow.bridge.panel
	check(Driver.choose(lab,"settings"),"open assistant settings")
	panel.act("opt"+str(panel.Settings.ASSISTANT))
	check(not ann.ash and ann.active!="" and ann.visible,"draft change preserves speech and captions")
	panel.act("apply")
	Driver.settle(lab)
	check(ann.ash and ann.warm and ann.active=="" and ann.next=="" and not ann.visible,"Apply discards the old voice and caption")
	check(not lab.preferences.met_ash and ann.greeting_pending,"a pending welcome does not mark Ash as met")
	advance(Ann.HARD_GAP-.01)
	check(ann.active=="" and ann.next=="" and not ann.available(),"the entire eight-second gap survives a speaker change")
	advance(.15)
	check(ann.next=="first_link_warm_1" and not lab.preferences.met_ash,"Ash waits for a clear channel")
	Driver.choose(lab,"settings")
	advance(.6)
	check(ann.next=="" and ann.active=="" and not lab.preferences.met_ash,"a canceled introduction is not consumed")
	panel.act("back")
	Driver.settle(lab)
	advance(.6)
	check(ann.ash and ann.warm and ann.active=="first_link_warm_1","Ash introduces himself on return to the cockpit")
	check(ann.caption==Ann.AshChinese["first_link_warm_1"][0],"Ash speaks with his own Chinese captions")
	check(lab.preferences.met_ash and lab.preferences.met_ann,"each assistant saves its own first meeting")
	check(lab.preferences.draft(true).met_ash,"resetting settings keeps the introduction")
	if ann.active!="":
		advance(float(ann.bank[ann.active].cuts[1])-ann.played+.03)
		Game.L.english=true
		advance(.025)
		check(ann.caption==Ann.AshEnglish["first_link_warm_1"][2],"Ash's spoken name and English text change at Ash's cut")
		advance(float(ann.bank[ann.active].length)-ann.played+.01)
		check(ann.active=="" and absf(ann.quiet_until-ann.timer-8.)<.02,"eight seconds start when Ash finishes")
		silence()
	# The warm story uses the shared bridge pool and Ash's own minute-long timing.
	check(ann.reserve("window",39,Ann.IDLE,ann._where(),0.,1.),"Ash story is available in the cockpit")
	advance(1.)
	check(ann.last_was_idle and ann.active=="window_warm_39","Ash speaks the requested story")
	ann._focus(false)
	var cursor := ann.played
	advance(31.)
	check(ann.played==cursor,"Ash story pauses on focus loss")
	ann._focus(true)
	advance(59.)
	check(ann.active=="window_warm_39" and ann.line_index>0,"Ash's one minute recording is not cut to Ann's timeline")
	if ann.active!="":
		advance(float(ann.bank[ann.active].length)-ann.played+.1)
	check(ann.idle_rest>=19.8 and ann.idle_rest<=30.,"Ash observes random rest after a story")
	silence()
	flow.bridge.cover()
	flow.bridge.present(true,true)
	Driver.settle(lab,5)
	check(lab.preferences.use_ash,"the saved assistant owns the next startup")
	Driver.key(lab,KEY_1)
	advance(.6)
	check(ann.ash and not ann.warm and ann.active.begins_with("link_sys_"),"first answer opens Ash's returning system feed")
	if ann.active!="": check(ann.caption==Ann.AshEnglish[ann.active][0],"returning Ash has his own translation")
	var same: Game.Preferences = lab.preferences.draft()
	lab.apply_preferences(same)
	check(ann.active.begins_with("link_sys_") and not ann.greeting_pending,"unchanged settings preserve a live greeting")
	var changed: Game.Preferences = lab.preferences.draft()
	changed.use_ash = false
	lab.apply_preferences(changed)
	check(not ann.ash and ann.active=="" and not ann.available(),"switching to Ann clears Ash and keeps his gap")
	lab.campaign = Run.new()
	advance(.1)
	check(not ann.greeting_pending,"no late greetings during a sortie")
	lab.campaign = null
	Game.L.english=false
	silence()

class UnsavedPreferences extends Game.Preferences:
	func save() -> bool: return false

func paused_switch() -> void:
	var sheet := flow.settings
	var pending := UnsavedPreferences.new()
	pending.use_ash = true
	var line := ann.active
	var recent := ann.recent.duplicate()
	var calls := ann.calls.duplicate()
	check(not sheet.commit_preferences(lab,root,pending) and ann.active==line and not ann.ash,"failed save preserves the current speaker")
	Driver.key(lab,KEY_ESCAPE)
	check(lab.halted,"pause during a report")
	sheet.open()
	sheet.choose(sheet.ASSISTANT)
	sheet.choose(sheet.APPLY)
	check(ann.ash and not ann.warm and not ann.greeting_pending and lab.halted,"pause can switch to system Ash silently")
	check(ann.active=="" and not ann.visible and not ann.available(),"switch stops the outgoing report and clears its captions")
	check(ann.calls==calls and ann.recent==recent,"switch does not reset alert budgets or cooldowns")
	Driver.key(lab,KEY_ESCAPE)
	advance(Ann.HARD_GAP+.1)
	check(ann._where()=="flight" and ann.active=="" and ann.next=="","no link after unpausing")
	check(ann.reserve("ann2_drive",1,Ann.NOTICE,"flight",0.,1.),"Ash accepts the next in-flight event")
	advance(.1)
	check(ann.active=="ann2_drive_sys_1" and ann.caption==Ann.AshChinese[ann.active][0],"the next flight call uses Ash's voice and captions")
	var restored: Game.Preferences = lab.preferences.draft()
	restored.use_ash = false
	lab.apply_preferences(restored)
	check(not ann.ash and not ann.greeting_pending and not lab.preferences.met_ash,"flight calls never consume the first introduction")

func dock_and_sortie() -> void:
	lab.campaign = Run.new()
	flow.rest()
	flow.dock.arrival.finish()
	var run := lab.campaign
	for slot: int in [8,9]: run.slots[slot] = run.card(1,false)
	run.rebuild()
	run.p.funds = 20
	run.offers[0] = 1
	ann.stock_arrived(run,run.offers.duplicate())
	advance(.9)
	check(ann.next=="" and ann.active=="","retained stock is silent")
	run.p.funds = 0
	ann.stock_arrived(run,[])
	advance(.1)
	check(ann.next=="ann2_last_piece_sys_1","unaffordable third copy only reports arrival")
	run.offers[0]=0
	advance(.9)
	check(ann.active=="" and ann.next=="","sold item cancels announcement")
	run.p.funds = 20
	run.offers[0]=1
	flow.dock.execute("offer 0")
	check(ann.next=="","viewing a card does not count as a merge")
	ann.stock_arrived(run,[])
	advance(.1)
	check(ann.next.begins_with("ann2_last_piece_sys_"),"match waits briefly before speaking")
	flow.dock.execute("offer 0")
	check(run.triples==1 and ann.next.begins_with("ann2_triple_done_sys_"),"a confirmed purchase triggers one merge call")
	advance(.4)
	check(ann.active.begins_with("ann2_triple_done_sys_") and not run.pending.is_empty(),"actual discovery screen")
	var before := ann.port_state(run)
	run.p.pieces[0] = 3
	ann.port_change(run,before)
	check(ann.next=="","no queued faction chatter during a merge")
	silence()
	before=ann.port_state(run)
	run.p.pieces[1]=3
	ann.port_change(run,before)
	check(ann.next=="","activation stays quiet")
	advance(.3)
	silence()
	advance(18.)
	before=ann.port_state(run)
	run.p.layers[0]+=1
	ann.port_change(run,before)
	check(ann.next=="","one layer is quiet")
	run.p.layers[0]+=12
	ann.port_change(run,before)
	check(ann.next=="","no faction reports")
	run.pending.clear()
	run.slots[9]=run.card(52)
	run.rebuild()
	run.offers[0]=52
	ann.stock_arrived(run,[])
	advance(1.)
	check(ann.active.begins_with("ann2_owned_sys_"),"new matching supply")
	flow.dock.execute("launch")
	advance(1.)
	check(ann.next=="" and ann.departure_line=="","no extra handoff during a report")
	if flow.bridge.departing: flow.bridge.finish_departure(true)
	check(lab.sector!=null,"voyage reaches live combat")
	if not ann.ash: paused_switch()

func late_changes() -> void:
	silence()
	var run := Run.new()
	lab.campaign = run
	flow.rest()
	flow.dock.arrival.finish()
	run.offers.fill(0)
	run.offers[0] = 1
	run.offers[1] = 52
	for slot: int in [8,9]: run.slots[slot] = run.card(1)
	run.rebuild()
	run.p.funds = 50
	ann.last["ann2_last_piece"] = 1
	ann.stock_arrived(run,[])
	flow.dock.execute("exit")
	advance(.9)
	check(ann.active=="" and ann.next=="","no shopping advice behind the exit confirmation")
	flow.dock.execute("close")
	advance(.1)
	check(ann.next.begins_with("ann2_last_piece_") and not ann.next.ends_with("_1"),"third copy is affordable before a purchase")
	var before := ann.port_state(run)
	check(run.buy(1),"buy another item before the cue plays")
	ann.port_change(run,before)
	run.p.funds = 0
	advance(.85)
	check(ann.active=="ann2_last_piece_sys_1","the match remains, but the captain can no longer afford it")
	silence()
	check(ann.reserve("ann2_triple_done",3,Ann.NOTICE,"port",.24,1.),"merge with a bonus choice")
	run.pending.clear()
	advance(.32)
	check(ann.active.begins_with("ann2_triple_done_sys_") and not ann.active.ends_with("_3"),"a claimed bonus leaves a plain merge confirmation")
	flow.title()
	silence()

func payments() -> void:
	silence()
	var duel := lab.duel
	var ship := lab.ship
	var build := Run.P.new()
	for pact: int in [Run.P.HEAT,Run.P.TIME]:
		build.pieces[pact]=build.required(pact,true)
	build.compile_stats()
	ship.equip(build)
	duel.equip(build)
	duel.armor=80.
	duel.shield=2.
	ship.energy=0.
	ship.budget=duel.heat_budget()
	ship._meter_heat(true)
	duel.fire_cost(ship)
	ann.in_flight([])
	check(ann.next=="" and not duel.heat_armor_cost,"shield-only forced fire is silent")
	duel.shield=.01
	duel.fire_cost(ship)
	ann.in_flight([])
	advance(.2)
	check(ann.active.begins_with("ann2_heat_armor_sys_") and not ann.active.ends_with("_3"),"forced fire crossed shield")
	silence()
	duel.pulse=1
	duel.shield=2.
	duel._timers(ship,false)
	ann.in_flight([])
	check(not duel.time_armor_cost and ann.next=="","shield-only extension stays silent")
	duel.shield=0.
	duel._timers(ship,false)
	ann.in_flight([])
	advance(.2)
	check(ann.active.begins_with("ann2_borrow_hull_sys_"),"extension payment has a distinct warning")
	silence()
	duel._timers(ship,true)
	ann.in_flight([])
	check(ann.next=="" and not duel.sustaining_time,"stopped extension is silent")
	ship.equip(lab.campaign.p)
	duel.equip(lab.campaign.p)
	ship.energy=ship.pacts.heat

func priority_changes() -> void:
	silence()
	var d := lab.duel
	ann.launch(lab.campaign.voyage,false)
	d.shield = 0.
	d.armor = d.pacts.armor*.26
	d.heat_armor_cost = true
	ann.in_flight([])
	check(ann.next_scope=="heat_cost" and ann.next!="","pending drain warning")
	advance(.04)
	d.armor = d.pacts.armor*.24
	ann.in_flight([])
	advance(.15)
	check(ann.active.begins_with("ann2_armor_"),"critical armor supersedes the pending cost warning")
	d.heat_armor_cost = false
	d.armor = d.pacts.armor
	ann.in_flight([])
	silence()
	advance(13.)
	d.heat_armor_cost = true
	ann.in_flight([])
	check(ann.next_scope=="heat_cost" and ann.next!="","a new drain can still be interrupted by a lock")
	advance(.04)
	d.heat_armor_cost = false
	lab.ship.locked = true
	lab.ship.quiet = 0
	ann.in_flight([])
	advance(.12)
	check(ann.active=="ann2_hot_lock_sys_1","stopping forced fire immediately replaces the stale drain with a lock")
	lab.ship.locked = false
	ann.in_flight([])
	silence()

func lead() -> void:
	silence()
	advance(10.)
	var sector := lab.sector
	var duel := lab.duel
	sector.intro=0
	duel.safe_ticks=120
	duel.shield=duel.pacts.shield
	var previous := ann.initial_count
	ann.initial_count=4
	var relief := sector.relief
	sector.relief=null
	var stream := sector.stream
	var waves := sector.waves
	sector.stream=null
	sector.waves=PackedStringArray()
	sector.make("C",Vector2(800,100),100)
	sector.make("C",Vector2(800,300),100)
	var first := sector.make("C",Vector2.ZERO,1)
	var second := sector.make("C",Vector2(0,600),2)
	sector.kill(first)
	ann.in_flight([])
	check(ann.next=="","one kill alone does not earn praise")
	sector.kill(second)
	ann.in_flight([])
	check(ann.next.begins_with("ann2_edge_sys_"),"two main kills with a safe lead")
	var run := lab.campaign
	var origin := run.clock_origin
	run.clock_origin = lab.tick - (Run.Rules.BATTLE_MS-900)*60/1000
	advance(.1)
	check(ann.next=="","hold praise if the mission clock is about to expire")
	run.clock_origin = origin
	ann.next = ""
	# Both kills may instead have happened while the pilot was in danger.
	ann.kills = 0
	ann.critical = true
	duel.armor = duel.pacts.armor*.2
	ann.in_flight([])
	duel.armor = duel.pacts.armor
	ann.in_flight([])
	check(ann.next=="","recovery cannot reuse kills from a critical interval")
	ann.next = ""
	ann.kills = 0
	ann.last_danger = -100.
	ann.in_flight([])
	advance(.9)
	check(ann.active.begins_with("ann2_edge_sys_"),"manual advantage acknowledged")
	silence()
	advance(20.)
	ann.initial_count=previous
	sector.relief=relief
	sector.stream=stream
	sector.waves=waves

func incidents() -> void:
	silence()
	var duel := lab.duel
	duel.armor=100.
	duel.shield=10.
	duel.protected_ticks=0
	duel.cues.clear()
	duel.hurt(174.,Game.Duel.Kind.DIRECT,Vector2.UP)
	lab._present_combat_cues()
	advance(.2)
	check(ann.active.begins_with("ann2_armor_sys_") and ann.next=="","critical shot wins over shield and hit on the same tick")
	silence()
	duel.armor=100.
	duel.shield=10.
	duel.protected_ticks=0
	duel.cues.clear()
	duel.hurt(10.,Game.Duel.Kind.DIRECT,Vector2.RIGHT)
	lab._present_combat_cues()
	advance(.25)
	check(ann.active.begins_with("ann2_break_sys_"),"loss of shield has its own warning")
	silence()
	duel.cues.clear()
	duel.protected_ticks=0
	duel.hurt(1.,Game.Duel.Kind.DIRECT,Vector2.LEFT)
	lab._present_combat_cues()
	advance(.3)
	check(ann.active.begins_with("ann2_hull_sys_"),"armor hit")
	silence()
	advance(5.)
	duel.pulse = 200
	ann.in_flight(["pulse"])
	duel.pulse = 0
	advance(.3)
	check(ann.next=="" and ann.active=="","stale overdrive call is discarded")
	duel.pulse = 200
	ann.in_flight(["pulse"])
	advance(.4)
	check(ann.active.begins_with("ann2_drive_sys_"),"confirmed overdrive")
	var drive := ann.active
	lab.set_halt(true)
	advance(.15)
	check(ann.active==drive and ann.visible and ann.next=="","pause keeps the current line and captions")
	lab.set_halt(false)
	duel.pulse = 0
	advance(.2)
	check(ann.active==drive,"resume and overdrive ending do not cut off the line")
	var interrupted := ann.timer
	lab.toggle_sound()
	check(ann.active=="" and ann.quiet_until==interrupted+Ann.HARD_GAP,"explicit mute still stops speech")
	lab.toggle_sound()
	advance(interrupted+Ann.HARD_GAP-.001-ann.timer)
	check(not ann.available(),"final millisecond after interruption is silent")
	ann.destroyed("K",true)
	check(ann.next=="","boss kill during the last millisecond is dropped")
	advance(1.)
	check(ann.available() and ann.next=="","no boss replay after the gap")
	ann.boss_destroyed=false
	var elite := lab.sector.make("E",Vector2.ZERO,1)
	lab.sector.kill(elite)
	advance(.42)
	check(ann.active=="","a single elite kill stays quiet")
	silence()
	duel.finished=true
	ann.outcome()
	advance(.65)
	check(ann.active.begins_with("m_clear_sys_"),"successful wave reports clear")
	duel.armor=0
	lab.campaign.defense=1
	ann.outcome()
	advance(.8)
	check(ann.next=="" and ann.active.begins_with("m_clear_sys_"),"outcome cannot interrupt an existing voice")
	silence()
	ann.outcome()
	advance(.8)
	check(ann.active.begins_with("m_breach_sys_"),"breach with defense remaining")
	silence()
	lab.campaign.last_loss = 0
	ann.last["m_breach"] = 1
	ann.outcome()
	advance(.8)
	check(ann.active=="m_breach_sys_1","no defense damage claim after a zero-cost loss")
	silence()
	lab.campaign.defense=0
	ann.outcome()
	advance(.8)
	check(ann.active.begins_with("m_loss_sys_"),"depleted defense")
	flow.title()
	advance(.25)
	check(ann.active.begins_with("m_loss_sys_") and ann.visible,"loss continues on the bridge")
	silence()
	Build.launch(lab,0,2)
	lab.sector.kill(lab.sector.boss.core)
	lab.duel.finished = true
	ann.outcome()
	advance(.72)
	check(ann.active.begins_with("m_boss_sys_"),"boss supersedes a generic clear")
	silence()
	ann.destroyed("K",true)
	lab.duel.armor=0
	lab.campaign.defense=0
	ann.outcome()
	advance(.73)
	check(ann.active.begins_with("m_loss_sys_"),"simultaneous loss supersedes a pending boss call")
	flow.title()

func autopilot() -> void:
	silence()
	ann.select_voice(true,ann.ash)
	lab.campaign = Run.new()
	lab.campaign.mode = Run.Mode.AUTO
	flow.rest()
	flow.dock.arrival.finish()
	flow.dock.execute("launch")
	check(flow.bridge.departing and lab.pilot!=null,"real autopilot departure")
	advance(.8)
	check(ann.active=="" and ann.next=="","voice waits for the flyby")
	flow.bridge.finish_departure(true)
	advance(.32)
	check(ann.active.begins_with("auto_launch_warm_"),"skip uses immediate transfer timing")
	silence()
	lab.tick=240
	lab.sector.intro=0
	lab.duel.shield=0.
	lab.pilot.brain.choice="escape"
	ann.in_flight(["break"])
	advance(.18)
	check(ann.active=="ann2_auto_break_warm_1","auto break reports an actual escape")
	advance(ann.bank[ann.active].length)
	advance(ann.quiet_until-ann.timer-.001)
	lab.duel.armor=lab.duel.pacts.armor*.2
	ann.in_flight(["armor"])
	check(ann.active=="" and ann.next=="","low armor cannot bypass the last millisecond of the hard gap")
	lab.duel.armor=lab.duel.pacts.armor
	ann.in_flight([])
	ann._report("heat_armor",1,"heat_cost",Ann.DRAIN,.1,3)
	ann._report("borrow_hull",2,"time_cost",Ann.DRAIN,.1)
	check(ann.next=="","neither armor payment can bypass the hard gap")
	advance(.25)
	check(ann.active=="" and ann.next=="" and ann.available(),"expired alerts do not wait in a queue")
	lab.pilot.brain.choice=""
	lab.duel.armor=lab.duel.pacts.armor*.2
	ann.in_flight(["armor"])
	advance(.18)
	check(ann.active=="ann2_auto_armor_warm_2","neutral alert if no evasion is confirmed")
	silence()
	advance(14.)
	lab.duel.armor=lab.duel.pacts.armor
	ann.in_flight([])
	lab.pilot.brain.choice="dodge"
	lab.duel.armor=lab.duel.pacts.armor*.18
	ann.in_flight(["armor"])
	lab.pilot.brain.choice=""
	advance(.15)
	check(ann.active=="ann2_auto_armor_warm_2","a change of maneuver keeps the warning without claiming evasion")
	silence()
	lab.duel.armor=lab.duel.pacts.armor
	ann.in_flight([])
	var rhythm := lab.pilot.rhythm
	for grade in 3:
		rhythm.start=lab.tick
		rhythm.grade=grade
		rhythm.age=0
		rhythm.until=rhythm.start+rhythm.DURATION[grade]
		advance(.65)
		check(ann.active=="" and ann.next=="","no autopilot rating")
		advance(52.)
		check(ann.active=="" and ann.next=="","held grade does not repeat")
		lab.tick+=600
	lab.duel.shield=0
	ann.in_flight(["armor"])
	advance(.32)
	check(ann.active.begins_with("ann2_auto_hull_warm_"),"autopilot uses the first person")
	flow.title()
	advance(.2)
	check(ann.active.begins_with("ann2_auto_hull_warm_") and ann.visible,"returning to the console keeps the active voice")
	flow.open_radio(false)
	advance(.25)
	check(ann.active.begins_with("ann2_auto_hull_warm_") and ann.next=="","joining a crew during speech skips the handoff without cutting the line")
	flow.coop.leave()
	flow.title()
	silence()
	flow.open_radio(false)
	advance(.44)
	check(ann.active.begins_with("coop_warm_"),"crew handoff")
	advance(14.)
	lab.campaign = Run.new()
	lab.campaign.cooperative = true
	ann.in_flight(["armor","pulse","break"])
	ann.destroyed("K",true)
	ann.outcome()
	advance(1.)
	check(ann.active=="" and ann.next=="","no single-player voice in team or relief combat")
	flow.coop.leave()
	flow.title()
	ann.select_voice(false,ann.ash)
	flow.begin_survival(Run.Voyage.NORMAL,true)
	flow.bridge.finish_departure(true)
	lab.duel.finished=true
	lab.duel.armor=0
	ann.outcome()
	advance(.95)
	check(ann.active=="" and ann.next=="","expedition does not announce a fictional defense value")
	flow.title()
	flow.begin_rush("K",0,true)
	flow.bridge.finish_departure(true)
	advance(.38)
	check(ann.active.begins_with("manual_hard_sys_"),"boss trial uses the high-threat launch")
	flow.title()

func challenge_transitions() -> void:
	lab.audio.music_enabled = false
	for trial: String in ["rush","practice","survival"]:
		silence()
		if trial=="survival": flow.begin_survival(Run.Voyage.NORMAL)
		else: flow.begin_rush("K" if trial=="practice" else "")
		var d := lab.sector
		for batch in 6:
			if d.finished: break
			Build.land_batch(d,lab.ship)
			Build.clear_stream(d)
			d.intro = 0
			if d.boss: d.boss.phase = d.boss.thresholds.size()+1
			for unit: Game.Sector.Unit in d.units.duplicate():
				if d._main(unit) and unit.hp>0: d.kill(unit)
			lab.advance(Vector2.ZERO,Vector2.RIGHT,false,Vector2.ZERO)
		for frame in 42:
			lab._process(1./60.)
			advance(1./60.)
		var line := ann.active
		check(line.begins_with("m_clear_" if trial=="survival" else "m_boss_"),trial+" starts a victory line")
		for frame in 180:
			if lab.menu: break
			lab._process(1./60.)
			advance(1./60.)
		var modes := flow.modes
		var expected: int = {"rush":modes.INTERVAL,"practice":modes.RESULT,"survival":modes.REWARD}[trial]
		check(modes.visible and modes.page==expected,trial+" reaches the automatic intermission")
		if line!="":
			check(ann.active==line and ann.visible and ann.played>.5,trial+" keeps the same line and subtitle")
			if trial=="rush": modes.choose(0)
			# Short lines retain their captions for at least 1.48 seconds.
			var left := maxf(1.48,ann.bank[line].length)-ann.played
			advance(left-.04)
			check(ann.active==line and ann.visible,trial+" reaches the final syllable")
			advance(.05)
			check(ann.active=="" and not ann.visible and absf(ann.quiet_until-ann.timer-Ann.HARD_GAP)<.03,trial+" gap starts at the natural end")
		flow.title()

func flight_checks(use_ash: bool) -> void:
	ann.select_voice(false,use_ash)
	dock_and_sortie()
	payments()
	lead()
	priority_changes()
	incidents()
	late_changes()
	autopilot()
	challenge_transitions()
	silence()
	check(ann.ash==use_ash,"the chosen speaker survives manual flight, autopilot and challenges")

func play() -> void:
	root.add_child(lab)
	flow=lab.flow
	ann=flow.assistant
	ann.simulate=true
	ann.rng.seed=29
	lab.set_physics_process(false)
	lab.set_process(false)
	flow.set_process(false)
	check(lab.preferences.file.is_empty(),"isolated settings")
	catalog()
	catalog(true)
	admission()
	flight_checks(false)
	ash_admission()
	flight_checks(true)
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	finish_suite()
