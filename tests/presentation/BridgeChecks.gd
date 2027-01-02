extends "res://tests/fixtures/TestTree.gd"

# Exercise the actual PilotFlow, not a duplicate boot or a second simulation.
# A child Game has no persistent profile. Only the driver advances the clocks.
const Game := preload("res://src/app/Game.gd")
const Driver := preload("BridgeDriver.gd")
const Mode := Game.Run.Mode
const Type := preload("res://src/ui/bridge/Type.gd")
const Skies := preload("res://src/ui/bridge/StarFields.gd")
var lab := Game.new()
var flow: Game.Flow
var gpu := DisplayServer.get_name()!="headless"

func _initialize() -> void:
	call_deferred("play")

func key(code: Key) -> void:
	Driver.key(lab,code)

func button_press(button: JoyButton) -> void:
	var pad := InputEventJoypadButton.new()
	pad.button_index = button
	for down: bool in [true,false]:
		pad.pressed = down
		lab._input(pad)
	Driver.settle(lab)

func back() -> void:
	key(KEY_ESCAPE)
	Driver.settle(lab)

func frame() -> void:
	if gpu: await RenderingServer.frame_post_draw
	else: await process_frame

func pointer(id: String,drag_away := false) -> void:
	await frame()
	var bridge := flow.bridge
	var dial := bridge.panel
	for b: Array in dial.buttons:
		if b[1]!=id: continue
		var p: Vector2 = bridge.position+dial.position+b[0].get_center()*dial.scale
		var motion := InputEventMouseMotion.new()
		motion.position = p
		lab._input(motion)
		var button := InputEventMouseButton.new()
		button.position = p
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = true
		lab._input(button)
		if drag_away: button.position = Vector2.ZERO
		button.pressed = false
		lab._input(button)
		Driver.settle(lab)
		return
	check(false,"missing live hit area "+id)

func orbit_controls() -> void:
	var bridge := flow.bridge
	var panel := bridge.panel
	await frame()
	var small := panel.nav_box(2,panel.menu().size())
	var motion := InputEventMouseMotion.new()
	motion.position=bridge.position+small.get_center()
	lab._input(motion)
	Driver.settle(lab,3)
	await frame()
	var wide := panel.nav_box(2,panel.menu().size())
	check(panel.chosen==2 and wide.size.x>small.size.x and wide.has_point(small.get_center()),
			"hover unfolds a key in place without losing the pointer")
	var button := InputEventMouseButton.new()
	button.button_index=MOUSE_BUTTON_LEFT
	button.position=bridge.position+wide.position+Vector2(3.,wide.size.y*.5)
	button.pressed=true
	lab._input(button)
	Driver.settle(lab,2)
	await frame()
	check(panel.armed=="db" and panel.nav_box(2,panel.menu().size())==wide,"press keeps a stable hit target through parallax")
	button.position=bridge.position+Vector2(380,80)
	button.pressed=false
	lab._input(button)
	check(panel.requested.is_empty(),"dragging off the moving key cancels navigation")
	button.button_index=MOUSE_BUTTON_WHEEL_DOWN
	button.pressed=true
	lab._input(button)
	Driver.settle(lab,2)
	var station:=panel.nav_box(0,panel.menu().size()).get_center()
	check(panel.chosen==3 and absf(angle_difference(panel.focus_angle,panel.HOME_STOPS.settings))>.003,
			"wheel moves the relay toward the selected station")
	Driver.settle(lab,5)
	check(absf(angle_difference(panel.focus_angle,panel.HOME_STOPS.settings))<.003,"relay catches up")
	var settled:=panel.nav_box(0,panel.menu().size())
	check(settled.has_point(station) and station.distance_to(settled.get_center())<settled.size.y*.075
			and station.x<600. and station.y>280. and station.y<440.,"the moving primary bearing retains its hit area")
	Driver.settle(lab,4)
	check(settled.get_center().distance_to(panel.nav_box(0,panel.menu().size()).get_center())<2.,"orbit stops drifting after landing")
	check(panel.nav_box(0,panel.menu().size()).get_area()>panel.nav_box(2,panel.menu().size()).get_area()*1.24 and panel.nav_box(5,panel.menu().size()).position.x>panel.nav_box(4,panel.menu().size()).end.x,
			"launch dominates and the power switch is separate")
	key(KEY_UP)
	Driver.settle(lab,2)
	key(KEY_UP)
	key(KEY_UP)
	Driver.settle(lab)
	await frame()
	check(panel.chosen==0 and panel.point(panel.nav_box(0,panel.menu().size()).get_center())=="solo","keys return to the primary contact")
	var globe:=panel.hub
	check(panel.point(globe)=="globe" and not panel.ships[0].visible and bridge.glass.visible,
			"the projected globe remains interactive")
	button.button_index=MOUSE_BUTTON_LEFT
	button.position=bridge.position+globe
	button.pressed=true
	lab._input(button)
	motion.position=bridge.position+panel.nav_box(2,panel.menu().size()).get_center()
	lab._input(motion)
	Driver.settle(lab,5)
	check(panel.armed=="globe" and panel.chosen==0 and panel.longitude>1.,"a leftward globe drag does not change the button selection")
	check(panel.roll_tilt>.02 and is_equal_approx(bridge.glass.material.get_shader_parameter("azimuth"),panel.longitude),
			"only the projected surface and track respond to the two drag axes")
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(panel.chosen==0 and panel.requested.is_empty(),"a map drag cannot start a flight")
	await frame()
	button.position=motion.position
	button.pressed=false
	lab._input(button)
	Driver.settle(lab,8)
	check(panel.armed=="" and panel.page=="home" and panel.requested=="",
			"releasing over a contact returns to idle without opening it")
	button.position=bridge.position+panel.hub
	button.pressed=true
	lab._input(button)
	bridge.release_pointer()
	check(panel.armed.is_empty(),"leaving the window releases the globe")
	lab.preferences.steady=true
	Driver.settle(lab,2)
	var frame_at_rest:=panel.world_frame()
	Driver.settle(lab,3)
	check(panel.point(panel.hub)!="globe" and panel.world_frame()==frame_at_rest and panel.anim==0.,
			"reduced motion freezes the world")
	lab.preferences.steady=false
	Driver.settle(lab)
	for destination:String in ["solo","multi","db","settings"]:
		# Return to the bearing that was selected, which has its own sky pose.
		for i in panel.menu().size():
			if panel.menu()[i][2]==destination:panel.choose(i)
		Driver.settle(lab,5)
		var before:=panel.hub
		var close_radius:=panel.radius
		panel.act(destination)
		bridge.advance(.1)
		check(panel.page=="home" and panel.hub.distance_to(before)>.5,"camera reacts before the page changes for "+destination)
		Driver.settle(lab,2)
		check(panel.page==destination and panel.camera_travel<.8 and panel.camera_travel>.1,
				"the shared orbit crosses the menu handoff for "+destination)
		Driver.settle(lab,5)
		if destination in ["solo","multi"]:
			check(panel.radius>close_radius and panel.chart_mode==0 and panel.hub.y>1100.
					and panel.history==[["home",0 if destination=="solo" else 1]],"single step from the bridge to its briefing")
		if destination=="db":
			check(panel.hub.distance_to(panel.LOUPE)<26. and panel.contact(1).x<minf(panel.contact(0).x,panel.contact(2).x),"archive controls curve around one magnified sample")
		key(KEY_ESCAPE)
		Driver.settle(lab,8)
		check(panel.page=="home" and panel.hub.distance_to(before)<2.,"reverse camera path restores home for "+destination)

func star_fields() -> void:
	var count := Skies.PHASES.size()
	check(count==40 and count==Skies.SHADERS.size()*Skies.PER_SHADER,"all forty fields are addressable")
	var mat := ShaderMaterial.new()
	var seen := {}
	for index in count:
		var next := Skies.choose(index)
		check(next>=0 and next<count and next!=index,"exclude last launch %d"%index)
		Skies.apply(mat,index)
		var plate: Vector2 = mat.get_shader_parameter("sky_id")
		var phase: Vector4 = mat.get_shader_parameter("world_phase")
		var address := mat.shader.code
		check(not seen.has(address) and plate.x>=0 and plate.x<Skies.PER_SHADER,"unique sky program %d"%index)
		seen[address] = true
		check(is_equal_approx(phase.x,deg_to_rad(Skies.PHASES[index].x)),"preserve longitude %d"%index)
	for old: int in [-1,count,999]:
		var fresh := Skies.choose(old)
		check(fresh>=0 and fresh<count,"missing or stale last field")
	check(Skies.sunlight(1,Vector2.ZERO,1.)<0,"no reflected sunrise on night side")

func starlight() -> void:
	# Keep the moving planet, aurora and the brightest stars out of this check.
	# A working clock alone says nothing about twinkling in a quiet field.
	var bridge := flow.bridge
	var original := bridge.stage.material
	var field := ShaderMaterial.new()
	Skies.apply(field,11)
	bridge.stage.material = field
	bridge.paint()
	await frame()
	var before := root.get_texture().get_image()
	Driver.settle(lab,13)
	await frame()
	var after := root.get_texture().get_image()
	bridge.stage.material = original
	bridge.paint()
	var rising := 0
	var falling := 0
	var count := 0
	for y in range(0,floori(before.get_height()/3.),2):
		for x in range(0,before.get_width(),2):
			var a := before.get_pixel(x,y).get_luminance()
			var b := after.get_pixel(x,y).get_luminance()
			count += 1
			if maxf(a,b)>.62: continue
			if b-a>.08: rising += 1
			if a-b>.08: falling += 1
	check(mini(rising,falling)>.00032*count,"fainter stars brighten and fade independently")
	check(rising+falling<.035*count,"quiet space between glints")

func boot() -> void:
	var bridge := flow.bridge
	var first := bridge.sky_index
	bridge.present(true)
	check(first>=0 and bridge.sky_index==first,"startup reserves one sky")
	check(bridge.visible and bridge.cold and bridge.silent,"cold start is quiet")
	check(bridge.stage.visible and bridge.lens.visible,"compile the sky behind the closed lens before speech")
	await frame()
	if gpu:
		var centre := root.size/2
		check(root.get_texture().get_image().get_pixel(centre.x,centre.y).v<.04,"warmup never reveals a sky through the closed lens")
	Driver.settle(lab,8)
	check(not bridge.panel.visible and not bridge.stage.visible,"terminal remains below the window")
	check(bridge.boot.visible,"cold startup shows the self-test")
	await frame()
	if gpu:
		var image := root.get_texture().get_image()
		for x: int in [0,image.get_width()-1]:
			for y: int in [0,image.get_height()-1]:
				check(image.get_pixel(x,y).v<0.04,"no sky at boot edges")
	key(KEY_ENTER)
	key(KEY_K)
	check(bridge.elapsed<1.,"an arbitrary key does not skip POST")
	Driver.settle(lab,86)
	check(bridge.silent and bridge.cold and bridge.prompt.awaiting,"boot waits for a choice")
	Driver.settle(lab,120)
	key(KEY_ENTER)
	check(bridge.prompt.answer<0 and bridge.prompt.awaiting and not bridge.stage.visible,"no timeout or implicit default")
	key(KEY_2)
	check(bridge.prompt.answer==1 and not bridge.prompt.awaiting,"choose the warm assistant")
	Driver.settle(lab,26)
	check(bridge.silent and bridge.cold,"do not announce the menu before the optic opens")
	Driver.settle(lab,25)
	check(not bridge.silent and bridge.cold and bridge.stage.visible and not bridge.panel.visible,"the window waits without showing a console")
	check(lab.preferences.last_sky==first,"remember the field once optics come online")
	Driver.settle(lab,120)
	check(bridge.cold and bridge.ui.hint_alpha()==0.,"unobstructed window after the prompt fades")
	if gpu: await starlight()
	var anchored := bridge.ui.origin
	var start_sky := bridge.sky_time
	Driver.settle(lab,180)
	check(bridge.ui.origin==anchored and bridge.ui.zoom==1.,"reading never rocks the horizon or zooms the field")
	check(bridge.sky_time>start_sky+17. and bridge.stage.material.get_shader_parameter("time_s")==bridge.sky_time,"local sky motion continues against the fixed horizon")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(7,2)
	lab._input(motion)
	check(bridge.cold and bridge.ui.hint_alpha()>0.,"pointer restores the prompt without opening the console")
	key(KEY_M)
	check(not lab.audio.muted and not lab.preferences.muted,"wake key does not toggle audio")
	# A single horizontal exposure passes over the live sky and seats the glass.
	var glass: ShaderMaterial = bridge.glass.material
	var coverage := 0.
	bridge.advance(.022)
	for i in range(1,4):
		bridge.advance(1./60.)
		await frame()
		check(bridge.glass.visible and glass.get_shader_parameter("sweeping") and not bridge.panel.visible,"scan before the instruments on frame %d"%i)
		var next: float = glass.get_shader_parameter("cover_amount")
		check(next>coverage and glass.get_shader_parameter("link")==0.,"coverage precedes exposure on frame %d"%i)
		var y:float=glass.get_shader_parameter("scan_y")
		check(is_equal_approx(y,bridge.stage.material.get_shader_parameter("scan_y")),"the window and near glass share the same focal boundary")
		coverage = next
	bridge.advance(.1)
	bridge.advance(.05)
	check(glass.get_shader_parameter("scan_y")>540. and bridge.stage.visible,"the focus plane advances down the field")
	check(glass.get_shader_parameter("cover_amount")>.5 and bridge.stage.material.get_shader_parameter("polarize")>.1,
			"the horizon is falling out of focus behind the sweep")
	bridge.advance(.1)
	bridge.advance(.055)
	check(not glass.get_shader_parameter("sweeping") and glass.get_shader_parameter("cover_amount")==1.
			and bridge.stage.material.get_shader_parameter("polarize")==1.,"a single pass clears the bright limb")
	if gpu:
		await frame()
		var sky := root.get_texture().get_image()
		sky.resize(32,18,Image.INTERPOLATE_LANCZOS)
		var lit := 0
		for y in 18:
			for x in 32:
				if sky.get_pixel(x,y).v>.05: lit+=1
		check(lit>72,"the window stays lit at scan completion")
	check(bridge.panel.scale==Vector2.ONE and glass.get_shader_parameter("link")>0. and bridge.panel.home_ink(0)==0.,
			"the globe resolves in place before the keys appear")
	bridge.advance(.1)
	bridge.advance(.035)
	check(bridge.panel.home_ink(0)>bridge.panel.home_ink(1) and bridge.panel.home_ink(1)>bridge.panel.home_ink(2)
			and bridge.panel.home_ink(3)==0.,"contacts arrive in order, one label and symbol at a time")
	Driver.settle(lab,20)
	var panel := bridge.panel
	check(panel.page=="home" and panel.phase>0.98 and panel.visible,"instrument settles on the orbital table")
	check(not glass.get_shader_parameter("sweeping") and bridge.stage.visible and bridge.glass.material.get_shader_parameter("link")==1.,
			"scan stops drawing after the sky has gone out of focus")
	var settled_origin:=bridge.ui.origin
	Driver.settle(lab,4)
	check(bridge.ui.origin==settled_origin and settled_origin.distance_to(anchored)<33. and bridge.ui.zoom>1. and bridge.ui.zoom<1.06,
			"the optical push stops once the menu seats")
	check(not bridge.boot.visible,"release the self-test after the optical handoff")
	check(panel.menu().size()==6 and panel.chosen==0 and panel.menu()[0][2]=="solo" and panel.menu()[1][2]=="multi","both deployments are on the first menu")
	check(panel.INDEX_CODES.m0==Game.L.Lex.EN.messages.game_name,"the first exercise carries its localized English name")
	check(bridge.stage.material.get_shader_parameter("polarize")==1.,"a single star chart owns the field")
	if gpu:
		await orbit_controls()
		check(not panel.sfx.pool.is_empty() and panel.sfx.pool[0].bus==&"Effects","console buttons share one effects bus with gameplay")
		var cursor := panel.sfx.cursor
		await pointer("solo",true)
		check(panel.page=="home" and panel.armed.is_empty(),"release outside cancels the physical key")
		await pointer("solo")
		check(panel.page=="solo" and panel.chosen==0,"one click causes exactly one page change")
		check(panel.sfx.cursor!=cursor and panel.sfx.recent.has("down") and panel.sfx.recent.has("seat"),"physical key press and landing have feedback")
		back()
	key(KEY_ESCAPE)
	Driver.settle(lab,15)
	check(bridge.cold and bridge.stage.visible and not bridge.panel.visible,"look up without power cycling")
	check(bridge.sky_index==first and bridge.ui.hint_alpha()>0.,"look up restores the prompt and the same sky")
	var before_pause := bridge.sky_time
	lab.preferences.steady = true
	Driver.settle(lab,2)
	check(bridge.sky_time==before_pause and bridge.ui.origin==anchored,"stopping motion holds this frame instead of rewinding")
	var origin: Vector2 = bridge.ui.origin
	var still: float = bridge.stage.material.get_shader_parameter("time_s")
	Driver.settle(lab,8)
	check(bridge.ui.origin==origin and still==bridge.stage.material.get_shader_parameter("time_s"),"reduce motion freezes sky and globe")
	key(KEY_ENTER)
	bridge.advance(.09)
	check(not glass.get_shader_parameter("sweeping") and bridge.panel.scale==Vector2.ONE and bridge.ui.zoom==1.,"reduce motion omits scan and zoom")
	Driver.settle(lab,2)
	back()
	check(bridge.cold and not glass.get_shader_parameter("sweeping"),"reduce motion also omits the reverse wave")
	lab.preferences.steady = false
	bridge.advance(.05)
	check(is_equal_approx(bridge.sky_time,before_pause+.05),"resuming motion skips the paused duration")
	key(KEY_K)
	Driver.settle(lab,16)
	check(not bridge.cold and panel.visible and panel.page=="home","return to instruments")
	bridge.present(true)
	key(KEY_SPACE)
	check(bridge.cold and bridge.elapsed<.1,"tap cannot skip boot")
	var hold := InputEventKey.new()
	hold.keycode = KEY_SPACE
	hold.pressed = true
	lab._input(hold)
	Driver.settle(lab,8)
	check(bridge.elapsed>2. and not bridge.prompt.awaiting,"holding space ramps up playback")
	hold.pressed = false
	lab._input(hold)
	var start := bridge.elapsed
	Driver.settle(lab,4)
	check(absf(bridge.elapsed-start-.4)<.001,"release restores normal speed")
	hold.pressed = true
	lab._input(hold)
	Driver.settle(lab,20)
	hold.echo = true
	lab._input(hold)
	key(KEY_2)
	check(bridge.prompt.awaiting and bridge.prompt.answer<0,"holding through POST consumes repeats and cannot choose")
	hold.pressed = false
	hold.echo = false
	lab._input(hold)
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(bridge.prompt.answer==0 and bridge.silent,"navigate and confirm a fresh choice")
	Driver.wake(lab)
	check(not bridge.cold and panel.phase>0.98,"complete the handoff")
	bridge.present(true,true)
	Driver.settle(lab,5)
	check(bridge.prompt.awaiting and bridge.cold,"reduced startup still asks")
	var press := InputEventMouseButton.new()
	press.position = bridge.position+bridge.prompt.row(1).get_center()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	lab._input(press)
	press.position = Vector2.ZERO
	press.pressed = false
	lab._input(press)
	check(bridge.prompt.awaiting,"release outside cancels the answer")
	press.position = bridge.position+bridge.prompt.row(1).get_center()
	press.pressed = true
	lab._input(press)
	press.canceled = true
	lab._input(press)
	check(bridge.prompt.awaiting and bridge.prompt.pressed<0,"a canceled mouse press cannot answer the startup prompt")
	check(not lab.block_click,"cancellation also releases the consumed fire button")
	press.canceled = false
	press.position = bridge.position+bridge.prompt.row(1).get_center()
	press.pressed = true
	lab._input(press)
	press.pressed = false
	lab._input(press)
	Driver.settle(lab)
	check(bridge.prompt.answer==1 and not bridge.cold and panel.visible,"fresh mouse choice can finish a quick start")
	flow.title()
	check(not bridge.cold and not bridge.prompt.awaiting,"returning to the bridge does not ask again")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	for button: InputEvent in [pad,press]:
		bridge.present(true)
		button.pressed = true
		lab._input(button)
		Driver.settle(lab,22)
		check(bridge.prompt.awaiting and bridge.elapsed==bridge.Prompt.PAUSE,"hardware hold stops at question")
		button.pressed = false
		lab._input(button)
		check(bridge.prompt.answer<0 and bridge.prompt.awaiting,"release of fast forward cannot select")
	press.pressed = true
	lab._input(press)
	bridge.prompt.release()
	check(bridge.prompt.cursor<0 and bridge.prompt.pressed<0,"focus loss clears a pending pointer choice")
	press.position = Vector2.ZERO
	press.pressed = false
	lab._input(press)
	check(bridge.prompt.awaiting,"losing focus cancels a click")
	key(KEY_UP)
	pad.pressed = true
	lab._input(pad)
	check(bridge.prompt.answer==1,"a fresh gamepad press confirms the highlighted option")
	Driver.wake(lab)
	pad.pressed = false
	lab._input(pad)
	panel.choose(0)
	for button: JoyButton in [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_A,JOY_BUTTON_B]:
		button_press(button)
		match button:
			JOY_BUTTON_DPAD_DOWN: check(panel.chosen==1,"one gamepad detent per press after startup")
			JOY_BUTTON_A: check(panel.page=="multi","gamepad opens the highlighted crew chart")
			JOY_BUTTON_B: check(panel.page=="home" and panel.chosen==1,"gamepad returns to the previous row")
	check(not lab.preferences.use_ash and not flow.assistant.ash,"a new pilot has Ann")
	check(Driver.choose(lab,"settings"),"settings opens from the bridge")
	panel.digit = panel.Settings.CAPTIONS
	button_press(JOY_BUTTON_DPAD_DOWN)
	check(panel.digit==panel.Settings.ASSISTANT,"the last A/V row controls the assistant")
	button_press(JOY_BUTTON_DPAD_RIGHT)
	check(panel.draft.use_ash and not lab.preferences.use_ash and not flow.assistant.ash,"selecting Ash only edits the draft")
	button_press(JOY_BUTTON_B)
	check(not flow.assistant.ash and not lab.preferences.use_ash,"cancel keeps Ann")
	Driver.choose(lab,"settings")
	if gpu: await pointer("opt"+str(panel.Settings.ASSISTANT))
	else: panel.act("opt"+str(panel.Settings.ASSISTANT))
	check(panel.draft.use_ash and panel.capture.action<0,"choose Ash without rebinding controls")
	key(KEY_LEFT)
	check(not panel.draft.use_ash,"left toggles the assistant")
	key(KEY_ENTER)
	if gpu: await pointer("apply")
	else:
		panel.act("apply")
		Driver.settle(lab)
	check(flow.assistant.ash and flow.assistant.warm and lab.preferences.use_ash,"applying changes only the speaker")
	bridge.present(true,true)
	Driver.settle(lab)
	key(KEY_3)
	key(KEY_4)
	check(bridge.prompt.awaiting and lab.preferences.use_ash,"old voice shortcuts cannot change the speaker")
	button_press(JOY_BUTTON_DPAD_UP)
	button_press(JOY_BUTTON_A)
	check(bridge.prompt.answer==1 and flow.assistant.ash and flow.assistant.warm,"gamepad selects personal Ash")
	bridge.present(true,true)
	Driver.settle(lab)
	for i in 4:
		key(KEY_TAB)
		check(bridge.prompt.cursor==i%2,"keyboard traverses two personalities")
	press.position = bridge.position+bridge.prompt.row(0).get_center()
	press.pressed = true
	lab._input(press)
	press.position = bridge.position+bridge.prompt.row(1).get_center()
	press.pressed = false
	lab._input(press)
	check(bridge.prompt.awaiting,"dragging between personalities cannot confirm either")
	press.position = bridge.position+bridge.prompt.row(0).get_center()
	press.pressed = true
	lab._input(press)
	press.pressed = false
	lab._input(press)
	check(bridge.prompt.answer==0 and flow.assistant.ash and not flow.assistant.warm,"mouse selects system Ash")
	flow.title()
	Driver.choose(lab,"settings")
	panel.act("opt"+str(panel.Settings.ASSISTANT))
	panel.act("apply")
	Driver.settle(lab)
	check(not flow.assistant.ash and not flow.assistant.warm,"switch back to Ann without changing personality")
	flow.title()

func verify_copy(body: String) -> void:
	var p := flow.bridge.panel
	var text := p.localize(body)
	var rows := p.brief_lines(text)
	check(rows.size()<=6 and p.brief_size>=22 and "".join(rows).replace(" ","")==text.replace(" ",""),"the full brief fits above sector advice")
	for line in rows:
		check(p.F.get_string_size(line,0,-1,p.brief_size).x<=p.BRIEF_WIDTH+1.,"no clipping in "+line)

func chart_motion() -> void:
	var b := flow.bridge
	var p := b.panel
	var horizon:=b.ui.origin
	key(KEY_F1)
	Driver.settle(lab,2)
	await frame()
	check(p.guides_open and p.page=="home","both procedures open as one local menu")
	if gpu:check(p.point(p.contact(0))=="dismiss","opened procedures suppress underlying hit areas")
	key(KEY_DOWN)
	check(p.guide_index==1 and p.chosen==0,"procedures own arrow navigation")
	back()
	check(not p.guides_open and p.page=="home","back closes the overlay first")
	Driver.path(lab,["solo"])
	Driver.settle(lab,3)
	var start:=p.world_frame()
	check(p.contact(2).x<minf(p.contact(0).x,p.contact(4).x)-100.,"five stops follow an inclined orbit")
	key(KEY_DOWN)
	b.advance(.073)
	var partial:=p.world_frame()
	check(start.distance_to(partial)>15. and partial.distance_to(p.VISTAS[1])>15.,"the planet retains depth between exercises")
	key(KEY_DOWN)
	b.advance(.001)
	check(partial.distance_to(p.world_frame())<2.,"a second input continues from the in-between view")
	for i in 5:
		p.choose(i)
		for sample in 15:b.advance(1./60.)
		await frame()
		check(p.chart_mode==i and p.brief_entry()==p.BRIEFS[i] and p.brief_clock>.99,"a single current exercise is visible "+str(i))
		check(b.ui.origin==horizon and b.glass.visible and p.orrery.visible,"a continuous window behind the briefing "+str(i))
		check(p.brief_entry()[0]==p.menu()[i][0],"briefing title and mode name match "+str(i))
		verify_copy(p.brief_entry()[1])
		check(p.contact(i).distance_to(p.orrery.at(p.angle_at("solo",i)))<13.,"control and orbital track share a mount")
		if gpu: check(p.point(p.nav_box(i,5).get_center())=="m"+str(i),"live mode target "+str(i))
	for idx:int in [3,1,4,3,0,3,1]:
		p.choose(idx)
		b.advance(1./60.)
		await frame()
		check(p.chart_mode==idx and p.brief_entry()==p.BRIEFS[idx],"no stale briefing after interruption %d"%idx)
		if gpu:check(not p.fleet.visible and not p.projection.visible,"no target remains after a route interruption")
		b.advance(.070)
		if gpu:
			await frame()
			var record_area:=false
			for hit:Array in p.buttons:
				if hit[1]=="records":record_area=hit[0].position.y<160.
			check(record_area==(idx!=4),"records have a fixed header position and training cannot activate them")
	if gpu:
		# Confirm the new route while the previous curve is still moving.
		var seen := lab.preferences.tutorial_seen
		lab.preferences.tutorial_seen = true
		var button := b.position+p.nav_box(1,5).get_center()
		mouse_at(button,true)
		b.advance(.031)
		await frame()
		mouse_at(button,false)
		Driver.settle(lab)
		check(p.page=="mission" and p.mode==Mode.SURVIVAL and flow.session.requested==Mode.SURVIVAL,
				"clicking during a reversal commits the highlighted expedition")
		back()
		await frame()
		check(p.page=="solo" and p.chosen==1 and p.chart_mode==Mode.SURVIVAL and p.brief_entry()==p.BRIEFS[1],
				"leaving difficulty restores the interrupted chart")
		lab.preferences.tutorial_seen = seen
	Driver.settle(lab,3)
	var distant:=p.world_frame()
	key(KEY_ESCAPE)
	b.advance(.087)
	check(p.phase<.025 and p.world_frame().is_equal_approx(distant),"return clears the old inscriptions before the camera pans")
	Driver.settle(lab,5)
	check(p.page=="home" and p.chosen==0,"direct return from the selected chart")
	Driver.choose(lab,"solo")
	p.choose(Mode.AUTO)
	Driver.settle(lab)
	Driver.confirm(lab)
	await frame()
	check(p.page=="mission" and p.preflight>.99 and p.chart_mode==Mode.AUTO and p.brief_entry()==p.BRIEFS[Mode.AUTO],
			"preflight inherits the selected autopilot briefing")
	var midpoint:=p.difficulty_stop(1)
	check(p.difficulty_stop(0).y<midpoint.y and midpoint.y<p.difficulty_stop(2).y and
			midpoint.x<minf(p.difficulty_stop(0).x,p.difficulty_stop(2).x),"ordered stops follow the selector arc")
	check(p.orrery.discharge_path()[0]==midpoint,"the highlighted sector owns the departure path")
	if gpu:
		for hit:Array in p.buttons: check(hit[1]!="engage","no extra launch button")
		var cursor := InputEventMouseMotion.new()
		cursor.position=b.position+p.difficulty_stop(0)
		lab._input(cursor)
		check(p.category==0 and flow.session.selection==0 and not lab.campaign,"hover previews the real sector without departure")
		var grab := b.position+p.difficulty_stop(0)-Vector2(0.,41.)
		mouse_at(grab,true)
		var finish := b.position+p.difficulty_stop(2)
		drag_to(finish)
		mouse_at(finish,false)
		check(p.category==2 and flow.session.selection==2 and not lab.campaign,"rail drag selects without launching")
	back()
	Driver.settle(lab,2)
	check(p.page=="solo" and p.chosen==Mode.AUTO and p.preflight<.001,"reversing restores the selected orbit")
	flow.title()

func training_pad() -> void:
	var desk := flow.desk
	Driver.path(lab,["solo"])
	for i in 4: button_press(JOY_BUTTON_DPAD_DOWN)
	button_press(JOY_BUTTON_A)
	check(desk.visible and not flow.bridge.visible,"gamepad opens training from the solo menu")
	var initial := desk.focus
	button_press(JOY_BUTTON_DPAD_DOWN)
	check(desk.focus==initial+1,"one D-pad press moves one loadout row")
	button_press(JOY_BUTTON_Y)
	var before := desk.targets.choice
	button_press(JOY_BUTTON_DPAD_DOWN)
	check(desk.targets.selecting and desk.targets.choice!=before and desk.focus==initial+1,
			"the drill selector owns gamepad input on its tab")
	button_press(JOY_BUTTON_B)
	check(desk.visible and not desk.targets.selecting,"back closes only the drill selector")
	button_press(JOY_BUTTON_B)
	check(not desk.visible and flow.bridge.visible,"gamepad returns to the cockpit from training")
	Driver.solo(lab,4)
	button_press(JOY_BUTTON_A)
	check(lab.training and not desk.visible and not lab.halted,"confirm runs the selected drill")
	if gpu:
		Driver.interrupt(lab)
		lab._physics_process(1./60.)
		check(flow.gate.dispersion.visible and not lab.halted and lab.tick==0,"the training release owns input and the flight clock")
	Driver.passage(lab)
	button_press(JOY_BUTTON_B)
	button_press(JOY_BUTTON_Y)
	button_press(JOY_BUTTON_A)
	check(lab.halted and flow.settings.visible,"pause options are accessible from the same controller")
	button_press(JOY_BUTTON_B)
	check(not flow.settings.visible and lab.halted,"closing settings does not also resume")
	button_press(JOY_BUTTON_B)
	check(not lab.halted,"a fresh back press resumes practice")
	flow.title()

func modified_key(code: Key,modifier: String) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	for down: bool in [true,false]:
		event.set(modifier,down)
		event.pressed = down
		lab._input(event)

func mouse_at(point: Vector2,down: bool,index := MOUSE_BUTTON_LEFT,ctrl := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = index
	event.ctrl_pressed = ctrl
	event.pressed = down
	lab._input(event)

func drag_to(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = point
	lab._input(event)

func shift_key(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SHIFT
	event.physical_keycode = KEY_SHIFT
	event.shift_pressed = down
	event.pressed = down
	lab._input(event)

func binding_shortcuts() -> void:
	for code: Key in [KEY_CTRL,KEY_ALT,KEY_META]: key(code)
	for modifier: String in ["ctrl_pressed","alt_pressed","meta_pressed","shift_pressed","echo"]:
		modified_key(KEY_K,modifier)
	# A physical Shift press precedes the key carrying the modifier.
	shift_key(true)
	modified_key(KEY_TAB,"shift_pressed")
	shift_key(false)
	mouse_at(Vector2.ZERO,true,MOUSE_BUTTON_MIDDLE,true)
	mouse_at(Vector2.ZERO,false,MOUSE_BUTTON_MIDDLE)

func settings_gestures() -> void:
	var p := flow.bridge.panel
	Driver.choose(lab,"settings")
	var language := Rect2(1440,240,270,48)
	p.area(language,"opt0")
	var press := InputEventMouseButton.new()
	press.position = flow.bridge.position+p.position+language.get_center()*p.scale
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	lab._input(press)
	check(p.armed=="opt0","language toggle waits for confirmation")
	press.canceled = true
	lab._input(press)
	check(p.armed.is_empty() and p.draft.english==lab.preferences.english,"a canceled toggle leaves the original language selected")
	# Headless does not draw the hit areas. Register one as the last frame would.
	var track := Rect2(1440,700,270,48)
	p.area(track,"opt8")
	var point := flow.bridge.position+p.position+track.get_center()*p.scale
	mouse_at(point,true)
	var voice: int = p.draft.levels[3]
	check(p.pressed_volume==p.Settings.VOICE and voice!=lab.preferences.levels[3],"voice drag previews a new level")
	key(KEY_UP)
	drag_to(point+Vector2(70,0))
	check(p.digit==p.Settings.EFFECTS and p.draft.levels[3]==voice,"row navigation ends the previous slider gesture")
	mouse_at(point,false)
	# If an earlier release never arrives, a fresh press owns the pointer.
	mouse_at(point,true)
	mouse_at(press.position,true)
	drag_to(point+Vector2(70,0))
	check(p.armed=="opt0" and p.pressed_volume<0 and p.draft.levels[3]==voice,"a fresh press cannot keep dragging the last slider")
	mouse_at(point,false)
	mouse_at(point,true)
	key(KEY_TAB)
	drag_to(point+Vector2(70,0))
	check(p.rail_tab==1 and p.digit==p.Settings.BIND and p.draft.levels[3]==voice,"Tab cancels an active drag before the next motion")
	mouse_at(point,false)
	check(p.point(track.get_center())!="opt8","old sliders cannot be pressed again before redraw")
	back()

	Driver.choose(lab,"settings")
	key(KEY_TAB)
	p.area(track,"opt"+str(p.Settings.BIND))
	mouse_at(point,true)
	key(KEY_ENTER)
	mouse_at(point,false)
	check(p.capture.action==0 and p.armed.is_empty() and p.warning.is_empty(),"entering capture drops the previous press and ignores its release")
	key(KEY_M)
	root.mouse_exited.emit()
	check(p.capture.action==0 and not p.warning.is_empty(),"leaving the window with the pointer keeps keyboard focus")
	root.focus_exited.emit()
	root.focus_entered.emit()
	check(p.capture.action<0 and p.warning.is_empty(),"focus loss cancels capture and its warning")
	key(KEY_K)
	check(p.draft.keys==lab.preferences.keys,"the first key after focus returns is not rebound")
	back()

	Driver.choose(lab,"settings")
	key(KEY_TAB)
	key(KEY_DOWN)
	key(KEY_ENTER)
	key(KEY_K)
	check(p.draft.keys[1]==KEY_K,"free Shift before recording a combination")
	key(KEY_UP)
	key(KEY_ENTER)
	var before := p.draft.keys.duplicate()
	binding_shortcuts()
	check(p.capture.action==0 and p.draft.keys==before and p.warning.is_empty(),"modified presses, echoes and releases leave capture listening")
	mouse_at(point,true,MOUSE_BUTTON_MIDDLE)
	mouse_at(point,false,MOUSE_BUTTON_MIDDLE)
	check(p.capture.action<0 and p.draft.keys[0]==-MOUSE_BUTTON_MIDDLE,"the next plain mouse click binds once")
	key(KEY_ENTER)
	shift_key(true)
	root.focus_exited.emit()
	root.focus_entered.emit()
	key(KEY_ENTER)
	shift_key(false)
	check(p.capture.action==0 and p.draft.keys[0]==-MOUSE_BUTTON_MIDDLE,"a new capture ignores an old Shift release")
	key(KEY_ESCAPE)
	back()

func in_flight_bindings() -> void:
	var sheet := flow.settings
	sheet.open()
	var point := sheet.origin+sheet.knob(sheet.VOICE).get_center()
	mouse_at(point,true)
	var voice: int = sheet.edit.levels[3]
	key(KEY_TAB)
	drag_to(sheet.origin+sheet.rect(sheet.CAPTIONS).get_center())
	check(sheet.focus==sheet.CAPTIONS and sheet.edit.levels[3]==voice,"in-flight Tab ends the voice drag")
	key(KEY_TAB)
	check(sheet.focus==sheet.ASSISTANT,"assistant comes after subtitles")
	button_press(JOY_BUTTON_A)
	check(sheet.edit.use_ash and not lab.preferences.use_ash,"gamepad can change the assistant draft")
	key(KEY_TAB)
	key(KEY_ENTER)
	check(sheet.capture.action==0 and sheet.dragging<0,"in-flight binding takes over from a volume drag")
	mouse_at(point,false)
	binding_shortcuts()
	button_press(JOY_BUTTON_A)
	check(sheet.capture.action==0 and sheet.edit.keys==lab.preferences.keys and sheet.error.is_empty(),"both editors reject the same shortcuts")
	button_press(JOY_BUTTON_B)
	check(sheet.capture.action<0 and sheet.visible,"gamepad back cancels the binding without closing settings")
	key(KEY_TAB)
	key(KEY_ENTER)
	shift_key(true)
	check(sheet.capture.action==1,"Shift is not committed until its release")
	shift_key(false)
	check(sheet.capture.action<0 and sheet.edit.keys[1]==KEY_SHIFT,"Shift alone is a valid dash binding")
	modified_key(KEY_TAB,"shift_pressed")
	check(sheet.focus==sheet.BIND,"Shift+Tab still navigates outside capture")
	key(KEY_ESCAPE)

func settings() -> void:
	var p := flow.bridge.panel
	check(Driver.choose(lab,"settings"),"open console settings")
	var fullscreen := p.draft.fullscreen
	p.draft.fullscreen = true
	p.digit = 1
	var resolution := p.draft.resolution
	p.act("opt2",true)
	check(p.digit==1 and p.draft.resolution==resolution,"a native resolution is read-only")
	p.digit = 1
	key(KEY_DOWN)
	check(p.digit==3,"fullscreen navigation skips the resolution display")
	key(KEY_UP)
	check(p.digit==1,"reverse navigation also skips native resolution")
	p.draft.fullscreen = fullscreen
	if not OS.has_feature("web") and p.Pref.max_index(p.Pref.usable(p.get_window()).size)>=2:
		p.draft.fullscreen = false
		p.digit = 2
		for x: float in [50.0,1850.0]:
			p.hovered = Vector2(x,100)
			p.draft.resolution = 1
			key(KEY_ENTER)
			check(p.draft.resolution==2,"keyboard resolution changes ignore a stationary mouse")
		p.hovered = Vector2(1500,100)
		p.draft.resolution = 1
		p.act("opt2",true)
		check(p.draft.resolution==0,"a click on the left half still lowers the resolution")
	var levels := lab.preferences.levels.duplicate()
	p.act("opt0")
	check(p.display_values()[0]=="English" and not Game.L.english and p.localize(Game.L.Msg.settings_defaults)=="Defaults","preview language for the entire console")
	p.act("opt8")
	key(KEY_LEFT)
	p.act("opt9")
	check(p.draft.captions_off and p.draft.levels[3]==levels[3]-5 and not lab.preferences.captions_off,"voice level and caption switches remain independent")
	back()
	check(not lab.preferences.captions_off and lab.preferences.levels==levels,"cancel restores the previous voice mix")
	Driver.choose(lab,"settings")
	var music := lab.audio.music_enabled
	key(KEY_ENTER)
	check(p.draft.muted and lab.audio.muted and not lab.preferences.muted,"preview the master mute")
	key(KEY_DOWN)
	key(KEY_ENTER)
	check(p.draft.music_off==music and lab.audio.music_enabled!=music,"music has a separate switch")
	key(KEY_UP)
	key(KEY_LEFT)
	check(p.draft.levels[0]==levels[0]-5 and lab.preferences.levels==levels,"isolated volume draft")
	key(KEY_TAB)
	key(KEY_ENTER)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	lab._input(pad)
	check(p.capture.action==0 and p.warning.is_empty() and p.draft.keys==lab.preferences.keys,
			"gamepad navigation does not create keyboard bindings")
	key(KEY_M)
	check(p.capture.action==0 and not p.warning.is_empty() and not lab.audio.muted,"duplicate binding cannot leak to global input")
	key(KEY_ESCAPE)
	check(p.capture.action<0 and p.page=="settings","cancel binding only")
	back()
	check(p.page=="home" and levels==lab.preferences.levels and lab.audio.music_enabled and not lab.audio.muted,"leaving discards the preview")
	Driver.choose(lab,"settings")
	key(KEY_TAB)
	key(KEY_ENTER)
	key(KEY_K)
	check(p.capture.action<0 and p.draft.keys[0]==KEY_K,"accept new thrust key")
	key(KEY_TAB)
	for i in 5: key(KEY_UP)
	key(KEY_ENTER)
	key(KEY_UP)
	check(p.pad_focus=="apply","keyboard reaches apply")
	Driver.confirm(lab)
	check(lab.preferences.keys[0]==KEY_K and lab.preferences.english and Game.L.english,"settings applied to live profile")
	check(not Driver.choose(lab,"log") and p.page=="home","no service log button")
	key(KEY_U)
	check(p.page=="home" and p.requested=="","retired shortcut cannot open a hidden page")
	for entry:Array in p.BRIEFS+p.FLEET_BRIEFS: verify_copy(entry[1])
	Driver.choose(lab,"settings")
	p.act("default")
	p.act("opt0")
	p.act("apply")
	Driver.settle(lab)
	check(not Game.L.english and lab.preferences.keys==p.Pref.DEFAULT,"language and default controls restored")

func first_flight() -> void:
	var b := flow.bridge
	if gpu:
		for id: String in ["solo","m0"]: await pointer(id)
	else: Driver.solo(lab)
	check(flow.session.prompt=="lesson" and not lab.campaign,"first-run safety prompt")
	Driver.choose(lab,"second")
	check(b.panel.page=="mission" and flow.session.prompt=="difficulty","choose the manual flight difficulty")
	if gpu: await pointer("level1")
	else: Driver.confirm(lab)
	if not lab.campaign:
		check(false,"preflight must create a run")
		return
	var run := lab.campaign
	check(flow.bans.visible and not flow.bans.selecting and run.wave==0 and run.bans.size()==7 and not run.strategy,"show this run's seven exclusions first")
	check(not b.visible and not b.shade.visible and not flow.dock.visible,"manifest covers the console")
	var bans := run.bans.duplicate()
	key(KEY_ENTER)
	check(flow.bans.selecting and not run.strategy and run.bans==bans,"show strategies for the same pool")
	key(KEY_DOWN) # The second strategy is below the first on the active track.
	key(KEY_ENTER)
	check(run.strategy==2 and run.wave==1 and flow.dock.visible and flow.dock.arrival.visible,"confirm enters first berth")
	flow.dock.arrival.finish()
	var plan := run.voyage
	await frame()
	flow.dock.execute("launch")
	check(not b.departing and not b.visible and not flow.wave_cue.visible,"no second bridge flyby or centre dial on leaving the first port")
	check(lab.current_plan==plan and lab.sector.voyage==plan and lab.tick==0,"flight and next wave use the committed plan")
	var gate := flow.gate
	var intro := lab.sector.intro
	var before := run.fleet_rng.state
	if gpu:
		check(gate.mode==gate.LAUNCH and gate.hull==lab.hull and gate.start.is_equal_approx(flow.dock.ship.position),"dock camera release starts at the projected ship")
		gate._process(.55)
		Driver.interrupt(lab)
		check(gate.departing() and is_equal_approx(gate.time,.55) and not lab.halted and not lab.tap,"port launch ignores all keys, pointer and controller buttons")
		lab._physics_process(1./60.)
		check(gate.departing() and gate.dispersion.visible and gate.flight.coat==1. and lab.tick==0 and lab.sector.intro==intro,"port glass disperses over the held flight clock")
		gate._process(1.64)
		lab._physics_process(1./60.)
		check(not gate.dispersion.visible and gate.flight.coat==0. and gate.flight.drive>.7 and lab.tick==0 and lab.sector.intro==intro,"fully physical under thrust before the first clock tick")
		gate._process(gate.flight.RETURN-gate.time-.065)
		check(gate.vessel.position.distance_to(lab.hull.get_global_transform_with_canvas().origin)<1.0,"handover matches the pilot")
		gate._process(.13)
	else:
		# VoyageGate.dissolve deliberately skips the frame copy when no
		# renderer exists. There is no held physics tick on this path.
		check(gate.mode==gate.IDLE and not gate.previous and not gate.departing() and not gate.flight.visible,
				"headless launch skips the camera and releases the first tick immediately")
	check(not gate.visible and lab.hull.modulate.a==1. and run.fleet_rng.state==before,"ship released without touching combat RNG")
	lab._physics_process(1./60)
	check(lab.tick==1 and lab.sector.intro==intro-1,"first live tick")
	flow.title()
	check(not b.cold and b.panel.page=="home","debrief skips POST")
	Driver.solo(lab)
	check(b.panel.page=="profile" and b.panel.menu()[0][2]=="resume","saved progress defaults to resume")
	Driver.choose(lab,"resume")
	check(lab.campaign and lab.campaign.strategy==2 and lab.campaign.bans==bans and not b.departing and lab.tick==0,"resume in battle avoids a second flyby or reroll")

func confirm_chain() -> void:
	# A returning pilot can retain an Expedition checkpoint but reset preferences.
	# "Replace progress" and the first tutorial then use the same instrument.
	var saved := flow.session.profile(Mode.SURVIVAL).progress.duplicate(true)
	var previous := flow.session.archive
	flow.session.archive = flow.session.Archive.new()
	lab.preferences.tutorial_seen = false
	var p := flow.bridge.panel
	Driver.solo(lab,Mode.SURVIVAL)
	check(p.page=="profile" and not saved.is_empty(),"route checkpoints are independent")
	Driver.choose(lab,"new")
	check(p.confirmation=="new" and p.chosen==0,"overwrite begins on keep")
	Driver.choose(lab,"second")
	check(p.page=="confirm" and p.confirmation=="lesson" and p.chosen==0,"tutorial replaces confirmation without inheriting destructive selection")
	back()
	check(p.page=="profile" and flow.session.profile(Mode.SURVIVAL).progress==saved,"leaving chained prompts keeps the original run")
	back()
	check(p.page=="solo" and p.chosen==Mode.SURVIVAL,"return to the selected route")
	p.choose(4)
	p.act("records")
	check(p.page=="solo" and not flow.records.visible,"training cannot open another mode's records")
	lab.preferences.tutorial_seen = true
	flow.session.archive = previous
	flow.title()

func procedure_routes() -> void:
	flow.title()
	var p:=flow.bridge.panel
	Driver.choose(lab,"multi")
	for i in 2:
		p.choose(i)
		Driver.settle(lab,3)
		check(p.multi and p.brief_entry()==p.FLEET_BRIEFS[i] and p.chart_mode==2*i,
				"fleet briefing follows the matching manual or automatic route")
	if gpu:
		await pointer("procedures")
		await pointer("book")
	else:
		key(KEY_F1)
		key(KEY_DOWN)
		key(KEY_ENTER)
	check(flow.book.visible and not flow.bridge.visible and not p.guides_open,"procedures open the port handbook")
	back()
	check(flow.bridge.visible and not flow.book.visible,"the handbook returns to the live terminal")
	Driver.choose(lab,"db")
	key(KEY_F1)
	key(KEY_ENTER)
	check(lab.demo and lab.lesson==1 and not flow.bridge.visible,"the same procedures menu launches flight instruction")
	flow.title()

func steady_trial() -> void:
	if not gpu: return
	flow.title()
	var panel := flow.bridge.panel
	lab.preferences.steady = true
	Driver.path(lab,["solo"])
	panel.choose(Mode.RUSH)
	Driver.settle(lab)
	for page: String in ["solo","mission"]:
		if page=="mission": Driver.confirm(lab)
		await frame()
		check(panel.page==page and not panel.fleet.visible and panel.brief_entry()==panel.BRIEFS[Mode.RUSH] and panel.brief_clock==1.,
				"steady mode always shows the trial briefing without a moving portrait in "+page)
	lab.preferences.steady = false
	flow.title()

func trial_emblems() -> void:
	const Grid := preload("res://src/ui/bridge/TrialFormation.gd")
	const P := Game.Run.P
	var stats := P.new()
	var fit := {"pieces":stats.pieces,"layers":stats.layers,"honor_mask":0}
	fit.layers[P.TIME] = 999
	var emblem := Grid.Emblem.new(fit)
	check(emblem.lead==-1 and emblem.total==0 and emblem.protocols.is_empty(),"no emblem for unactivated stacks")
	fit.pieces[P.AIM] = 2
	emblem = Grid.Emblem.new(fit)
	check(emblem.lead==P.AIM and emblem.total==0,"an active zero-stack protocol still has its own emblem")
	fit.pieces[P.HEAT] = 2
	fit.pieces[P.SEAT] = 1
	fit.pieces[P.SOLO] = 2
	fit.layers[P.HEAT] = 315
	fit.layers[P.SOLO] = 900
	fit.layers[P.AIM] = 83
	emblem = Grid.Emblem.new(fit)
	check(emblem.lead==P.AIM and emblem.total==83,"honor mask, Solo count and inactive stacks all follow the flight rules")
	fit.honor_mask = 1<<P.HEAT
	fit.pieces[P.REPAIR] = 2
	fit.pieces[P.COOL] = 2
	fit.layers[P.REPAIR] = 97
	fit.layers[P.COOL] = 28
	emblem = Grid.Emblem.new(fit)
	check(emblem.lead==P.HEAT and emblem.total==523 and emblem.protocols==[P.HEAT,P.REPAIR,P.AIM,P.COOL,P.SEAT],"badge uses the highest active stack and its caption adds up all active stacks")
	fit.layers[P.AIM] = 315
	emblem = Grid.Emblem.new(fit)
	check(emblem.lead==P.HEAT and emblem.total==755,"a tie uses stable protocol order without dropping either stack")
	fit.layers[P.AIM] = 486
	emblem = Grid.Emblem.new(fit)
	check(emblem.lead==P.AIM and emblem.total==926,"a secondary protocol can be the highest")
	check(Grid.CAPACITY==Grid.ROWS.size()-1,"every occupied slot count has a layout")
	var grid := Grid.new()
	var records := []
	for n in range(1,Grid.CAPACITY+1):
		records.append(fit)
		grid.arrange(records)
		check(grid.centers.size()==n and grid.emblems.size()==n,"show all %d fits with no empty sockets"%n)
		var clear := true
		for i in n:
			var cell := grid.centers[i]
			var bounds := Rect2(cell-Vector2.ONE*grid.radius,Vector2.ONE*grid.radius*2.)
			clear = clear and Rect2(540,178,840,634).encloses(bounds)
			for j in i:
				var distance := (cell-grid.centers[j]).abs()
				clear = clear and distance.x+distance.y>=2.*grid.radius-1.
		check(clear,"diamond contacts stay separate between the two readouts for %d fits"%n)

func trial_picker() -> void:
	const Build := preload("res://tests/fixtures/BuildFixture.gd")
	const Session := preload("res://src/app/CampaignSession.gd")
	flow.title()
	var original:=flow.session
	flow.session=Session.new()
	flow.session.flow=flow
	var p:=flow.bridge.panel
	Driver.solo(lab,Mode.RUSH)
	await frame()
	check(p.page=="mission" and p.trial_count()==0 and not lab.campaign,"the trial has no launch target without a clear")
	Driver.confirm(lab)
	check(not lab.campaign and flow.session.prompt=="build","empty trial refuses keyboard confirmation")
	back()
	var page_size:=p.Formation.CAPACITY
	var count:=page_size
	for i in count:
		var kind:=Mode.AUTO if i%2 else Mode.STANDARD
		var record:=Build.victory(i%6,kind)
		record.run_id="source-%d"%i
		record.date=Time.get_datetime_string_from_unix_time(1767033711-i*120,true)
		flow.session.profile(kind).records.push_front(record)
	var rejected:=Build.victory(5)
	rejected.build.slots[3].id=-19
	flow.session.archive.records.append(rejected)
	flow.session.profile(Mode.SURVIVAL).records.append(Build.victory(5))
	Driver.confirm(lab)
	await frame()
	check(p.page=="mission" and p.trial_count()==page_size and flow.session.trial_builds.size()==count,"combine both cleared routes and omit incompatible reports")
	for i in count:
		var fit:Dictionary=flow.session.trial_builds[i]
		check(fit.source=="source-%d"%i,"keep archive identity even when the icon and stack sum match")
	button_press(JOY_BUTTON_DPAD_DOWN)
	check(flow.session.selection==3,"pad moves into the staggered row below")
	button_press(JOY_BUTTON_DPAD_RIGHT)
	check(flow.session.selection==4,"pad right moves to the next emblem")
	var wheel:=InputEventMouseButton.new()
	wheel.pressed=true
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	lab._input(wheel)
	check(flow.session.selection==3 and not lab.campaign,"wheel previews without starting a trial")
	key(KEY_UP)
	check(flow.session.selection==0,"up returns to the closest contact in the preceding row")
	key(KEY_RIGHT)
	key(KEY_RIGHT)
	key(KEY_DOWN)
	key(KEY_UP)
	check(flow.session.selection==2,"a vertical round trip preserves the column on staggered rows")
	key(KEY_LEFT)
	key(KEY_LEFT)
	if gpu:
		await frame()
		for hit:Array in p.buttons:
			check(not str(hit[1]).begins_with("level") and hit[1]!="engage","trial only exposes saved fits")
		for i in page_size:
			check(p.point(p.trial_pin(i))=="fit"+str(i),"each emblem has its own contact")
		var from:=p.trial_pin(0)
		var to:=p.trial_pin(3)
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=flow.bridge.position+p.position+from*p.scale
		click.pressed=true
		lab._input(click)
		click.position=flow.bridge.position+p.position+from.lerp(to,.74)*p.scale
		click.pressed=false
		lab._input(click)
		check(not lab.campaign,"releasing inside the adjacent diamond cancels even within the original rectangular bounds")
	key(KEY_PAGEDOWN)
	check(flow.session.selection==count-1 and not lab.campaign,"the last visible record is the final storage slot")
	key(KEY_DOWN)
	check(flow.session.selection==0,"record navigation wraps after the final entry")
	key(KEY_UP)
	check(flow.session.selection==count-1,"record navigation wraps before the first entry")
	Driver.settle(lab)
	Driver.confirm(lab)
	check(p.trial_latched() and not lab.campaign,"first confirmation only aligns the craft")
	var echo:=InputEventKey.new()
	echo.pressed=true
	echo.echo=true
	echo.keycode=KEY_ENTER
	lab._input(echo)
	check(not lab.campaign and p.trial_latched(),"keyboard repeat cannot launch")
	button_press(JOY_BUTTON_DPAD_LEFT)
	check(not p.trial_latched(),"changing preview drops launch authorization")
	button_press(JOY_BUTTON_A)
	back()
	check(p.page=="mission" and not p.trial_latched(),"escape disarms before leaving the formation")
	button_press(JOY_BUTTON_A)
	p._focus_lost()
	check(not p.trial_latched(),"returning from another window cannot reuse a lock")
	if gpu:
		await pointer("fit7",true)
		check(not lab.campaign and not p.trial_latched(),"cancel a record click by releasing outside")
		await pointer("fit7")
		check(p.trial_latched() and not lab.campaign,"first click seats the emblem without sailing")
		await pointer("fit7")
	else:
		p.select_trial(7)
		button_press(JOY_BUTTON_A)
		button_press(JOY_BUTTON_A)
	check(flow.contracts.visible and not lab.campaign,"selected record reaches contract selection")
	button_press(JOY_BUTTON_X)
	button_press(JOY_BUTTON_A)
	var run:=lab.campaign
	check(run and run.rush and run.rush.loadout.source=="source-7" and not lab.pilot,"confirmed autopilot fit flies under hand control")
	check(flow.session.profile(Mode.RUSH).progress.is_empty(),"departure has no reusable checkpoint")
	flow.title()
	flow.session=original

func _clear_click(at: Vector2,drag_away := false) -> void:
	var btn := InputEventMouseButton.new()
	btn.position = at
	btn.button_index = MOUSE_BUTTON_LEFT
	btn.pressed = true
	lab._input(btn)
	if drag_away: btn.position = Vector2.ZERO
	btn.pressed = false
	lab._input(btn)

func _clear_wave(kind: int,id: String,level:=Game.Run.Voyage.HARD) -> void:
	const Build := preload("res://tests/fixtures/BuildFixture.gd")
	var winner := Build.loadout(0,2,3)
	winner.mode = kind
	winner.difficulty = level
	winner.voyage.difficulty = level
	winner.run_id = id
	winner.strategy = Game.Run.Strategy.CROSS
	lab.campaign = winner
	flow.launch(winner.voyage)
	Driver.passage(lab)
	var d := lab.sector
	d.intro = 0
	d.boss.phase = d.boss.thresholds.size()+1
	for u: Game.Sector.Unit in d.units.duplicate():
		if d._main(u) and u.hp>0: d.kill(u)
	lab.advance(Vector2.ZERO,Vector2.RIGHT,false,Vector2.ZERO)
	check(flow.voyage_complete() and lab.feedback.finish_delay>0,"wave fifteen has a victory cue")
	key(KEY_ENTER)
	check(not flow.clear_pending() and not flow.dock.visible,"the last hit cannot also select a build")
	flow.wave_cue._process(lab.feedback.finish_delay+.01)
	lab._process(lab.feedback.finish_delay+.01)
	flow._process(.01)
	Driver.passage(lab)

func trial_exchange() -> void:
	const Build := preload("res://tests/fixtures/BuildFixture.gd")
	const Session := preload("res://src/app/CampaignSession.gd")
	var original := flow.session
	flow.session = Session.new()
	flow.session.flow = flow
	var s := flow.session
	var p := flow.bridge.panel
	var panel := flow.clearance
	var music := lab.audio.music_enabled
	lab.audio.music_enabled = false
	var store := s.profile(Mode.RUSH)
	for i in p.Formation.CAPACITY:
		var row := Build.victory(i%6)
		row.run_id = "old-"+str(i)
		s.archive.records.append(row)
	s.collect_trial_builds()
	var expected := store.trial_slots.duplicate()
	for kind: int in [Mode.STANDARD,Mode.AUTO]:
		for level: int in [Game.Run.Voyage.EASY,Game.Run.Voyage.NORMAL]:
			var profile := s.profile(kind)
			var count := profile.records.size()
			_clear_wave(kind,"lower-%d-%d"%[kind,level],level)
			check(not panel.visible and s.incoming_trial.is_empty() and store.trial_slots==expected,"lower difficulties never prompt for replacement")
			check(profile.records.size()==count and profile.progress.is_empty(),"lower victories close without writing records")
			flow._choose(0)
			check(flow.bridge.visible and not flow.dock.visible,"return to bridge without an extra port")
	_clear_wave(Mode.AUTO,"new-clear")
	await frame()
	check(s.incoming_trial.get("source")=="new-clear" and s.prompt=="" and s.profile(Mode.AUTO).progress.stop=="won","a full archive waits on the actual victory with the pending decision intact")
	check(panel.visible and not flow.bridge.visible and not flow.dock.visible,"the settlement owns its own screen before voyage actions")
	if not panel.visible: return
	var removed := expected[5]
	var center := panel.origin+panel.grid.centers[5]+panel.OFFSET
	_clear_click(center,true)
	check(panel.marked.is_empty(),"dragging away cannot mark a build")
	_clear_click(center)
	_clear_click(center)
	var move := InputEventMouseMotion.new()
	move.position = panel.origin+panel.grid.centers[1]+panel.OFFSET
	lab._input(move)
	check(panel.marked==removed and panel.selected==5 and store.trial_slots==expected,"double-clicks and pointer transit cannot delete or change the target")
	key(KEY_ESCAPE)
	check(panel.visible and panel.marked.is_empty() and s.trial_builds[5].source==removed,"undo the mark on the result")
	_clear_click(center)
	var commit := panel.origin+panel.REPLACE_RECT.get_center()
	_clear_click(commit,true)
	check(panel.visible and store.trial_slots==expected,"release outside to cancel a replacement")
	_clear_click(commit)
	for i in 4: flow._process(.1)
	expected[5] = "new-clear"
	check(not panel.visible and s.incoming_trial.is_empty() and flow.voyage_complete() and not lab.menu and not flow.bridge.visible,"after replacement the same victory resumes")
	check(store.trial_slots==expected and store.retired_trials.has(removed) and s.trial_builds.size()==19,"only the marked slot is replaced")
	key(KEY_ENTER)
	check(flow.bridge.visible and not flow.dock.visible and s.profile(Mode.AUTO).progress.is_empty(),"closing the victory releases the checkpoint")
	flow.title()
	_clear_wave(Mode.STANDARD,"other")
	check(panel.visible and s.incoming_trial.get("source")=="other","a new standard clear also offers the exchange immediately")
	key(KEY_RIGHT)
	button_press(JOY_BUTTON_A)
	check(panel.marked==expected[1],"gamepad marks the pilot's choice")
	key(KEY_ESCAPE)
	key(KEY_TAB)
	key(KEY_ENTER)
	check(not panel.visible and s.incoming_trial.is_empty() and store.trial_slots==expected and store.retired_trials.has("other"),"declining on the victory screen loses no previous build")
	flow._choose(1)
	Driver.settle(lab)
	check(p.page=="mission" and s.prompt=="build" and not p.trial_latched(),"the victory shortcut requires choosing a trial build")
	flow.title()
	check(not flow.clear_pending() and p.page=="home","no deferred management at the title")
	var extra := Build.victory(4)
	extra.run_id = "unassigned"
	s.archive.records.push_front(extra)
	Driver.solo(lab,Mode.RUSH)
	await frame()
	check(p.page=="mission" and s.prompt=="build" and not panel.visible and s.incoming_trial.is_empty() and not p.trial_latched() and s.trial_builds.size()==19,"an over-capacity history opens directly on the launch grid")
	p.select_trial(5)
	Driver.confirm(lab)
	check(p.trial_latched() and s.trial_lock=="new-clear" and not lab.campaign and store.trial_slots==expected,"the replaced slot arms the incoming build without a flight")
	Driver.confirm(lab)
	key(KEY_SPACE)
	key(KEY_ENTER)
	var actual := lab.campaign.rush.loadout
	var recorded: Dictionary = s.profile(Mode.AUTO).records[0].build
	check(actual.source=="new-clear" and actual.layers==recorded.layers and actual.slots==recorded.slots and actual.cargo==recorded.cargo,"the second click flies the exact victory build, without another save step")
	flow.title()
	lab.audio.music_enabled = music
	flow.session = original

func other_routes() -> void:
	const Build := preload("res://tests/fixtures/BuildFixture.gd")
	flow.session.archive.records.append(Build.victory())
	for mode: int in [Mode.SURVIVAL,Mode.RUSH]:
		flow.title()
		Driver.solo(lab,mode)
		if mode==Mode.RUSH:Driver.confirm(lab)
		if gpu and mode==Mode.RUSH: await pointer("fit0")
		else: Driver.confirm(lab)
		if mode==Mode.RUSH:
			key(KEY_SPACE)
			Driver.confirm(lab)
		check(flow.bridge.departing and lab.campaign and lab.campaign.mode==mode,"first challenge departs directly without fabricating a market")
		var bridge:=flow.bridge
		var gate:=flow.gate
		if gpu:
			check(gate.mode==gate.RELEASE and gate.dispersion.visible and gate.previous==gate.dispersion.texture,"each challenge disperses its last actual page")
			gate._process(.38)
		var age:=bridge.age
		Driver.interrupt(lab)
		lab._physics_process(1./60.)
		check(bridge.departing and bridge.age==age and not lab.halted and lab.tick==0 and lab.pending==Vector2.ZERO,"no input advances departure or queues combat")
		check(not bridge.glass.visible and not bridge.panel.visible and bridge.flight.visible,"clear horizon behind the outgoing page")
		Driver.settle(lab,15)
		if gpu: gate._process(1.12)
		Driver.interrupt(lab)
		check(bridge.departing and not gate.dispersion.visible,"the flyby continues after dispersion")
		lab._lost_focus()
		check(bridge.departing and lab.halted and not flow.builds.visible and lab.tick==0,"focus loss pauses combat without seeking or covering the flyby")
		Driver.passage(lab)
		check(not bridge.departing and lab.halted and flow.builds.visible and lab.tick==0,"the clock hands off to a paused battle")
		if mode==Mode.RUSH: flow.session.finish(lab.campaign,lab.duel,lab.ship)
	flow.title()
	confirm_chain()
	Driver.solo(lab,Mode.RUSH)
	var saved := flow.session.profile(Mode.RUSH).progress
	check(flow.bridge.panel.page=="profile" and saved.stop=="interval" and not saved.has("wave"),
		"trial profile uses a boss circuit without a campaign wave")
	await frame()
	Driver.choose(lab,"new")
	check(flow.bridge.panel.page=="confirm" and flow.bridge.panel.confirmation=="new",
		"the trial overwrite prompt uses the same saved circuit")
	await frame()
	Driver.choose(lab,"second")
	Driver.confirm(lab)
	Driver.confirm(lab)
	check(flow.contracts.visible and not saved.is_empty(),"a replacement is not spent while selecting")
	key(KEY_SPACE)
	key(KEY_ENTER)
	check(flow.bridge.departing,"restarting a trial enters the first flyby")
	flow.title()
	check(not flow.bridge.departing and not flow.bridge.panel.locked and not flow.wave_cue.visible,"discarded departure releases the pilot without announcing a wave")
	lab.set_steady(true)
	lab.preferences.steady = true
	Driver.solo(lab,Mode.AUTO)
	Driver.confirm(lab)
	key(KEY_ENTER)
	key(KEY_ENTER)
	check(flow.dock.visible and not flow.dock.arrival.visible,"reduced motion still passes through the real opening and dock")
	flow.dock.execute("launch")
	check(lab.pilot and not flow.bridge.departing and not flow.wave_cue.visible
		and not flow.gate.surface.visible and not flow.gate.vessel.visible and lab.instruments.modulate.a==1.,
		"reduced motion hands directly to the flight HUD without a second flyby or crest")
	flow.title()
	flow.bridge.panel.act("quit")
	flow.bridge.advance(.19)
	key(KEY_ENTER)
	check(flow.bridge.closing and flow.bridge.blackout.visible and not lab.exiting and flow.bridge.panel.page=="home","shutdown shutter excludes input")
	flow.bridge.cancel_shutdown()
	check(not flow.bridge.closing and not flow.bridge.panel.locked,"failed save may cancel disconnect")

func play() -> void:
	root.add_child(lab)
	flow = lab.flow
	lab.set_process(false)
	lab.set_physics_process(false)
	flow.set_process(false)
	check(lab.preferences.file.is_empty(),"isolated profile")
	for ch in "星轨协议借时者局前策略限池休整港插件筛选返航":
		check(Type.BOLD.has_char(ch.unicode_at(0)) and Type.MEDIUM.has_char(ch.unicode_at(0)),"console glyph "+ch)
	for ch in "单舰行动编队协同舰载档案星轨协议深空远征自律航程王牌试炼战术演训场通关构筑航程完成":
		check(Type.DECK.has_char(ch.unicode_at(0)),"display face covers "+ch)
	var figures := Type.caption(0,true)
	var w := figures.get_string_size("0",0,-1,36).x
	for ch in "123456789":
		check(figures.get_string_size(ch,0,-1,36).x==w,"fixed-width navigation numerals "+ch)
	star_fields()
	await boot()
	await chart_motion()
	training_pad()
	settings_gestures()
	in_flight_bindings()
	settings()
	await first_flight()
	await procedure_routes()
	await steady_trial()
	trial_emblems()
	await trial_picker()
	await trial_exchange()
	await other_routes()
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	finish_suite()
