extends "res://src/ui/port/Passage.gd"

signal latched
signal settled
signal powered(cue: String)
const Sortie := preload("SortieArt.gd")
const GOLD := Color("ffd382")
const BERTH := Vector2(842,455)
const PARKED := Vector2.ONE*8.55
const ATTITUDE := .734
const DURATION := 6.48
const COURSE := Vector2(sin(ATTITUDE),-cos(ATTITUDE))
const Body := preload("port/Projection.gd")
var duration := DURATION
var elapsed := 0.
var clock_origin := 0.
var funds := 0
var wave := 0
var hull: Body
var approach := 1.
var seat := 1.
var origin := Vector2.ZERO
var angle := ATTITUDE
var scale_in := 1.
var cruise := false
var first := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	# Present the glass, callouts and physical ship at the same instant.
	process_priority = -1
	setup_wake()
	resized.connect(place)
	hide()
	set_process(false)

func begin(run: RefCounted,motion := true,flight := Transform2D.IDENTITY,interval := .0) -> void:
	wave = run.wave
	funds = run.p.funds
	first = wave==1 and interval<=0.
	duration = DURATION if first else RETURN
	if run.cooperative:
		duration = interval if interval>0. else (4.38 if first else RETURN)
	elapsed = 0.
	cruise = not first and flight!=Transform2D.IDENTITY
	if cruise:
		origin = flight.origin-(size-FRAME)*.5
		angle = flight.get_rotation()
		scale_in = flight.x.length()
	else:
		origin = BERTH-COURSE*922.
		angle = ATTITUDE
		scale_in = 3.8
	if not motion:
		finish()
		return
	show()
	set_process(true)
	_pose()

func finish() -> void:
	var moving := visible
	hide()
	set_process(false)
	approach = 1.
	seat = 1.
	coat = 1.
	drive = 0.
	speed = 0.
	place()
	if moving: settled.emit()

func _process(delta: float) -> void:
	if not visible: return
	var before := elapsed/duration
	elapsed += delta
	if elapsed>=duration:
		finish()
		return
	var progress := elapsed/duration
	var ignition := .09/DURATION if first else .164
	var pass_by := 2.41/DURATION if first else .414
	if before<ignition and progress>=ignition: powered.emit("thrust")
	if before<pass_by and progress>=pass_by: powered.emit("pass")
	var start_scan := .674 if first else .603
	if before<start_scan and progress>=start_scan: powered.emit("link")
	if before<.872 and progress>=.872: latched.emit()
	_pose()

func _pose() -> void:
	approach = elapsed/duration
	age = approach*(DURATION if first else RETURN)
	u = age-IGNITION
	seat = smoothstep(.871,1.,approach)
	if first: _launch()
	else: _return()
	place()
	queue_redraw()

func _launch() -> void:
	# Keep the bridge flyby exactly through ignition. The camera lets the
	# ship get out ahead, then gains on it during the projection sweep.
	const CROSSING := .301
	var dt := maxf(0.,u-CROSSING)
	location = centerline(minf(u,CROSSING))
	size_factor = scale_at(minf(u,CROSSING))
	if dt>0.:
		var rate := (centerline(CROSSING)-centerline(CROSSING-.001))*1000.
		var capture := rate/5.78
		var lead := COURSE*184.
		location += capture*(1.-exp(-5.78*dt))+(BERTH+lead-location-capture)*smoothstep(.14,1.67,dt)-lead*smoothstep(1.54,3.04,dt)
		size_factor = 4.48+(size_factor-4.48)*exp(-4.18*dt)+(PARKED.x-4.48)*smoothstep(1.31,3.04,dt)
	rotation_flight = lerp_angle(1.017-.068*smoothstep(.18,.9,u),ATTITUDE,smoothstep(.38,1.43,u))
	var fold := smoothstep(.14,.65,u)*(1.-smoothstep(1.85,3.08,u))*.86
	hull.bank(fold,age,1.-smoothstep(.22,.498,u))
	follow = smoothstep(.42,.935,u)
	_advance_field((u-.249)/3.18)
	drive = smoothstep(.04,.27,u)*(1.-smoothstep(2.63,3.37,u))
	drive *= 1.-.25*sin(PI*smoothstep(.27,1.82,u))
	coat = smoothstep(1.86,3.18,u)

func _return() -> void:
	# Centre the pursuit camera once. As the engines light, hull motion,
	# the receding battlefield and the trails take the same heading.
	var p := approach
	var aligned := smoothstep(.0,.204,p)
	var run_up := smoothstep(.167,.76,p)
	location = origin.lerp(BERTH-COURSE*548.,aligned)+COURSE*548.*run_up
	rotation_flight = lerp_angle(angle,ATTITUDE,aligned)
	size_factor = lerpf(scale_in,2.18,aligned)+1.79*smoothstep(.18,.52,p)+(PARKED.x-3.97)*smoothstep(.52,.876,p)
	_advance_field((p-.135)/.735)
	drive = smoothstep(.13,.239,p)*(.44+.56*speed)*(1.-smoothstep(.712,.88,p))
	coat = smoothstep(.561,.866,p)
	hull.bank(.79*smoothstep(.149,.357,p)*(1.-smoothstep(.611,.857,p)),age,0.)

func place() -> void:
	if not hull: return
	var offset := (size-FRAME)*.5
	if approach>=1.:
		hull.position = offset+BERTH
		hull.rotation = ATTITUDE
		hull.scale = PARKED
		hull.bank(0.,age,0.)
	else:
		direction = Vector2.UP.rotated(rotation_flight)
		hull.position = offset+location
		hull.rotation = rotation_flight
		hull.scale = Vector2.ONE*size_factor
		var reach := (245.+1730.*speed)*smoothstep(.15,.295,approach)
		if first:
			reach = lerpf(2140.,1250.,follow)*smoothstep(.05,.65,u)
		engines(hull.position,reach,u if first else elapsed)
	hull.expose(clock_origin+elapsed,coat,-1,0.,Vector2.ZERO)

func handle(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		finish()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE]:
		finish()

func _draw() -> void:
	if not visible: return
	draw_set_transform((size-FRAME)*.5)
	if first:
		aperture_flash()
		if u<.98: flyby_stars()
	if drive<=.001: return
	var passing := drive*(follow if first else 1.)
	streaks(COURSE,passing)

static func dial(canvas: Control,time: float,motion: bool,ink: Color) -> float:
	var t := smoothstep(0,0.44,time) if motion else 1.0
	var p := Vector2.ZERO
	var size_r := 257.0+31*(1-t)
	var phase := time*0.19 if motion else 0.0
	Chart.glow(canvas,p,Vector2(674,347),Color("4b90bc34"))
	canvas.draw_circle(p,size_r-17,Color("071422d6"),true,-1,true)
	canvas.draw_arc(p,size_r-18,0,TAU,128,Color(ink,0.25),1.4,true)
	canvas.draw_arc(p,size_r,0,TAU,128,Color(ink,0.42),1.6,true)
	for i in 72:
		var v := Vector2.from_angle(i*TAU/72)
		var major := i%6==0
		canvas.draw_line(v*(size_r+4),v*(size_r+(18 if major else 10)),Color(ink,0.76 if major else 0.33),2.0 if major else 1.4,true)
	for side: int in [-1,1]:
		var start := Vector2.RIGHT*side
		var reach := 380+305*t
		for j in 3:
			var pos := start*(size_r+44)+Vector2.DOWN*(j-1)*9
			canvas.draw_line(pos,Vector2(side*(reach-j*39),pos.y),Color(ink,0.53-j*0.15),1.6,true)
		var pin := start*(size_r+32)+Vector2.DOWN*3
		canvas.draw_colored_polygon(PackedVector2Array([pin+Vector2.UP*15,pin-start*22,pin+Vector2.DOWN*15]),GOLD)
		var a := phase+side*PI/2
		canvas.draw_arc(p,size_r-8,a,a+1.44,48,Color(ink,0.82),2.4,true)
		Chart.flare(canvas,Vector2.from_angle(a)*(size_r-8),8,Chart.WHITE)
	Sortie.insignia(canvas,Vector2(0,-size_r+2),ink,false)
	return t
