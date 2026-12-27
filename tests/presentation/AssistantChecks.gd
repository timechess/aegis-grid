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

func catalog() -> void:
	var han := RegEx.create_from_string("[一-龥]")
	var missing := ""
	var shared := 0
	var stories := 0
	check(Ann.Bank.size()==256 and Ann.Chinese.size()==256 and Ann.English.size()==256,"complete voice and caption catalogs")
	for id: String in Ann.Bank:
		if not Ann.English.has(id) or not Ann.Chinese.has(id):
			check(false,"missing caption key "+id)
			continue
		var item: Dictionary = Ann.Bank[id]
		var en: Array = Ann.English[id]
		var zh: Array = Ann.Chinese[id]
		check(en.size()==zh.size() and en.size()==item.get("cuts",[]).size()+1,"matching caption cuts "+id)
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
		var stream := load(Ann.file(id)) as AudioStream
		check(stream!=null and absf(stream.get_length()-item.length)<.12,"decodable complete line "+id)
		check(stream!=null and not stream.has_loop(),"non-looping voice "+id)
		if "_sys_" in id:
			shared += 1
			check(Ann.Bank.has(id.replace("_sys_","_warm_")),"paired call "+id)
		elif not Ann.Bank.has(id.replace("_warm_","_sys_")):
			stories += 1
			check(id.get_slice("_warm_",0) in ["window","console","catalog","dock"],"warm-only line is a story "+id)
	check(missing=="","missing subtitle characters "+missing)
	check(shared==74 and stories==108,"74 paired calls and 108 new warm stories")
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
	ann._focus(false)
	check(not ann.available() and ann.active=="","lost focus clears voice")
	ann._focus(true)
	ann.select_voice(false)
	check(not ann.available(),"switching context does not reset the cooldown")
	ann.idle_place = "window"
	ann.idle = Ann.IDLE_DELAY.window-.02
	advance(.05)
	check(ann.idle<.05 and ann.next=="","a blocked first attempt restarts the dwell clock")
	advance(19.)
	check(ann.active=="" and ann.next=="","idle call cannot be postponed until cooldown ends")
	advance(1.4)
	check(ann.last_was_idle and ann.active!="" and "_sys_" in ann.active,"a fresh dwell starts another system observation")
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
	flow.bridge.panel.page = "home"
	lab.preferences.levels[3]=90
	lab.preview_mix(lab.preferences)
	lab.preferences.english=false
	Game.L.english=false
	silence()

func dock_and_sortie() -> void:
	lab.campaign = Run.new()
	flow.rest()
	flow.dock.arrival.finish()
	var run := lab.campaign
	for slot: int in [8,9]: run.slots[slot] = run.card(1,false)
	run.rebuild()
	run.p.funds = 20
	run.offers[0] = 1
	flow.dock.execute("offer 0")
	check(ann.next=="","viewing a card does not count as a merge")
	flow.dock.execute("offer 0")
	check(run.triples==1 and ann.next.begins_with("triple_sys_"),"a confirmed purchase triggers one merge call")
	advance(.4)
	check(ann.active.begins_with("triple_sys_") and not run.pending.is_empty(),"actual discovery screen")
	var before := ann.port_state(run)
	run.p.pieces[0] = 3
	ann.port_change(run,before)
	check(ann.next=="","no queued faction chatter during a merge")
	silence()
	before=ann.port_state(run)
	run.p.pieces[1]=3
	ann.port_change(run,before)
	check(ann.next=="faction_sys_1","activation is distinct from stack growth")
	advance(.3)
	silence()
	advance(18.)
	before=ann.port_state(run)
	run.p.layers[0]+=1
	ann.port_change(run,before)
	check(ann.next=="","one layer is quiet")
	run.p.layers[0]+=Ann.STACK_GAIN
	ann.port_change(run,before)
	check(ann.next=="faction_sys_2","substantial stack growth")
	advance(.5)
	run.pending.clear()
	flow.dock.execute("launch")
	advance(1.)
	check(ann.active=="faction_sys_2" and ann.next=="" and ann.departure_line=="","departure preserves the port line without queuing a greeting")
	if flow.bridge.departing: flow.bridge.finish_departure(true)
	check(lab.sector!=null,"voyage reaches live combat")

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
	check(ann.active.begins_with("m_armor_sys_") and ann.next=="","critical shot wins over shield and hit on the same tick")
	silence()
	duel.armor=100.
	duel.shield=10.
	duel.protected_ticks=0
	duel.cues.clear()
	duel.hurt(10.,Game.Duel.Kind.DIRECT,Vector2.RIGHT)
	lab._present_combat_cues()
	advance(.25)
	check(ann.active.begins_with("m_shield_sys_"),"loss of shield has its own warning")
	silence()
	duel.cues.clear()
	duel.protected_ticks=0
	duel.hurt(1.,Game.Duel.Kind.DIRECT,Vector2.LEFT)
	lab._present_combat_cues()
	advance(.3)
	check(ann.active.begins_with("m_hit_sys_"),"armor hit")
	silence()
	duel.pulse = 200
	ann.in_flight(["pulse"])
	duel.pulse = 0
	advance(.3)
	check(ann.next=="" and ann.active=="","stale overdrive call is discarded")
	duel.pulse = 200
	ann.in_flight(["pulse"])
	advance(.4)
	check(ann.active.begins_with("m_drive_sys_"),"confirmed overdrive")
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
	check(ann.active.begins_with("m_elite_sys_"),"enemy destruction, not sighting, credits a kill")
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
	ann.select_voice(true)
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
	var rhythm := lab.pilot.rhythm
	for grade in 3:
		rhythm.start=lab.tick
		rhythm.grade=grade
		rhythm.age=0
		rhythm.until=rhythm.start+rhythm.DURATION[grade]
		advance(.65)
		var expected: String = ["a_regular_warm_","a_ace_warm_","a_rookie_warm_"][grade]
		check(ann.active.begins_with(expected),"actual autopilot interval "+expected)
		advance(52.)
		check(ann.active=="" and ann.next=="","held grade does not repeat")
		lab.tick+=600
	ann.in_flight(["armor"])
	advance(.32)
	check(ann.active.begins_with("a_hit_warm_"),"autopilot uses the first person")
	flow.title()
	advance(.2)
	check(ann.active.begins_with("a_hit_warm_") and ann.visible,"returning to the console keeps the active voice")
	flow.open_radio(false)
	advance(.25)
	check(ann.active.begins_with("a_hit_warm_") and ann.next=="","joining a crew during speech skips the handoff without cutting the line")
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
	ann.select_voice(false)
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
			var left := maxf(1.48,Ann.Bank[line].length)-ann.played
			advance(left-.04)
			check(ann.active==line and ann.visible,trial+" reaches the final syllable")
			advance(.05)
			check(ann.active=="" and not ann.visible and absf(ann.quiet_until-ann.timer-Ann.HARD_GAP)<.03,trial+" gap starts at the natural end")
		flow.title()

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
	admission()
	dock_and_sortie()
	incidents()
	autopilot()
	challenge_transitions()
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	finish_suite()
