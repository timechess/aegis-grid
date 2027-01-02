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
	rotation(false)
	rotation(true)
	continuous_navigation()
	menu_changes()
	repeated_stays()
	port_and_flight()
	await playback_exit()
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	finish_suite()

func rotation(use_ash: bool) -> void:
	ann.select_voice(true,use_ash)
	ann.voyage_seen = false
	var expected := {}
	for id: String in ann.bank:
		if id.get_slice("_warm_",0) in ["window","console","catalog","dock"]:
			expected[id] = true
	check(expected.size()==117,"all 108 stories and nine earlier warm observations")
	for key: String in ["catalog_warm_1","catalog_warm_2","catalog_warm_32"]:
		ann.idle_played = expected.duplicate()
		ann.idle_played.erase(key)
		check(ann._idle_line("catalog")!=key,"no shared combat memories before a first flight "+key)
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
			ann._idle_call(place,Ann.IDLE_DELAY+.01)
			ann.mix(.2)
			var id := ann.active
			check(expected.has(id) and not seen.has(id) and id!=previous,"shared rotation in "+place+" "+id)
			if id=="": return
			check(ann.last[id.get_slice("_warm_",0)]==id.get_slice("_warm_",1).to_int(),"whole variant number "+id)
			seen[id] = true
			previous = id
			ann.mix(ann.bank[id].length+1.5)
		check(seen.size()==expected.size(),"full cycle in "+place)
	ann.select_voice(false,use_ash)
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

func continuous_navigation() -> void:
	flow.title()
	ann.select_voice(true)
	ann.mix(100.)
	var driver := preload("BridgeDriver.gd")
	for i in 4:
		flow.bridge.panel.page="home"
		driver.key(lab,KEY_DOWN)
		advance(2.)
		flow.bridge.panel.page="plugins"
		advance(2.)
		flow.bridge.panel.page="settings"
		advance(1.)
	advance(.3)
	check(ann.active!="" and ann.last_was_idle,"first story after twenty seconds across active cockpit pages")
	flow.title()

func menu_changes() -> void:
	ann.select_voice(true)
	ann.mix(100.)
	advance(9.99)
	flow.bridge.panel.page = "plugins"
	advance(10.)
	check(ann.active=="" and ann.next=="","initial cockpit delay")
	ann.advance(.02)
	var story := ann.active
	check(story!="" and ann.last_idle==story and ann.visible,"archive starts a real shared story")
	flow.bridge.panel.page = "home"
	ann.advance(.1)
	check(ann.active==story and ann.visible,"let the same story continue within the bridge")
	if story=="": return
	advance(Ann.Bank[story].length-ann.played+.01)
	var rest := ann.idle_rest
	advance(10.)
	flow.bridge.panel.page = "enemies"
	advance(rest-10.1)
	check(ann.active=="" and ann.next=="" and absf(ann.idle_rest-.1)<.001,"a page change preserves the sampled rest")
	advance(.2)
	check(ann.active!="" and ann.active!=story and ann.idle_played.size()==2,"the next page continues the shared rotation")
	flow.title()
	ann.mix(100.)
	flow.bridge.panel.page = "enemies"
	advance(19.95)
	check(ann.next=="" and ann.active=="","just before the first call")
	flow.begin_voyage()
	check(ann.next=="" and ann.active=="" and not ann.visible,"a pending story cannot enter the voyage")
	flow.title()

func repeated_stays() -> void:
	for warm: bool in [true,false]:
		for page: String in ["window","home","solo","plugins"]:
			flow.title()
			ann.select_voice(warm)
			ann.mix(100.)
			if page=="window":
				flow.bridge.look_up()
				for i in 25: flow.bridge.advance(.1)
			else:
				flow.bridge.panel.page = page
			var place := ann._where()
			var expected: String = {"window":"window","home":"home","solo":"mode","plugins":"catalog"}[page]
			check(place==expected,"reach "+page)
			if place!=expected: return
			advance(Ann.IDLE_DELAY+.5)
			var heard := {}
			var pauses := {}
			for i in 4:
				var id := ann.active
				check(id!="" and not heard.has(id),"fresh line without leaving "+page)
				if id=="": return
				heard[id] = true
				advance(Ann.Bank[id].length-ann.played+.01)
				var ended := ann.timer
				advance(19.9)
				check(ann.active=="" and ann.next=="","the full pause follows the end of "+id)
				while ann.active=="" and ann.timer-ended<30.1: ann.advance(.05)
				var gap := ann.timer-ended
				pauses[snappedf(gap,.05)] = true
				check(gap>=19.99 and gap<=30.05 and ann.active!="" and ann.active!=id,"20-30 s between calls on "+page)
				if ann.active=="": return
			check(pauses.size()>1,"vary pauses while staying on "+page)
			advance(Ann.Bank[ann.active].length+1.)
			flow.begin_voyage()
			check(ann.idle_rest<0. and ann.next=="","leaving during a rest cancels the next story")
	flow.title()
	ann.select_voice(true)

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
	check(not ann.available() and ann._where()=="port","a cut story keeps its gap in port")
	advance(Ann.HARD_GAP-.01)
	check(not ann.available(),"last moment of post-story silence in port")
	advance(.02)
	check(ann.available(),"port reports become available after the gap")
	for warm: bool in [true,false]:
		ann.select_voice(warm)
		check(remains_quiet(250),"no port chatter even at extended dwell")
	var before := ann.port_state(lab.campaign)
	lab.campaign.p.pieces[1] = 3
	ann.port_change(lab.campaign,before)
	ann.advance(.3)
	check(ann.active=="","protocol changes remain quiet")
	flow.title()
	ann.select_voice(true)
	start_story()
	ann.advance(Ann.Bank["window_warm_30"].length)
	check(ann.active=="" and not ann.available(),"natural end keeps silence on the bridge")
	flow.begin_survival(Run.Voyage.NORMAL,false)
	check(not ann.available() and ann.next=="","a completed story keeps its gap during launch")
	advance(Ann.HARD_GAP+.01)
	lab.duel.armor = 1
	ann.in_flight(["armor"])
	ann.advance(.15)
	check(ann.active.begins_with("ann2_armor_warm_"),"first critical armor warning is heard")
	ann.advance(10.)
	check(remains_quiet(220),"no combat idle")
	ann.select_voice(false)
	check(remains_quiet(220),"no combat idle with the system voice")
	flow.title()
	ann.select_voice(true)

func play_stream(use_ash := false) -> void:
	# Use the actual stream even with the test runner's dummy audio driver.
	ann.simulate = false
	ann.select_voice(true,use_ash)
	ann.mix(100.)
	advance(12.)
	flow.book.open()
	advance(8.1)
	flow.title()
	check(ann.last_was_idle and ann.active!="","automatic story survives the handbook transition")
	var story := ann.active
	var held := true
	for i in 20:
		await create_timer(.05).timeout
		# An offscreen runner may lose OS focus before its first mixer tick.
		# A paused player still has a nonzero cursor. Check the interruption
		# before sending the same focus-return signal as the lobby test.
		if not ann.focused:
			held = held and ann.active==story and ann.output.stream_paused and ann.visible
			root.focus_entered.emit()
			continue
		ann.advance(.05)
		if ann.output.get_playback_position()>.1: break
	check(held and ann.active==story,"focus changes keep the original story")
	check(ann.output.playing and ann.output.stream!=null,"playing a real story")
	check(ann.output.get_playback_position()>0.,"the audio mixer consumed the story")
	if ann.output.stream!=null and story!="":
		check(ann.output.stream.resource_path==Ann.file(story,use_ash),"the selected assistant owns the decoded story")

func check_stopped(label: String) -> void:
	check(not ann.output.playing and ann.output.stream==null and not ann.visible and ann.caption=="",label)
	# Let the audio thread finish its stop before tearing the game down.
	await create_timer(.16).timeout
	ann.simulate = true

func playback_exit() -> void:
	await play_stream()
	var story := ann.active
	var stream := ann.output.stream
	var fit := preload("res://tests/fixtures/BuildFixture.gd").trial_fit()
	flow.session.prompt = "build"
	flow.session.trial_builds.assign([fit])
	flow.session.trial_lock = fit.source
	flow.session.decide(0)
	ann.advance(.05)
	check(flow.contracts.visible and ann.active==story and ann.visible and ann.output.stream==stream,"trial contracts keep the bridge story and its captions")
	flow.contracts.key_pressed(KEY_SPACE)
	ann.advance(.05)
	check(flow.contracts.preview and ann.active==story and ann.output.playing,"reading selected effects keeps real speech")
	var pos := ann.played
	root.focus_exited.emit()
	advance(18.)
	await create_timer(.15).timeout
	check(ann.output.stream_paused and ann.active==story and ann.played==pos,"losing focus holds the actual cockpit stream")
	root.focus_entered.emit()
	await create_timer(.18).timeout
	ann.advance(.18)
	check(ann.output.playing and ann.active==story and ann.played>pos,"restoring focus resumes the same story")
	flow.contracts.close()
	flow.contracts.close()
	ann.advance(.05)
	check(not flow.contracts.visible and ann.active==story and ann.output.stream==stream,"returning to build selection continues the line once")
	lab.campaign = Run.new()
	flow.rest()
	await check_stopped("entering the port stops real speech before arrival")
	flow.title()
	await play_stream(true)
	flow.begin_survival(Run.Voyage.NORMAL,false)
	await check_stopped("direct launch stops real speech before the first flight tick")
	flow.title()
	await play_stream(true)
	flow.open_radio(false)
	await check_stopped("crew handoff stops the story immediately")
	ann.simulate = false
	check(not ann.available(),"crew handoff respects the interrupted story gap")
	advance(Ann.HARD_GAP-.01)
	check(ann.active=="","no premature lobby playback")
	advance(.06)
	root.focus_exited.emit()
	advance(15.)
	check(ann.next.begins_with("coop_warm_") and ann.active=="","permission prompt preserves pending handoff")
	root.focus_entered.emit()
	ann.advance(.3)
	check(ann.active.begins_with("coop_warm_"),"handoff after the full gap and focus return")
	await create_timer(.16).timeout
	ann.advance(.16)
	var greeting := ann.active
	if ann.output.stream!=null and greeting!="":
		check(ann.output.stream.resource_path==Ann.file(greeting,true),"Ash stays on the channel through the crew handoff")
	var position := ann.played
	root.focus_exited.emit()
	advance(15.)
	await create_timer(.2).timeout
	check(ann.output.stream_paused and ann.active==greeting and ann.played==position and ann.visible,"permission prompt pauses audio and captions")
	root.focus_entered.emit()
	await create_timer(.2).timeout
	ann.advance(.2)
	check(ann.output.playing and ann.active==greeting and ann.played>position,"same handoff resumes with the mixer")
	ann.reset_channel()
	await check_stopped("release the lobby stream")
	flow.coop.leave()
	flow.title()
	lab.preferences.levels[3] = 0
	start_story()
	check(not ann.audible_start,"caption-only story")
	ann.simulate = false
	ann.advance(8.)
	lab.preferences.levels[3] = 90
	ann.advance(.05)
	await create_timer(.2).timeout
	ann.advance(.2)
	check(ann.output.playing and ann.output.get_playback_position()>7.9 and ann.played>8.,"raising voice volume joins the caption at its current position")
	ann.reset_channel()
	await check_stopped("stop the resumed stream")
	lab.preferences.levels[3] = 0
	start_story()
	flow.begin_rush(preload("res://tests/fixtures/BuildFixture.gd").trial_fit(),{},true)
	check(not ann.visible and ann.active=="" and ann.caption=="","no story text on launch")
	preload("BridgeDriver.gd").passage(lab)
	ann.advance(.3)
	check(ann.active=="" and not ann.available(),"a launch cannot bypass the caption-only story gap")
	advance(Ann.HARD_GAP)
	check(ann.available() and ann.next=="","suppressed departures are not replayed")
