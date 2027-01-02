extends Control

const Pref := preload("res://src/app/Preferences.gd")
const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const Hints := preload("res://src/ui/CombatHints.gd")

const L := preload("res://src/ui/FlightText.gd")
var settings := preload("res://src/ui/Settings.gd").new()
const DuelEffects := preload("res://src/render/DuelEffects.gd")
const LessonPanel := preload("res://src/ui/LessonPanel.gd")
var panel := LessonPanel.new()
const Chart := preload("res://src/ui/StarChart.gd")
const Stacks := preload("res://src/campaign/StackReport.gd")
var builds := preload("res://src/ui/BuildPanel.gd").new()
const Bridge := preload("res://src/ui/bridge/Bridge.gd")
const Duel := preload("res://src/combat/Duel.gd")
const Z := Vector2.ZERO
const R := Vector2.RIGHT
const GREEN := Color("61f6ce")
const WHITE := Color("ecf8ff")
const MUTED := Color("a2bed6")
const GOLD := Color("ffc566")
const BLUE := Color("24dffc")
const INK := Color("061421")
const TITLES := ["",Msg.pilot_flow_flight_wrapping,Msg.pilot_flow_fire_overdrive,Msg.pilot_flow_drift_trails,Msg.pilot_flow_perfect_drift,Msg.pilot_flow_trail_burst,Msg.pilot_flow_precision_ram,Msg.pilot_flow_relaunch]
const School := preload("res://src/training/TrickSchool.gd")
var school := School.new()
var victory_hold := 0
var quiet_ticks := 0
var goal_ribbon := -1
# The unattended lesson plays both examples. T chooses one explicitly
# and its selection survives replay, practice and retry within lesson 4.
enum DriftDemo { BOTH, WINGS, COMET }
const COMET_START := 510
var drift_demo := DriftDemo.BOTH
var flame_example := false
var slow_lesson := false
var half_step := false
const LENGTHS := [0,1030,924,540,984,570,453,570]
const START_CHARGE := 90
const PULSE_HITS := 5
const BLOCKS := 3
const DRIFT_BRAKE := 60
const TrailRules := preload("res://src/combat/TrailRules.gd")
const Sector := preload("res://src/combat/Sector.gd")
var bans := preload("res://src/ui/BanPanel.gd").new()
var assistant := preload("res://src/audio/FlightAssistant.gd").new()
var session := preload("CampaignSession.gd").new()
const Run := preload("res://src/campaign/DockRun.gd")
const Mode := Run.Mode
var modes := preload("res://src/ui/ModePanel.gd").new()
var records := preload("res://src/ui/archive/ClearRecords.gd").new()
var contracts := preload("res://src/ui/trial/TrialPanel.gd").new()
var book := preload("res://src/ui/Handbook.gd").new()
var desk := preload("res://src/training/TrainingDesk.gd").new()
var dock := preload("res://src/ui/Dock.gd").new()
var coop := preload("res://src/coop/CoopSession.gd").new()
var comms := preload("res://src/coop/SignalPanel.gd").new()
var approach := preload("res://src/ui/FinalApproach.gd").new()
var lab: Node2D
var bridge := Bridge.new()
var gate := preload("res://src/ui/VoyageGate.gd").new()
var wave_cue := preload("res://src/ui/WaveCue.gd").new()
var last_report: Stacks
var clearance := preload("res://src/ui/ClearBuildPanel.gd").new()
const Port := preload("res://src/ui/PortConsole.gd")
var button_face := Port.new()
var flight_keys := preload("res://src/ui/port/Glass.gd").new()
var font := Port.Type.body()
var frame := 0
var complete := false
var clock := 0.0
var selected := 0
var option_focus := -1
var demo_stride := 1
var last_mouse := Vector2.INF

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	button_face.c = self
	flight_keys.c = self
	session.flow = self
	bridge.flow = self
	add_child(bridge.shade)
	bridge.shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bridge)
	for view: Control in [desk, dock, book, bans, records, modes, coop, builds, approach, settings, contracts]:
		view.flow = self
		add_child(view)
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	comms.crew = coop
	add_child(comms)
	comms.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for overlay: Control in [wave_cue,gate]:
		add_child(overlay)
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gate.launched.connect(_handoff)
	clearance.flow = self
	add_child(clearance)
	clearance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(assistant)
	assistant.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	assistant.attach(self)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func begin_voyage(kind: int = Mode.STANDARD,level := -1) -> void:
	lab.campaign = Run.new()
	lab.campaign.mode = kind
	lab.campaign.difficulty = clampi(lab.preferences.difficulty if level<0 else level,0,Run.Voyage.max_level(kind))
	lab.campaign.roll_bans()
	session.start(lab.campaign)
	bans.open(lab.campaign)
	bridge.cover()
	lab.audio.notify("ui_chart")
	queue_redraw()

func begin_survival(level: int,inaugural := false) -> void:
	var run := Run.new()
	run.difficulty = level
	Run.Survival.new().start(run)
	lab.campaign = run
	session.start(run)
	launch(run.voyage,false,inaugural)

func begin_rush(fit: Dictionary,selection := {},inaugural := false) -> void:
	var run := Run.new()
	if not Run.BossRush.new().start(run,fit,selection):
		title()
		session.ask_sortie(false,Mode.RUSH)
		return
	if not session.profile(Mode.RUSH).consume_trial():
		contracts.queue_redraw()
		return
	contracts.hide()
	session.prompt = ""
	lab.campaign = run
	session.start(run)
	launch(run.voyage,false,inaugural)

func after_challenge() -> void:
	var run: Run = lab.campaign
	if lab.duel.armor<=0:
		modes.result(run,lab.duel.armor>0)
	elif run.survival:
		modes.reward(run)
	else:
		modes.interval(run)

# Only a non-terminal sortie enters the port. The finish event has already
# paid out, adjusted the line and written its checkpoint before this test.
func bound_for_port() -> bool:
	var r: Run = lab.campaign
	if not r or lab.menu or not lab.duel.finished or r.cooperative or not r.uses_defense(): return false
	if lab.duel.armor<=0: return r.defense>0
	return r.wave<15

func land() -> void:
	if not bound_for_port(): return
	if lab.duel.armor>0: post_battle()
	else: after_breach()

func _last_bearing() -> Transform2D:
	if lab.menu or not lab.sector or lab.duel.armor<=0 or not lab.hull.visible: return Transform2D.IDENTITY
	if not lab.steady: dock.sky.take_field(lab.sky)
	return lab.hull.get_global_transform_with_canvas()

func rest(moored := false) -> void:
	var flight := Transform2D.IDENTITY if moored else _last_bearing()
	_start(-1,false)
	var run: Run = lab.campaign
	dock.open(run,false,flight,false,moored)
	if lab.manual and dock.arrival.visible and dock.arrival.first:
		gate.undock()
	else:
		dissolve(.13 if not moored else .18)

func exhausted() -> bool:
	if not lab.campaign or not lab.duel.finished or lab.duel.armor>0: return false
	if lab.campaign.uses_defense(): return lab.campaign.defense<=0
	return lab.campaign.rescues==0

func after_breach() -> void:
	var r: Run = lab.campaign
	if not r or r.cooperative or not r.uses_defense() or r.defense<=0: return
	if r.wave==15:
		# There is no sixteenth port. Return to the same shop without
		# issuing another allowance, challenge draft or clear receipt.
		if r.regroup(): show_ordeal(r,not lab.menu)
	else: rest()

func voyage_complete() -> bool:
	return lab.campaign!=null and lab.campaign.uses_defense() and not lab.campaign.cooperative and lab.duel.finished and lab.duel.armor>0 and lab.stage_id==15

func post_battle() -> void:
	var run: RefCounted = lab.campaign
	if not run or not bound_for_port() or lab.duel.armor<=0: return
	if run.burden.required(run.wave):
		if run.burden.offer(run): show_ordeal(run,true)
	else:
		rest()

# Campaign losses are resolved by their own result panels. R may restart
# practice and lessons, never a settled voyage or a pending expedition.
func _retry_practice() -> void:
	if not lab.campaign: _start(lab.lesson,false,drift_demo)

func show_ordeal(run: RefCounted,approaching := false) -> void:
	if lab.campaign!=run: return
	var flight := _last_bearing() if approaching else Transform2D.IDENTITY
	_start(-1,false)
	dock.open(run,true,flight,approaching)
	dissolve(.13 if approaching else .23)

# Actions originate on the cockpit instruments. Every action that advances
# a run is dispatched to the existing session, port or room state machine.
func route(action: String) -> void:
	var console := bridge.panel
	var kind := console.mode
	match action:
		"new": session.ask_new(kind)
		"resume":
			session.resume(kind)
			console.status = session.warning()
		"crew":
			if not OS.has_feature("web") and kind in [Mode.STANDARD,Mode.AUTO]:
				session.ask_sortie(true,kind)
		"engage":
			if session.prompt in ["difficulty","build"]:
				session.decide(session.selection)
		"first","second":
			if session.prompt in ["new","lesson","rescue"]:
				session.decide(int(action=="second"))
		"lesson":
			session.acknowledge_lesson()
			begin_lesson()
		"training":
			desk.open()
			dissolve()
		"book":
			book.open()
			dissolve()
		"records":
			records.open(kind)
			dissolve()
	if coop.visible or desk.visible or records.visible:
		bridge.cover()

func begin_lesson() -> void:
	_start(1,true)
	training_entry()

func training_entry() -> void:
	if lab.manual: gate.release(lab)

func open_radio(automatic: bool) -> void:
	bridge.cover()
	coop.open(automatic)
	assistant.join_crew()
	dissolve(0.22)

func title() -> void:
	last_report = null
	if lab.campaign and lab.sector and lab.sector.audit:
		lab.sector.audit.finish(lab.sector,"abandoned")
		lab.sector.audit = null
	session.before_exit()
	session.prompt = ""
	session.requested = Mode.STANDARD
	session.trial_builds.clear()
	contracts.hide()
	session.trial_lock = ""
	session.incoming_trial = {}
	clearance.hide()
	modes.hide()
	records.hide()
	bans.hide()
	book.hide()
	dock.arrival.finish()
	dock.hide()
	lab.campaign = null
	lab.training = false
	desk.hide()
	_start(-1,false)
	var initial := not bridge.started and get_tree().current_scene==lab
	bridge.present(initial,OS.get_cmdline_user_args().has("--skip-intro"))
	bridge.panel.status = session.warning()

func _start(stage: int, showing: bool, example := DriftDemo.BOTH) -> void:
	if stage>=0 or lab.campaign!=null: assistant.dismiss_idle()
	gate.finish()
	wave_cue.finish()
	approach.finish()
	builds.close()
	modes.hide()
	bridge.cover()
	if stage!=0: lab.current_plan = null
	complete = false
	victory_hold = 0
	drift_demo = example if stage==4 else DriftDemo.BOTH
	flame_example = drift_demo==DriftDemo.COMET or (stage==4 and not showing and drift_demo==DriftDemo.BOTH)
	_focus_primary()
	frame = 0
	panel = LessonPanel.new()
	demo_stride = 2 if stage==1 else (3 if stage==3 else 1)
	lab.menu = stage<0
	lab.demo = showing
	lab.lesson = maxi(0,stage)
	lab.duel_mode = stage>=3 or stage==0
	lab.course = stage==1
	lab.restart()
	if stage>=4:
		_prepare_trick()
		demo_stride = 2 if stage==4 else 3
	if lab.menu:
		lab.hull.hide()
		lab.rings.hide()
		lab.ordnance.hide()
	else:
		lab.ordnance.show()
	if stage==1:
		lab.ship.pos.x = lab.duel.arena_size.x*0.5-340
	if stage==2: lab.duel.charge = START_CHARGE
	if stage==3:
		lab.duel.dummy = true
		lab.duel.single_hull = false
		lab.duel.sentry = Vector2(-290,150)
		lab.duel.old_sentry = lab.duel.sentry
		lab.duel.aim = Vector2.UP
		lab.duel.until_fire = -1
		_practice_volley()
	lab._sync(true)
	lab.block_click = Input.is_action_pressed("fire")
	Input.set_default_cursor_shape(Input.CURSOR_ARROW if lab.menu or showing or lab.pilot else Input.CURSOR_CROSS)
	queue_redraw()

func _prepare_trick() -> void:
	school = School.new()
	school.setup(lab,flame_example)

func _demo_length() -> int:
	if drift_demo==DriftDemo.WINGS: return COMET_START
	if drift_demo==DriftDemo.COMET: return LENGTHS[4]-COMET_START
	return LENGTHS[lab.lesson]

func _example_frame() -> int:
	return frame-COMET_START if flame_example and drift_demo==DriftDemo.BOTH else frame

func _swap_hint() -> String:
	return L.t(Msg.pilot_flow_t_switch_to_twin_trails if flame_example else Msg.pilot_flow_t_switch_to_comet_fire)

func _focus_primary() -> void:
	# Only movement after the actions appear can override the default for Enter.
	selected = 0
	option_focus = -1
	last_mouse = get_local_mouse_position()

# The last impact belongs to the battle. Once the finale is over, settle
# this pilot's build before opening exit or crew commands.
func clear_pending() -> bool:
	if clearance.visible: return true
	if session.incoming_trial.is_empty(): return false
	if coop.visible:
		if coop.defeating or coop.state.get("stage")!="end" or not coop.state.get("win",false): return false
	elif lab.menu or lab.feedback.finish_delay>0 or not voyage_complete(): return false
	clearance.present()
	return true

func _process(dt: float) -> void:
	if bridge.visible: bridge.advance(dt)
	elif coop.visible and coop.console.visible and not lab.steady: bridge.advance_sky(dt)
	assistant.advance(dt)
	if clear_pending():
		clearance.advance(dt)
		return
	if settings.visible or coop.visible or builds.visible: return
	if not lab.steady: clock += dt
	if modes.visible:
		modes.advance(clock)
		return
	if contracts.visible or records.visible or desk.visible or dock.visible or book.visible or bans.visible: return
	if lab.menu or flight_locked(): return
	if lab.halted or complete or lab.duel.finished:
		var mouse := get_local_mouse_position()
		if lab.duel.finished and lab.feedback.finish_delay>0:
			last_mouse = mouse
			return
		if mouse!=last_mouse:
			last_mouse = mouse
			for i: int in [0,1]:
				if _button_rect(i).has_point(mouse):
					selected = i
					option_focus = -1
					queue_redraw()
		queue_redraw()

func combat_finished() -> void:
	assistant.outcome()
	if lab.manual: Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if lab.campaign and lab.sector:
		if not lab.sector.relay: capture_stacks()
		if bound_for_port():
			# Keep the physical impact and, on a boss kill, the collapse.
			# Nothing waits for a result-menu click.
			lab.feedback.finish_delay = maxf(lab.feedback.finish_delay,.24)
		elif lab.manual and not lab.campaign.cooperative and lab.duel.armor>0:
			var boss_clear: bool = lab.sector.boss!=null
			var label := Msg.pilot_flow_boss_defeated if boss_clear else Msg.pilot_flow_wave_clear
			if wave_cue.finale(lab.sector.voyage): label = Msg.pilot_flow_voyage_complete
			lab.feedback.finish_delay = wave_cue.clear_field(label,boss_clear,lab.steady,lab.sector.voyage)
	_focus_primary()

func halt_changed() -> void:
	if lab.halted:
		# Focus loss pauses simulation immediately. Keep the camera clear
		# until the passage hands the ship over to the pause screen.
		if flight_locked(): return
		_focus_primary()
		if not lab.menu and not desk.visible and not complete:
			builds.open()
	else:
		builds.close()
	queue_redraw()

func _button_rect(i: int) -> Rect2:
	if builds.visible: return builds.button(i)
	if complete:
		# The primary label includes the next course's full name.
		return Rect2(size*0.5+Vector2(-380 if i==0 else 120,105),Vector2(476 if i==0 else 260,76))
	return Rect2(size*0.5+Vector2(-380+392*i,105),Vector2(368,76))

func _option_rect() -> Rect2:
	return Rect2(size/2+Vector2(-380,1),Vector2(760,60))

func _draw_options() -> void:
	var b := _option_rect()
	var lit := option_focus==0 or b.has_point(get_local_mouse_position())
	var ink := Port.FROST if lit else MUTED
	button_face.key(b,Port.ACTIVE,false,lit)
	var p := b.position+Vector2(0,b.size.y*0.5)
	Chart.sliders(self,p+R*61,ink)
	_label(p+Vector2(105,9),Msg.menu_settings,26,ink)
	_label(p+Vector2(0,7),Lex.line("pilot_flow_language_english",L.english),20,ink,b.size.x-59,HORIZONTAL_ALIGNMENT_RIGHT)
	flight_keys.nav_mark(b.end-Vector2(28,b.size.y/2),"step",ink,22.,lit)

func _options_input(event: InputEvent,key: int) -> bool:
	if key==KEY_TAB:
		option_focus = 0 if option_focus<0 else -1
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		option_focus = -1
		if _option_rect().has_point(event.position):
			settings.open()
			return true
	if option_focus<0: return false
	if key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
		settings.open()
		return true
	if key in [KEY_ESCAPE,KEY_UP,KEY_DOWN]:
		option_focus = -1
		return true
	return key in [KEY_LEFT,KEY_RIGHT]

func _choose(i: int) -> void:
	if voyage_complete():
		var kind: int = Mode.RUSH if lab.campaign.difficulty==Run.Voyage.HARD else lab.campaign.mode
		title()
		if i==1:
			if session.profile(kind).progress.is_empty(): session.ask_sortie(false,kind)
			else: bridge.request("profile",kind)
	elif exhausted():
		var kind: int = lab.campaign.mode
		title()
		if i==1: session.ask_sortie(false,kind)
	elif i==1:
		if lab.training and lab.sector and lab.duel.finished: desk.open(true)
		else: title()
	elif complete:
		var stage: int = lab.lesson+1
		if stage<TITLES.size(): _start(stage,true)
		else: book.open()
	elif lab.duel.finished:
		if lab.campaign and lab.duel.armor>0: post_battle()
		elif lab.campaign: after_breach()
		else: _start(0,false)
	else:
		lab.set_halt(false)
		if lab.demo: Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func flight_locked() -> bool:
	return bridge.departing or gate.departing() or gate.mode==gate.RELEASE

# Every handled press belongs to the UI, including global shortcuts.
# Releases still reach the active panel if the modifiers have changed.
func handle(event: InputEvent) -> bool:
	# A passage owns the entire input stream, before controller translation,
	# shortcuts and the destination panel. Only its clock can hand it over.
	if flight_locked() or gate.mode==gate.RETRIEVE or (dock.visible and dock.arrival.visible) or approach.visible:
		get_viewport().set_input_as_handled()
		return true
	# POST tracks the physical button until release. Beyond it, all menus
	# share one set of navigation keys without changing the flight bindings.
	if event is InputEventJoypadButton and not (bridge.visible and bridge.cold):
		var code := Pref.menu_button(event)
		if contracts.visible and code==KEY_P: code = KEY_SPACE
		# X passes a team draft turn. Outside that turn P may toggle music.
		if code==KEY_NONE or (code==KEY_P and not _local_shortcut(code)): return true
		if code!=KEY_ESCAPE:
			if settings.visible and settings.capture.action>=0: return true
			if bridge.visible and bridge.panel.capture.action>=0: return true
		var press := InputEventKey.new()
		press.keycode = code
		press.pressed = true
		event = press
	if clear_pending():
		clearance.handle(event)
		return true
	if bridge.visible and (bridge.cold or bridge.closing or bridge.panel.page=="settings"):
		bridge.handle(event)
		return true
	if coop.visible and not coop.party:
		coop.handle(event)
		return true
	if settings.visible:
		settings.handle(event)
		return true
	if event is InputEventKey and event.pressed:
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return true
		if not event.echo and not _local_shortcut(event.keycode) and lab.audio_shortcut(event):
			return true
	return _panel_input(event)

func _local_shortcut(key: Key) -> bool:
	if key==KEY_F: return bridge.visible and bridge.panel.page=="plugins"
	if key!=KEY_P or not coop.visible or not bans.visible or not bans.team or not bans.selecting: return false
	return not coop.hands_off() and coop.party and not coop.party.paused and coop.party.room.can_pass(coop.me)

# The first visible layer owns the event. During co-op only its flight
# controller can pass an input through to the ship.
func _panel_input(event: InputEvent) -> bool:
	if coop.visible and (coop.port_locked() or comms.handle(event)): return true
	if contracts.visible: contracts.handle(event)
	elif builds.visible: builds.handle(event)
	elif coop.visible: return coop.handle(event)
	elif modes.visible: modes.handle(event)
	elif lab.campaign and lab.duel.finished and (lab.campaign.survival or lab.campaign.rush): return true
	elif records.visible: records.handle(event)
	elif bans.visible: bans.handle(event)
	elif book.visible: book.handle(event)
	elif dock.visible: dock.handle(event)
	elif desk.visible: desk.handle(event)
	elif lab.menu: bridge.handle(event)
	else: return _flight_input(event)
	return true

func _flight_input(event: InputEvent) -> bool:
	# Practice shortcuts and Escape must also wait for the final impact.
	if lab.duel.finished and lab.feedback.finish_delay>0: return true
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		if not lab.halted and not complete and not lab.duel.finished and not lab.demo and lab.preferences.flight_binding(event):
			return false
		key = event.keycode
	if lab.halted and not lab.duel.finished and not complete and _options_input(event,key): return true
	if (lab.lesson or lab.training) and _practice_shortcut(key): return true
	if key==KEY_ESCAPE: _escape()
	elif lab.halted or complete or lab.duel.finished: _result_input(event,key)
	elif lab.lesson and key==KEY_V: _start(lab.lesson,true,drift_demo)
	elif lab.demo: _demo_input(event,key)
	elif key==KEY_R: _retry_practice()
	else: return false
	return true

func _practice_shortcut(key: Key) -> bool:
	if lab.lesson==4 and not lab.halted and key==KEY_T:
		_start(4,lab.demo,DriftDemo.WINGS if flame_example else DriftDemo.COMET)
		return true
	if lab.lesson>=4 and not lab.halted and not complete and not lab.demo and key==KEY_G:
		slow_lesson = not slow_lesson
		queue_redraw()
		return true
	if lab.lesson and not lab.halted and key in [KEY_PAGEUP,KEY_PAGEDOWN]:
		_start(clampi(lab.lesson+(1 if key==KEY_PAGEDOWN else -1),1,TITLES.size()-1),true)
		return true
	if lab.training and key==KEY_T:
		desk.open()
		return true
	if lab.training and not lab.sector and not lab.halted and key==KEY_C:
		lab.duel.meter = Duel.Pacts.Meter.new()
		lab.hits = 0
		return true
	return false

func _escape() -> void:
	if bound_for_port(): return
	if lab.duel.finished and lab.campaign: _choose(0)
	elif lab.duel.finished or complete: title()
	elif lab.halted: _choose(0)
	else: lab.set_halt(true)

func _result_input(event: InputEvent, key: Key) -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	if bound_for_port(): return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		for i in 2:
			if _button_rect(i).has_point(event.position):
				_choose(i)
				return
	if key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
		var step := -1 if key in [KEY_UP,KEY_LEFT] else 1
		selected = posmod(selected+step,2)
		queue_redraw()
	elif key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]: _choose(selected)
	elif key==KEY_R and (complete or lab.duel.finished): _retry_practice()

func _demo_input(event: InputEvent, key: Key) -> void:
	var chapter := key-KEY_0 if key>=KEY_1 and key<KEY_0+TITLES.size() else 0
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		chapter = LessonPanel.chapter_at(size,event.position)
	if chapter:
		_start(chapter,true,drift_demo if chapter==lab.lesson else DriftDemo.BOTH)
		lab.audio.notify("ui_page")
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: _start(lab.lesson,false,drift_demo)

const VOLLEY_INTERVAL := 150
const DEMO_OVERDRIVE := 500

func _practice_volley() -> void:
	# The same blockable rounds in the replay and in practice, with no hull damage.
	var first := minf(850,lab.duel.arena_size.x*0.5-250)
	for j in 5:
		lab.duel.spawn(Duel.Kind.ROW,Vector2(first+58*j,-40),Vector2.LEFT*780,8,0,VOLLEY_INTERVAL)

func check_goal() -> void:
	if victory_hold>0:
		_observe()
		return
	match lab.lesson:
		1: complete = lab.crossings>0 and lab.gate==4
		2:
			complete = lab.pulse_hits>=PULSE_HITS
			if not complete and lab.duel.cues.has("cool"):
				lab.duel.charge = maxf(lab.duel.charge,START_CHARGE)
		3:
			complete = lab.trail.blocks>=BLOCKS
			if not complete and lab.tick>0 and lab.tick%VOLLEY_INTERVAL==0: _practice_volley()
		_: complete = lab.lesson>=4 and school.passed(lab)
	if complete:
		complete = false
		victory_hold = 1
		quiet_ticks = 0
		goal_ribbon = lab.trail.last_drift
	queue_redraw()

# Keep both drift replays in the frame with the same controls the pilot has.
func _demo_brake() -> void:
	var braking: bool = lab.ship.vel.length()>95
	var aim: Vector2 = -lab.ship.vel.normalized() if braking else lab.ship.aim
	var thrust: bool = braking and lab.ship.heading.dot(aim)>0.8
	lab.advance(Vector2.UP if thrust else Z,aim,false,Z)

# Called after normal player input. Later actions cannot restart this timer.
func _observe() -> void:
	victory_hold += 1
	var busy: bool = lab.lesson==2 and lab.duel.pulse>0
	if lab.lesson in [3,4,5] and goal_ribbon>=0:
		for segment: RefCounted in lab.trail.segments:
			if segment.id<=goal_ribbon:
				busy = true
				break
	quiet_ticks = 0 if busy else quiet_ticks+1
	if victory_hold>=100 and quiet_ticks>=42:
		complete = true
		panel.stamped_at = clock
		lab.audio.stop_engines()
		lab._display(1.0)
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		_focus_primary()
	queue_redraw()

# Scripted controls run on the same 60 Hz simulation as practice.
func play_frame() -> void:
	frame += 1
	if frame>=_demo_length():
		_start(lab.lesson,false,drift_demo)
		return
	queue_redraw()
	var f: int = lab.tick
	if lab.lesson>=4:
		if lab.lesson==4 and drift_demo==DriftDemo.BOTH and frame==COMET_START:
			flame_example = true
			panel = LessonPanel.new()
			lab.restart()
			_prepare_trick()
			lab._sync(true)
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			return
		var local := _example_frame()
		if local>=44 and local%demo_stride==0:
			if lab.lesson==4 and f>=DRIFT_BRAKE: _demo_brake()
			elif lab.lesson==4 or not school.passed(lab): school.play(lab)
			else: lab.advance(Z,lab.ship.aim,false,Z)
		return
	match lab.lesson:
		1:
			if frame<74 or frame%2!=0 or lab.gate==4: return
			if lab.crossings==0:
				lab.advance(Vector2.UP,R,false,R if f==12 else Z)
				return
			var goal: Vector2 = lab.GATES[mini(3,lab.gate)]
			var delta: Vector2 = goal-lab.ship.pos
			var desired := delta.normalized()*minf(575,delta.length()*3.0)
			var steering: Vector2 = desired-lab.ship.vel
			var direction := steering.normalized()
			var drive := Vector2.UP if steering.length()>45 and lab.ship.heading.dot(direction)>0.87 else Z
			if lab.gate>=3 and delta.length()<103:
				drive = Z
				direction = lab.ship.heading
			lab.advance(drive,direction,false,Z)
		2:
			# Fly past, turn the guns back, then brake with a short burst of thrust.
			var travel: float = lab.ship.pos.distance_to(lab.target)/(Duel.Model.MUZZLE_SPEED*Duel.Model.DT)
			var aim: Vector2 = R if f<75 else lab.ship.pos.direction_to(lab.practice_target(f+travel))
			var thrust := (f>=15 and f<75) or (f>=101 and f<119)
			lab.activate = f>=DEMO_OVERDRIVE and lab.duel.charge==100 and not lab.ship.locked
			lab.advance(Vector2.UP if thrust else Z,aim,f>=86 and f<810,Z)
		3:
			if frame%3!=0: return
			if f>=DRIFT_BRAKE:
				_demo_brake()
				return
			var turn := f>=40
			var aim := (R.rotated(deg_to_rad(-66)) if f<50 else Vector2.UP) if turn else R
			lab.advance(Vector2.UP if not turn else Z,aim,false,aim if f==40 else Z,f>=40 and f<50)

func _label(pos: Vector2, text: String, height: int, ink: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(self,font,pos,text,align,width,height,ink)

func _center(y: float, text: String, height: int, ink: Color) -> void:
	_label(Vector2(0,y),text,height,ink,size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _next_lesson() -> String:
	return L.msg("pilot_flow_next")+L.t(TITLES[lab.lesson+1]) if lab.lesson<TITLES.size()-1 else Msg.pilot_flow_dock_tutorial

func _button(i: int, text: String,mark := "launch") -> void:
	var focused := i==selected and option_focus<0
	if (lab.campaign or lab.training) and lab.duel.finished:
		var b := _button_rect(i)
		var ink := flight_keys.ICE if focused else flight_keys.SOFT
		flight_keys.channel(b,ink,focused,false)
		var middle := b.get_center()
		flight_keys.title(middle+Vector2(-121,12),text,33,242.,WHITE if focused else flight_keys.PALE,flight_keys.MID)
		if focused:
			flight_keys.nav_mark(middle+Vector2(-149 if i==0 else 149,0),mark,ink,36.,true)
		return
	button_face.command(_button_rect(i),L.t(text),i==0,focused,Port.SCALE,28 if i==0 else 26)

func _caption() -> String:
	match lab.lesson:
		1:
			if lab.crossings==0: return Msg.pilot_flow_wrapping_preserves_your_speed_and_direction
			if lab.gate<3: return Msg.pilot_flow_your_ship_coasts_when_you_cut
			return Msg.pilot_flow_stay_below_for_half_a_second if lab.gate==3 else Msg.pilot_flow_docked
		2:
			if lab.ship.locked: return Msg.pilot_flow_overheated_overdrive_offline
			if lab.duel.pulse_ticks>0 and lab.duel.pulse==0: return Msg.pilot_flow_overdrive_ended
			if lab.tick>=DEMO_OVERDRIVE: return Msg.pilot_flow_overdrive_s_of_heat_free_fire
			if frame<96: return Msg.pilot_flow_you_can_turn_and_fire_as
			if lab.duel.charge<100: return Msg.pilot_flow_lead_the_target
			return Msg.pilot_flow_overdrive_ready
		3:
			if lab.ship.drift_count==0: return Msg.pilot_flow_dash_into_a_sharp_turn_at
			if frame<270: return Msg.pilot_flow_trails_block_bullets_and_burn_enemy
			if frame<408: return Msg.pilot_flow_blocks_and_hits_both_use_up
			return Msg.pilot_flow_beams_cut_through_trails
		4:
			if not school.passed(lab): return School.TIPS[0]
			if flame_example: return Msg.pilot_flow_comet_drifts_leave_fire
			return School.NOTES[0]
		5:
			return School.NOTES[1] if school.passed(lab) else School.TIPS[1]
		6,7:
			if not school.moved and not school.passed(lab): return Msg.pilot_flow_vanguard_shielded_rams
			if lab.lesson==6: return School.NOTES[2]
			return School.TIPS[3] if frame<360 else School.NOTES[3]
	return ""

func _trail_meter() -> void:
	if lab.ship.drift_count==0: return
	var remaining := 0
	if not lab.trail.segments.is_empty(): remaining = lab.trail.segments.back().durability
	var ink := GREEN if remaining>0 else GOLD
	if lab.trail.segments.is_empty() and lab.trail.blocks>0:
		_center(69,L.msg("pilot_flow_success_intercepts")%lab.trail.blocks,27,GOLD)
		return
	_center(69,L.msg("pilot_flow_trail")%[remaining,TrailRules.DURABILITY],26,ink)
	var start := Vector2(size.x/2-156,87)
	draw_rect(Rect2(start,Vector2(312,6)),Color("284054"))
	if remaining>0: draw_rect(Rect2(start,Vector2(312.0*remaining/TrailRules.DURABILITY,6)),ink)

func _gauges() -> void:
	var p: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	var z: float = lab.camera.zoom.x
	for i in 3:
		var pos: Vector2 = p+[Vector2(-67,0),Vector2(69,-39),Vector2(0,58)][i]*z
		var diff: Vector2 = [Vector2(-110,-92),Vector2(110,-120),Vector2(85,115)][i]
		var ink: Color = [GOLD,lab.rings.FUEL,lab.rings.SHIELD][i]
		var side := signf(diff.x)
		draw_circle(pos,4,ink)
		draw_polyline(PackedVector2Array([pos,pos+diff,pos+diff+R*side*105]),ink,1.5,true)
		_label(pos+diff+Vector2(-102 if side<0 else 4,-12),[Msg.pilot_flow_heat,Msg.pilot_flow_fuel,Msg.pilot_flow_shields][i],26,ink)

func _training_meter() -> void:
	var d: Duel = lab.duel
	var active := d.pulse>0
	var y := size.y-(253 if lab.demo else 165)
	var value := d.pulse/float(Duel.PULSE) if active else d.charge/100.0
	var text := L.msg("pilot_flow_energy")%d.charge
	if active: text = L.msg("pilot_flow_overdrive_s")%(d.pulse/60.0)
	elif d.charge==100: text = Msg.pilot_flow_wait_for_cooldown if lab.ship.locked else Msg.pilot_flow_overdrive_overdrive
	_center(y,text,24,Color("d0b7ff"))
	var start := Vector2(size.x/2-156,y+16)
	draw_rect(Rect2(start,Vector2(312,6)),Color("373054"))
	draw_rect(Rect2(start,Vector2(312*value,6)),Color("d0b7ff"))

func _training() -> void:
	var stage: int = lab.lesson
	if stage in [2,3]: _training_meter()
	if stage==1 and (lab.crossings==0 or (lab.demo and frame<205)):
		for side: int in [-1,1]:
			var pos := Vector2(size.x-28 if side>0 else 52,size.y*0.5+200*lab.camera.zoom.y)
			for j in 3:
				var a := pos-R*(j*16)
				draw_polyline(PackedVector2Array([a-Vector2(11,15),a,a-Vector2(11,-15)]),GREEN,3,true)
	LessonPanel.header(self,TITLES,stage,lab.demo)
	if stage>=4: _coach()
	if lab.demo:
		if stage in [3,4]:
			var pilot: Vector2 = size/2+lab.camera.relative(lab.hull.position)
			LessonPanel.bend(self,pilot,_example_frame(),stage==4)
		if stage==2 and lab.ship.locked: _gauges()
		if stage==3: _trail_meter()
		panel.draw(self,stage,frame,_demo_length(),_caption())
		return
	var goal := ""
	var tip := ""
	match stage:
		1:
			goal = L.msg("pilot_flow_pass_beacons")%mini(lab.gate,3)
			if lab.crossings==0:
				goal = Msg.pilot_flow_wrap_across_an_edge
				tip = Msg.pilot_flow_mouse_to_steer_move_up_thrust
			elif lab.gate>=3:
				goal = Msg.pilot_flow_stop_inside_the_dock_ring
				tip = Msg.pilot_flow_stay_below_for_half_a_second
		2:
			goal = L.msg("pilot_flow_overdrive_hits")%[lab.pulse_hits,PULSE_HITS]
			if lab.ship.locked: tip = Msg.pilot_flow_overheated_overdrive_offline
			elif lab.duel.pulse>0: tip = Msg.pilot_flow_overdrive_s_of_heat_free_fire
			elif lab.duel.charge<100: tip = Msg.pilot_flow_fire_gun_charge_on_hit
		3:
			goal = L.msg("pilot_flow_trail_blocks")%[lab.trail.blocks,BLOCKS]
		_:
			goal = School.GOALS[stage-4]
			tip = School.TIPS[stage-4]
	if stage in [6,7] and not school.moved and not school.passed(lab):
		if lab.duel.style.counts.has(Msg.pilot_flow_ram):
			goal = Msg.pilot_flow_normal_ram_r_retry
			tip = Msg.pilot_flow_ram_within_s_of_dashing
		elif stage==7:
			goal = Msg.pilot_flow_precision_ram
			tip = School.TIPS[2]
	if stage==7 and school.moved and not school.passed(lab):
		var style: Variant = lab.duel.style
		if style.returning():
			goal = Msg.pilot_flow_relaunching
			tip = ""
		elif style.redirect<style.now:
			goal = Msg.pilot_flow_chain_broken_r_retry
	if stage==4:
		if flame_example: tip = Msg.pilot_flow_comet_drifts_leave_fire
		if lab.ship.drift_count>0 and not lab.ship.perfect_turn and lab.duel.style.now-lab.duel.style.last_drift<102:
			tip = School.NOTES[0]
	if victory_hold==0 and stage in [3,4]:
		var strip := Rect2(size.x/2-246,90,492,55)
		LessonPanel.turn_meter(self,lab.ship,stage==4,lab.instruments.visibility_for(strip))
	if victory_hold>0:
		goal = L.msg("pilot_flow_done")+L.t(TITLES[stage])
		if stage==2: goal = L.msg("pilot_flow_overdrive_hits_2")%lab.pulse_hits
		if stage==3: goal = L.msg("pilot_flow_trail_blocks_2")%lab.trail.blocks
		tip = ""
	_center(72,goal,32,GREEN)
	_center(size.y-87,tip,25,WHITE)
	_center(size.y-39,Msg.pilot_flow_v_demo_r_retry_pgup_pgdn,20,MUTED)

func capture_stacks() -> void:
	var run: Run = lab.campaign
	if not run or run.before.is_empty(): return
	# A downed pilot may still win with the crew. Wait for the room's
	# outcome before dropping that pilot's last-wave data.
	if not run.cooperative and not run.uses_defense():
		last_report = null
		return
	last_report = Stacks.new(run)
	if not run.cooperative and lab.duel.armor<=0:
		last_report.discarded = run.wave==15 or run.defense<=0
	if not run.cooperative: run.last_stacks = last_report.record()

func restore_stacks(run: Run,stop: String) -> void:
	last_report = null
	if not run.uses_defense(): return
	if stop in ["won","breach"] and not run.before.is_empty():
		last_report = Stacks.new(run)
		last_report.discarded = stop=="breach" and run.wave==15
		run.last_stacks = last_report.record()
	elif not run.last_stacks.is_empty():
		var previous := Stacks.new(null)
		if previous.load_record(run.last_stacks,run.wave): last_report = previous
		else: run.last_stacks.clear()

func dissolve(seconds := 0.26) -> void:
	if lab.manual: gate.dissolve(0.16 if lab.steady else seconds)

func announce_launch(plan: Sector.Voyage, from_port := false) -> void:
	last_report = null
	if not lab.manual: return
	gate.release(lab,dock.ship if from_port else null)
	if not gate.departing(): _announce(plan,from_port)

func _handoff(from_port: bool) -> void:
	if lab.menu: return
	lab.clear_flight_input()
	lab.block_thrust = Input.is_action_pressed("move_up")
	Input.set_default_cursor_shape(Input.CURSOR_ARROW if lab.pilot or lab.halted or lab.demo else Input.CURSOR_CROSS)
	if lab.halted:
		halt_changed()
	elif lab.current_plan and not lab.training:
		_announce(lab.current_plan,from_port)

func _announce(plan: Sector.Voyage,from_port: bool) -> void:
	# The flight HUD already identifies an ordinary wave. Keep the takeoff
	# clear of the splash dial, including in a cooperative lane.
	if from_port and plan.boss_key=="":
		wave_cue.finish()
	else:
		wave_cue.enter(plan,lab.steady,from_port)

func launch(plan: Sector.Voyage, from_port := false, inaugural := false) -> void:
	# The exact equipment, RNG and checkpoint are committed before any animation.
	session.depart()
	lab.current_plan = plan
	_start(0,false)
	var first := inaugural or (from_port and plan.id==1)
	assistant.launch(plan,first)
	# A strategy run already flew the physical hull into its projection.
	# Only routes that skip the port still need the bridge flyby here.
	if inaugural and not from_port and not plan.cooperative and not lab.steady and lab.manual:
		last_report = null
		bridge.depart()
		return
	lab.audio.notify("ui_launch")
	announce_launch(plan,from_port)

func _coach() -> void:
	var point: Vector2 = size/2+lab.camera.relative(lab.duel.sentry)
	var pilot: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	var demo: bool = lab.demo
	var row := 142 if demo else 162
	if lab.lesson==5:
		_label(Vector2(50,row),Msg.pilot_flow_comet_dash_dash_to_leave_fire,25,Chart.GOLD)
		_label(Vector2(50,row+38),Msg.pilot_flow_hits_in_s_detonate,23,WHITE)
		var count := Duel.HeatLoad.HITS if school.passed(lab) else DuelEffects.active_marks(lab.duel.scorch,lab.duel.style.now)
		LessonPanel.ignition(self,point,count)
		if demo and lab.tick==0: LessonPanel.target_arrow(self,pilot,point,true)
	if lab.lesson in [6,7]:
		if not demo: _label(Vector2(50,row),Msg.pilot_flow_vanguard_shielded_rams,25,LessonPanel.AIR)
		if not school.moved and not school.passed(lab):
			if demo and lab.lesson==7:
				var ghost: Vector2 = size/2+lab.camera.relative(School.preview(lab.duel.sentry))
				LessonPanel.next_target(self,ghost,pilot)
			LessonPanel.strike_zone(self,point,pilot,School.RAM_GATE*lab.camera.zoom.x)
		if school.moved and not school.passed(lab) and lab.duel.style.redirect>=lab.duel.style.now:
			LessonPanel.target_arrow(self,pilot,point,false)
	if not demo or lab.lesson==4:
		var meters := L.msg("pilot_flow_fuel_shields")%[lab.ship.fuel,lab.duel.shield]
		if demo or lab.lesson!=4: meters = L.msg("pilot_flow_speed")%floori(lab.ship.vel.length())+meters
		_label(Vector2(50,119),meters,22,MUTED)
	if not lab.demo:
		_label(Vector2(size.x-410,66),Msg.pilot_flow_half_speed_g_to_resume if slow_lesson else Msg.pilot_flow_g_half_speed,22,GREEN,360,HORIZONTAL_ALIGNMENT_RIGHT)
	if demo and school.passed(lab):
		_center(104,L.msg("pilot_flow_done")+L.t(School.GOALS[lab.lesson-4]),30,GOLD)
	if lab.lesson==4:
		var ink := Chart.GOLD if flame_example else LessonPanel.AIR
		_label(Vector2(50,165),L.msg("pilot_flow_now")+L.t(Msg.pilot_flow_comet_fire if flame_example else Msg.pilot_flow_twin_trails),26,ink)
		_label(Vector2(50,205),_swap_hint()+L.t(Msg.pilot_flow_replay if demo else Msg.pilot_flow_retry),23,WHITE)

func _style() -> void:
	var s: Variant = lab.duel.style
	if lab.duel.finished or lab.halted or complete: return
	var point: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	if s.speed_fx>0.05 and not lab.steady:
		var dir: Vector2 = lab.ship.vel.normalized()
		for j in 8:
			var pos := point+dir.orthogonal()*(62+13*j)*(1 if j%2 else -1)-dir*(30+posmod(lab.tick*12+j*53,165))
			draw_line(pos,pos-dir*96*s.speed_fx,Color(BLUE,s.speed_fx*0.36),1.6,true)
	if s.dash_echo>s.now and not lab.steady:
		var along: Vector2 = lab.ship.vel.normalized()
		for j in range(1,5):
			var p := point-along*float(j*39)
			var side := along.orthogonal()*17
			draw_colored_polygon(PackedVector2Array([p+along*29,p+side-along*16,p-along*9,p-side-along*16]),Color(BLUE,0.085*(5-j)*(s.dash_echo-s.now)/16.0))
	if s.redirect>=s.now and lab.duel.shield>0:
		var timing: float = (s.redirect-s.now+1.0)/(s.RETURN_WINDOW+1.0)
		var armed: bool = not s.waiting_dir.is_zero_approx()
		var dry: bool = lab.rings.fuel_low
		var ink := Color("ff8068") if dry else (GREEN if armed else GOLD)
		var aim: Vector2 = s.waiting_dir if armed else lab.ship.aim
		var radius: float = Duel.HIT_RADIUS*lab.camera.zoom.x+15.0+12.0*timing
		var angle := aim.angle()
		# An open sector shrinks towards the launch vector. Leave the
		# centre and the incoming side free instead of adding another ring.
		var arc := timing*1.23
		draw_arc(point,radius,angle-1.23,angle+1.23,36,Color(INK,0.85),6,true)
		draw_arc(point,radius,angle-arc,angle+arc,36,ink,4.5,true)
		for side: int in [-1,1]:
			var end := Vector2.from_angle(angle+side*arc)
			draw_line(point+end*(radius-4),point+end*(radius+4),WHITE,2.7,true)
		var tip := point+aim*(radius+13)
		var chevron := PackedVector2Array([tip-aim*12+aim.orthogonal()*9,tip,tip-aim*12-aim.orthogonal()*9])
		draw_polyline(chevron,INK,7,true)
		draw_polyline(chevron,ink,3.5,true)
		if armed: draw_circle(point+aim*radius,4,WHITE,true,-1,true)
		var center := point+Vector2(0,radius+16)
		if center.y>size.y-14: center.y = point.y-radius-16
		for index in 5:
			var at := center+Vector2((index-2)*13,0)
			draw_line(at-Vector2(3,-3),at+Vector2(3,-3),INK,7,true)
			draw_line(at-Vector2(3,-3),at+Vector2(3,-3),ink if s.chain>index else Color(MUTED,0.48),4,true)
		if not dry and lab.lesson:
			var cue := Msg.pilot_flow_locked if armed else Msg.pilot_flow_dash_relaunch
			if lab.lesson==7 and not armed and not school.passed(lab):
				var tenths := maxi(1,ceili((s.redirect-s.now)/6.0))
				cue = L.msg("pilot_flow_press_dash_s")%(tenths*0.1)
			cue = L.t(cue)
			var width := font.get_string_size(cue,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
			var at := point+Vector2(-width*0.5,-radius-29)
			if at.y<227 or at.x<18 or at.x+width>size.x-18: at = Vector2(size.x-296,351)
			draw_string_outline(font,at,cue,HORIZONTAL_ALIGNMENT_LEFT,-1,22,6,INK)
			_label(at,cue,22,ink)
	# Mark the actual shielded ram window. The blades describe a contact
	# attack, not a full circle that might suggest immunity to projectiles.
	if lab.duel.shield>0 and lab.duel.pacts.active(Duel.Pacts.RAM) and lab.duel.rushing(lab.ship):
		var axis: Vector2 = lab.ship.boost_dir.rotated(-lab.camera.rotation)
		var distance: float = Duel.HIT_RADIUS*lab.camera.zoom.x
		var crest := point+axis*(distance+12)
		for side: int in [-1,1]:
			var wing := point+axis.rotated(side*0.64)*(distance+4)
			var root := point+axis*(distance-2)
			draw_colored_polygon(PackedVector2Array([crest,wing,root]),Color(INK,0.94))
			draw_line(wing,crest,BLUE,5.5,true)
			draw_line(wing.lerp(crest,0.26),crest,WHITE,2.6,true)

func _draw() -> void:
	if clearance.visible or settings.visible or coop.visible or modes.visible or builds.visible: return
	if contracts.visible or records.visible or desk.visible or dock.visible or book.visible or bans.visible: return
	if lab.menu or (lab.halted and flight_locked()): return
	if lab.duel_mode and lab.lesson!=3: _style()
	if lab.lesson and not complete and not lab.halted: _training()
	if lab.duel.finished:
		if bound_for_port() or (lab.campaign and (lab.campaign.survival or lab.campaign.rush)): return
		if lab.feedback.finish_delay<=0:
			var primary := Msg.pilot_flow_retry_2
			if lab.campaign and lab.duel.armor>0: primary = Msg.pilot_flow_returning_to_port
			if voyage_complete():
				_button(0,Msg.ban_panel_bridge,"bridge")
				_button(1,Msg.voyage_ace_trial if lab.campaign.difficulty==Run.Voyage.HARD else Msg.pilot_flow_new_run)
				return
			if lab.campaign and lab.duel.armor>0 and lab.campaign.burden.required(lab.campaign.wave):
				primary = Msg.pilot_flow_pick_an_ordeal
			if exhausted():
				_button(0,Msg.ban_panel_bridge,"bridge")
				_button(1,Msg.pilot_flow_new_run)
				return
			if lab.campaign and lab.campaign.uses_defense() and lab.duel.armor<=0:
				primary = Msg.pilot_flow_returning_to_port
			_button(0,primary,"reset" if primary==Msg.pilot_flow_retry_2 else "launch")
			if lab.training and lab.sector: _button(1,Msg.pilot_flow_change_target,"index")
			elif lab.campaign: _button(1,Msg.pilot_flow_save_exit_to_title,"save")
			else: _button(1,Msg.pilot_flow_return,"bridge")
		return
	if lab.halted or complete:
		draw_rect(Rect2(Z,size),Color(INK,0.78))
		if complete:
			var shortcuts := L.msg("pilot_flow_r_retry")
			if lab.lesson==4: shortcuts += "          "+_swap_hint()+L.msg("pilot_flow_retry")
			panel.finish(self,lab.lesson,TITLES[lab.lesson],LessonPanel.result(lab),1.0 if lab.steady else clock-panel.stamped_at,shortcuts)
			_button(0,_next_lesson())
			_button(1,Msg.pilot_flow_return)
			return
		var origin := size/2
		var bounds := Rect2(origin-Vector2(412,207),Vector2(824,480))
		Chart.console(self,bounds)
		for side: int in [-1,1]:
			var pt := origin+Vector2(side*180,-87)
			Chart.flare(self,pt,7,Chart.DIM)
			draw_line(pt+R*side*15,pt+R*side*149,Color(Chart.DIM,0.50),1.4,true)
		if lab.sector and lab.sector.boss:
			var tip: String = lab.sector.boss.regalia.tip if lab.sector.boss.regalia.left>0 else Hints.describe(lab.sector)
			_center(origin.y-150,tip,maxi(16,L.fitted(font,L.t(tip),760,21)),GOLD)
		elif lab.training and lab.sector:
			var hint := L.t(Hints.describe(lab.sector))
			_center(origin.y-150,hint,L.fitted(font,hint,760,21),GOLD)
		_center(size.y/2-65,Msg.pilot_flow_paused,62,WHITE)
		_draw_options()
		var leave := Msg.pilot_flow_return
		if lab.campaign and lab.campaign.rush:
			leave = Msg.ace_abandon
		if session.warning()!="": _center(size.y/2+229,session.warning(),21,MUTED)
		_button(0,Msg.pilot_flow_resume)
		_button(1,leave)
