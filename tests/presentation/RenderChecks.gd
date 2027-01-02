extends "res://tests/fixtures/TestSuite.gd"
const Console := preload("res://tests/presentation/BridgeDriver.gd")
# Graphical smoke and frame diagnostics. Save only explicitly requested examples.
const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
const OutputPaths := preload("res://tests/fixtures/OutputPaths.gd")
const Lab := preload("res://src/app/Game.gd")
const Z := Vector2.ZERO
var lab: Lab
var sample := 100
var proofs: Dictionary[String,String] = {}

func _read_proofs(args: PackedStringArray) -> bool:
	for i in args.size():
		var flag := args[i]
		if flag not in ["--port-proof","--glossary-proof","--return-proof"]: continue
		var path := args[i+1] if i+1<args.size() else ""
		if path.strip_edges().is_empty() or path.begins_with("--") or proofs.has(flag):
			check(false,"expected one output file for "+flag)
			return false
		for existing: String in proofs:
			if OutputPaths.same_file(path,proofs[existing]):
				check(false,flag+" and "+existing+" need different output files")
				return false
		proofs[flag] = path
	return true

func measure(label: String, combat: bool, lock_position := false) -> void:
	var samples: Array[float] = []
	var calls := 0
	var shadows := 0
	var previous := Time.get_ticks_usec()
	for i in range(sample+18):
		if combat:
			var d := lab.sector
			d.protected_ticks = 100
			var aim := lab.ship.pos.direction_to(d.units[0].p)
			if lock_position: lab.advance(Z,aim,false,Z)
			else: lab.advance(Vector2.UP if i<48 else Z,aim,i%4<2,aim.orthogonal() if i==27 else Z)
			lab._sky()
			shadows = maxi(shadows,d.active.size())
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i>=18:
			samples.append((now-previous)/1000.0)
			calls = maxi(calls,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		previous = now
	samples.sort()
	var median := samples[sample>>1]
	var high := samples[floori(sample*0.95)]
	print("Frame ",label," ",snappedf(median,0.01)," ms median / ",snappedf(high,0.01)," p95   calls ",calls,"   rounds ",shadows)
	check(median>0 and calls>0,"live canvas "+label)
	check(lab.hull.position.is_finite() and lab.camera.zoom.is_finite(),"finite viewport "+label)

func check_hud_opening() -> void:
	# Only the rendered pose moves here, including at a corner.
	var before := lab.hull.position
	var flight := lab.ship.pos
	lab.hull.position = -lab.duel.arena_size*0.5+Vector2(12,15)
	await RenderingServer.frame_post_draw
	var panel := lab.instruments
	var body_count := 0
	for node in lab.get_children():
		if node is Lab.FlightHull: body_count += 1
	check(body_count==1 and panel.cutout.get_shader_parameter("pilot").is_equal_approx(panel.size/2+lab.camera.relative(lab.hull.position)),"one hull and one local HUD opening")
	check(panel.material==panel.cutout and lab.ship.pos==flight,"display-only opening")
	lab.hull.position = before

func check_passages() -> void:
	var panel := lab.fleet_art.contact_light
	for i in Fixture.KEYS.size():
		lab.flow.title()
		Fixture.launch(lab,i,1,0)
		lab.flow.gate.finish()
		lab.waiting = false
		var d := lab.sector
		d.intro = 0
		var b := d.boss
		b.phase = b.thresholds.size()
		d.craft = lab.ship
		b.change_phase(d)
		var release := b.phase_field.windup
		for step in b.transition:
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
			if step!=release: continue
			for lite: bool in [false,true]:
				lab.set_economy(lite)
				await RenderingServer.frame_post_draw
				check(panel.visible and panel.light.get_shader_parameter("voice")==i and panel.size.is_equal_approx(d.arena_size),"phase release "+b.core.k)
				check(lab.hud.layer>lab.threat_layer.layer and panel.light.get_shader_parameter("economy")==lite,"phase display order and detail "+b.core.k)
		await RenderingServer.frame_post_draw
		check(not panel.visible and lab.hud.layer<lab.threat_layer.layer,"restore projectile priority "+b.core.k)
	lab.set_economy(false)
	lab.flow.title()

func check_shard_angles() -> void:
	# Exercise the exact quarter turns and the last subpixel frame.
	# The runner treats renderer errors as failures even with a zero exit code.
	lab.set_process(false)
	lab.feedback.clear()
	for kind: String in ["phase","armor"]:
		lab.feedback.receive(kind,Vector2(1172,-643),Vector2.UP,197,{"hitstop":false,"kick":false},false)
	for t: float in [PI/8,PI/4,1-sqrt(1-PI/4.8),0.99999]:
		for f in lab.feedback.events: f.age = f.life*t
		lab.feedback.queue_redraw()
		await RenderingServer.frame_post_draw
		check(lab.feedback.events.size()==2,"phase and armor shards at "+str(t))
	lab.feedback.clear()
	lab.set_process(true)

func handbook() -> void:
	lab.flow.title()
	var book := lab.flow.book
	book.open()
	var states := {}
	for index in book.LESSONS.size():
		if index: book.flip(1)
		for unused in 3: await RenderingServer.frame_post_draw
		var frame := book.preview.get_texture().get_image()
		check(frame and frame.get_size()==Vector2i(1920,1080),"readable port example")
		if not frame: continue
		var state: int = book.LESSONS[index][1]
		var full := state==book.FULL
		if state==book.FIT: check(book.sample.r.partners(5)==[3] and book.sample.selected==2,"tutorial slots")
		if full: check(book.sample.r.p.active(0) and book.sample.r.p.layers[0]==68,"tutorial stacks")
		if state==book.BUY: check(book.sample.armed_id==5 and book.sample.offer==0,"tutorial buy")
		if state==book.FROZEN: check(book.sample.r.frozen,"tutorial frozen shelf")
		if state==book.ORDERS: check(book.sample.selected==8 and book.sample.r.slots[8].id==28,"tutorial selects a stored recast order")
		if state not in states:
			var lit := 0
			for y in range(12,1080,12):
				for x in range(12,1920,12):
					if frame.get_pixel(x,y).v>0.54: lit += 1
			states[state] = lit
			check(lit>180,"actual content in tutorial state %d"%state)
			check(book.preview.render_target_update_mode==SubViewport.UPDATE_DISABLED,"port guide rendered once")
			if full and proofs.has("--port-proof"):
				frame.resize(960,540,Image.INTERPOLATE_LANCZOS)
				check(frame.save_jpg(proofs["--port-proof"],0.92)==OK,"write "+proofs["--port-proof"])
	check(states.has_all([book.OPEN,book.BUY,book.FIT,book.FULL,book.FROZEN,book.ORDERS]),"live examples cover all port lessons")
	check(not lab.campaign and book.sample!=lab.flow.dock,"tutorial isolated from play")
	# Glossary navigation and text coverage live in BridgeArchiveChecks.
	# Exercise the actual scope here too for the optional rendered proof.
	if proofs.has("--glossary-proof"):
		lab.flow.title()
		lab.manual = true
		check(Console.path(lab,["db","plugins"]),"open module index")
		Console.key(lab,KEY_TAB)
		Console.key(lab,KEY_DOWN)
		Console.key(lab,KEY_DOWN)
		Console.settle(lab)
		lab.manual = false
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.resize(1152,648,Image.INTERPOLATE_LANCZOS)
		check(shot.save_png(proofs["--glossary-proof"])==OK,"write "+proofs["--glossary-proof"])
	lab.flow.title()

func rebound() -> void:
	lab.flow._start(6,false)
	var d := lab.duel
	d.active.clear()
	d.shield = d.pacts.shield
	lab.ship.pos = d.sentry-Vector2.RIGHT*(Lab.Duel.BODY+Lab.Duel.HIT_RADIUS+4.0)
	lab.ship.vel = Vector2.RIGHT*720
	lab.advance(Z,Vector2.RIGHT,false,Vector2.RIGHT)
	for i in 2:
		lab.advance(Z,Vector2.UP,false,Z)
		lab._display(1)
		await RenderingServer.frame_post_draw
	check(d.ram_ok or d.style.redirect>d.style.now,"active launch window")
	lab.advance(Z,Vector2.UP,false,Vector2.UP)
	for i in 2:
		lab._display(1)
		lab.flow.queue_redraw()
		await RenderingServer.frame_post_draw
	check(d.style.waiting_dir==Vector2.UP and lab.ship.rebound_left>0,"buffer arrow rendered during impact")
	if proofs.has("--return-proof"):
		var frame := get_viewport().get_texture().get_image()
		frame.resize(960,540,Image.INTERPOLATE_LANCZOS)
		check(frame.save_jpg(proofs["--return-proof"],0.92)==OK,"write "+proofs["--return-proof"])
	for i in 5: lab.advance(Z,Vector2.UP,false,Z)
	lab._display(1)
	await RenderingServer.frame_post_draw
	check(d.style.redirected and d.style.dash_echo>d.style.now,"new heading and launch afterimages")
	lab.flow.title()

func routes() -> void:
	lab.manual = true
	var bridge := lab.flow.bridge
	check(Console.path(lab,["solo"]) and bridge.panel.page=="solo","open the orbital chart")
	for i in 5:
		bridge.panel.choose(i)
		await measure("route-%d"%i,false)
		check(bridge.visible and bridge.panel.chosen==i and not lab.flow.modes.visible,"orbital chart follows focus on route %d"%i)
	bridge.cover()
	lab.manual = false
	var panel := lab.flow.modes
	var run := Lab.Run.new()
	Lab.Run.Survival.new().start(run)
	run.survival.offer(run)
	panel.reward(run)
	await measure("supplies",false)
	check(not bridge.visible and panel.visible,"route scene hidden behind supplies")
	lab.flow.title()

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("RenderChecks requires a graphical display")
		get_tree().quit(1)
		return
	if not _read_proofs(OS.get_cmdline_user_args()):
		finish_suite()
		return
	lab = Lab.new()
	add_child(lab)
	# This benchmark drives the panel directly. A desktop mouse event during
	# the frame sample must not change the route under measurement.
	lab.set_process_input(false)
	lab.set_physics_process(false)
	lab.manual = false
	lab.audio.muted = true
	lab.flow.title()
	await measure("title",false)
	await routes()
	await handbook()
	await rebound()
	await check_passages()
	lab.flow.title()
	lab.manual = true
	check(Console.path(lab,["db","enemies"]),"enter cockpit database")
	lab.manual = false
	await measure("silhouettes",false)
	for key: String in Fixture.KEYS: lab.flow.session.archive.discover(key)
	lab.flow.bridge.panel._entry(lab.flow.bridge.panel.files.targets.find("D"))
	await measure("bestiary",false)
	lab.flow.title()
	var levels := [4,8,11,13,14,15]
	for id: int in levels:
		lab.flow.launch(Fixture.plan(id))
		var d := lab.sector
		lab.waiting = false
		if id==11:
			Fixture.clear_stream(d)
			for u in d.units:
				if u.hp>0: d.kill(u)
			d.intro = 0
			lab.advance(Z,Vector2.RIGHT,false,Z)
		if d.boss:
			d.boss.phase = d.boss.titles.size()
			d.boss.core.hp = floori(d.boss.core.cap*0.26)
		for i in (168 if id==13 else 114):
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
		if id==14: check(d.boss.action=="cross" and d.boss.gate.size()==2,"phase-three fire gate rendered")
		await measure("R%02d"%id,true)
		check(not d.finished and not d.intro,"still rendering R%d"%id)
		if d.boss:
			d.kill(d.boss.core)
			lab.advance(Z,Vector2.RIGHT,false,Z)
			var list := lab.feedback.events.filter(func(f: Variant) -> bool: return f.kind=="collapse")
			check(list.size()==1 and list[0].encounter==d.boss.core.k,"sampled boss finale R%d"%id)
			if id==14: check(list[0].anchors.size()>0,"spine snapshot retained")
			for j in 11:
				lab.feedback.advance_fx(0.075,lab.ship.pos)
				await RenderingServer.frame_post_draw
			lab.feedback.advance_fx(1.5,lab.ship.pos)
			lab.instruments.queue_redraw()
			await RenderingServer.frame_post_draw
			check(lab.feedback.finish_delay<=0 and d.finished,"results after presentation R%d"%id)
			check(not lab.instruments.material,"no flight mask over results R%d"%id)
	for id: int in [14,15]:
		lab.flow.launch(Fixture.plan(id))
		var d := lab.sector
		lab.waiting = false
		d.intro = 0
		if id==14: d.apply_damage(d.boss.core,d.boss.core.cap)
		for i in (169 if id==14 else 70):
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
			if i==40: await RenderingServer.frame_post_draw
		check(d.boss.action==("coil" if id==14 else "return"),"live reactive attack R%d"%id)
		if id==15:
			for i in 48:
				d.protected_ticks = 100
				lab.advance(Z,Vector2.RIGHT,false,Z)
			var seen := false
			for star in d.active:
				if star.pattern!=d.Path.HOUR or star.age<48 or star.age>=94: continue
				lab._display(1)
				await RenderingServer.frame_post_draw
				lab.ship.pos = star.pos-Vector2.RIGHT*35
				lab.advance(Z,Vector2.RIGHT,false,Vector2.RIGHT)
				seen = d.boss.rewind_left>0
				break
			check(seen,"reverse stars and cyan trail")
		await measure("coil" if id==14 else "second",true)
	Fixture.launch(lab,3,4)
	lab.waiting = false
	for i in 117:
		lab.sector.protected_ticks = 100
		lab.advance(Z,Vector2.from_angle(i*0.081),false,Vector2.from_angle(i*0.072) if i%23==0 else Z)
	await measure("flame",true)
	# Trigger both shield effects through the live hit path. No synthetic
	# projectile or status state is needed to draw the repair and the pulse.
	var support := Fixture.loadout(3,Lab.Pacts.FLAME)
	for i in 4: support.slots[i] = support.card([81,115,127,126][i])
	support.rebuild()
	lab.campaign = support
	lab.flow.launch(support.voyage)
	lab.waiting = false
	lab.sector.intro = 0
	var core := lab.sector.boss.core
	lab.ship.pos = core.p+Vector2.DOWN*(core.radius+110)
	lab.sector.shield = 0
	lab.fx.flight.broken()
	lab.fx.flight.flip()
	lab.fx.flight.chord_hit(core)
	lab.fx.flight.count_hit(1,{})
	lab.ordnance.queue_redraw()
	await RenderingServer.frame_post_draw
	check(lab.sector.shield==29 and lab.fx.flight.sand==5,"81 contact and 115 grain both restore shields")
	check(core.stunned_until>lab.tick,"127 pulse has a live target on screen")
	await check_shard_angles()
	for i in Fixture.KEYS.size():
		Fixture.launch(lab,i,0)
		lab.waiting = false
		var fight := lab.sector
		fight.intro = 0
		for j in range([17,62,23,71,63,59,46][i]):
			fight.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
			if j%30==0: await RenderingServer.frame_post_draw
		await measure("final-"+fight.boss.core.k,true,true)
		check(fight.voyage.enhanced and fight.boss.core.k==Fixture.KEYS[i],"enhanced boss "+fight.boss.core.k)
		var sky: Vector4 = lab.sky.get_shader_parameter("encounter")
		check(sky.x==float(i+1) and sky.w==1.0 and sky.z>0.0,"distinct final sky "+fight.boss.core.k)
		lab.set_steady(true)
		lab._sky()
		sky = lab.sky.get_shader_parameter("encounter")
		check(sky.x==float(i+1) and sky.z==0.0,"still sky in reduced mode "+fight.boss.core.k)
		lab.set_steady(false)
		if i==0:
			await check_hud_opening()
			fight.boss.interrupt(fight,3,lab.ship.pos)
			for _frame in 3:
				lab.advance(Z,Vector2.RIGHT,false,Z)
				await RenderingServer.frame_post_draw
			check(not fight.boss.stun,"rendered stagger release before next move")
	lab.flow.title()
	Fixture.first_port(lab)
	lab.flow.dock.arrival.finish()
	await measure("dock",false)
	var custom := Lab.Run.new()
	custom.set_bans([1,4,5,8,10,11,14])
	custom.tier = 6
	custom.enter()
	custom.slots[0] = custom.card(46)
	custom.pool[46] -= 1
	custom.rebuild()
	custom.replace_offer(0,Lab.Run.TRANSFER)
	custom.badges[0] = Lab.Pacts.ETCH
	var dock := lab.flow.dock
	dock.r = custom
	dock.execute("offer 0")
	await RenderingServer.frame_post_draw
	dock.execute("info")
	await RenderingServer.frame_post_draw
	check(dock.dialog.tags.is_empty() and dock.dialog.grant==Lab.Pacts.ETCH,"real issued badge in credential archive")
	dock.execute("close")
	dock.execute("offer 0")
	dock.execute("offer 0")
	await RenderingServer.frame_post_draw
	check(not dock.modal_open() and custom.at(8)==Lab.Run.TRANSFER and custom.tags(8).is_empty() and custom.slots[8].badge==Lab.Pacts.ETCH,"issued credential first appears in cargo")
	dock.execute("slot 8")
	dock.execute("use_token")
	await RenderingServer.frame_post_draw
	check(dock.dialog.options.size()==1 and dock.modal_open(),"credential fit selection on use")
	dock.execute("transfer 0")
	await RenderingServer.frame_post_draw
	check(custom.tags(0)==[0,7,3] and dock.selected==0,"issued badge on fitted card")
	dock.execute("info")
	await RenderingServer.frame_post_draw
	check(dock.dialog.tags==[0,7,3],"fitted card archive")
	dock.execute("close")
	lab.flow.bans.open(custom)
	await measure("pool",false)
	var panel := lab.flow.bans
	check(not panel.details and panel.remaining[1]==0,"open with eligible factions")
	var toggle := InputEventKey.new()
	toggle.keycode = KEY_TAB
	toggle.pressed = true
	panel.handle(toggle)
	await measure("bans",false)
	check(panel.details and panel.visible,"Tab shows the full exclusions without starting a run")
	var back := InputEventMouseButton.new()
	back.pressed = true
	back.button_index = MOUSE_BUTTON_LEFT
	back.position = panel.offset+panel.TOGGLE.get_center()
	panel.handle(back)
	check(not panel.details and panel.visible,"pointer restores summary without closing")
	check(custom.excluded[1].size()==13 and custom.excluded[10].size()==7 and 101 in custom.excluded[10] and 19 not in custom.excluded[10],"restriction list keeps Coolant on open majors")
	lab.queue_free()
	await get_tree().process_frame
	finish_suite()
