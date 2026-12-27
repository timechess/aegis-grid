extends "res://tests/fixtures/TestTree.gd"

const Game := preload("res://src/app/Game.gd")
const Ann := preload("res://src/audio/FlightAssistant.gd")
const Run := Game.Run
var lab := Game.new()
var flow: Game.Flow
var ann: Ann

func _initialize() -> void:
	play.call_deferred()

func advance(seconds: float) -> void:
	# Advance both the dwell counter and the short-lived request window.
	while seconds>.00001:
		var dt := minf(seconds,.05)
		ann.advance(dt)
		seconds -= dt

func play() -> void:
	root.add_child(lab)
	lab.set_physics_process(false)
	lab.set_process(false)
	flow = lab.flow
	flow.set_process(false)
	ann = flow.assistant
	ann.simulate = true
	ann.rng.seed = 176
	check(lab.preferences.file.is_empty(),"use an isolated cockpit")
	rotation()
	menu_changes()
	port_and_flight()
	await playback_exit()
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	finish_suite()

func rotation() -> void:
	var expected := {}
	for id: String in Ann.Bank:
		if id.get_slice("_warm_",0) in ["window","console","catalog","dock"]:
			expected[id] = true
	check(expected.size()==117,"all 108 stories and nine earlier warm observations")
	ann.select_voice(true)
	ann.idle_played = expected.duplicate()
	ann.idle_played.erase("catalog_warm_1")
	check(ann._idle_line("catalog")!="catalog_warm_1","a first connection cannot recall a previous voyage")
	ann.voyage_seen = true
	ann.idle_played = expected.duplicate()
	ann.idle_played.erase("catalog_warm_1")
	check(ann._idle_line("home")=="catalog_warm_1","a remembered voyage joins the whole pool")
	ann.idle_played.clear()
	var previous := ""
	for place: String in ["window","home","mode","catalog"]:
		var seen := {}
		for i in expected.size():
			ann.mix(100.)
			ann._idle_call("",0.)
			ann._idle_call(place,Ann.IDLE_DELAY[place]+.01)
			ann.mix(.2)
			var id := ann.active
			check(expected.has(id) and not seen.has(id) and id!=previous,"shared rotation in "+place+" "+id)
			if id=="": return
			check(ann.last[id.get_slice("_warm_",0)]==id.get_slice("_warm_",1).to_int(),"whole variant number "+id)
			seen[id] = true
			previous = id
			ann.mix(Ann.Bank[id].length+1.5)
		check(seen.size()==expected.size(),"full cycle in "+place)
	ann.select_voice(false)
	for place: String in ["window","home","mode","catalog"]:
		for i in 12:
			ann.mix(100.)
			ann._idle_call("",0.)
			ann._idle_call(place,36.)
			ann.mix(.2)
			var id := ann.active
			check("_sys_" in id and not id.begins_with("dock_"),"system status only "+place)
			check(not id.begins_with("catalog_") or place=="catalog","archive terminal is contextual")
			check(id!="window_sys_3" or place=="window","exterior view is contextual")
			ann.mix(10.)

func menu_changes() -> void:
	ann.select_voice(true)
	ann.mix(100.)
	advance(31.99)
	check(ann.active=="" and ann.next=="","console waits for dwell")
	ann.advance(.02)
	var canceled := ann.next
	check(canceled!="" and ann.idle_played.is_empty(),"reservation alone does not consume a story")
	flow.bridge.panel.page = "plugins"
	ann.advance(.3)
	check(ann.next=="" and ann.active=="" and ann.idle_played.is_empty(),"changing page cancels pending voice")
	advance(34.72)
	ann.advance(.21)
	var story := ann.active
	check(story!="" and ann.last_idle==story and ann.visible,"archive starts a real shared story")
	flow.bridge.panel.page = "home"
	ann.advance(.1)
	check(ann.active==story and ann.visible,"let the same story continue within the bridge")
	advance(250.)
	check(ann.active=="" and ann.next=="" and ann.idle_played.size()==1,"one continuing story per stay")
	ann.advance(.25)
	check(ann.active=="","no delayed second story")
	flow.bridge.panel.page = "enemies"
	advance(35.05)
	check(ann.next!="","pending before committing the voyage")
	flow.begin_voyage()
	check(ann.next=="" and ann.active=="" and not ann.visible,"a pending story cannot enter the voyage")
	flow.title()

func start_story() -> void:
	if ann.active!="": ann.mix(Ann.Bank[ann.active].length+1.5)
	ann.mix(100.)
	check(ann.reserve("window",30,Ann.IDLE,"home",0.,1.),"reserve a minute-long line")
	ann.advance(.01)
	check(ann.active=="window_warm_30" and ann.visible,"start a minute-long line")

func remains_quiet(seconds: int) -> bool:
	for i in seconds:
		ann.advance(1.)
		if ann.active!="" or ann.next!="" or ann.visible: return false
	return true

func port_and_flight() -> void:
	start_story()
	ann.advance(21.)
	lab.campaign = Run.new()
	flow.rest()
	flow.dock.arrival.finish()
	check(ann.active=="" and ann.next=="" and not ann.visible and ann.caption=="","port entry immediately clears voice and text")
	check(ann.available() and ann._where()=="port","a canceled story leaves port reports available")
	for warm: bool in [true,false]:
		ann.select_voice(warm)
		check(remains_quiet(250),"no port chatter even at extended dwell")
	var before := ann.port_state(lab.campaign)
	lab.campaign.p.pieces[1] = 3
	ann.port_change(lab.campaign,before)
	ann.advance(.3)
	check(ann.active=="faction_sys_1","the port still announces real protocol changes")
	flow.title()
	ann.select_voice(true)
	start_story()
	ann.advance(Ann.Bank["window_warm_30"].length)
	check(ann.active=="" and not ann.available(),"natural end keeps silence on the bridge")
	flow.begin_survival(Run.Voyage.NORMAL,false)
	check(ann.available() and ann.next=="","a story gap cannot block the first alarm")
	lab.duel.armor = 1
	ann.in_flight(["armor"])
	ann.advance(.15)
	check(ann.active.begins_with("m_armor_warm_"),"first critical armor warning is heard")
	ann.advance(10.)
	check(remains_quiet(220),"no combat idle")
	ann.select_voice(false)
	check(remains_quiet(220),"no combat idle with the system voice")
	flow.title()
	ann.select_voice(true)

func play_stream() -> void:
	# Use the actual stream even with the test runner's dummy audio driver.
	ann.simulate = false
	start_story()
	for i in 20:
		await create_timer(.05).timeout
		ann.advance(.05)
		if ann.output.get_playback_position()>.1: break
	check(ann.output.playing and ann.output.stream!=null,"playing a real story")
	check(ann.output.get_playback_position()>0.,"the audio mixer consumed the story")

func check_stopped(label: String) -> void:
	check(not ann.output.playing and ann.output.stream==null and not ann.visible and ann.caption=="",label)
	# Let the audio thread finish its stop before tearing the game down.
	await create_timer(.16).timeout
	ann.simulate = true

func playback_exit() -> void:
	await play_stream()
	lab.campaign = Run.new()
	flow.rest()
	await check_stopped("entering the port stops real speech before arrival")
	flow.title()
	await play_stream()
	flow.begin_survival(Run.Voyage.NORMAL,false)
	await check_stopped("direct launch stops real speech before the first flight tick")
	flow.title()
	await play_stream()
	flow.open_radio(false)
	await check_stopped("crew handoff stops the story immediately")
	ann.advance(.3)
	check(ann.active.begins_with("coop_warm_"),"immediate handoff after idle")
	flow.coop.leave()
	flow.title()
	lab.preferences.levels[3] = 0
	start_story()
	check(not ann.audible_start,"caption-only story")
	flow.begin_rush("K",0,true)
	check(not ann.visible and ann.active=="" and ann.caption=="","no story text on launch")
	flow.bridge.finish_departure(true)
	ann.advance(.3)
	check(ann.active.begins_with("manual_hard_warm_"),"the departure call is unaffected")
