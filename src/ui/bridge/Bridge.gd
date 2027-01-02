extends Control

# The optical link is a layer in PilotFlow. CampaignSession is the only owner
# of checkpoints. The flight underneath this layer is always Game's live arena.
const Optical := preload("OpticalLink.gd")
const StarFields := preload("StarFields.gd")
const Preferences := preload("res://src/app/Preferences.gd")
const Terminal := preload("terminal.gd")
const Passage := preload("flight.gd")
const Prompt := preload("LinkPrompt.gd")
const SCREEN := Vector2(1920,1080)
const WAKE := 11.17
const MUSIC_IN := 9.58
const LOOK_TIME := .80
const RELEASE_TIME := 1.35
const SCAN_TIME := .35
var flow: Control
# The instrument itself has a fixed aperture. Mask the expanded viewport
# behind it so the combat sky cannot leak past the optics during POST.
var shade := ColorRect.new()
var panel := Terminal.new()
var ui := Optical.Bridge.new()
var boot := Optical.Boot.new()
var prompt := Prompt.new()
var quick_start := false
signal assistant_chosen(warm: bool, ash: bool)
signal optics_online
var flight := Passage.new()
var sight := preload("sight.gd").new()
var stage: ColorRect
var sky_index := -1
var sky_time := 5.
var lens: ColorRect
var glass: ColorRect
var blackout: ColorRect
var elapsed := 0.
var go := -1.
var reverse := false
var return_from := 1.
var closing := false
var exit_clock := .0
var departing := false
var from_port := false
var age := -1.
var started := false
var cold: bool:
	get: return go<0.0 and not departing and not closing
var silent: bool:
	get: return visible and elapsed<MUSIC_IN

func _sheet(shader:Shader) -> ColorRect:
	var sheet:=ColorRect.new()
	sheet.size=SCREEN
	sheet.mouse_filter=MOUSE_FILTER_IGNORE
	sheet.material=ShaderMaterial.new()
	sheet.material.shader=shader
	add_child(sheet)
	return sheet

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	size=SCREEN
	clip_contents=true
	shade.color=Color.BLACK
	shade.mouse_filter=MOUSE_FILTER_IGNORE
	shade.hide()
	hide()
	stage=_sheet(null)
	optics_online.connect(_remember_sky)
	add_child(ui)
	add_child(flight)
	glass=_sheet(preload("visor.gdshader"))
	panel.flow=flow
	flow.lab.audio.silenced.connect(panel.sfx.silence)
	panel.route_selected.connect(flow.route)
	panel.look_up.connect(look_up)
	panel.exit_requested.connect(disconnect_pilot)
	add_child(panel)
	add_child(sight)
	lens=_sheet(preload("lens.gdshader"))
	boot.view=ui
	add_child(boot)
	add_child(prompt)
	blackout=_sheet(preload("shutdown.gdshader"))
	blackout.z_index=3
	blackout.hide()
	flow.resized.connect(_center)
	_center()

func _center() -> void:
	position=((flow.size-SCREEN)*.5).round()
	if departing:flight.align_to(flow.lab)
	queue_redraw()

func _draw() -> void:
	# Keep the underlying horizon out of the sensor's black phase.
	if not departing or age<4.1:draw_rect(Rect2(Vector2.ZERO,SCREEN),Color.BLACK)

# Preferences are loaded after _ready. Record only an actual connection,
# so opening and cancelling at the voice prompt cannot skip a sky.
func _remember_sky() -> void:
	var prefs: Preferences = flow.lab.preferences
	if prefs.last_sky!=sky_index:
		prefs.last_sky=sky_index
		prefs.save()

func present(cold_start:=false, quick:=false) -> void:
	# Return directly to the instruments after debrief; never replay POST.
	if closing:return
	panel.prefs=flow.lab.preferences
	if sky_index<0:
		sky_index=StarFields.choose(panel.prefs.last_sky)
		StarFields.apply(stage.material,sky_index)
	panel.release()
	panel.locked=false
	panel.requested=""
	panel.path_pair=""
	panel.history.clear()
	panel.multi=false
	panel.mode=0
	panel.close_t=-100.
	panel.lift_animate=-100.
	panel.lift=0.
	panel.settle_s=-100.
	panel.access_at=-100.
	panel.launching_at=-100.
	panel.view=Vector2.ZERO
	panel.hovered=Vector2.INF
	panel.restore=0
	panel.change("home",true)
	elapsed=0. if cold_start else maxf(16.5,elapsed)
	quick_start=cold_start and quick
	if cold_start:
		ui.hint_since=3.94
		prompt.begin(panel.prefs.steady)
		if quick_start or panel.prefs.steady:
			elapsed=Prompt.PAUSE
			prompt.ask()
	reverse=false
	go=-1. if cold_start else elapsed-2.
	age=-1.
	departing=false
	started=true
	modulate.a=1.
	panel.bearing=panel.target_angle()
	activate()
	paint()

func activate() -> void:
	shade.modulate.a=1.
	shade.show()
	show()
	if get_tree().current_scene==flow.lab:Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
	_center()

func release_pointer() -> void:
	panel.release()
	prompt.release()
	sight.leave()

func cover() -> void:
	# An interrupted launch (return, reconnect, scene change) must release
	# the same simulation lock without announcing the discarded wave.
	if departing:
		departing=false
		flight.hide()
		age=-1.
		panel.locked=false
		panel.sfx.stop_passage()
	if not visible:return
	release_pointer()
	shade.hide()
	hide()
	if get_tree().current_scene==flow.lab:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func look_up() -> void:
	if go<0. or reverse or departing or closing:return
	ui.hint_since=elapsed-7.23
	return_from=clampf((elapsed-go)/(.16 if panel.prefs.steady else LOOK_TIME),0.,1.)
	reverse=true
	go=elapsed
	panel.release()

func request(dest:String,kind:int) -> void:
	if not visible:
		present()
	panel.mode=kind
	if dest=="mission":panel.category=flow.session.selection
	panel.transfer(dest)

func disconnect_pilot() -> void:
	if closing or OS.has_feature("web"):return
	closing=true
	exit_clock=0.
	sight.hide()
	panel.locked=true
	blackout.show()
	blackout.material.set_shader_parameter("progress",0.)

func cancel_shutdown() -> void:
	closing=false
	panel.locked=false
	blackout.hide()
	activate()

func depart(port:bool) -> void:
	panel.release()
	panel.locked=true
	departing=true
	panel.launching_at=elapsed
	from_port=port
	go=elapsed-2.
	reverse=false
	age=0.
	activate()
	flight.align_to(flow.lab)
	paint()

func finish_departure(skipped:=false) -> void:
	if not departing:return
	departing=false
	flight.hide()
	age=-1.
	if skipped:
		panel.sfx.stop_passage()
	cover()
	panel.locked=false
	modulate.a=1.
	flow.gate.finish()
	flow.lab.clear_flight_input()
	flow.lab.block_click=Input.is_action_pressed("fire")
	flow.lab.block_thrust=Input.is_action_pressed("move_up")
	flow.wave_cue.enter(flow.lab.current_plan,flow.lab.steady)
	flow.lab.audio.notify("ui_launch")

func handle(event:InputEvent) -> void:
	if closing:return
	var key:=KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key=event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
	var click:bool=event is InputEventMouseButton and event.pressed and event.button_index<=MOUSE_BUTTON_MIDDLE
	if departing:
		if click or key in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
			finish_departure(true)
		return
	if cold:
		if elapsed<WAKE:
			var was_waiting:=prompt.awaiting
			var cursor:=prompt.cursor
			prompt.handle(event.xformed_by(Transform2D(0.,-position)) if event is InputEventMouse else event)
			if was_waiting and not prompt.awaiting:
				assistant_chosen.emit(prompt.answer==1,panel.prefs.use_ash)
				panel.sfx.play("lock",-4.)
				if quick_start:
					elapsed=16.5
					go=elapsed-2.
					optics_online.emit()
				paint()
			elif prompt.awaiting and prompt.cursor>=0 and cursor!=prompt.cursor:
				panel.sfx.clock=prompt.time
				panel.sfx.play("step",-6.)
			return
		if event is InputEventMouseMotion and event.relative.length_squared()>1.:
			ui.hint_since=elapsed-7.23
		if click or key!=KEY_NONE or (event is InputEventJoypadButton and event.pressed):
			go=elapsed
			panel.enter_console(elapsed)
		return
	if reverse:return
	if key==KEY_ESCAPE:
		if not panel.previous():look_up()
		return
	var e:=event
	if event is InputEventMouse:
		e=event.xformed_by(Transform2D(0.,-position))
	sight.handle(e)
	panel.handle(e)

# The console and radio share one sky. Never seek when changing pages
# or pausing motion, and do not catch up after a long focus loss.
func advance_sky(dt:float) -> void:
	if not panel.prefs.steady: sky_time+=clampf(dt,0.,.1)

func advance(dt:float) -> void:
	if not visible:return
	if closing:
		exit_clock+=dt
		blackout.material.set_shader_parameter("progress",clampf(exit_clock/.43,0.,1.))
		if exit_clock>=.51 and not flow.lab.exiting:
			flow.lab._notification(NOTIFICATION_WM_CLOSE_REQUEST)
		return
	var step:=minf(.1,dt)
	if cold and elapsed<WAKE:
		var before:=elapsed
		elapsed+=prompt.advance(step)
		if before<Prompt.PAUSE and elapsed>=Prompt.PAUSE:
			elapsed=Prompt.PAUSE
			prompt.ask()
		if before<MUSIC_IN and elapsed>=MUSIC_IN: optics_online.emit()
		if elapsed>=WAKE: prompt.release()
	else:
		elapsed+=step
	if elapsed>=WAKE:advance_sky(step)
	if departing:
		var previous:=age
		age+=minf(.1,dt)
		panel.sfx.clock=elapsed
		if previous<.09 and age>=.09:panel.sfx.play("thrust")
		if previous<2.41 and age>=2.41:panel.sfx.play("pass")
		if previous<4.42 and age>=4.42:panel.sfx.play("seat",-5.,.81)
		if age>=Passage.HANDOVER+.16:
			finish_departure()
			return
	paint()

func paint() -> void:
	boot.present(elapsed)
	var t := elapsed-7.23
	# The arrival settles once. Keep the horizon at rest while reading.
	var drift := 0. if panel.prefs.steady else exp(-maxf(0.,t-2.)*.88)*(1.-smoothstep(7.,10.,t))
	var duration:=.16 if panel.prefs.steady else (RELEASE_TIME if reverse else LOOK_TIME)
	var crossing:=(elapsed-go)/duration if go>=0. else 0.
	if reverse:
		crossing=return_from-crossing
		if crossing<=0.:
			reverse=false
			go=-1.
	# Share one focal boundary with the window and the near optics. During
	# departure and a normal look up, the glass loses its tint together.
	var cover_amount:=clampf((crossing-.027)*LOOK_TIME/SCAN_TIME,0.,1.)
	var polarize:=smoothstep(.148,.337,crossing)
	var k:=clampf((crossing-.414)/.586,0.,1.)
	var scanning:=not (departing or panel.prefs.steady) and (not reverse or return_from<.465)
	if reverse and not scanning:
		cover_amount=smoothstep(.0,.51,crossing)
		polarize=smoothstep(.062,.439,crossing)
	if panel.prefs.steady:
		cover_amount=clampf(2.*crossing,0.,1.)
		polarize=cover_amount
		k=clampf(2.*crossing-1.,0.,1.)
	ui.launching=departing
	flight.visible=departing
	if departing:
		# Extinguish the plotted world before refocusing the real horizon.
		k=0. if from_port else 1.-smoothstep(.24,.89,age)
		cover_amount=0. if from_port else 1.-smoothstep(.89,1.36,age)
		polarize=cover_amount
		flight.advance(age)
		modulate.a=1.-smoothstep(Passage.HANDOVER-.16,Passage.HANDOVER+.16,age)
		shade.modulate.a=1.-smoothstep(3.94,4.12,age)
		if age>4.:queue_redraw()
	ui.tilt=maxf(k,smoothstep(0.,.28,crossing))
	ui.t=t
	var push_in:=.0 if panel.prefs.steady else smoothstep(0.,.628,crossing)
	if departing:push_in*=1.-smoothstep(.03,.89,age)
	ui.zoom=1.+.062*drift+.043*push_in
	ui.origin=Vector2(1530.-78.*drift,1570.+140.*drift)+Vector2(25.,8.)*push_in
	if flight.visible:
		var view:=Passage.window(age,ui.origin,ui.zoom)
		ui.origin=Vector2(view.x,view.y)
		ui.zoom=view.z
	if flight.visible and age>3.03:
		var lock:=smoothstep(3.03,4.435,age)
		ui.origin=ui.origin.lerp(flight.GLOBE,lock)
		ui.zoom=lerpf(ui.zoom,flight.RADIUS/1048.,lock)
		flight.register_chart(ui.origin,ui.zoom)
	# Prime the selected shader behind the closed lens, before the assistant speaks.
	# A fast or reduced-motion boot starts directly at the voice selector.
	var prime := elapsed<.18 or (prompt.awaiting and prompt.time<.12)
	stage.visible=t>1.91 or prime
	lens.visible=t<4.04
	stage.material.set_shader_parameter("focus",smoothstep(2.4,3.53,t))
	lens.material.set_shader_parameter("t",t)
	panel.clock(elapsed,k)
	var scan_y:=lerpf(-46.,1126.,cover_amount) if scanning else 1126.
	stage.material.set_shader_parameter("scan_y",scan_y)
	stage.material.set_shader_parameter("bank",.036*push_in)
	stage.material.set_shader_parameter("polarize",polarize)
	stage.material.set_shader_parameter("centre",ui.origin)
	stage.material.set_shader_parameter("time_s",sky_time)
	stage.material.set_shader_parameter("zoom",ui.zoom)
	glass.visible=cover_amount>0. or panel.visible
	if glass.visible:
		var optics:ShaderMaterial=glass.material
		optics.set_shader_parameter("cover_amount",cover_amount)
		optics.set_shader_parameter("scan_y",scan_y)
		optics.set_shader_parameter("sweeping",scanning and not reverse and cover_amount<1.)
		optics.set_shader_parameter("solar_angle",panel.solar_angle)
		optics.set_shader_parameter("spectrum",panel.spectrum)
		optics.set_shader_parameter("link",k)
		optics.set_shader_parameter("time",panel.anim)
		optics.set_shader_parameter("gaze",panel.view)
		optics.set_shader_parameter("transfer",panel.gate*(-1. if panel.backwards else 1.))
		optics.set_shader_parameter("detail",panel.detail_shade)
		optics.set_shader_parameter("world",panel.world_frame())
		optics.set_shader_parameter("intensity",panel.exposure)
		optics.set_shader_parameter("azimuth",panel.longitude+(panel.engaged-panel.HOME_STOPS.solo)*.188+panel.gate*.091)
		optics.set_shader_parameter("rim",panel.ring)
		optics.set_shader_parameter("bank",panel.bank)
		optics.set_shader_parameter("contact",panel.focus_angle)
		optics.set_shader_parameter("pitch",panel.roll_tilt)
		optics.set_shader_parameter("economy",panel.prefs.economy)
	sight.acquire(panel,not departing and k>.981 and not closing)
	ui.queue_redraw()
