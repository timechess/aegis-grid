extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# One ship all the way through the berth, including a skipped arrival and
# the first departure. Only the backdrop fades. No battle or port state is
# touched here; in particular the funding transaction has already happened.
signal latched
const L := preload("FlightText.gd")
const Type := preload("bridge/Type.gd")
const Chart := preload("StarChart.gd")
const Sortie := preload("SortieArt.gd")
const Voyage := preload("res://src/campaign/Voyage.gd")
const CRADLE := preload("DockLight.gd").CENTER
const BERTH := CRADLE+Vector2(0,8)
const PARKED := Vector2.ONE*3.16
const MINT := Color("91d9ff")
const GOLD := Color("ffd382")
const DURATION := 1.63
const FRAME := Vector2(1920,1080)
const ALIGN := Vector2(960,481)
var duration := DURATION
var elapsed := 0.0
var funds := 0
var wave := 0
var hull: Node2D
var console := preload("PortConsole.gd").new()
var approach := 1.0
var seat := 1.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	console.c = self
	resized.connect(place)
	hide()
	set_process(false)

func begin(run: RefCounted,motion := true) -> void:
	wave = run.wave
	funds = run.p.funds
	duration = DURATION if wave==1 else 1.21
	if run.cooperative: duration = 0.92
	elapsed = 0.0
	# A reduced-motion transition already fades in the dock itself.
	# No extra flash or invisible input barrier over the first interaction.
	if not motion:
		finish()
		return
	modulate.a = 1.0
	show()
	set_process(true)
	_pose()

func finish() -> void:
	hide()
	set_process(false)
	approach = 1.0
	seat = 1.0
	place()

func _process(delta: float) -> void:
	if not visible: return
	var before := elapsed
	elapsed += delta
	if elapsed>=duration:
		finish()
		return
	if before<duration*0.52 and elapsed>=duration*0.52:
		latched.emit()
	_pose()

func _pose() -> void:
	var u := elapsed/duration
	approach = smoothstep(0.02,0.48,u)
	seat = smoothstep(0.53,0.87,u)
	modulate.a = 1.0-smoothstep(0.69,1.0,u)
	place()
	queue_redraw()

func place() -> void:
	if not hull: return
	var origin := (size-FRAME)*0.5
	var track := ALIGN.lerp(BERTH,seat)
	var travel := 1.0-approach
	# A new ship is lifted in along its rails. A returning pilot banks
	# into the same carriage from the flight line before the jaws close.
	var entry := Vector2(0,378) if wave==1 else Vector2(-398*travel,435)
	hull.position = origin+track+entry*travel
	hull.rotation = 0.0 if wave==1 else atan2(796*travel,435)*travel
	hull.scale = PARKED*lerpf(0.78 if wave==1 else 0.38,1.0,approach)

func handle(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		finish()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE]:
		finish()

func _rails(p: Vector2,lock: float,r: float) -> void:
	# Carriage guides end on the inner edge of the circular cradle.
	var reach := r-37
	for i in range(-5,6):
		var h := i*reach/6
		var span := sqrt(reach*reach-h*h)
		var hue := Color(console.SCALE,0.18 if i==0 else 0.09)
		console.edge(p+Vector2(-span,h),p+Vector2(span,h),hue,1.2)
		console.edge(p+Vector2(h,-span),p+Vector2(h,span),hue,1.2)
	for side: int in [-1,1]:
		var u := Vector2(side,0)
		var axis := p+u*lerpf(266,114,lock)
		var h := Vector2(0,170)
		var pad := u*13
		for j: int in [-1,1]:
			var at := p+Vector2(0,j*86)
			var anchor := at+u*sqrt((r-7)*(r-7)-86*86)
			var foot := axis+Vector2(0,j*86)
			console.rib(foot,anchor,21,console.EDGE,console.BLACK)
			console.edge(foot,anchor,console.BLACK,8)
			console.edge(foot,anchor,MINT if lock>0.95 else console.SCALE,1.8)
			console.screw(anchor,5.4)
		console.rib(axis-h,axis+h,31,console.EDGE,console.BLACK)
		console.edge(axis-h,axis+h,console.BLACK,11)
		console.edge(axis-h+pad,axis+h+pad,console.SCALE,1.6)
		for j in 12:
			var nose := axis+Vector2(0,151-j*28)
			var lit := (j<lock*12)
			var ink := MINT if lit else console.EDGE
			console.edge(nose-Vector2(0,7),nose+Vector2(0,7),ink,3.2)
			if lit: console.halo(nose,23,Color(MINT,0.37))
		for s: int in [-1,1]:
			var v := Vector2(0,s)
			var anchor := axis+v*81+u*45
			var jaw := axis+v*47-u*15
			console.rib(anchor,jaw,39,console.EDGE,console.BLACK)
			console.edge(anchor,jaw,console.BLACK,8)
			console.edge(anchor,jaw,MINT if lock>0.92 else console.EDGE,2)
			console.lamp(jaw-v*14,jaw+v*14,MINT,2.9)
			console.screw(anchor,5.5)

func _readouts(fade: float,route: float) -> void:
	# Display the credited balance rather than a second, simulated payout.
	var ink := Color(MINT,fade)
	var money := Color(GOLD,fade)
	console.stamp_id(Vector2(230,418),Lex.legend("tag_03_initial_berth") if wave==1 else Lex.legend("rtn_docking"),23,ink)
	L.draw(self,Type.display(),Vector2(227,505),Msg.port_view_port,HORIZONTAL_ALIGNMENT_LEFT,352,66,Color(console.FROST,fade))
	var text := L.msg("squad_art_wave")%wave
	L.draw(self,Type.body(),Vector2(230,572),text,HORIZONTAL_ALIGNMENT_LEFT,332,30,ink)
	console.stamp_id(Vector2(1370,418),Lex.legend("credit_balance"),23,ink)
	L.draw(self,Type.body(),Vector2(1370,572),Msg.arrival_credits,HORIZONTAL_ALIGNMENT_LEFT,315,30,ink)
	Chart.coin(self,Vector2(1388,479),money)
	console.stamp_id(Vector2(1420,507),"%02d"%funds,78,money)
	if route<=0.0: return
	var base := Vector2(960,872)
	for j in 15:
		var p := base+Vector2((j-7)*36,0)
		var tone := Color(MINT if j<wave else console.EDGE,route)
		if j+1 in Voyage.BOSS: console.tick(p,7,11,tone)
		else: console.edge(p-Vector2(8,0),p+Vector2(8,0),tone,3)
		if j==wave-1:
			console.halo(p,42,Color(MINT,0.69*route))
			console.tick(p,6,11,Color(console.FROST,route))
	for side: int in [-1,1]:
		var u := Vector2.RIGHT*side
		console.edge(base+u*310,base+u*543,Color(console.EDGE,route),1.6)
	console.flush()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),console.BLACK)
	draw_set_transform((size-FRAME)*0.5)
	var p := ALIGN.lerp(CRADLE,seat)
	var u := elapsed/duration
	var lock := smoothstep(0.28,0.54,u)
	# Clear the text before revealing the underlying labels, and let the
	# ship cross the lower instrument line before illuminating the route.
	var fade := 1.0-smoothstep(0.53,0.69,u)
	var route := fade*smoothstep(0.19,0.32,u)
	var r := lerpf(318,153,seat)
	var angle := (1.0-approach)*(0.7 if wave==1 else -0.96)
	console.halo(p,752,Color("103960c2"),1.68)
	console.collar(p,r,MINT,angle,120)
	for side: int in [-1,1]:
		var a := p+Vector2(side*(r+24),0)
		var b := Vector2(960+side*738,527)
		var elbow := Vector2(960+side*381,527)
		var line := Color(console.EDGE,fade)
		console.edge(b,elbow,line,1.4)
		console.edge(elbow,a,line,1.4)
		console.tick(a,6.2,10.1,Color(MINT,fade))
		console.halo(a,37,Color(MINT,0.5*fade))
		console.arc(p,r+31,Color(console.EDGE,0.61),1.6,side*PI/2-0.69,side*PI/2+0.69)
		console.arc(p,r-42,Color(MINT,0.41),2.2,side*PI/2-0.52+angle,side*PI/2+0.52+angle)
	_rails(p,lock,r)
	console.flush()
	if fade>0.0: _readouts(fade,route)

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
