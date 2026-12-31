extends "res://tests/fixtures/TestTree.gd"

const Game := preload("res://src/app/Game.gd")
const Renderer := preload("res://src/render/ModuleRenderer.gd")
const Feedback := preload("res://src/render/CombatFeedback.gd")
const Hull := preload("res://src/render/FlightHull.gd")
const LIFE := Renderer.TrailArt.Exhaust.AFTERGLOW
var view := SubViewport.new()
var canvas := Node2D.new()
var length := 0
var age := 0

func _initialize() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("ImpactPixels requires a graphical display")
		quit(1)
		return
	call_deferred("sample")

func paint() -> void:
	var a := Vector2(96,96)
	Renderer.draw_rays(canvas,[{"kind":93,"a":a,"b":a+Vector2.RIGHT*length,"color":Color("f1bc7c"),"life":LIFE,"end":LIFE,"first":true,"weak":false,"layers":120,"radius":0,"contacts":[a+Vector2.RIGHT*length]}],age,null,null,false)
func frame(item: CanvasItem = null) -> Image:
	if item: item.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()

func sample() -> void:
	view.size = Vector2i(320,192)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	await exhaust()
	await shield_contact()
	await clock_width()
	view.size = Vector2i(384,384)
	await shatter()
	await hull_lights()
	await gauges()
	await clock_stop()
	finish_suite()

func exhaust() -> void:
	view.add_child(canvas)
	canvas.draw.connect(paint)
	for sample_at: Array in [[0,5],[153,5],[153,23],[153,34],[153,LIFE]]:
		length = sample_at[0]
		age = sample_at[1]
		var img := await frame(canvas)
		var pixels := 0
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x,y).a>0.25: pixels += 1
		print("93 length=",length," age=",age," pixels=",pixels)
		var valid := pixels==0 if age==LIFE else pixels>=(10 if age==34 else 100)
		check(valid,"Unexpected impact coverage at length %d age %d: %d pixels"%[length,age,pixels])
	canvas.queue_free()

func shield_contact() -> void:
	var fx := Feedback.new()
	view.add_child(fx)
	fx.mount_hurt(view)
	var p := Vector2(view.size)*0.5
	var tuning := {"kick":true,"hitstop":false}
	for dir: Vector2 in [Vector2.DOWN,Vector2.RIGHT.rotated(1.2),Vector2.LEFT]:
		fx.clear()
		fx.receive("shield",p,dir,1,tuning,false)
		fx.advance_fx(0.05,p)
		var img := await frame()
		var bounds := img.get_used_rect()
		var worst := 0.0
		var reach := 0.0
		for y in range(bounds.position.y,bounds.end.y):
			for x in range(bounds.position.x,bounds.end.x):
				if img.get_pixel(x,y).a<0.12: continue
				var offset := Vector2(x+0.5,y+0.5)-p
				reach = maxf(reach,offset.length())
				worst = maxf(worst,absf(offset.angle_to(dir)))
		check(reach>=51.0 and reach<56.0 and worst<=PI/4.0,"contact stays on the inner gauge and follows the hit normal")
	fx.clear()
	fx.receive("break",p,Vector2.RIGHT,60,tuning,false,true)
	for tick in 20:
		fx.advance_fx(1.0/60,p)
		if not tick in [0,1,4,19]: continue
		var img := await frame()
		var white := 0
		var blue := 0
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x,y)
				if c.a<0.5: continue
				if minf(c.r,minf(c.g,c.b))>0.87: white += 1
				if c.b-c.r>0.39: blue += 1
		check(blue==0,"no saturated shield activation on break")
		if tick<2: check(white>40,"first two frames show silver fractures")
		if tick==4: check(white==0 and img.get_used_rect().has_area(),"dim plates after the flash")
		if tick==19: check(fx.events.is_empty() and not img.get_used_rect().has_area(),"no break residue after twenty ticks")
	fx.hurt_layer.queue_free()
	fx.queue_free()

func clock_width() -> void:
	var ray := ColorRect.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/ClockRay.gdshader")
	ray.material = mat
	ray.position = Vector2(0,-4)
	ray.size = Vector2(320,200)
	mat.set_shader_parameter("span",320.0)
	mat.set_shader_parameter("shot",1.0)
	mat.set_shader_parameter("age",0.073)
	view.add_child(ray)
	var incoming := preload("res://src/render/DuelEffects.gd").Incoming.new()
	incoming.duel = Feedback.Duel.new()
	view.add_child(incoming)
	for radius: float in [6.0,10.5,15.0,19.5,24.0]:
		mat.set_shader_parameter("half_width",radius)
		mat.set_shader_parameter("force",(radius-6.0)/18.0)
		var img := await frame()
		var core := 0
		for y in range(64,128):
			var c := img.get_pixel(150,y)
			if c.a>0.75 and c.r>0.66 and c.g>0.76: core += 1
		check(core>=10 and core<=14,"lance retains one thin white core at radius "+str(radius))
		if radius==6: continue
		for sign_: int in [-1,1]:
			var y := 95 if sign_>0 else 96
			var rail := y+roundi(radius)*sign_
			var rim := maxf(img.get_pixel(150,rail).a,img.get_pixel(150,rail-sign_).a)
			check(rim>0.59 and img.get_pixel(150,rail+3*sign_).a<0.27,"visible rails end at the collision radius")
			if radius>=15:
				check(img.get_pixel(150,y+10*sign_).a<0.58,"see through the wide band")
	for center: Vector2 in [Vector2(85,96),Vector2(155,81),Vector2(226,120)]:
		var shot := Feedback.Duel.Threat.new()
		shot.radius = 8.0
		shot.kind = Feedback.Duel.Kind.DIRECT
		shot.pos = center
		shot.previous = center
		shot.velocity = Vector2.DOWN*700.0
		incoming.duel.active.append(shot)
	incoming.sync(Vector2(view.size)*0.5,Vector2(view.size))
	var result := await frame()
	for shot in incoming.duel.active:
		var rim := result.get_pixelv(Vector2i(shot.pos)+Vector2i(6,0))
		check(rim.r>0.75 and rim.b<0.5,"hostile projectile clear over the core, translucent band and outer rail")
	incoming.queue_free()
	ray.queue_free()

func shatter() -> void:
	var fx := Feedback.new()
	var duel := Feedback.Duel.new()
	view.add_child(fx)
	for kind: String in ["win","loss"]:
		fx.receive(kind,Vector2(view.size)/2,Vector2.UP,17,{"kick":false,"hitstop":false},false)
		fx.advance_fx(0.14,Vector2.ZERO)
		var burst := await frame(fx)
		fx.shatter(duel,0.63)
		var first := await frame(fx)
		check(first.get_data()!=burst.get_data(),kind+" draws fragments over the blast")
		# Extra display frames at a fixed age must never shift the fragments.
		var repeated := await frame(fx)
		check(first.get_data()==repeated.get_data(),kind+" fragments stay fixed on redraw")
		fx.advance_fx(0.4,Vector2.ZERO)
		var expired := await frame(fx)
		check(not expired.get_used_rect().has_area(),kind+" leaves no fragments after expiry")
	fx.queue_free()

func hull_lights() -> void:
	var hull := Hull.new()
	view.add_child(hull)
	hull.position = Vector2(view.size)/2
	hull.set_process(false)
	hull.integrity(25,0,false,0,true)
	var idle := await frame()
	hull.drift_lights(Hull.Model.DRIFT_FLASH,true)
	var drift := await frame()
	check(drift.get_data()!=idle.get_data(),"shielded cold wings light on the first drift frame")
	hull.drift_lights(0,false)
	var stopped := await frame()
	check(stopped.get_data()==idle.get_data(),"no drift light leaks into the next draw")
	hull.flash_muzzles()
	var firing := await frame()
	check(firing.get_data()!=idle.get_data(),"muzzle flashes are visible")
	# A spectator anchor may clear the flash before the next process tick.
	hull.set("_flash",0.0)
	var quiet := await frame()
	check(quiet.get_data()==idle.get_data(),"a quiet anchor clears the muzzle canvas")
	hull.integrity(25,1,true,0,true,0.30)
	var hot := await frame()
	for step in range(1,16):
		hull.integrity(25,1.0-step/float(Hull.Model.LOCK_STEPS-Hull.Model.COOL_WAIT),true,step,true,0.30)
	var cooling := await frame()
	check(cooling.get_data()!=hot.get_data(),"small cooling steps eventually update the grille")
	hull.clear_flash()
	var ship := Hull.Model.new()
	ship.vel = ship.heading*510
	var straight := await frame()
	for step in 8: hull.pose(ship)
	var swept := await frame()
	check(swept.get_data()!=straight.get_data(),"gradual sweep changes accumulate from the painted pose")
	hull.sweep += 0.003
	hull.refresh_interpolated()
	var parked := await frame()
	var exact := await frame(hull)
	check(parked.get_data()==exact.get_data(),"a spectator can stop between local sweep thresholds")
	hull.queue_free()

func gauges() -> void:
	var hud := preload("res://src/render/DiegeticHUD.gd").new()
	view.add_child(hud)
	hud.position = Vector2(view.size)/2
	var idle := await frame()
	var paints := [0]
	hud.draw.connect(func() -> void: paints[0] += 1)
	hud.refresh()
	await frame()
	check(paints[0]==0,"unchanged readings reuse the painted gauges")
	hud.fuel_low = true
	hud.fuel_pulse = 1.0
	hud.refresh()
	var warning := await frame()
	check(warning.get_data()!=idle.get_data(),"low fuel lights the warning")
	hud.reduced = true
	hud.refresh()
	var steady := await frame()
	check(steady.get_data()!=warning.get_data(),"steady mode mutes an existing pulse")
	hud.sweep = 0.6
	hud.wing = Vector2.UP
	hud.refresh()
	var up := await frame()
	hud.wing = Vector2.RIGHT
	hud.refresh()
	var right := await frame()
	check(up.get_data()!=right.get_data(),"laurels follow the turn even at constant sweep")
	hud.scale = Vector2.ONE*0.65
	hud.refresh()
	var zoomed := await frame()
	var exact := await frame(hud)
	check(zoomed.get_data()==exact.get_data(),"gauge seams follow the display scale")
	hud.queue_free()

func clock_stop() -> void:
	# The cockpit uses a 1920-wide canvas even on a half-size display.
	view.size = Vector2i(960,540)
	view.size_2d_override = view.size*2
	view.size_2d_override_stretch = true
	var lab := Game.new()
	view.add_child(lab)
	lab.process_mode = Node.PROCESS_MODE_DISABLED
	lab.audio.muted = true
	preload("res://tests/fixtures/BuildFixture.gd").launch(lab,3,2)
	lab.ship.pos = Vector2(-180,95)
	lab._sync(true)
	var show_fx := lab.clock_show
	show_fx.launch({"a":lab.ship.pos,"b":Vector2.RIGHT*350,"radius":12,"contacts":[]},1,10)
	lab._present("nova",lab.ship.pos+Vector2.RIGHT*30,Vector2.RIGHT)
	lab._process(1.0/60)
	await frame()
	var origin: Vector2 = show_fx.post.get_shader_parameter("origin")
	var pilot := lab.hull.get_global_transform_with_canvas().origin*0.5
	check(origin.is_equal_approx(pilot),"the clock wave follows the current camera in framebuffer pixels")
	lab.previous_pos = lab.ship.pos-Vector2(24,0)
	lab._display(0.25)
	lab._sky()
	origin = show_fx.post.get_shader_parameter("origin")
	pilot = lab.hull.get_global_transform_with_canvas().origin*0.5
	check(origin.is_equal_approx(pilot),"the wave follows the visible hull between physics steps")
	var marker := ColorRect.new()
	marker.position = Vector2(26,22)
	marker.size = Vector2(10,10)
	lab.hud.add_child(marker)
	lab._process(0.18)
	var held := await frame()
	check(held.get_pixel(15,13).v>0.9,"zoom keeps a fixed cockpit marker visible during play")
	marker.queue_free()
	lab._process(show_fx.stage.release-show_fx.stage.clock+0.015)
	lab.set_halt(true)
	var kick: Vector2 = show_fx.post.get_shader_parameter("kick")
	check(kick.length()>1.0,"release shock is active while checking instrument alignment")
	for steady: bool in [false,true]:
		lab.set_steady(steady)
		origin = show_fx.post.get_shader_parameter("origin")
		var zoom: float = show_fx.post.get_shader_parameter("zoom")
		var weak: float = show_fx.post.get_shader_parameter("weak")
		var readout := Vector2(50,36)
		var pixel := (lab.hud.transform*readout)*0.5
		var projected := origin+(pixel-origin+kick*weak)*(1.0+zoom*weak)
		check(projected.distance_to(readout*0.5)<0.01,"clock zoom and recoil keep the armor counter in place")
	show_fx.reset()
	check(lab.hud.transform==Transform2D.IDENTITY,"an interrupted volley restores the cockpit")
	lab.set_halt(false)
	await relay_stop(lab)
	await lab.audio.shutdown()
	lab.queue_free()

func relay_stop(lab: Game) -> void:
	var room := lab.flow.coop
	var live := room.live
	room.lab = lab
	room.show()
	live.audio = lab.audio
	lab.fx.now = lab.tick
	lab.fx.glow(lab.ship.pos,lab.ship.pos+Vector2.RIGHT*600,"ffffff",24,20,52)
	lab.fx.rays.back().merge({"slots":1,"threads":10,"contacts":[],"first":false})
	var packet := live.capture(lab,709,22500)
	check(live.accept(packet,709,29500,room.size),"receive a full volley")
	if not live.clock_show:
		check(false,"watching the pilot starts the clock effect")
		return
	live.clock_show.present(0.26)
	live.sync_flight_materials(live.sector,live.sector,live.play_tick)
	check(live.clock_show.get_index()<live.incoming.get_index(),"spectator keeps incoming rounds above the lance")
	check(live.lit_count==1,"the relay illuminates the arena from the pilot's shot")
	# A room button at the center must remain above both beam and post-process.
	var button := ColorRect.new()
	button.position = Vector2(840,480)
	button.size = Vector2(240,120)
	button.color = Color.RED
	room.add_child(button)
	var shot := await frame()
	var center := shot.get_pixel(480,270)
	check(center.r>0.9 and center.g<0.1,"time stop leaves the room overlay untouched")
	room.size = Vector2(2400,1080)
	check(live.position==room.size*0.5 and (live.scale*live.border.size).is_equal_approx(room.size),"a paused relay fits a wider room without another packet")
	var origin: Vector2 = live.clock_show.post.get_shader_parameter("origin")
	check(origin.is_equal_approx(live.hull.get_global_transform_with_canvas().origin*0.5),"the frozen wave is recentered with the arena")
	live.reset(0)
	check(live.lit_count==0 and live.damage_axis==Vector2.ZERO,"pilot handoff clears all previous lighting")
