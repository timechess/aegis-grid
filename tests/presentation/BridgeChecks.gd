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
	# A 100 ms step skips the first two frames of the tilt at 60 Hz.
	for i in range(1,4):
		bridge.advance(1./60.)
		await frame()
		check(bridge.glass.visible==bridge.panel.visible,"console shell and instruments enter together on frame %d"%i)
		if bridge.glass.visible:
			var offset: Vector2 = bridge.glass.material.get_shader_parameter("deck_offset")
			check(offset.y>bridge.size.y,"console starts below the window on frame %d"%i)
	Driver.settle(lab,20)
	var panel := bridge.panel
	check(panel.page=="home" and panel.phase>0.98 and panel.visible,"instrument settles at the five route keys")
	check(not bridge.boot.visible,"release the self-test after the optical handoff")
	check(panel.menu().size()==5 and panel.chosen==0,"home selection")
	if gpu:
		check(not panel.sfx.pool.is_empty() and panel.sfx.pool[0].bus==&"Effects","console buttons share one effects bus with gameplay")
		var cursor := panel.sfx.cursor
		await pointer("launch",true)
		check(panel.page=="home" and panel.armed.is_empty(),"release outside cancels the physical key")
		await pointer("launch")
		check(panel.page=="launch" and panel.chosen==0,"one click causes exactly one page change")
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
			JOY_BUTTON_A: check(panel.page=="db","gamepad opens the highlighted database")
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

func training_pad() -> void:
	var desk := flow.desk
	Driver.path(lab,["launch","solo"])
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
	Driver.choose(lab,"log")
	const Notes := preload("res://src/ui/ReleaseNotes.gd")
	for entry: Array in Notes.RELEASES:
		for english: bool in [false,true]:
			var title:=Game.L.translate(entry[1],english)
			check(Type.display().get_string_size(title,0,-1,40).x<=Notes.WIDTH,"log title fits "+title)
			var sections:=Game.L.translate(entry[2],english).split("\n\n",false)
			check(sections.size() in [2,3],"log sections "+title)
			for section in sections:
				var lines:=section.split("\n",false)
				check(lines.size()==2,"log headline and sentence "+section)
				for j in lines.size():
					var width:=Type.body().get_string_size(lines[j],0,-1,28 if j==0 else 24).x
					check(width<=Notes.WIDTH,"log line fits "+lines[j])
	for i in p.RELEASES.size():
		check(p.item==i,"revision "+str(i))
		key(KEY_DOWN)
	check(p.item==0,"service log wraps")
	back()
	Driver.choose(lab,"settings")
	p.act("default")
	p.act("opt0")
	p.act("apply")
	Driver.settle(lab)
	check(not Game.L.english and lab.preferences.keys==p.Pref.DEFAULT,"language and default controls restored")

func first_flight() -> void:
	var b := flow.bridge
	if gpu:
		for id: String in ["launch","solo","m0"]: await pointer(id)
	else: Driver.solo(lab)
	check(flow.session.prompt=="lesson" and not lab.campaign,"first-run safety prompt")
	Driver.choose(lab,"second")
	check(b.panel.page=="mission" and flow.session.prompt=="difficulty","choose the manual flight difficulty")
	if gpu: await pointer("engage")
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
	key(KEY_RIGHT)
	key(KEY_ENTER)
	check(run.strategy==2 and run.wave==1 and flow.dock.visible and flow.dock.arrival.visible,"confirm enters first berth")
	flow.dock.arrival.finish()
	var plan := run.voyage
	await frame()
	flow.dock.execute("launch")
	if not b.departing:
		check(false,"first port starts a flyby")
		return
	check(lab.current_plan==plan and lab.sector.voyage==plan and not flow.wave_cue.visible,"flight and next wave use the committed plan")
	check(is_equal_approx(b.flight.ring.shield_ratio,clampf(lab.duel.shield/lab.ship.pacts.shield,0,1)) and b.flight.fighter.bare==(lab.duel.shield<=0),"takeoff shows the committed shield state")
	var intro := lab.sector.intro
	var clock := run.clock_origin
	var before := run.fleet_rng.state
	for i in 46:
		b.advance(.1)
		lab._physics_process(1./60)
		if i in [4,18,32,43]: await frame()
	check(b.departing and lab.tick==0 and lab.sector.intro==intro and clock==run.clock_origin and before==run.fleet_rng.state,"flyby spends no ticks or RNG")
	check(b.flight.location.distance_to(b.flight.landing)<1.0,"handover matches the pilot")
	Driver.settle(lab,3)
	check(not b.visible and not b.shade.visible and not b.departing and flow.wave_cue.visible,"handover releases the overlay")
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

func steady_trial() -> void:
	if not gpu: return
	flow.title()
	var panel := flow.bridge.panel
	lab.preferences.steady = true
	Driver.path(lab,["launch","solo"])
	panel.choose(Mode.RUSH)
	Driver.settle(lab)
	for page: String in ["solo","mission"]:
		if page=="mission": Driver.confirm(lab)
		await frame()
		check(panel.page==page and panel.fleet.visible and panel.fleet.material.get_shader_parameter("opacity")>0.9,
				"steady mode keeps the trial target lit in "+page)
	lab.preferences.steady = false
	flow.title()

func other_routes() -> void:
	for mode: int in [Mode.SURVIVAL,Mode.RUSH]:
		flow.title()
		Driver.solo(lab,mode)
		Driver.confirm(lab)
		check(flow.bridge.departing and lab.campaign and lab.campaign.mode==mode,"first challenge departs directly without fabricating a market")
		lab._lost_focus()
		check(not flow.bridge.departing and lab.halted and lab.tick==0,"focus loss hands off to a paused battle")
	flow.title()
	confirm_chain()
	Driver.solo(lab,Mode.RUSH)
	var saved := flow.session.profile(Mode.RUSH).progress
	check(flow.bridge.panel.page=="profile" and saved.stop=="battle" and not saved.has("wave"),
		"trial profile uses a boss circuit without a campaign wave")
	await frame()
	Driver.choose(lab,"new")
	check(flow.bridge.panel.page=="confirm" and flow.bridge.panel.confirmation=="new",
		"the trial overwrite prompt uses the same saved circuit")
	await frame()
	Driver.choose(lab,"second")
	Driver.confirm(lab)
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
	check(lab.pilot and not flow.bridge.departing and flow.wave_cue.steady,"reduced motion hands off without flyby")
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
	star_fields()
	await boot()
	training_pad()
	settings_gestures()
	in_flight_bindings()
	settings()
	await first_flight()
	await steady_trial()
	await other_routes()
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	finish_suite()
