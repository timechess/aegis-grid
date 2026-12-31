extends Node2D

# Presentation time runs through short local simulation stops and the end of a duel.
const Parts := preload("DuelEffects.gd")
const Duel := preload("res://src/combat/Duel.gd")
const ICE := Color("73edff")
const GREEN := Color("55ffc0")
const VIOLET := Color("b195ff")
const ROSE := Color("ff607a")
const BRIGHT := Color("f5ffff")
const MAX_EVENTS := 24
const COLLAPSE_TIME := 1.18
# Integrate both decays together. At 60 Hz this is the original single
# lerp toward the pre-decay crest, even when a frame is split or skipped.
const ZOOM_FOLLOW := 42.0
const ZOOM_FADE := 13.0
const ZOOM_GAIN := (1.0-exp(-ZOOM_FOLLOW/60.0))/(exp(-ZOOM_FADE/60.0)-exp(-ZOOM_FOLLOW/60.0))

# A fragment's geometry and trajectory are fixed at impact. Only its outline
# repeats the first vertex. Drawing it must never change the face or pivot.
class Piece:
	var face: PackedVector2Array
	var outline: PackedVector2Array
	var center := Vector2.ZERO
	var offset: Vector2
	var drift: Vector2
	var spin: float

	func _init(points: Array[Vector2], angle: float, axis: Vector2, i: int) -> void:
		face = PackedVector2Array(points)
		outline = face.duplicate()
		outline.append(face[0])
		for v in face: center += v
		center /= face.size()
		offset = center.rotated(angle)
		drift = offset.normalized()*(46+i*23%63)-axis*22
		spin = (1.8+i%3)*(1 if i%2==0 else -1)

class Flash:
	var kind: String
	var attached: bool
	var wave: bool
	var large: bool
	var origin: Vector2
	var axis: Vector2
	var tint: Color
	var age := 0.0
	var life: float
	var seed_angle: float
	var facets := 0
	var pieces: Array[Piece] = []
	var angle := 0.0
	var encounter := ""
	var radius := 0.0
	var anchors := PackedVector2Array()
	var bell_link := Vector2.ZERO
	var reduced := false

	func _init(event: String) -> void:
		const ATTACHED := ["pulse","shield","armor","drift"]
		const WAVE := ["boost","pulse","break","win","loss","nova","slam"]
		const LARGE := ["collapse","phase","stagger"]
		kind = event
		attached = event in ATTACHED
		large = event in LARGE
		wave = large or event in WAVE

	func add_piece(points: Array[Vector2]) -> void:
		pieces.append(Piece.new(points,angle,axis,pieces.size()))

var pen := preload("VectorInk.gd").new()
var blasts := MultiMeshInstance2D.new()
var finale := preload("res://src/render/bosses/Finale.gd").new()
# The hull renderer supplies a physical break-up for articulated ships.
# Keep the crack event (sound and impulse), omit only its stock sprite.
const HullHistory := preload("HullHistory.gd")
var plated_bursts: Dictionary[Vector2,HullHistory.Sample] = {}
var events: Array[Flash] = []
var economy := false
var suppress_ram_flash := false
var stop_until := 0
var ready_at := 0
var priority := 0
# Both shield and hull share one camera gate. Enemy impacts are allowed
# every 24 steps, so the next legal hit still changes colour without
# restarting the shake. Neither recoil nor combat timing use this clock.
const HURT_INTERVAL := 42
var next_hurt_kick := 0
var hurt_kick := Vector2.ZERO
var hurt_age := 0.0
var surge := 0.0
var finish_delay := 0.0
var kick := Vector2.ZERO
var pulse_kick := Vector2.ZERO
var pulse_age := 0.0
var trauma := 0.0
var roll := 0.0
var bump := 0.0
var noise := FastNoiseLite.new()
var phase := 0.0
var crest := 0.0
var waves := [Vector4.ZERO,Vector4.ZERO]
var contrast := 0.0
var accent := Color("ffad58")

func _init() -> void:
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://assets/shaders/Blast.gdshader")
	blasts.material = skin
	blasts.multimesh = MultiMesh.new()
	blasts.multimesh.transform_format = MultiMesh.TRANSFORM_2D
	blasts.multimesh.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(348,348)
	blasts.multimesh.mesh = quad
	blasts.multimesh.instance_count = MAX_EVENTS
	blasts.multimesh.visible_instance_count = 0
	# As for the projectile batch, an empty initial MultiMesh has no useful bounds.
	const EDGE := preload("res://src/flight/FlightModel.gd").SECTOR*2
	RenderingServer.canvas_item_set_custom_rect(blasts.get_canvas_item(),true,Rect2(-EDGE,-EDGE,2*EDGE,2*EDGE))
	add_child(blasts)
	noise.seed = 274
	noise.frequency = 1.0
	noise.fractal_octaves = 2

func clear() -> void:
	events.clear()
	blasts.multimesh.visible_instance_count = 0
	waves.fill(Vector4.ZERO)
	contrast = 0.0
	finish_delay = 0
	next_hurt_kick = 0
	reset_motion()
	queue_redraw()
	if hurt_layer: hurt_layer.queue_redraw()

func reset_motion() -> void:
	phase = 0
	trauma = 0
	roll = 0
	crest = 0
	bump = 0
	stop_until = 0
	ready_at = 0
	priority = 0
	hurt_kick = Vector2.ZERO
	hurt_age = 0.0
	surge = 0.0
	kick = Vector2.ZERO
	pulse_kick = Vector2.ZERO

func stopped() -> bool:
	return Time.get_ticks_usec()<stop_until

func _stop(ms: int, rank: int) -> void:
	var now := Time.get_ticks_usec()
	if now<ready_at and rank<=priority: return
	priority = rank
	# A higher-priority cue can interrupt the cooldown, never stack durations.
	stop_until = maxi(stop_until,now+ms*1000)
	ready_at = now+250000

const CRYSTAL := 1
const ECHO := 2
const COMPACT := 4

func receive(kind: String, origin: Vector2, axis: Vector2, tick: int, tuning: Dictionary, charged: bool, through := false, redline := false, facets := 0) -> void:
	var tint := ICE
	var duration := 0.18
	var force := 0.0
	match kind:
		"downbeat":
			# The field draws its own impact. Keep the physical score running.
			if tuning.kick:
				trauma = minf(1.0,trauma+0.52)
				pulse_kick = -axis*3.7
				pulse_age = 0.0
			return
		"phase","stagger","collapse":
			tint = accent if kind!="stagger" else Color("ffdf7f")
			duration = COLLAPSE_TIME if kind=="collapse" else 0.64
			force = 6.2 if kind=="collapse" else 4.5
			if tuning.hitstop: _stop(82 if kind=="collapse" else 42,3)
		"sever","crack":
			tint = Color("ffba64") if kind=="crack" else Color("91e4ff")
			duration = 0.42 if kind=="crack" else 0.31
			force = 2.1
			if tuning.hitstop: _stop(24,1)
		"graze","slipgate","bloom","clock":
			tint = GREEN if kind=="graze" else accent
			duration = 0.25 if kind=="graze" else 0.51
		"weak","blocked":
			tint = Color("ffdd78") if kind=="weak" else Color("8cb5d5")
			duration = 0.18 if kind=="weak" else 0.105
		"nova":
			duration = 0.54
			tint = Color("ffad37")
			force = 5.2
			if tuning.hitstop: _stop(38,2)
		"slam","dash_hit":
			duration = 0.33
			tint = Color("65faff")
			force = 4.5 if kind=="slam" else 2.8
			if kind=="slam" and tuning.hitstop: _stop(50,2)
		"depart","emerge":
			duration = 0.19 if kind=="depart" else 0.27
			tint = Color("4cdafa") if kind=="depart" else Color("5affdc")
		"turn","warp","parry":
			duration = 0.30
			tint = Color("ffca52") if kind=="turn" else Color("a3fffa")
		"gun":
			if tuning.kick: kick = -axis*(1.8 if charged else 2.5)
			return
		"hit":
			if redline: tint = Color("ff9a43")
			elif charged: tint = VIOLET
			duration = 0.135
		"drift":
			tint = Color("a1e3f5")
			duration = 0.26
		"boost":
			tint = GREEN
			force = 1.3
		"shield","armor","break":
			var wounded := kind=="armor" or (kind=="break" and through)
			tint = ROSE if wounded else Color("80caff")
			if kind=="break": duration = 0.32
			if tuning.kick and tick>=next_hurt_kick:
				next_hurt_kick = tick+HURT_INTERVAL
				hurt_kick = -axis*(4.8 if wounded else 1.85)
				hurt_age = 0.0
				if wounded and tuning.hitstop: _stop(28,2)
		"ready":
			tint = VIOLET
			duration = 0.42
		"pulse":
			tint = VIOLET
			duration = 0.34
			force = 5.0
			if tuning.hitstop: _stop(90,1)
			if tuning.kick: surge = 1.0
		"win", "loss":
			duration = 0.35
			finish_delay = 0.30
			tint = ICE if kind=="win" else ROSE
			force = 5.0
		_: return
	if tuning.kick and force>0:
		trauma = minf(1.0,trauma+force*0.155)
		if kind=="boost": crest = -0.026
		elif kind=="pulse": crest = 0.022
		pulse_kick = -axis*force
		pulse_age = 0.0
	if events.size()>=MAX_EVENTS: events.pop_front()
	var fx := Flash.new(kind)
	fx.facets = facets
	fx.origin = origin
	fx.axis = axis
	fx.tint = tint
	fx.life = duration
	fx.seed_angle = float((tick*23)%31)*0.13
	fx.reduced = not tuning.kick
	events.append(fx)
	queue_redraw()
	if hurt_layer: hurt_layer.queue_redraw()

func last_pose(boss: Variant, reduced: bool) -> void:
	if events.is_empty() or events.back().kind not in ["collapse","sever","stagger"]: return
	var fx: Flash = events.back()
	fx.encounter = boss.core.k
	fx.angle = boss.orientation
	fx.reduced = reduced
	if fx.kind=="stagger":
		# A part breaks at its own position. The opening belongs to the
		# stunned core, which may be on the other side of the arena.
		fx.origin = boss.core.p
		fx.radius = boss.core.radius
		return
	if fx.kind=="sever":
		if fx.encounter=="O" and boss.action=="midnight":
			var axis := fx.origin.direction_to(boss.core.p)
			fx.bell_link = boss.core.p-fx.origin-axis*boss.core.radius
		if fx.encounter in ["A","R"] or fx.bell_link!=Vector2.ZERO:
			fx.life = 0.32 if reduced else 0.54
		else:
			fx.life = 0.28 if reduced else 0.42
		return
	if fx.encounter=="D":
		for link: Variant in boss.joints:
			if link.hp>0: fx.anchors.append(link.p)

func advance_fx(dt: float, player: Vector2) -> Vector2:
	finish_delay = maxf(0.0,finish_delay-dt)
	surge = maxf(0,surge-dt*18.0)
	var weight := trauma*trauma
	phase += dt*21.0
	var jitter := Vector2.ZERO
	if weight>0:
		jitter = Vector2(noise.get_noise_1d(phase),noise.get_noise_1d(phase+91.0))*weight*4.6
	roll = noise.get_noise_1d(phase+133.0)*weight*0.006 if weight>0 else 0.0
	trauma = maxf(0,trauma-dt*2.8)
	if bump!=0 or crest!=0:
		var follow := exp(-dt*ZOOM_FOLLOW)
		var fade := exp(-dt*ZOOM_FADE)
		bump = follow*bump + ZOOM_GAIN*(fade-follow)*crest
		crest *= fade
		if absf(bump)<0.00005 and absf(crest)<0.00005:
			bump = 0
			crest = 0
	var offset := jitter+kick
	if pulse_kick!=Vector2.ZERO:
		offset += pulse_kick*cos(pulse_age*53.0)*exp(-pulse_age*19.0)
		pulse_age += dt
		if pulse_age>0.20: pulse_kick = Vector2.ZERO
	if hurt_kick!=Vector2.ZERO:
		offset += hurt_kick*cos(hurt_age*63.0)*exp(-hurt_age*15.0)
		hurt_age += dt
		if hurt_age>=0.22: hurt_kick = Vector2.ZERO
	if kick!=Vector2.ZERO:
		kick *= exp(-dt*43.0)
		if kick.length_squared()<0.0001: kick = Vector2.ZERO
	if not events.is_empty(): _advance_events(dt,player)
	return offset.limit_length(6.0)

func _advance_events(dt: float, player: Vector2) -> void:
	waves.fill(Vector4.ZERO)
	contrast = 0
	var slot := 0
	for i in range(events.size()-1,-1,-1):
		var fx := events[i]
		fx.age += dt
		if fx.age>=fx.life:
			events.remove_at(i)
			continue
		if fx.attached:
			fx.origin = player
		if slot<2 and fx.wave:
			var t := fx.age/fx.life
			var amp := 34.0 if fx.kind=="boost" else 64.0
			var r := lerpf(34,amp*5,sqrt(t))
			if fx.large:
				amp = 93 if fx.kind=="collapse" else 54
				r = lerpf(85,740,sqrt(t))
			if fx.kind=="pulse":
				r = lerpf(158,17,t/0.32) if t<0.32 else lerpf(17,320,sqrt((t-0.32)/0.68))
				if t<0.32: amp = -amp
			waves[slot] = Vector4(fx.origin.x,fx.origin.y,r,amp*(1-t)*(1-t))
			slot += 1
			if fx.kind!="boost": contrast = maxf(contrast,1.0-smoothstep(0.02,0.072,fx.age))
	queue_redraw()
	if hurt_layer: hurt_layer.queue_redraw()

func shatter(d: Duel, heading: float) -> void:
	var fx: Flash = events.back()
	if fx.kind=="win":
		fx.angle = d.aim.angle()
		for sign_x: int in [-1,1]:
			var w := Parts.wing_shape(sign_x,sign_x*Parts.spread(d))
			fx.add_piece([w[0],w[1],w[5]])
			fx.add_piece([w[1],w[2],w[4],w[5]])
			fx.add_piece([w[2],w[3],w[4]])
		var gem := Parts.core_shape()
		for i in 4: fx.add_piece([Vector2.ZERO,gem[i],gem[(i+1)%4]])
	else:
		fx.angle = heading
		for s: int in [-1,1]:
			fx.add_piece([Vector2(12*s,-13),Vector2(39.5*s,13.5),Vector2(36.5*s,24.5),Vector2(13*s,15)])
			fx.add_piece([Vector2(0,-52),Vector2(13.5*s,-12.5),Vector2(0,-16)])
			fx.add_piece([Vector2(0,-16),Vector2(16.5*s,6),Vector2(12.8*s,24),Vector2(0,20.5)])

func _pieces(fx: Flash, a: float, travel: float) -> void:
	if fx.pieces.is_empty(): return
	var size := Vector2.ONE*(0.45+0.55*a)
	var fill := Color(fx.tint.lerp(Color("141632"),travel),a*0.85)
	var rim := Color(fx.tint.lerp(BRIGHT,a),a)
	for piece in fx.pieces:
		var dest := fx.origin+piece.offset+piece.drift*travel
		var rot := fx.angle+travel*piece.spin
		draw_set_transform(dest-(piece.center*size).rotated(rot),rot,size)
		draw_colored_polygon(piece.face,fill)
		draw_polyline(piece.outline,rim,1.9,true)
	draw_set_transform(Vector2.ZERO)

# A small faceted burst, tightly confined to the contact normal. Impact
# speed decays while the bright nose and longer trailing edge separate.
func _sparks(fx: Flash,t: float) -> void:
	var normal := fx.axis.normalized()
	if normal.is_zero_approx(): normal = Vector2.from_angle(fx.seed_angle)
	var a := 1.0-t
	var root := fx.origin
	var power := 1.45
	if fx.reduced: power *= 0.72
	var spread := 1.0-a*a*a
	var peak := 1.0-smoothstep(0.0,0.45,t)
	if not fx.reduced and not economy:
		pen.halo(root,(48+24*spread)*power,Color(fx.tint,a*a*0.73))
	if peak>0.01:
		var side := normal.orthogonal()
		var width := (19+19*peak)*power
		pen.edge(root-side*width,root+side*width,Color(fx.tint,peak*0.49),8*peak+1)
		pen.edge(root-side*width,root+side*width,Color(BRIGHT,peak),2.8)
		pen.edge(root-normal*12,root+normal*23,Color(BRIGHT,peak),2.6)
	if a<0.025: return
	var count := 7
	if economy: count = 4
	for j in count:
		var z := sin(fx.seed_angle+j*2.4)
		var angle := lerpf(-1.28,1.28,float(j)/(count-1))+0.21*z
		var axis := normal.rotated(angle)
		var tip := root+axis*(7+(59+24*z)*power*spread)
		var edge := axis.orthogonal()*(1.2+2.9*a)*power
		var tail := tip-axis*(6+30*a)*power
		var tip_ink := Color(BRIGHT,a)
		var base := Color(fx.tint,a)
		pen.tri(tail,tip-edge,tip+axis*6,Color(fx.tint,0.0),base,tip_ink)
		pen.tri(tail,tip+edge,tip+axis*6,Color(fx.tint,0.0),base,tip_ink)
		pen.edge(tip-axis*13*a,tip,tip_ink,1.3+1.3*a)

# Two thin, edge-on flares. The departing slit contracts, the landing
# opens in the direction of travel. Leave the hull centre unobstructed.
func _seam(fx: Flash, t: float) -> void:
	var arriving := fx.kind=="emerge"
	var a := 1.0-t
	var side := fx.axis.orthogonal()
	var base := fx.origin+fx.axis*5.0
	var arc := (1.0-a*a) if arriving else a*a
	var width := 65.0 if fx.reduced else 56.0+60.0*arc
	var depth := 11.0 if fx.reduced else 12.0+13.0*arc
	var ink := fx.tint
	var fade := Color(ink,0)
	var rim := PackedVector2Array()
	for j in 29:
		var phi := PI*(j/28.0-0.5)
		rim.append(base+side*width*sin(phi)+fx.axis*depth*cos(phi))
	var strength := 0.7 if fx.reduced else 1.0
	draw_colored_polygon(rim,Color(ink,0.24*a*strength))
	for glow in 3:
		draw_polyline(rim,Color(ink,(0.05+glow*0.065)*a*strength),float(25-10*glow),true)
	draw_polyline(rim,Color(BRIGHT,a*strength),2.3,true)
	if fx.reduced: return
	for sign_side: int in [-1,1]:
		var wing := side*sign_side
		var spoke := base+wing*(35+24*arc)
		var peak := spoke+fx.axis*(54.0+49.0*arc)
		draw_polygon(PackedVector2Array([base+wing*11,peak,base+wing*width]),PackedColorArray([Color(ink,0.48*a),fade,fade]))
		for j in 4:
			var tail := spoke+wing*j*10
			var head := tail+fx.axis*(26+(106-18*j)*arc)
			# Submit the triangle directly. Its base can vanish on the last fade frame.
			pen.tri(tail-wing*3*a,head,tail+wing*3*a,Color(ink,0.9*a),fade,Color(BRIGHT,a))
			pen.disc(head,1.9*a,Color(BRIGHT,a))

# Keep the contact flash on the target and eject metal along its tangent.
func _ram_contact(fx: Flash, t: float) -> void:
	var p := fx.origin
	var flash := exp(-7.0*t)
	pen.halo(p,96*flash,Color(ICE,flash*0.75))
	pen.disc(p,12*flash,Color(BRIGHT,flash))
	var fade := 1.0-t
	for i in (12 if economy else 26):
		var side := 1 if i%2 else -1
		var axis := fx.axis.rotated(side*PI*0.5+0.61*sin(i*4.5+fx.seed_angle))
		var q := p+axis*(15+(89+54*sin(i*7.2))*(1-exp(-5*t)))
		var tip := q+axis.rotated(t*3)*23*fade
		var wing := (tip-q).orthogonal()*0.22
		var tone := Color(ICE if i%3 else Color("e79352"),fade)
		pen.tri(q,q.lerp(tip,0.3)+wing,tip,Color("101d29",fade),tone,Color(BRIGHT,fade))
		pen.tri(q,q.lerp(tip,0.3)-wing,tip,tone,Color("354f6c",fade),tone)

func _round_impact(fx: Flash, t: float) -> void:
	var spread := 1.0-exp(-5*t)
	var fade := 1.0-t
	var axis := fx.axis.normalized()
	if fx.facets&ECHO:
		for j in 2:
			var theta := axis.angle()
			pen.arc(fx.origin+axis*13*j,14+spread*38,Color(VIOLET,fade*0.78),2.2,theta-0.93,theta+0.93)
	if fx.facets&CRYSTAL:
		for i in (5 if fx.facets&COMPACT or economy else 11):
			var dir := axis.rotated(1.57*sin(i*2.31+fx.seed_angle))
			var p := fx.origin+dir*spread*(51+27*cos(i*8.9))
			var spin := dir.rotated(3.5*t)
			var wing := spin.orthogonal()*4*fade
			var end := p+spin*19*fade
			pen.tri(p-wing,p+wing,end,Color("278da0",fade),Color("7dffdc",fade),Color(BRIGHT,fade))
			pen.edge(p+wing,end,Color(BRIGHT,fade),1.4)

func _draw() -> void:
	pen.c = self
	pen.pixel = clampf(1.0/maxf(0.01,get_screen_transform().x.length()),0.8,2.4)
	var count := 0
	# Give the most recent kill full geometry. Older blasts retain their
	# shock fronts and fading cores, even in the 1500-projectile stress sample.
	for index in range(events.size()-1,-1,-1):
		var fx := events[index]
		var t := fx.age/fx.life
		var a := 1.0-t
		var spread := 1.0-a*a
		var p := fx.origin
		var c := fx.tint
		var dir := fx.axis
		var angle := dir.angle()
		match fx.kind:
			"phase","stagger","collapse","sever","crack":
				if fx.kind=="crack" and plated_bursts.has(p): continue
				pen.flush()
				if fx.kind=="stagger" and fx.radius>0:
					var reach := fx.radius+23+a*a*(49 if fx.reduced else 153)
					for j in 4:
						var v := Vector2.from_angle(PI*0.25+j*PI/2)
						var tip := p+v*reach
						var wing := v.orthogonal()*27
						var arc := PackedVector2Array([tip+wing+v*21,tip,tip-wing+v*21])
						draw_polyline(arc,Color("070d1d",0.80*a),9.0,true)
						draw_polyline(arc,Color(c,a),5.2,true)
						pen.edge(tip,tip+v*37*a,Color(BRIGHT,a),2.9)
					continue
				if fx.kind=="sever" and fx.encounter!="":
					finale.sever(self,fx.encounter,p,angle,t,fx.reduced,fx.bell_link)
					continue
				if fx.kind=="collapse" and fx.encounter!="":
					finale.render(self,fx.encounter,p,fx.angle,t,fx.anchors,fx.reduced)
				var large := fx.large
				var scale := (1.55 if fx.kind=="collapse" else 1.40) if large else 0.64
				if fx.reduced: scale *= 0.54
				var radius := (16+137*spread)*scale
				blasts.multimesh.set_instance_transform_2d(count,Transform2D(0.0,p).scaled_local(Vector2.ONE*scale))
				blasts.multimesh.set_instance_color(count,Color(c,a))
				count += 1
				pen.edge(p-Vector2.RIGHT*radius*2,p+Vector2.RIGHT*radius*2,Color(c,0.42*a*a),maxf(1.0,a*9))
				for i in (32 if large and not fx.reduced and fx.encounter.is_empty() else 11):
					var v := Vector2.from_angle(i*2.4+fx.seed_angle)
					var rad := radius*(0.58+0.12*((i*7)%10))
					var pos := p+v*rad
					var end := pos+v*(17+36*(i%4))*a*a*scale
					pen.edge(pos,end,Color(c,a*0.42),1+5*a)
					pen.edge(pos.lerp(end,0.30),end,Color(BRIGHT,a),1.5)
					# A rigid shard spins as a unit. Rotating just its base
					# makes all three vertices collinear at a quarter turn.
					if large and i%2==0 and a>0.035:
						var shard := v.rotated(t*(2+i%4))
						var n := shard.orthogonal()*a*9
						pen.tri(pos-n,pos+n,pos+shard*26*a,Color(c,0.64*a),Color(c,0.64*a),Color(c,0.64*a))
				for i in 9:
					var theta := i*TAU/9.0+t*0.76
					pen.arc(p,radius,Color(c,a),1+a*3,theta,theta+0.43*a+0.14)
					if large: pen.arc(p,radius*1.52,Color(BRIGHT,0.6*a*a),1.8,theta,theta+0.54)
			"graze":
				for j in 5:
					var v := dir.rotated(0.21*(j-2))
					var dest := p+v*(19+spread*(24+j*12))
					pen.edge(dest,dest+v*27*a,Color(c,a),1.0+a*2)
			"slipgate","clock","bloom":
				for i in 6:
					var start := angle+i*TAU/6-0.76*t
					pen.arc(p,22+154*spread,Color(c,a),1.3+4*a,start,start+a*0.74)
			"blocked":
				pen.arc(p-dir*32,33+spread*8,Color(c,a),2+a*3,angle-0.71,angle+0.71)
				for side: int in [-1,1]:
					var q := p+dir.orthogonal()*side*39*spread
					pen.edge(q,q+dir*13*a,Color(BRIGHT,a),1.8)
			"nova":
				# Three broken arcs trace the real area of the third hit.
				var extent := 175.0*(1-exp(-8*t))
				for j in 3:
					var start := fx.seed_angle+j*TAU/3.0
					pen.arc(p,extent,Color("ffbd62",a*0.84),2+2*a,start,start+1.62)
					if not fx.reduced and not economy:
						pen.arc(p,extent*0.88,Color(BRIGHT,0.46*a),2,start+0.28,start+1.38)
				# The instance colour selects the faceted shock in the shared batch.
				blasts.multimesh.set_instance_transform_2d(count,Transform2D(0.0,p).scaled_local(Vector2.ONE*1.45))
				blasts.multimesh.set_instance_color(count,Color(1,0,1,a))
				count += 1
				for j in (8 if fx.reduced else 16):
					var v := Vector2.from_angle(fx.seed_angle+2.4*j)
					var r := 14+((j*43)%111+90)*spread
					var end := p+v*r+v.orthogonal()*sin(j*7.1)*t*21
					var root := end-v*(3+29*a*a)
					var edge := v.orthogonal()*(0.8+2.6*a)
					pen.tri(root+edge,root-edge,end,Color("c67e3f",a*0.74),Color("c67e3f",a*0.74),Color("c67e3f",a*0.74))
					pen.edge(root.lerp(end,0.28),end,Color("fff3cd",a),1.1+1.2*a)
			"slam","dash_hit":
				var r := 17+spread*(154 if fx.kind=="slam" else 99)
				_sparks(fx,t)
				if not fx.reduced and not suppress_ram_flash: _ram_contact(fx,t)
				# A pair of swept pressure fronts with a gap on the ship side.
				for side: int in [-1,1]:
					var start := angle+side*(0.69+0.33*t)
					var end := start+side*1.95*a
					pen.arc(p,r,Color(c,a*a*0.36),2+13*a,start,end)
					pen.arc(p,r,Color(BRIGHT,a),1+3*a,start,end)
					pen.arc(p,r*0.78,Color(c,a*0.72),1+3*a,start,end)
					for i in 4:
						var n := Vector2.from_angle(start+side*i*0.48)
						pen.edge(p+n*r*0.87,p+n*r*(1.02+0.31*a),Color(c,a),2*a+1)
			"turn":
				# Leave a cut star at the bend while the gilded wings travel on.
				for j in 4:
					var axis := dir.rotated(0.7854+PI*0.5*j)
					var length: float = (46.0 if fx.reduced else 48.0+56*spread)*a
					var base := p+axis*(14+24*t)
					if length<0.3: continue
					pen.tri(base-axis.orthogonal()*6,base+axis*length,base+axis.orthogonal()*6,Color(c,0.78*a),Color(c,0.78*a),Color(c,0.78*a))
					pen.edge(base,base+axis*length*0.75,Color(BRIGHT,a),3.8*a)
			"depart","emerge":
				pen.flush()
				_seam(fx,t)
			"warp","parry":
				for i in 3:
					var r := 33+spread*(96 if fx.kind!="parry" else 24)-i*8
					pen.arc(p,r,Color(c,a*(1.0-i*0.28)),1+3*a,angle-1.28,angle+1.28)
			"hit","weak":
				if fx.kind=="weak":
					# A cut gold star reads differently from an incoming circular shot.
					var flare := Color("ffbf4e",a)
					var light := Color("fff5ce",a)
					for i in 4:
						var ray := Vector2.from_angle(angle+PI/2*i)
						var edge := ray.orthogonal()*(2.0+3.8*a)
						var reach := (20.0 if i%2==0 else 47.0)*a
						pen.tri(p-edge,p+edge,p+ray*reach,light,light,flare)
						pen.arc(p,6+spread*28,flare,1.8,ray.angle()-0.47,ray.angle()+0.47)
				if fx.facets and not fx.reduced: _round_impact(fx,t)
				_spall(fx,t)

			"drift":
				for side: int in [-1,1]:
					var arc := angle+side*PI/2
					pen.arc(p,68+spread*42,Color(c,a),1+3*a,arc-0.55*a,arc+0.55*a)
			"boost":
				var arc := 1.22*a
				for side: int in [-1,1]:
					var from := angle+side*2.1
					pen.arc(p,32+spread*62,Color(c,a*0.78),1+2*a,from-arc*0.45,from+arc*0.45)
			"ready":
				for i in 8:
					var dir_in := Vector2.from_angle(angle+i*TAU/8)
					var tip := p+dir_in*(22+106*a*a)
					pen.edge(tip,tip+dir_in*29*a,Color(c,a),3)
					pen.disc(tip,3*a,Color(BRIGHT,a))
			"pulse":
				var r := lerpf(82.0,17.0,minf(t*3.2,1.0)) if t<0.32 else 17.0+116*smoothstep(0.32,1.0,t)
				for i in 6:
					var start := angle+i*TAU/6+t*0.6
					pen.arc(p,r,Color(c,a),1.5+3*a,start,start+0.80)
					var v := Vector2.from_angle(start)
					pen.edge(p+v*r,p+v*(r+15*a),Color(BRIGHT,a),2.3)
				pen.disc(p,23*a,Color(c,0.3*a))
			"win","loss":
				blasts.multimesh.set_instance_transform_2d(count,Transform2D(0.0,p))
				blasts.multimesh.set_instance_color(count,Color(c,a))
				if count==0:
					pen.flush()
					_pieces(fx,a,spread)
					_fracture(fx,a,spread,13,25)
				count += 1
	pen.flush()
	blasts.multimesh.visible_instance_count = count

func _fracture(fx: Flash, a: float, spread: float, count: int, radius: float) -> void:
	for i in count:
		var v := Vector2.from_angle(fx.seed_angle+i*TAU/count)
		var speed := 36+((i*41)%73)
		var p := fx.origin+v*(radius+speed*spread)-fx.axis*spread*17
		var shard := v.rotated(spread*(i%5-2)*1.2)
		var edge := shard.rotated(PI/2)*(3+8*a)
		if i%3==1 and a>0.04:
			pen.tri(p-edge,p+edge,p+shard*(10*a),Color(fx.tint,0.55*a),Color(fx.tint,0.55*a),Color(fx.tint,0.55*a))
		pen.edge(p-edge,p+edge,Color(fx.tint,a),1.2+1.5*a)
		if i%2==0: pen.edge(p+edge,p+edge-shard*9,Color(BRIGHT,a*0.8),1.6)

# Put the brief loss cue above the pilot's own salvo and below incoming
# rounds. It has the same event list, pause behaviour and lifetime as the
# rear layer; it cannot replay a hit or advance a second clock.
var hurt_layer: Node2D

func mount_hurt(world: Node) -> void:
	hurt_layer = Node2D.new()
	world.add_child(hurt_layer)
	hurt_layer.draw.connect(_draw_hurt)

func _draw_hurt() -> void:
	pen.c = hurt_layer
	pen.pixel = clampf(1.0/maxf(0.01,hurt_layer.get_screen_transform().x.length()),0.8,2.4)
	for fx in events:
		if fx.kind in ["shield","armor","break"]:
			_pressure(fx,fx.age/fx.life)
	pen.flush()
	pen.c = self

# Only live shields can carry an unbroken arc. Keep it inside the same
# physical ring as DiegeticHUD. Fuel and heat sit nine units farther out.
const BLOCK_HALF_ANGLE := deg_to_rad(41.0)
const BREAK_FLASH := 2.0 / 60.0

func _pressure(fx: Flash, t: float) -> void:
	var dir := fx.axis.normalized()
	if dir.is_zero_approx(): return
	var reduced := fx.reduced or economy
	var less := 0.53 if reduced else 1.0
	match fx.kind:
		"armor": _armor_hit(fx, dir, t, less, reduced)
		"break": _shield_break(fx, t, dir, Duel.HIT_RADIUS, less, reduced)
		"shield": _shield_hit(fx, dir, t, less)

func _shield_hit(fx: Flash, dir: Vector2, t: float, less: float) -> void:
	var fade := (1.0-smoothstep(0.23, 0.98, t))*less
	var peak := (1.0-smoothstep(0.1, 0.64, t))*less
	var crest := lerpf(0.06, 0.61, 1.0-exp(-t*5.3))
	var tint := Color("1cadfa")
	var glass := Color("72fff7")
	var count := 12 if economy else 22
	for side: int in [-1, 1]:
		var prev := Vector2.ZERO
		var prior_light := Color.TRANSPARENT
		var prior_inset := Vector2.ZERO
		for i in count+1:
			var u := float(i)/count
			var angle := BLOCK_HALF_ANGLE*u
			var n := dir.rotated(side*angle)
			var lip := fx.origin+n*(Duel.HIT_RADIUS-0.9)
			var wave := exp(-absf(angle-crest)*12.0)
			var fall := (1.0-smoothstep(0.68,1.0,u))*(1.0-smoothstep(crest+0.04,crest+0.33,angle))
			var contact := (1.0-smoothstep(0.0,0.39,angle))*peak
			var depth := 5.0+9.0*contact+4.0*wave
			var inset := lip-n*depth
			var light := Color(glass,fade*fall*(0.73+0.27*wave))
			if i>0:
				var dark := Color(tint,0.0)
				pen.tri(prev,lip,inset,prior_light,light,dark)
				pen.tri(prev,inset,prior_inset,prior_light,dark,dark)
				var line := Color(glass.lerp(BRIGHT,0.31+0.62*contact),fade*fall)
				pen.edge(prev,lip,line,3.6+2.1*contact+1.3*wave)
				if contact>0.03: pen.edge(prev-n*4.6,lip-n*4.6,Color(BRIGHT,contact),1.6)
			prev = lip
			prior_light = light
			prior_inset = inset

# Flash only the struck plates. The bank shader catches the highlights on
# the actual wing geometry. These three broken red strokes sit below it.
func _armor_hit(fx: Flash, dir: Vector2, t: float, less: float, reduced: bool) -> void:
	var p := fx.origin
	var at := p+dir*(Duel.HIT_RADIUS-11.0)
	var fade := (1.0-smoothstep(0.23,0.98,t))*less
	var peak := (1.0-smoothstep(0.09,0.52,t))*less
	var progress := 1.0-exp(-t*4.3)
	var white := Color("f0f8ff")
	var steel := Color("8eabce")
	var alarm := Color("e82049")
	for j in range(-1,2):
		var angle := dir.angle()+j*0.53
		var span := 0.195 if j!=0 else 0.221
		pen.arc(p,37.0,Color("280a19",0.96*fade),10.0,angle-span,angle+span)
		pen.arc(p,37.0,Color(alarm,fade),7.2,angle-span,angle+span)
		pen.arc(p,34.8,Color("ff8087",0.96*fade),2.0,angle-span,angle+span)
		var v := Vector2.from_angle(angle+span)
		pen.edge(p+v*33.1,p+v*39.0,Color("ef4966",fade),1.9)
	pen.halo(at,42.0,Color(white,0.56*peak))
	for side: int in [-1,1]:
		var knee := at+dir*3.0+dir.orthogonal()*side*12.0
		var end := at-dir*9.0+dir.orthogonal()*side*(25.0 if side==1 else 20.0)
		pen.edge(at+dir*6.0,knee,Color(white,peak),3.3)
		pen.edge(knee,end,Color(steel,peak),2.5)
	for i in (4 if reduced else 9):
		var tilt := sin(i*5.67+fx.seed_angle)
		var axis := dir.rotated((1.0 if i%2 else -1.0)*(0.49+0.66*tilt+0.07*(i%4)))
		var distance := (40.0+24.0*sin(2.31*i)+4.7*i)*progress
		var head := at+axis*distance
		var tail := head-axis*minf(distance,8.0+3.3*(i%5))
		var across := axis.orthogonal()*(1.01+1.04*peak)
		pen.tri(head-across,head+across,tail,Color(white,fade),Color(steel,fade),Color(steel,0.0))
		pen.edge(head,head.lerp(tail,0.52),Color(white,fade),2.17)

func _shield_break(fx:Flash,t:float,dir:Vector2,r:float,less:float,reduced:bool)->void:
	var p:=fx.origin
	var fresh := fx.age<=BREAK_FLASH+0.000001
	var fade := (1.0-smoothstep(0.18,0.87,t))*less
	if fade<0.001: return
	var release := 1.0-exp(-maxf(0.0,t-0.062)*9.6)
	var ice := Color("ffffff") if fresh else Color("c2ceda")
	var silver := Color("e4f0ff") if fresh else Color("93a0b3")
	var slate := Color("738294") if fresh else Color("455368")
	var deep := Color("222839")
	# The opening stays black. A pair of small red failure marks follows
	# the two broken ends instead of drawing a new ring around the pilot.
	for sign_: int in [-1,1]:
		var n := dir.rotated(0.43*sign_)
		var angle := n.angle()
		var gap := Color("c22543",fade*0.98)
		pen.arc(p,r-2.0,gap,4.7,angle-0.16,angle+0.16)
		pen.edge(p+n*(r-9.0),p+n*(r+2.0),gap,3.1)
		# Connect each peeling plate to a crack at the old shield radius.
		# Once separated, the origin goes completely dark.
		var foot := p+n*(r-2.0)
		for i in 8:
			var sweep := (0.55+0.134*i)*sign_
			var tooth := dir.rotated(sweep)
			var nick := p+tooth*(r+float((i*7)%5)-2.0)
			var strength := 1.0 if fresh else 0.86*(1.0-smoothstep(0.10,0.33,t))
			pen.edge(foot,nick,Color(ice,strength*less),4.5 if i<5 else 2.1)
			foot = nick
		if fresh:
			var crack := p+dir*(r-10.0)
			var kink := p+dir.rotated(sign_*0.16)*(r+3.5)
			var cap := p+n*(r-2.0)
			pen.edge(crack,kink,Color(ice,less),3.45)
			pen.edge(kink,cap,Color(ice,less),2.65)
	# Tear the longer, rolled plate from the side without an engine lug.
	# A short top edge, a turned side fragment and a heel travel separately.
	for j in 4:
		var angular:float=[-.65,-1.36,.88,1.88][j]
		var span:float=[.94,.45,.71,.93][j]
		var turn:float=[.42,-1.34,-.91,1.29][j]
		var n:=dir.rotated(angular)
		var side:=n.rotated(.5*PI)
		var travel:=release*(.61+.39*less)
		var dist:float=[77.,95.,101.,63.][j]
		var skid:float=[-14.,-19.,-41.,23.][j]
		var pivot:=p+n*(r+travel*dist)+side*travel*skid
		# Keep a clear corridor through the wound and outside the barrels.
		if j==2:pivot+=dir*36.*travel
		if j==0:pivot-=dir*10.*travel
		var normal:=n.rotated(turn*(.81*travel+t*1.93))
		var tangent:=normal.rotated(PI*.5)
		var w:=r*span*.5*(1.-.30*t)
		var depth:float=[12.,8.,11.,7.][j]
		var thick:=normal*depth*(1.-.63*t)
		var a:=pivot-tangent*w-normal*(w*.21)
		var b:=pivot+normal*(w*.19)
		var c:=pivot+tangent*(w*1.07)-normal*(w*.22)
		var d:=pivot+tangent*(w*.34)-thick*1.27
		var e:=a-thick*1.87+tangent*(.64*w)
		var g:=pivot-tangent*(w*.3)-thick*.52
		var cold:=Color(ice,fade)
		var rim:=Color(silver,fade*.92)
		var glass:=Color(slate,.77*fade)
		var edge:=Color(deep,.45*fade)
		if fresh: pen.halo(pivot,42.,Color(ice,0.41*less))
		pen.tri(a,b,g,cold,rim,glass)
		pen.tri(b,c,d,cold,rim,edge)
		pen.tri(b,g,d,rim,glass,edge)
		pen.tri(a,e,g,rim,Color(deep,.18*fade),glass)
		pen.edge(a,b,cold,4.55)
		pen.edge(b,c,rim,3.8)
		pen.edge(c,d,cold,2.05)
		pen.edge(a,e,rim,1.89)
		pen.edge(d,g,Color(slate,fade),1.83)
		if j==0 or j==2:
			var chip:=c+tangent*(12.+6.*travel)-thick*.61
			pen.tri(c+thick*.3,d+tangent*w*.65,chip,Color(silver,.0),Color(slate,.47*fade),cold)
			var cut := Color("b81e3a",fade)
			pen.edge(b,g,cut,2.67)
			pen.edge(g,e,cut,2.1)
		if not reduced:
			for i in 3:
				var v:=n.rotated((i-1)*.33+sin(j+i*2.72)*.21)
				var center:=p+v*(r+travel*(114.+55.*sin(i*4.13+j)))
				var strut:=v.orthogonal()*(2.+(i%4)*2.13)*(1.-t)
				var tail:=center-v*(29.+17.*cos(i*1.37))*release
				pen.tri(center-strut,center+strut,tail,Color(ice,fade),Color(silver,fade),Color(slate,0.))
				pen.edge(center-strut,center+strut,Color(ice,.92*fade),2.2)
	# A through-hit costs armour as well. Keep the marker inside the
	# struck side. A clean shield break never gets this extra mark.
	if fx.tint.r>0.8:
		pen.arc(p,r-15.0,Color("ba1738",fade),4.0,dir.angle()-0.29,dir.angle()+0.29)

func _spall(fx:Flash,t:float)->void:
	var p:=fx.origin
	var dir:=fx.axis.normalized()
	if dir.is_zero_approx():return
	var n:=dir.orthogonal()
	var less:=.39 if fx.reduced else 1.
	var cold:=fx.tint.b>fx.tint.r
	var hue:=Color("89faff") if cold else Color("ffb04f")
	var tone:=Color("409adf") if cold else Color("ff5923")
	var fade:=(1.-smoothstep(.14,.99,t))*less
	var peak:=(1.-smoothstep(.05,.51,t))*less
	var shift:=1.-pow(1.-t,3.)
	var bright:=Color("fff5c5")
	pen.halo(p,75.,Color(tone,.65*peak))
	for j:int in [-1,1]:
		var end:=p+n*j*(15.+24.*shift)+dir*5.
		pen.tri(p-dir*4.2,p+dir*7.,end,Color(hue,peak),Color(BRIGHT,peak),Color(hue,.0))
		pen.edge(p,p.lerp(end,.63),Color(hue,peak),1.68)
	for i in (3 if fx.reduced else 10):
		var k:=sin(6.681*i+fx.seed_angle*41.)
		var axis:=dir.rotated((1. if i%2 else -1.)*(.22+.145*i+k*.17))
		var tail:=p+axis*shift*(3.+i*.85)
		var q:=p+axis*shift*(38.+15.*k+i*3.61)
		var w:=axis.orthogonal()*(1.4+peak*.89)*(1.-.47*t)
		var flare:=bright if i%3==0 else hue
		pen.tri(q-w*.26,q+w*.26,tail,Color(flare,fade),Color(flare,fade),Color(tone,.0))
		pen.edge(q,q.lerp(tail,.19),Color(flare,fade),1.55)
