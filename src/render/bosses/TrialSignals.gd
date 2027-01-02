extends "Arsenal.gd"

# Modifiers share the fleet's world-space inks and simulation clocks. The
# pilot, hostile shots and actual collision edges take visual priority.
const BRONZE := Color("af6037")
const FROST := Color("3982bf")
const ABYSS := Color("152b48")

func _trial_signals(d: Variant) -> void:
	for u: Unit in d.units:
		if u.hp<=0: continue
		var s := u.trial
		var p := u.at(weight)
		var r := u.radius+13.
		if s.expires:
			var end := -PI*.5+TAU*clampf((s.expires-d.battle)/300.,0.,1.)
			arc(p,r,Color(BLACK,.85),7)
			arc(p,r,GOLD,3.,-PI*.5,end)
			jewel(p+dir(end)*r,end,7.,4.,AMBER,IVORY)
		elif s.protected:
			for j in 4:
				var a := j*PI*.5
				arc(p,r,Color(BLACK,.81),7.,a-.44,a+.44)
				arc(p,r,Color(IRIS,.94),3.3,a-.44,a+.44)
			var tip := p-Y*r
			disc(tip,10.,BLACK)
			edge(tip-X*5.,tip+X*5.,IRIS,4.)
		else:
			if s.squad>=0 and d.trial.picks.has("rotation"):
				var h := p-Y*(r+14.)
				stroke([h-X*10.,h+Y*7.,h+X*10.],BLACK,7.)
				stroke([h-X*10.,h+Y*7.,h+X*10.],GOLD,3.4)
			if s.shield or s.reserve or d.battle-s.cracked<14:
				_barrier(u,p,r,d.battle,u==d.boss.core)
	if not d.mirror:
		for i in 4:
			var left: int = d.trial.lock_until[i]-d.battle
			if left>0: _sealed_edge(i,left)
	if d.craft and d.trial.frozen:
		_frozen_dial(d.craft.pos,d.trial.frozen,d.battle-d.trial.freeze_at)

func _barrier(u: Unit,p: Vector2,r: float,tick: int,core: bool) -> void:
	var s := u.trial
	var age := tick-s.struck
	var crack := tick-s.cracked
	var tint := IRIS if s.reserve else ICE
	if not core and s.shield>0:
		var span := 1.05*s.shield/s.limit
		arc(p,r,Color(BLACK,.74),6.,-PI*.5-span,-PI*.5+span)
		arc(p,r,tint,2.8,-PI*.5-span,-PI*.5+span)
	if age>=14 or economy: return
	var shatter := crack<14
	var f := clampf((age+weight)/14.,0.,1.)
	var opacity := (1.-smoothstep(.08,1.,f))*(.84 if shatter else .44)
	if steady: opacity *= .55
	var offset := 0. if steady else f*(21. if shatter else 5.)
	for j in 6:
		var a := (j+.5)*TAU/6.
		var w := .36*(1.-f*.82 if shatter else 1.)
		var radius := r+offset*(1.12 if j%2 else .72)
		arc(p,radius,Color(FROST,.54*opacity),9.,a-w,a+w)
		arc(p,radius,Color(tint,opacity),2.8,a-w,a+w)
		if shatter and not steady:
			var e := p+dir(a+w)*radius
			tri(e,e+dir(a+w)*f*13.,p+dir(a)*radius,Color(IVORY,opacity),Color(tint,0.),Color(tint,opacity*.3))

func _sealed_edge(i: int,left: int) -> void:
	var side := (X if i<2 else Y)*(1 if i%2 else -1)
	var tangent := side.orthogonal()
	var at := (bounds-Vector2.ONE*12)*side
	var extent := bounds*tangent
	var fade := lerpf(.22,.9,smoothstep(0,24,left))
	var ink := Color(CHERRY,fade)
	edge(at-extent,at+extent,Color(BLACK,fade*.77),15.)
	edge(at-extent,at+extent,ink,4.5)
	var count := maxi(5,roundi(extent.length()/86))
	for j in count:
		var mid := at+extent*((2.*j+1.)/count-1.)
		var tip := mid-side*16.
		if not economy:
			tri(mid-tangent*33.,tip,mid+tangent*33.,Color(CHERRY,0.),Color(FLARE,.52*fade),Color(CHERRY,0.))
		stroke([mid-tangent*15.,tip,mid+tangent*15.],ink,2.8)

# The sweep follows the remaining fraction of the current stolen second.
# Keep the pilot and the flight heading unpainted inside the chapter ring.
func _frozen_dial(p: Vector2,left: int,age: int) -> void:
	var seal := 1.0 if steady else smoothstep(0,8,age+weight)
	var r := lerpf(85.,69.,seal)
	var end := -PI*.5+TAU*((left-1)%60+1)/60.
	var alpha := lerpf(.45,1.,smoothstep(0,7,left))
	var light := Color(ICE,alpha)
	arc(p,r,Color(BLACK,.87*alpha),14.)
	arc(p,r+6.,Color(FROST,.8*alpha),2.4)
	arc(p,r-6.,Color(ICE,.64*alpha),2.)
	arc(p,r-1.,Color(FROST,.75*alpha),5.,-PI*.5,end)
	arc(p,r-1.,light,2.,-PI*.5,end)
	for j in 12:
		var a := j*TAU/12.
		var v := dir(a)
		if j%3==0:
			jewel(p+v*r,a,12.,5.5,Color(ABYSS,alpha),Color(GOLD,alpha))
		else:
			edge(p+v*(r-4.),p+v*(r+5.),light,2.7)
	var n := dir(end)
	var base := p+n*(r+7.)
	if not economy: halo(base,32.,Color(ICE,.75*alpha))
	plate(p+n*(r-21.),base+n.orthogonal()*6.,base+n*6.,base-n.orthogonal()*6.,Color(AMBER,alpha),Color(IVORY,alpha),1.6)

# Tracking fire and spent interceptors use the same locked radius, with
# distinct sights during the windup. Only the solid rim is damaging.
func _trial_disk(z: Zone) -> void:
	if z.tag=="scorch":
		_cinders(z)
		return
	var mine := z.tag=="shrapnel"
	var p := z.a
	var r := z.width
	var age := z.age-z.windup
	var n := 3 if mine else 4
	var step := TAU/n
	if age<0:
		var f := z.ramp()
		var lock := smoothstep(.33,1.,f)
		var tone := AMBER.lerp(CHERRY,lock)
		var bright := GOLD.lerp(IVORY,lock)
		disc(p,r,Color(tone,.06+.075*lock))
		arc(p,r,Color(BLACK,.72),7.)
		arc(p,r,Color(tone,.43),2.6)
		for i in n:
			var a := i*step-PI*.5
			for j in 4:
				var k := a+j*.25*step
				arc(p,r,tone,3.4,k,k+step*.158)
			var sweep := .5*step*maxf(.01,f)
			arc(p,r-6.,Color(bright,.60),2.1,a-sweep,a+sweep)
			var v := dir(a)
			var h := v.orthogonal()
			var distance := r+(1.-lock)*23.
			var tip := p+v*distance
			stroke([tip+h*12.,tip-v*11.,tip-h*12.],bright,3.)
			if mine:
				var root := p+v*(19.+13.*(1.-lock))
				plate(root-v*10.,root-h*12.,root+v*11.,root+h*12.,BRONZE,bright,1.6)
			else:
				var mark := p+v*(24.+18.*(1.-lock))
				edge(mark,mark+v*14.,Color(bright,.83),2.8)
		if mine:
			disc(p,10.,BLACK)
			disc(p,5.+3.*lock,tone)
		else: arc(p,11.,Color(tone,.78),2.)
		return
	var f := clampf((age+weight)/16.,0.,1.)
	var glow := 1.-smoothstep(0,1.,f)
	if age==0:
		disc(p,r,Color(FLARE,.19 if steady else .31))
		arc(p,r,IVORY,5.5)
	halo(p,r*1.3,Color(FLARE,.50*glow))
	if steady: return
	for i in n*3:
		var a := i*step/3.-PI*.5
		var v := dir(a)
		var x := (r-17.)*sqrt(f)
		var h := v.orthogonal()*(13. if mine else 6.)*glow
		var q := p+v*x
		if not economy: tri(q-h,q+h,p+v*(x*.43),Color(AMBER,glow),Color(IVORY,.8*glow),Color(FLARE,0.))
		arc(p,r+9.*f,Color(AMBER,glow*.78),3.*glow,a-.12,a+.12)

func _cinders(z: Zone) -> void:
	var age := z.age-z.windup
	if age<0: return
	var r := z.width
	var p := z.a
	var after := maxi(0,age-z.duration+1)
	var fade := 1.-smoothstep(0,15,after)
	var beat := float((age+1)%z.period)/z.period
	var pulse := .28 if steady else (1.-smoothstep(0.,.48,beat) if age+1>=z.period else 0.)
	var amber := GOLD.lerp(IVORY,pulse*.67)
	if not after:
		disc(p,r,Color(CHERRY,.115+.07*pulse))
		arc(p,r,Color(BLACK,.67),6.5)
		arc(p,r,Color(FLARE,.88),3.1)
	if not steady:
		arc(p,r*(.47+.52*beat),Color(AMBER,(.15+.42*beat)*fade),2.4)
	for i in (6 if economy else 12):
		var a := i*2.4
		var f := fposmod(i*.385+(.0 if steady else (age+weight)*.026),1.)
		var v := dir(a)
		var root := p+v*(r*(.9-f*.34))
		var tip := root-v*19.+v.orthogonal()*(19.+12.*pulse)
		var h := v.orthogonal()*7.
		var light := fade*sin(f*PI)
		tri(root-h,root+h,tip,Color(CHERRY,.44*light),Color(amber,.79*light),Color(FLARE,0.))
		arc(p,r-6.,Color(amber,.62*light),2.6,a-.16,a+.16)

# A matched pair of short, pearlescent wakes marks a spatial exchange.
# There is no projectile or damage between the two positions.
func _exchange_wake(p: Vector2,age: int,arriving: bool) -> void:
	var f := clampf((age+weight)/26.,0.,1.)
	var alpha := 1.-smoothstep(.16,1.,f)
	var ink := ICE if arriving else ROSE
	var span := lerpf(87.,160.,1.-f if arriving else f)
	halo(p,span*1.45,Color(ink,.35*alpha),1.3)
	if steady or economy: return
	for side: int in [-1,1]:
		for j in 3:
			var v := dir(-PI*.5+side*(j-1)*.26)
			var n := v.orthogonal()*side
			var h := span*(1.-.14*j)
			var strand := curve(p+v*h*.94,p+n*h*1.65+v*h*.64,p+n*h*.8-v*h*.71,p-v*h*1.34+n*24.,12)
			stroke(strand,Color(ink,(.68-.17*j)*alpha),3.2-j*.4)
			if not j: stroke(strand,Color(IVORY,.45*alpha),1.4)
