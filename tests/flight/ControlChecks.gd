extends "res://tests/fixtures/TestSuite.gd"
const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
const Console := preload("res://tests/presentation/BridgeDriver.gd")
# Drive actual input handlers and fixed-step dispatch. Deliberately separate
# from the ballistic fixtures which send a fully resolved aim to advance().
const Lab := preload("res://src/app/Game.gd")
const Z := Vector2.ZERO
var lab := Lab.new()

func key(code: Key, repeat := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	e.echo = repeat
	lab._input(e)

func physical(code: Key,down: bool,ctrl := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	e.ctrl_pressed = ctrl
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func press(held: bool,at := Vector2(500,210)) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = held
	e.position = at
	lab._input(e)

func click(at: Vector2) -> void:
	press(true,at)
	press(false,at)

func step(n := 1) -> void:
	for i in n: lab._physics_process(1.0/60)

func enter() -> void:
	check(lab.menu and lab.flow.bridge.visible,"title")
	key(KEY_M)
	check(lab.audio.muted,"mute")
	key(KEY_M,true)
	check(lab.audio.muted,"ignore repeat")
	var music := lab.audio.music_enabled
	key(KEY_B)
	check(lab.audio.music_enabled!=music and lab.audio.muted,"music toggle independent of mute")
	key(KEY_B)
	key(KEY_F8)
	key(KEY_F)
	key(KEY_H)
	check(lab.menu and not lab.steady,"no development shortcuts on title")
	key(KEY_TAB)
	var panel := lab.flow.bridge.panel
	check(panel.menu()[panel.chosen][2]=="settings","Tab focuses Settings")
	Console.confirm(lab)
	check(panel.page=="settings","bridge controls available")
	key(KEY_UP)
	key(KEY_UP)
	key(KEY_ENTER)
	check(panel.draft.steady and not lab.steady,"preview does not commit motion settings")
	for i in 4: key(KEY_UP)
	check(panel.pad_focus=="apply","application control reachable by keyboard")
	Console.confirm(lab)
	lab.flow._process(0.2)
	check(lab.steady and panel.anim==0 and panel.page=="home","reduced motion title")
	key(KEY_UP)
	check(panel.menu()[panel.chosen][2]=="db","database above settings")
	Console.confirm(lab)
	key(KEY_UP)
	check(panel.menu()[panel.chosen][2]=="enemies","reverse wraps to enemies")
	Console.confirm(lab)
	key(KEY_3)
	check(panel.page=="enemies" and panel.files.targets[panel.item] in panel.Best.SECTIONS[2],"enemy list keyboard navigation")
	lab.flow._process(0.2)
	check(panel.anim==0,"reduced motion in the archive")
	key(KEY_ENTER)
	check(lab.menu and panel.page=="enemies","silhouettes stay locked")
	key(KEY_ESCAPE)
	Console.settle(lab)
	lab.flow.launch(Fixture.plan(4))
	lab.waiting = false
	check(lab.sector and lab.stage_id==4,"flight controls")
	check(not lab.ship.tune.hitstop and not lab.ship.tune.kick,"reduced motion persists on launch")

func timing() -> void:
	lab.ship.fire_cd = 5
	press(true)
	press(false)
	step(4)
	check(not lab.ship.shot and lab.fire_buffer==1,"short tap retained")
	step()
	check(lab.ship.shot and lab.bullets.size()==1 and lab.fire_buffer==0,"shot on first legal tick")
	step(12)
	check(lab.bullets.size()==1,"one tap, one shot")
	lab.ship.fire_cd = 6
	press(true)
	press(false)
	step(6)
	check(not lab.ship.shot and lab.bullets.size()==1,"early tap expires")
	lab.ship.locked = true
	lab.ship.fire_cd = 2
	press(true)
	press(false)
	step()
	check(not lab.ship.shot and not lab.fire_buffer,"no hidden shot across lock")
	lab.ship.locked = false
	lab.duel.charge = 94
	key(KEY_SPACE)
	step()
	check(not lab.duel.pulse and not lab.pulse_buffer,"no false near-ready")
	lab.duel.charge = 96
	key(KEY_SPACE)
	step(6)
	check(lab.pulse_buffer==6 and not lab.duel.pulse,"stores near-ready input")
	lab.duel.power(4)
	step()
	check(lab.duel.pulse>0 and not lab.pulse_buffer,"automatic trigger at full charge")
	check(not lab.slow_frames and not lab.feedback.stopped(),"no slow motion or impact stop")
	key(KEY_R)
	check(lab.tick==0 and not lab.duel.pulse and lab.stage_id==4,"fresh test sector")
	lab.duel.charge = 98
	key(KEY_SPACE)
	step(12)
	lab.duel.power(2)
	step()
	check(not lab.duel.pulse and not lab.pulse_buffer,"expired input stays expired")

func cancel() -> void:
	lab.ship.fire_cd = 4
	lab.duel.charge = 97
	key(KEY_SHIFT)
	key(KEY_SPACE)
	press(true)
	check(lab.pending!=Z and lab.tap and lab.fire_buffer and lab.pulse_buffer,"pending actions")
	key(KEY_ESCAPE)
	var t := lab.tick
	step(4)
	check(lab.halted and t==lab.tick and not lab.tap and not lab.activate,"pause freezes input")
	check(lab.pending==Z and not lab.fire_buffer and not lab.pulse_buffer,"pause clears buffers")
	Input.action_press("fire")
	key(KEY_ESCAPE)
	step(5)
	check(not lab.halted and not lab.ship.shot and lab.block_click,"no click-through on resume")
	Input.action_release("fire")
	press(false)
	check(not lab.block_click,"button rearmed after release")
	key(KEY_R)
	key(KEY_SHIFT)
	step()
	check(lab.ship.boosted and lab.ship.vel.length()>0,"boost reaches model immediately")
	step()
	check(not lab.ship.boosted and lab.pending==Z,"no repeat ignition")
	lab._display(0.5)
	var v := lab.previous_pos.lerp(lab.ship.pos,0.5)
	check(lab.hull.position.is_equal_approx(v) and lab.rings.position.is_equal_approx(v),"gauge and hull interpolate together")
	key(KEY_F8)
	check(lab.steady,"motion cannot change from a stray function key")
	key(KEY_ESCAPE)
	key(KEY_TAB)
	key(KEY_ENTER)
	check(lab.flow.settings.visible,"settings available")
	for i in 3: key(KEY_DOWN)
	key(KEY_RIGHT)
	for i in 4: key(KEY_UP) # Wrap from Language to Apply
	key(KEY_ENTER)
	key(KEY_ESCAPE)
	check(not lab.halted,"pause controls return to combat")
	check(not lab.steady and lab.ship.tune.hitstop and lab.ship.tune.kick,"restore full motion")
	lab._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(lab.halted,"loss of application focus pauses combat")
	key(KEY_ESCAPE)
	key(KEY_SHIFT)
	lab._notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	var panel := lab.flow.builds
	check(lab.halted and lab.pending==Z and panel.visible and panel.choice==0,"window focus also clears queued ignition")
	key(KEY_RIGHT)
	lab._lost_focus()
	check(panel.choice==1,"repeat blur event does not change the visible pause choice")
	key(KEY_ENTER)
	check(lab.menu and lab.flow.bridge.visible,"return home")

func resume_controls() -> void:
	lab.flow.launch(Fixture.plan(1))
	lab.waiting = false
	lab.set_steady(true)
	step(lab.sector.intro)
	# A completed drift keeps emitting while the pilot coasts.
	lab.ship.vel = Vector2.RIGHT*600
	lab.ship.step(Z,Vector2.UP,false,Vector2.UP,true,false,-PI/2)
	check(lab.ship.drift_ready,"drift before pause")
	lab.flow.coop.show()
	lab.tap = true
	lab.pending = Vector2.RIGHT
	lab.fire_buffer = 3
	lab.pulse_buffer = 4
	lab.activate = true
	lab._lost_focus()
	check(not lab.halted and not lab.tap and lab.pending==Z and lab.fire_buffer==0 and lab.pulse_buffer==0 and not lab.activate,"co-op blur clears buffered fire and overdrive without pausing")
	lab.flow.coop.hide()
	lab.trail.advance(lab.ship,lab.duel,lab.tick)
	var clouds := lab.trail.clouds.size()
	var left := lab.ship.drift_left
	lab._lost_focus()
	key(KEY_ESCAPE)
	step(4)
	check(lab.ship.drift_left==left-4 and lab.trail.clouds.size()==clouds+4,"resume the existing plume")
	lab.ship.rebound_from_hull(Vector2.UP)
	check(not lab.ship.drift_ready and not lab.ship.drift_left,"hull contact still cuts off the plume")

	lab.preferences.keys[0] = -MOUSE_BUTTON_LEFT
	lab.preferences.keys[2] = KEY_W
	lab.preferences.apply_controls()
	key(KEY_ESCAPE)
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = lab.flow._button_rect(0).get_center()
	button.pressed = true
	Input.action_press("move_up")
	lab._input(button)
	check(not lab.halted and lab._drive()==Z,"resume click is not a thrust command")
	Input.action_release("move_up")
	button.pressed = false
	lab._input(button)
	Input.action_press("move_up")
	check(lab._drive()==Vector2.UP,"thrust rearmed after releasing Resume")
	Input.action_release("move_up")
	# Confirming Resume consumes the space press. A modifier held later
	# must not hide the release from the flight controls.
	lab.preferences.keys[2] = KEY_SPACE
	lab.preferences.keys[3] = KEY_X
	lab.preferences.apply_controls()
	key(KEY_ESCAPE)
	key(KEY_SPACE)
	check(not lab.halted and lab.block_click and not lab.tap,"resume key cannot fire through the pause panel")
	var release := InputEventKey.new()
	release.keycode = KEY_SPACE
	release.physical_keycode = KEY_SPACE
	release.ctrl_pressed = true
	lab._input(release)
	key(KEY_SPACE)
	check(not lab.block_click and lab.tap,"a modified release rearms the next fire key")
	lab.clear_flight_input()
	lab.preferences.keys[2] = KEY_W
	lab.preferences.keys[0] = KEY_SPACE
	lab.preferences.apply_controls()
	key(KEY_ESCAPE)
	key(KEY_SPACE)
	check(not lab.halted and lab.block_thrust,"resume key cannot thrust through the pause panel")
	release.ctrl_pressed = false
	release.alt_pressed = true
	lab._input(release)
	check(not lab.block_thrust,"a modified release rearms thrust")
	lab.preferences.keys = Lab.Preferences.DEFAULT.duplicate()
	lab.preferences.apply_controls()
	key(KEY_ESCAPE)
	Input.action_press("move_up")
	key(KEY_ESCAPE)
	check(lab._drive()==Vector2.UP,"Escape resumes with independently held thrust")
	Input.action_release("move_up")
	lab.set_steady(false)
	lab.flow.title()

func modified_controls() -> void:
	lab.preferences.keys[2] = KEY_J
	lab.preferences.apply_controls()
	lab.flow._start(0,false)
	lab.waiting = false
	physical(KEY_W,true,true)
	physical(KEY_J,true,true)
	check(Input.is_action_pressed("move_up") and Input.is_action_pressed("fire"),
		"the engine reports loosely matched physical keys even with Ctrl held")
	step()
	check(lab._drive()==Z and not lab.ship.shot and lab.bullets.is_empty(),
		"held actions cannot bypass captured keyboard shortcuts")
	physical(KEY_W,false,true)
	physical(KEY_J,false)
	physical(KEY_W,true)
	physical(KEY_J,true)
	step()
	check(lab._drive()==Vector2.UP and lab.ship.shot,"release restores unmodified thrust and fire")
	physical(KEY_W,false)
	physical(KEY_J,false)
	for letter: Key in [KEY_R,KEY_C,KEY_T]:
		lab.flow._start(0,false)
		lab.training = true
		var shot := InputEventKey.new()
		shot.keycode = letter
		shot.physical_keycode = KEY_J
		shot.pressed = true
		lab._input(shot)
		check(lab.tap and not lab.flow.desk.visible,"a physical fire binding takes priority over a translated practice key")
		shot.pressed = false
		lab._input(shot)
	lab.preferences.keys = Lab.Preferences.DEFAULT.duplicate()
	lab.preferences.apply_controls()
	lab.flow.title()

func lesson_motion() -> void:
	lab.flow._start(6,false)
	check(lab.duel.dummy and lab.ship.tune.hitstop,"a scripted lesson retains its normal timing")
	lab.ship.fuel = 0
	lab.ship.heat = lab.ship.pacts.heat
	lab._sync(true)
	check(lab.rings.alert>0 and not lab.hull.muted_vents,"the live pose has active warning pulses")
	lab._present("nova",lab.ship.pos,Vector2.RIGHT)
	lab.feedback.advance_fx(0.01,lab.ship.pos)
	lab.set_halt(true)
	var flash := lab.feedback.events.back() as Lab.Feedback.Flash
	check(not flash.reduced and lab.sky.get_shader_parameter("wave_a")!=Vector4.ZERO,"paused impact retains the current wave")
	lab.set_steady(true)
	check(not lab.ship.tune.hitstop,"steady mode disables lesson hitstop")
	check(lab.rings.alert==0 and lab.hull.muted_vents,"paused vents and fuel warnings respond immediately")
	check(flash.reduced and flash.age==0.01 and lab.sky.get_shader_parameter("wave_a")==Vector4.ZERO,
			"steady mode softens the paused impact without advancing it")
	check(lab.flow.coop.live.steady,"the spectator inherits the motion preference before subscribing")
	lab._present("dash_hit",lab.ship.pos,Vector2.RIGHT)
	var ram := lab.feedback.events.back() as Lab.Feedback.Flash
	check(ram.kind=="dash_hit" and ram.reduced,"a paused ram starts in steady mode")
	lab._display(1.0)
	lab.set_steady(false)
	check(not lab.feedback.suppress_ram_flash and ram in lab.feedback.events and not ram.reduced,
			"restoring full motion reveals the contact of an undamaged, paused ram")
	check(lab.rings.alert>0 and not lab.hull.muted_vents,"the paused pose can resume its original warnings")
	lab.set_halt(false)
	check(lab.ship.tune.hitstop,"leaving steady mode restores the lesson timing")
	key(KEY_R)
	check(lab.ship.tune.hitstop,"restart uses the same timing as the active lesson")
	lab.flow.title()

func result_focus() -> void:
	var flow := lab.flow
	var origin := flow.position
	flow._start(1,false)
	# Move the panel under the headless pointer before the buttons appear.
	flow.position += flow.get_local_mouse_position()-flow._button_rect(1).get_center()
	lab.crossings = 1
	lab.gate = 4
	for i in 180:
		if flow.complete: break
		flow.check_goal()
	flow._process(0)
	check(flow.complete and flow.selected==0,"a stationary cursor cannot replace Next Lesson with Return")
	flow.position = origin
	flow._start(0,false)
	lab.hull.flash_muzzles()
	lab.duel.finished = true
	lab.feedback.finish_delay = 0.3
	lab._finish_combat()
	check(lab.hull._flash==0 or lab.hull.is_processing(),"victory cannot freeze the last muzzle flash")
	flow._process(0)
	flow.position += flow.get_local_mouse_position()-flow._button_rect(1).get_center()
	flow._process(0)
	lab.feedback.finish_delay = 0
	flow._process(0)
	check(flow.selected==0,"motion before practice results appear cannot preselect Return")
	flow.position = origin
	flow.title()

func battle_clock() -> void:
	var lane := {"seat":2,"groups":["CSBT"],"hull":1.0,"hit":1.0,"basis":0,"cap":0}
	for reduced: bool in [false,true]:
		lab.set_steady(reduced)
		lab.flow.launch(Lab.Sector.Voyage.new(7,RandomNumberGenerator.new(),"",null,0,0,lane))
		lab.waiting = false
		step(lab.sector.intro)
		var before := lab.tick
		lab._trick("slam",Z,Vector2.UP)
		lab.duel.charge = 100
		key(KEY_SPACE)
		step(18)
		check(lab.tick==before+18 and lab.duel.pulse>0,"timed co-op combat keeps every step")
	lab.set_steady(false)
	lab.flow.launch(Fixture.plan(1))
	lab.waiting = false
	lab._present("pulse",Z,Vector2.RIGHT)
	step()
	check(lab.tick==0 and lab.slow_frames>0,"regular solo overdrive keeps its slowdown")
	lab.flow.title()

func resize_battle() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1920,1080)
	add_child(view)
	var game := Lab.new()
	view.add_child(game)
	game.set_physics_process(false)
	game.audio.muted = true
	var plan := Lab.Sector.Voyage.new(8,RandomNumberGenerator.new(),"D")
	plan.groups = PackedStringArray(["D"])
	plan.total = plan.strength("D")
	game.flow.launch(plan)
	var d := game.sector
	var span := d.arena_size
	var pos := Vector2(-0.46*span.x,120)
	game.ship.pos = pos
	d.intro = 0
	d.begin(game.ship,1,false)
	d.apply_damage(d.boss.core,d.boss.core.hp,false,Lab.Sector.Pacts.Source.MAIN)
	var warning := d.boss.phase_field
	check(absf(warning.a.x)>span.y/2+warning.reach,"the advertised shelter is beyond a square crop")
	game.set_halt(true)
	for frame: Vector2i in [Vector2i(1920,1920),Vector2i(2560,1080),Vector2i(1280,720)]:
		view.size = frame
		var fit := Vector2(frame)/span
		check(d.arena_size==span and game.ship.pos==pos and game.crossings==0,"resizing preserves the ship and battlefield")
		check(game.camera.current_zoom.is_equal_approx(Vector2.ONE*minf(fit.x,fit.y)),"the complete arena fits the new aspect")
		check(game.threat_clip.clip_contents!=is_equal_approx(fit.x,fit.y),"clip the upper warning layer only when the view has margins")
		check(game.danger_art.global_position==Z and game.incoming.global_position==Z,"threats remain aligned with hits after resizing")
		check(warning==d.boss.phase_field and absf(warning.a.x)<d.arena_size.x/2 and absf(warning.b.x)<d.arena_size.x/2,"both advertised shelters stay inside")
		game.set_halt(false)
	view.size = Vector2i(1920,1920)
	game.restart()
	check(is_equal_approx(game.duel.arena_size.x,game.duel.arena_size.y),"a fresh battle adopts the new aspect")
	check(not game.threat_clip.clip_contents and game.incoming.global_position==Z,"the next arena has no stale clip")
	view.queue_free()

func hangar() -> void:
	Fixture.first_port(lab)
	lab.flow.dock.arrival.finish()
	var run := lab.campaign
	var plan := run.voyage
	var goods := run.offers.duplicate()
	run.slots[0] = run.card(103)
	run.slots[1] = run.card(119)
	run.slots[2] = run.card(26)
	run.slots[6] = run.card(3)
	run.slots[7] = run.card(38)
	run.slots[8] = run.card(160)
	run.slots[9] = run.card(85,false,2)
	run.rebuild()
	run.sell(9)
	run.frozen = true
	run.p.free = 2
	run.p.pay_this_wave = 10
	run.progress["check"] = 0.5
	var initial := run.defense
	lab.flow.dock.execute("launch")
	check(run.voyage==plan and run.offers==goods and not lab.pilot,"manual launch")
	if lab.flow.bridge.departing: key(KEY_SPACE)
	key(KEY_R)
	check(run.defense==initial and not lab.duel.finished,"no accidental loss during flight")
	lab.waiting = false
	run.clock_origin = lab.tick-7200
	lab.advance(Z,Vector2.RIGHT,false,Z)
	lab.feedback.finish_delay = 0
	check(run.timed_out and lab.duel.finished and run.last_loss==3 and run.defense==initial-3,"timeout charges all surviving ships")
	key(KEY_R)
	check(lab.duel.finished and run.defense==initial-3,"no manual rescue on breach")
	lab._process(.01)
	check(lab.flow.dock.visible and run.wave==2 and run.defense==initial-3,"move to next port")
	lab.flow.title()

func settings_click(i: int,dx := 0.0) -> void:
	var page := lab.flow.settings
	click(page.origin+page.rect(i).get_center()+Vector2(dx,0))

func preferences() -> void:
	const Prefs := Lab.Preferences
	var page := lab.flow.settings
	var path := "user://preferences-%s.cfg"%Time.get_ticks_usec()
	var first := Prefs.new()
	first.open(path,"zh")
	check(not first.english and not first.economy,"new Chinese profile at full detail")
	check(not first.use_ash,"Ann is the default")
	check(first.last_sky==-1,"a new profile can draw any sky")
	var legacy := ConfigFile.new()
	legacy.set_value("display","last_sky","bad")
	legacy.set_value("volume","effects",72)
	legacy.set_value("preferences","use_ash","false")
	legacy.save(path)
	first.open(path,"zh")
	check(first.last_sky==-1,"ignore invalid sky history")
	check(not first.use_ash,"invalid assistant preferences default to Ann")
	check(first.levels==[100,100,72,90] and not first.captions_off and not first.met_ann,"upgrade three-channel settings")
	legacy.set_value("voyage","met_ann",true)
	legacy.save(path)
	first.open(path,"zh")
	check(first.met_ann and not first.met_ash,"meeting Ann on an old profile leaves Ash's introduction available")
	first.met_ann = false
	first.met_ash = true
	first.use_ash = true
	check(first.save(),"save an Ash-only profile")
	first.open(path,"zh")
	check(first.use_ash and first.draft().use_ash and not first.draft(true).use_ash,"only resetting preferences defaults to Ann")
	check(first.met_ash and not first.met_ann,"Ash's introduction survives reload without marking Ann as met")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	first.open(path,"fr")
	check(first.english and not first.use_ash,"a fresh profile returns to Ann and falls back to English")
	check(Prefs.SIZES[Prefs.max_index(Vector2i(1366,728))]==Vector2i(1152,648),"keep window chrome in usable area")
	lab.preferences.file = path
	lab.audio.muted = false
	lab.preferences.muted = false
	page.open()
	settings_click(0)
	page.edit.steady = true
	for i in page.MASTER: key(KEY_DOWN)
	check(page.focus==page.MASTER and page.selected==page.MASTER,"reduced motion tracks rapid mixer navigation before the next frame")
	page.edit.steady = false
	settings_click(page.MASTER,40)
	var center := page.origin+page.DIAL
	press(true,center+Vector2.from_angle(page.START+page.SPAN*.25)*193.)
	check(page.dragging==page.MASTER and page.edit.levels[0]==25,"the gain arc is calibrated to the selected mixer channel")
	var slide := InputEventMouseMotion.new()
	slide.position = center+Vector2.from_angle(page.START+page.SPAN*.75)*193.
	lab._input(slide)
	check(page.edit.levels[0]==75,"turning the dial updates the live mix")
	slide.position = center+Vector2.DOWN*194.
	lab._input(slide)
	check(page.edit.levels[0]==100,"the meter gap holds the nearer end of the active drag")
	press(false,slide.position)
	click(center)
	check(page.dragging==-1 and page.edit.muted,"the hub toggles mute after release")
	click(center)
	check(not page.edit.muted,"a second tap restores the level")
	settings_click(page.GRAPHICS)
	check(page.edit.economy and not lab.economy,"preview quality is isolated")
	key(KEY_ESCAPE)
	check(not page.visible and not Lab.L.english and not FileAccess.file_exists(path),"dismiss previews without saving")
	page.open()
	settings_click(0)
	settings_click(page.MASTER,40)
	settings_click(page.GRAPHICS)
	settings_click(page.MUSIC,140)
	settings_click(page.EFFECTS,100)
	settings_click(page.VOICE,40)
	settings_click(page.CAPTIONS)
	settings_click(page.ASSISTANT)
	check(page.edit.use_ash and not lab.preferences.use_ash and not lab.flow.assistant.ash,"voice change waits for Apply")
	check(page.edit.captions_off and not lab.preferences.captions_off,"captions are a draft until applied")
	settings_click(page.BIND+1)
	key(KEY_W)
	check(page.capture.action==1 and page.error!="" and page.edit.keys[1]==KEY_SHIFT,"conflict cannot steal a key")
	key(KEY_ESCAPE)
	check(page.visible and page.capture.action<0,"escape cancels only key capture")
	for i in 4:
		settings_click(page.BIND+i)
		key([KEY_E,KEY_Q,KEY_Z,KEY_X][i])
	settings_click(page.APPLY)
	var loaded := Prefs.new()
	loaded.open(path,"zh")
	check(loaded.use_ash and lab.preferences.use_ash,"assistant choice persists")
	check(loaded.english and Lab.L.english and loaded.keys.slice(0,4)==[KEY_E,KEY_Q,KEY_Z,KEY_X],"saved language and controls")
	check(Lab.L.t("按住 {move_up} 提速").contains("E") and Lab.L.t("急转约 60° + {dash}").contains("Q"),"tutorial follows live bindings")
	check(loaded.economy and loaded.draft().economy and lab.economy and lab.flow.coop.live.economy,"performance setting saved and shared with viewing")
	check(not loaded.steady and not lab.steady and lab.wake.economy and lab.fleet_art.portraits.economy,"quality independent of motion")
	check(lab.fleet_art.signals.economy and lab.danger_art.signals.economy and lab.flow.coop.live.danger_art.signals.economy,"boss cues and strikes share detail in both views")
	check(lab.fleet_art.contact_light.light.get_shader_parameter("economy"),"phase lighting follows performance setting")
	check(loaded.levels==[50,82,69,50] and loaded.captions_off,"independent slider persistence")
	check(is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(0.25)),"master gain")
	var threat_bus := AudioServer.get_bus_index(lab.audio.alerts[0].bus)
	check(lab.audio.music.active.bus=="Score" and lab.audio.alerts[0].bus==lab.audio.ACCENTS
		and AudioServer.get_bus_send(threat_bus)=="Effects","alert routing follows effects slider")
	check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Effects")),
		linear_to_db(0.69*0.69)),"effect gain stays independent of score")
	lab.flow._start(2,false)
	lab.duel.charge = 100
	key(KEY_SHIFT)
	key(KEY_SPACE)
	press(true)
	check(not lab.tap and not lab.activate and lab.pending==Z,"retired keys no longer fire")
	key(KEY_Q)
	key(KEY_X)
	key(KEY_Z)
	check(lab.tap and lab.activate and lab.pending!=Z,"new bindings drive flight events")
	check(InputMap.action_get_events("move_up")[0].physical_keycode==KEY_E,"held controls use new key")
	key(KEY_ESCAPE)
	lab.preferences.met_ann = true
	lab.preferences.met_ash = true
	lab.preferences.last_sky = 37
	lab.preferences.tutorial_seen = true
	lab.preferences.difficulty = 2
	var builds := lab.flow.builds
	click(builds.button(2).get_center())
	check(page.visible,"open Settings from the pause panel")
	settings_click(page.RESET)
	settings_click(0)
	settings_click(page.APPLY)
	loaded.open(path)
	check(not loaded.use_ash and not lab.flow.assistant.ash and not lab.flow.assistant.greeting_pending,"reset switches to Ann without a greeting during flight")
	check(loaded.last_sky==37,"defaults retain the last visible star field")
	check(loaded.met_ann and loaded.met_ash and not loaded.captions_off and loaded.levels==Prefs.VOLUMES,"reset audio settings without replaying introduction")
	check(loaded.difficulty==2 and loaded.tutorial_seen,"defaults keep difficulty and completed tutorial")
	check(not lab.economy and not lab.flow.coop.live.economy,"defaults restore both views")
	check(not lab.danger_art.signals.economy and not lab.fleet_art.contact_light.light.get_shader_parameter("economy"),"defaults restore phase lighting")
	check(not Lab.L.english and lab.preferences.keys==Prefs.DEFAULT and lab.halted,"defaults preserve pause")
	check(not page.visible and builds.visible and builds.choice==0,"releasing Apply does not select Exit underneath")
	check(not builds.BUTTONS[2].has_point(builds.pointer),"Settings loses its old hover when returning to pause")
	key(KEY_ENTER)
	check(not lab.halted and not lab.menu,"Enter after Apply resumes the flight")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	lab.preferences.file = ""
	lab.flow.title()

func crew_palette() -> void:
	var crew := lab.flow.coop
	var panel := lab.flow.comms
	check(panel.atlas==null,"solo play doesn't load squad stickers")
	if OS.has_feature("web"): return
	crew.open()
	crew.party = crew.Party.new()
	crew.party.self_id = 1
	crew.party.room.create("test",1,"North",41)
	panel._process(0)
	check(panel.atlas and panel.atlas.get_size()==Vector2(panel.COLS*panel.CELL,3*panel.CELL),"the lobby has all eighteen stickers")
	physical(KEY_T,true)
	check(panel.picking and panel.pressed_at>=0,"holding T opens the palette")
	crew.party.now += panel.HOLD_MS
	physical(KEY_T,false,true)
	check(not panel.picking and panel.pressed_at<0,"Ctrl held at release still closes a held palette")
	key(KEY_T)
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(not panel.picking and crew.party.emotes.get(1,{}).get("frame")==1,"send the second sticker by keyboard")
	crew.state.stage = "battle"
	crew.state.pilots[1].life = 10
	crew.state.pilots[1].status = "fly"
	var thrust := InputEventKey.new()
	thrust.keycode = KEY_T
	thrust.physical_keycode = KEY_W
	thrust.pressed = true
	check(not panel.handle(thrust) and not panel.picking,"translated T cannot open chat instead of flying")
	crew._return_title()
	check(not panel.visible and panel.atlas==null,"leaving the room releases the palette")

func _ready() -> void:
	add_child(lab)
	lab.set_physics_process(false)
	enter()
	timing()
	cancel()
	resume_controls()
	modified_controls()
	lesson_motion()
	result_focus()
	battle_clock()
	resize_battle()
	hangar()
	preferences()
	crew_palette()
	lab.queue_free()
	await get_tree().process_frame
	finish_suite()
