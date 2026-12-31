extends RefCounted

const Exhaust := preload("res://src/build/TrailControl.gd")
const S := preload("ModuleState.gd")
const Unit := Exhaust.Unit
const Mark := preload("GrowthArt.gd")
const Face := preload("FireControlArt.gd")
const Weapon := preload("WeaponArt.gd")
const GOLD := Color("f4c285")
const BRONZE := Color("cd8457")
const SEA := Color("80c4bc")
const SILVER := Color("c5e1e8")
const DEEP := Color("0e2132")
const ICE := Color("def7ff")

static func clamp_mark(c: Node2D,at: Vector2,radius: float,tone: Color,phase: float,open := false) -> void:
	for side in 2:
		var a := phase+PI*side
		var v := Vector2.from_angle(a)
		var r := radius+(12 if open else 0)
		c.draw_arc(at,r,a-0.33,a+0.33,16,DEEP,6,true)
		c.draw_arc(at,r,a-0.33,a+0.33,16,tone,3.7,true)
		for dir: int in [-1,1]:
			var edge := v.rotated(0.33*dir)
			Face.plate(c,at+edge*(r+6),at+edge*(r-12),4.3,tone)

static func guidance(c: Node2D,q: Exhaust) -> void:
	var state: int = q.fx.panel[S.GUIDE]
	var elite := state>2
	if elite: state -= 2
	if state:
		var v := -q.ship.heading
		for side: int in [-1,1]:
			var axis := v.rotated(0.44*side)
			var at := q.ship.pos+axis*74
			Face.plate(c,at-axis*29,at+axis*19,5.7,GOLD if state==2 else BRONZE,elite)
			if elite: Face.plate(c,at+axis*4,at+axis.rotated(side*.75)*23,3.7,ICE)
		if state==2: Mark.gem(c,q.ship.pos+v*74,v,ICE,6.8)
	var marked: Unit
	for cloud: Variant in q.lab.trail.clouds:
		var seg: Variant = cloud.segment
		if seg.track<=0 or cloud.through or seg.fade>=0 or not seg.target: continue
		if seg.target==marked or seg.target.hp<=0 or seg.target.guard>0: continue
		marked = seg.target
		var turn := marked.p.angle_to_point(cloud.center)
		clamp_mark(c,marked.p,marked.radius+24,GOLD,turn)
		var life := clampf(seg.track/90.,0.,1.)
		# Single winch mouth, no additional projectile or straight line
		# that could be mistaken for the path of a turning cloud.
		var spool := marked.p+Vector2.from_angle(turn)*(marked.radius+32.)
		c.draw_circle(spool,12.,DEEP)
		c.draw_arc(spool,11.,turn,turn+TAU*life,26,ICE if elite else GOLD,3.,true)
		Mark.gem(c,spool,Vector2.from_angle(turn+life*PI),GOLD,6.5)
		if elite: c.draw_arc(spool,16.,turn-.95,turn+.95,12,GOLD,2.2,true)

static func draw(c: Node2D,q: Exhaust) -> void:
	var now := q.now
	if q.r.has(120): guidance(c,q)
	if q.r.has(93):
		var stored := floori(q.r.progress.get("93:",0.0))
		meter(c,q.ship.pos,stored)
	for f in q.rings:
		var pos: Vector2 = f.pos
		var t: float = (f.end-now)/240.0
		preload("HeavyArt.gd").gate(c,pos,t,f.left>=0)
		var nearest: Unit = q.fx.nearest(q.ship.pos)
		if nearest:
			var v := pos.direction_to(nearest.p)
			Face.plate(c,pos+v*121,pos+v*160,9,SEA)

static func meter(c: Node2D,pos: Vector2,stored: int) -> void:
	for i in 3:
		var point: Vector2 = pos+Vector2(i*21-21,-70)
		c.draw_circle(point,10,DEEP)
		if stored>i: flare(c,point,22,GOLD,0.55)
		chip(c,point,Vector2(4,14),7,CORE if stored>i else Color("547488"))

static func ray(c: Node2D,f: Dictionary,alpha: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var ink := Color(f.color,alpha)
	match int(f.kind):
		93: counter(c,f,(1-alpha)*f.life/60.0,steady)
		97: nova(c,f,1-alpha,steady)
		120:
			if f.has("target"):
				if f.target.hp<=0 or f.target.guard>0: return
				a = f.target.p
			clamp_mark(c,a,f.radius+alpha*42,ink,0.65)

const CORE := Color("fff9d5")
const COPPER := Color("e56932")

static func flare(c: Node2D,at: Vector2,r: float,tint: Color,alpha: float) -> void:
	if r<1 or alpha<0.01: return
	for i in range(8,0,-1):
		c.draw_circle(at,r*i/8.,Color(tint,alpha*(1.-i/9.)*0.3))

static func chip(c: Node2D,at: Vector2,d: Vector2,width: float,tint: Color) -> void:
	if width<0.18 or d.length_squared()<0.2 or tint.a<0.015: return
	var n := d.normalized().orthogonal()*width
	c.draw_colored_polygon(PackedVector2Array([at-d*0.24,at+n,at+d,at-n]),tint)

static func sparks(c: Node2D,at: Vector2,age: float,angle: float,force: float,steady: bool) -> void:
	if age<0 or age>=0.28: return
	var alpha := 1.-smoothstep(0.015,0.28,age)
	var light := alpha*(0.36 if steady else 1.)
	flare(c,at,force*(68+age*360),COPPER,0.77*light)
	flare(c,at,force*48,CORE,light)
	for i in int(force*30):
		var d := Vector2.from_angle(angle+sin(i*8.71)*1.38+cos(i*5.41)*0.48)
		var speed := (800.+560.*sin(i*1.87))*force
		var dist := speed*(1.-exp(-4.*age))*0.25
		chip(c,at+d*dist,d*(8.+speed*0.045)*alpha,(2.6+1.4*cos(i*2.7))*alpha,Color(GOLD if i%2 else CORE,alpha))
	for i in 4:
		var axis := Vector2.from_angle(angle+i*PI*0.5)
		chip(c,at,axis*exp(-age*17.)*force*(124 if i%2 else 188),6.*alpha,Color(CORE,light))

# Three pieces come together only on the third intercept. Keep the
# first two cues short, like the original counter, with no aimed flash.
static func furnace(c:Node2D,at:Vector2,axis:Vector2,phase:float,k:float,elite:bool,steady:bool,released:bool)->void:
	var ink:=Ink.new()
	ink.c=c
	var less:=.46 if steady else 1.
	var pull:=smoothstep(.0,1.0,phase)
	var alpha:=1.-smoothstep(.0,.205,phase) if released else 1.
	if alpha<.007:return
	var slip:=1.-exp(-13.*phase) if released else 0.
	var snap:=1. if released else pow(phase,2.3)
	var radius:=lerpf(90.+k*23.,20.,pull) if not released else 20.+slip*16.
	var glow:=Color("f15b15")
	var foil:=Color("ffcd72")
	var hot:=Color("fff7c3")
	var slate:=Color("2b2531")
	var gold:=Color("ef9539")
	var strength:=(.32+.62*snap)*less*alpha*(.72 if released else 1.0)
	ink.halo(at,87.+k*42.,Color(glow,.84*strength))
	ink.halo(at,37.+22.*snap,Color(foil,.8*strength))
	if not released:
		for i in (5 if steady else 14):
			var a:=float(i)*2.39996+pull*.93
			var phi:=fposmod(phase*1.72+i*.348,1.)
			var dir:=Vector2.from_angle(a)
			var tip:=at+dir*(9.+(1.-phi)*radius*1.22)
			var q:=tip+(dir-dir.orthogonal()*.47)*phi*(29.+k*24.)
			var n:=dir.orthogonal()*(.92+1.27*phi)
			var weight:=sin(phi*PI)*(.53+.47*pull)
			ink.tri(tip-n,tip+n,q,Color(hot,weight),Color(foil,weight),Color(glow,0.))
	for j in 3:
		var a:=TAU*j/3.+(axis.angle()+PI if released else 1.29*pull)
		var n:=Vector2.from_angle(a)
		var d:=n.orthogonal()
		var p:=at+n*radius
		# Once fired, the third jaw is the flat breech. The other
		# two unfold towards the victim. No arrow points backwards.
		if released and j==0:
			var back := at-axis*(23.0+5.0*slip)
			var wing := axis.orthogonal()
			var seam := back-axis*5.4
			for sign_: int in [-1,1]:
				var base := back+wing*sign_*19.0
				var rib := seam+wing*sign_*13.0
				var apex := base+axis*24.0-wing*sign_*9.0
				ink.tri(back,base,apex,Color(DEEP,alpha),Color(GOLD,alpha),Color(COPPER,alpha))
				ink.tri(back,base,rib,Color(COPPER,alpha),Color(BRONZE,alpha),Color(DEEP,alpha))
				ink.edge(rib,base,Color(foil,alpha),2.2)
				ink.edge(base,apex,Color(hot,alpha),2.8)
			ink.edge(seam-wing*13.0,seam+wing*13.0,Color(GOLD,alpha),3.6)
			continue
		# Thin dark back edge and one folded brass face. The tips
		# close inwards. Their release follows the outgoing heat.
		var w:=(.67+.33*snap)*(1.-.20*slip)
		var a0:=p-d*(23.+10.*k)*w+n*3.
		var b:=p-d*4.*w+n*14.*w
		var q:=p+d*28.*w-n*10.*w
		var tip:=p+d*4.*w-n*(9.+7.*snap)*w
		var v:=p-d*8.*w-n*6.*w
		ink.tri(a0,b,v,Color(slate,alpha),Color(BRONZE,alpha),Color(DEEP,alpha))
		ink.tri(b,p,v,Color(GOLD,alpha),Color(slate,alpha),Color(DEEP,alpha))
		ink.tri(b,p,q,Color(BRONZE,alpha),Color(slate,alpha),Color(GOLD,alpha))
		ink.tri(q,p,tip,Color(gold,alpha),Color(COPPER,alpha),Color(hot,alpha))
		ink.tri(p,tip,v,Color(glow,alpha),Color(hot,alpha),Color(BRONZE,alpha))
		ink.edge(a0,b,Color(foil,alpha),2.1)
		ink.edge(b,q,Color(GOLD,.74*alpha),1.75)
		ink.edge(v,tip,Color(hot,alpha),2.8)
		ink.edge(tip,q,Color(foil,alpha),1.86)
		if elite:
			var heel:=b+n*13.
			ink.tri(a0-n*6.,heel,q+n*9.,Color(BRONZE,.0),Color(foil,alpha*.76),Color(slate,0.))
			ink.edge(heel,q+n*9.,Color(ICE,.91*alpha),2.3)
		if not released:
			var near:=at+n*(3.+7.*snap)
			ink.tri(tip,tip+n*7.,near,Color(foil,.97*alpha),Color(glow,0.),Color(glow,.24))
			ink.edge(near,near.lerp(tip,.47),Color(hot,.92*alpha),2.16)
	if not released:
		ink.disc(at,4.+10.*snap,Color(foil,alpha))
		ink.disc(at,2.+6.*snap,Color(hot,alpha))
	else:
		var n:=axis.orthogonal()
		# The interceptor holds both rails open towards the target. A
		# recessed dark back plate leaves a blunt heel at the source.
		var rear := at-axis*(19.0+slip*4.0)
		ink.edge(rear-n*16.0,rear+n*16.0,Color(DEEP,alpha),6.5)
		ink.edge(rear-n*16.0,rear+n*16.0,Color(GOLD,alpha),2.65)
		for j:int in [-1,1]:
			var heel:=at+n*17.*j-axis*21.
			var throat := at+n*14.0*j
			var beak := at+n*7.0*j+axis*36.0
			ink.tri(heel,throat+n*9.0*j,beak,Color(BRONZE,alpha),Color(COPPER,alpha),Color(hot,alpha))
			ink.edge(heel,beak,Color(foil,alpha),3.9)
			ink.tri(at+axis*13.,at-axis*5.,heel,Color(hot,alpha),Color(foil,alpha),Color(glow,0.))
		ink.disc(at,5.*alpha,Color(foil,alpha))
	ink.flush()

# Derive every ember from the ray itself so it follows simulation time,
# including freezes and spectator interpolation, without a particle emitter.
# Cooling metal flakes. A separated tail can outlive the six-unit cut,
# but it never reignites as a second ball at the old point of contact.
static func cinders(c:Node2D,a:Vector2,b:Vector2,age:float,k:float,steady:bool,hit:bool)->void:
	if age<.1 or age>=Exhaust.AFTERGLOW/60.:return
	var axis:=a.direction_to(b)
	var count:=clampi(ceili(a.distance_to(b)*(.033+.019*k)),0,47)
	var tip_count:=roundi(6.+k*6.) if hit else 0
	var pen:=Ink.new()
	pen.c=c
	var phase:=a.x*.017+a.y*.031
	var left:=1.-smoothstep(.33,.8,age)
	for i in count+tip_count:
		var theta:=phase+i*2.4+2.1*sin(i*5.13)
		var end:=i>=count
		var u:=fposmod(i*.618+phase,1.) if not end else 1.
		var t:=age-.10-.075*u-.034*(1.+sin(theta))
		var life:=.448+.134*cos(i*5.67+phase)
		if t<=0. or t>=life:continue
		var fade:=smoothstep(0.,.042,t)*(1.-smoothstep(.23,1.,t/life))*left
		var dir:=Vector2.from_angle(theta)
		var drift:=dir*(50.+21.*sin(i*3.87+phase))+axis*37.
		if end:
			dir=(-axis*0.42+axis.orthogonal()*signf(cos(theta))).normalized() if axis!=Vector2.ZERO else dir
			drift=dir*(91.+33.*cos(i*1.8))
		var pos:=a.lerp(b,u)+drift*(1.-exp(-5.*t))*.59
		var roll:=dir.rotated(sin(phase+13.*t+float(i))*.57)
		var colour:=Color("ffce70").lerp(Color("dc4823"),t/life)
		var scale_:=.73 if steady else 1.
		var tip:=pos+roll*(4.+4.*k)*fade
		var wing:=roll.orthogonal()*(1.1+.74*sin(i*3.61)+.46*k)*scale_
		pen.tri(tip,pos+wing,pos-wing,Color(colour,.89*fade),Color("ff8534",.77*fade),Color(COPPER,.0))
		pen.tri(pos+wing,pos-wing,pos-drift*.27*fade,Color(colour,.53*fade),Color(COPPER,.57*fade),Color(COPPER,.0))
		pen.edge(pos,tip,Color(colour,.88*fade),1.4*scale_)
	pen.flush()

const Ink := preload("VectorInk.gd")

# Advection only moves the sheath. The white filament stays on the hit line.
static func flame_thread(pen: Ink,a: Vector2,b: Vector2,t: float,k: float,steady: bool) -> void:
	var length:=a.distance_to(b)
	if length<1. or t>=.56:return
	var axis:=a.direction_to(b)
	var n:=axis.orthogonal()
	var heat:=1.-smoothstep(.095,.56,t)
	var core:=1.-smoothstep(.105,.35,t)
	var lapse:=smoothstep(.14,.365,t)
	var pulse:=exp(-absf(t-.047)*21.)
	var less:=.47 if steady else 1.
	var mass:=(.72+k*.45+.27*pulse)*heat*less
	var steps:=clampi(ceili(length/4.9),6,254)
	# A clean, narrow bed of molten metal. The outer lip breaks in the
	# firing direction. Noise stays on that lip, not in the bloom radius.
	for side:int in [-1,1]:
		var normal:=n*side
		var dir:=float(side)
		for layer in 4:
			for i in steps+1:
				var u:=float(i)/steps
				var x:=u*length
				var z:=x-t*(1090.+layer*187.)
				var v:=z*.018+dir*1.73+layer*3.37
				var profile:=.52*sin(v)+.27*cos(v*2.23)+.21*sin(v*4.21+dir)
				var envelope:=pow(maxf(0.,4.*u*(1.-u)),.55)
				var p:=a+axis*x
				var ember:=.04+.65*smoothstep(.2,.74,sin(.038*x-7.*t)*.65+.35*sin(.153*x+dir*1.93))
				var left:=lerpf(1.,ember,lapse)
				if layer==0:
					var width:=minf(length*.39,22.+k*26.+pulse*8.)*(.4+.6*envelope)
					pen.strip(p,p+normal*width,Color("f24e15",mass*.24*left),Color("de3215",0.),i==0)
				if layer==1:
					var width:=(5.+9.*k+4.*pulse)*(.84+profile*.17)*(.59+envelope*.41)
					pen.strip(p,p+normal*width*1.85,Color("ff7224",.88*mass*left),Color("e84e0e",0.),i==0)
				if layer==2:
					var curl:=pow(.55+.45*profile,2.)
					var width:=minf((9.+18.*k+5.*pulse)*envelope,length*.29)*curl
					var alpha:=minf(.91,.93*mass*curl*left)
					var lip:=p+normal*(3.+width)
					pen.strip(lip,lip-normal*(2.+width*.64),Color("ffcf68",alpha),Color("ff5a1a",0.),i==0)
				if layer==3:
					var w:=minf(4.+k*2.2+1.7*pulse,length*.12)*(.57+.43*envelope)*(.97+.2*profile)
					pen.strip(p,p+normal*w*2.,Color("ffe188",heat*.96*left),Color("ff6825",0),i==0)
		# Irregular copper shavings pulled out of the beam. They taper
		# towards the thermal core, never beyond the first solid surface.
		for i in (2 if steady else 6+roundi(k*6.)):
			var phase:=fposmod(.319*side+i*.6180339+t*(1.58+.73*sin(i*3.7)),1.)
			var u:=pow(phase,.73)
			var width:=sin(PI*u)*minf(length*.16,7.+k*15.+float(i%4)*4.8)
			var span:=minf(u*length,51.+23.*(i%4)+22.*pulse)
			var p:=a.lerp(b,u)+normal*width
			var q:=p-axis*span-normal*width*.94
			var b0:=p.lerp(q,.44)+normal*.32*width
			var w:=normal*(1.77+cos(side+i*7.19)*.98)
			var alpha:=sin(PI*phase)*heat*less
			pen.tri(p,b0+w,b0-w,Color("ff9121",0.),Color("ffea83",alpha),Color("ff6d13",0.))
			pen.tri(q,b0+w,b0-w,Color("ff4019",0.),Color("ffdb85",alpha),Color("ff6d13",0.))
			if i%2==0:pen.edge(b0,b0.lerp(p,.46),Color("ffc978",alpha*.84),1.48)
	# Six world units of hot contact, regardless of stack count.
	pen.edge(a,b,Color("ff7e1d",.79*heat*(1.-lapse)),9.1)
	pen.edge(a,b,Color("fffcec",core),6.)
	pen.halo(a,85.+pulse*54.,Color("ff761a",core*.61*less))

# Clip the fire at the armour plane. Sparks travel along that plane,
# not back down the approaching ray where they resemble muzzle exhaust.
static func strike(pen: Ink,at: Vector2,axis: Vector2,t: float,k: float,steady: bool) -> void:
	if t<0.0 or t>=0.31: return
	var n := axis.orthogonal()
	var less := 0.47 if steady else 1.0
	var weld := (1.0-smoothstep(0.026,0.108,t))*(0.55+0.45*less)
	var flash := (1.0-smoothstep(0.015,0.119,t))*less
	var fade := (1.0-smoothstep(0.035,0.27,t))*less
	var size := 0.83+0.31*k
	var travel := 1.0-exp(-24.0*t)
	var copper := Color("ff8b30")
	var hot := Color("fff4bd")
	pen.halo(at,62.0*size,Color(copper,0.67*flash))
	pen.halo(at,32.0,Color(hot,0.72*weld))
	pen.disc(at-axis*2.0,7.7,Color(hot,weld))
	pen.edge(at-axis*12.0,at,Color(CORE,weld),5.8)
	for j: int in [-1,1]:
		var along := n*j
		var length := size*(50.0+14.0*travel)*(1.0+0.09*j)
		var tip := at+along*length
		var edge := at+along*length*0.61
		var base := at-axis*4.2
		pen.tri(at+axis*1.3,base,tip,Color(CORE,weld),Color(copper,flash),Color(copper,0.0))
		pen.edge(at,edge,Color(CORE,weld),2.4)
		pen.tri(edge+axis*1.35,edge-axis*1.35,tip,Color(hot,weld),Color(CORE,weld),Color(copper,0.0))
		# A wafer of metal rolls back at either end of the cut.
		var heel := edge-axis*(8.0+travel*14.0)
		pen.tri(at+along*8.0,heel,tip-axis*8.0,Color(hot,flash),Color(copper,0.47*fade),Color(copper,0.0))
		pen.edge(heel,heel.lerp(tip-axis*5.0,0.48),Color(copper,0.62*flash),1.43)
		for i in (2 if steady else 5+roundi(k*4.0)):
			var r := sin(4.33*i+1.71*j)
			var out := (along-axis*(0.18+0.67*absf(r))).normalized()
			var distance := (58.0+float(i%6)*15.0+23.0*r)*size*(1.0-exp(-t*(11.0+i%5)))
			var head := at+along*(9.0+6.0*(i%3))+out*distance
			var foot := head-out*minf(distance,fade*(13.0+float(i%5)*4.7))
			var wing := out.orthogonal()*(0.97+flash*0.73)
			pen.tri(head+wing,head-wing,foot,Color(hot,fade),Color(copper,fade),Color(copper,0.0))
			pen.edge(head,head.lerp(foot,0.27),Color(CORE,0.75*fade),1.36)

static func counter(c: Node2D,f: Dictionary,age: float,steady: bool) -> void:
	var a: Vector2 = f.a
	var b: Vector2 = f.b
	var axis := a.direction_to(b) if a!=b else Vector2(f.get("axis",Vector2.RIGHT))
	var k := float(f.layers)/120.
	if f.radius>0:
		var phase := clampf(age*60./Exhaust.WINDUP,0.,1.)
		furnace(c,a,axis,phase,k,not f.weak,steady,false)
		return

	var fired: bool = f.get("first",false)
	var alpha := 1.-smoothstep(.15,.35,age) if fired else 1.-smoothstep(.09,.217,age)
	if not fired:
		sparks(c,a,age,axis.angle()+PI,.55,steady)
		for j in 3:
			var angle:=j*TAU/3.+age*6.
			c.draw_arc(a,18+age*238.,angle,angle+1.48,18,Color(GOLD,alpha),4,true)
		return
	furnace(c,a,axis,age,k,not f.weak,steady,true)

	# A point-blank hit never extends through the target.
	var hit: bool = not f.get("contacts",[]).is_empty()
	if age>=.56:
		cinders(c,a,b,age,k,steady,hit)
		return
	var pen := Ink.new()
	pen.c = c
	var tip := a.lerp(b,smoothstep(0.,0.05,age))
	flame_thread(pen,a,tip,age,k,steady)
	if hit:
		strike(pen,b,axis,age-(0.05 if a!=b else 0.),k,steady)
	pen.flush()
	cinders(c,a,b,age,k,steady,hit)
	if not f.weak and alpha>0.:
		for side: int in [-1,1]:
			var wing := Vector2.from_angle(axis.angle()+side*1.39)
			chip(c,a+wing*(18.+age*393.),wing*32,8.,Color(BRONZE,alpha))

static func nova(c: Node2D,f: Dictionary,t: float,steady: bool) -> void:
	var at: Vector2 = f.a
	var k := float(f.layers)/120.
	if not f.radius:
		for i in 3:
			var angle := i*TAU/3.-1.24
			var u := Vector2.from_angle(angle+(1.-t)*1.4)
			var p := at+u*(26.+(1.-t)*74.)
			c.draw_arc(at,165,angle-.32,angle+.32,18,Color(GOLD,.57),3.4,true)
			c.draw_arc(at,p.distance_to(at),u.angle()-.73,u.angle()-.12,20,GOLD,4.8,true)
			if not f.weak:
				var wing := u.orthogonal()
				var rear := p+u*(19.+23*t)
				for side: int in [-1,1]:
					Face.plate(c,rear+wing*side*25,p-u*9,7.6,BRONZE)
				c.draw_line(rear-wing*22,rear+wing*22,CORE,3.4,true)
			chip(c,p,-u*34,16,DEEP)
			chip(c,p,-u*30,11,BRONZE)
			chip(c,p+u.orthogonal()*4,-u*26,4.6,CORE)
		flare(c,at,46+t*48,GOLD,.35+.53*t)
		c.draw_circle(at,6.+t*(7+4*k),CORE)
		for i in 10:
			var u := Vector2.from_angle(i*2.4+t*1.8)
			chip(c,at+u*(16+110*fposmod(i*.43-t,1.)),-u*14.,1.7,Color(CORE,t))
		return
	var fade := 1.-smoothstep(.18,1.,t)
	var grow := 1.-exp(-10.*t)
	var light := fade*(.32 if steady else 1.)
	flare(c,at,192*grow,COPPER,light)
	flare(c,at,100,GOLD,light)
	for i in 3:
		var angle := i*TAU/3.-1.24
		var axis := Vector2.from_angle(angle)
		c.draw_arc(at,f.radius*grow,angle-.78,angle+.78,48,Color(GOLD,fade),6.2,true)
		c.draw_arc(at,f.radius*grow*.91,angle-.32,angle+.36,22,Color(CORE,fade),3.4,true)
		if not f.weak:
			var r: float = f.radius*grow*.73
			c.draw_arc(at,r,angle-.55,angle+.14,21,Color(CORE,fade),3,true)
			for j in 3:
				var radial := axis.rotated(-.49+.29*j)
				var start := at+radial*r
				var end := start+radial*(23.*grow)+radial.orthogonal()*(17.*grow)
				Face.plate(c,start,end,6.,Color(BRONZE,fade))
		if f.linked: c.draw_arc(at,f.radius*grow*.97,angle+.76,angle+1.2,18,Color(SILVER,fade),3,true)
		sparks(c,at,t*.28,angle,.74+.56*k,steady)
		chip(c,at+axis*12,axis*grow*fade*136,14.*fade,Color(CORE,fade))
	c.draw_circle(at,exp(-3.4*t)*50.,Color(Color.WHITE,light))
