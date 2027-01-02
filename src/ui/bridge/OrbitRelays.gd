extends "res://src/ui/bridge/art.gd"

# The parallax of the world and its orbital receiver is separate from
# the text printed on the near glass. No diagram is drawn over a brief.
const PEARL:=Color("daf6ff")
const HAIR:=Color("84bcda")
const CYAN:=Color("4bc5fc")
var deck:Control
var open:=1.
var time:=0.

func advance() -> void:
	time=deck.anim
	open=1. if deck.prefs.steady else smoothstep(.055,.44,deck.control_z)
	self_modulate.a=open
	queue_redraw()

# At every depth there is only one continuous bearing. Its two visible
# tangents and the focus carriage all use the projections of the controls.
func at(t:float,offset:=0.) -> Vector2:
	return deck.ring_point(t,offset)

func _draw() -> void:
	if not deck or open<=.001:return
	var home:=smoothstep(.33,.99,deck.home_weight)
	var library:=smoothstep(.42,.999,deck.library_weight)
	if home>.003:_receiver(home)
	if deck.ring_opacity>.004:_track(deck.ring_opacity,home)
	if deck.path_pair in ["route","map","return"] and not deck.prefs.steady:_unfold()
	if library>.003:_catalog(library)
	if deck.page=="mission" and deck.mode!=deck.Voyage.Mode.RUSH:
		_alert(deck.phase)
	if deck.locked and deck.tick-deck.launching_at<deck.LOCK_TIME:
		var path:=discharge_path()
		var k:float=deck.ignition_depth()
		var end:=clampi(roundi(k*(path.size()-1)),1,path.size()-1)
		draw_polyline(path.slice(maxi(0,end-13),end+1),Color(PEARL,1.-k),2.25,true)
		shine(path[end],Color(PEARL,1.-k),4.2)
	if deck.path_pair in ["catalog","settings"]:_relay()

func _track(k:float,home:float) -> void:
	var span:Vector2=deck.limits
	var reach:float=span.y-span.x
	var focus:float=deck.focus_angle
	var velocity:=sin(PI*deck.focus_travel)
	var pulse:float=clampf(1.-(deck.tick-deck.press_time)/.414,0.,1.) if not deck.prefs.steady else 0.
	var arc_wave:=.032+1.57*(1.-pulse)
	var ready:=1. if deck.prefs.steady else smoothstep(.02,.69,deck.control_z)
	var arc_span:=span.lerp(Vector2(focus-.49,focus+.77),1.-ready)
	var phase_scan:=fposmod(time*.146,reach+1.)-.5+span.x
	for m in 2:
		var route:=PackedVector2Array()
		var ink:=PackedColorArray()
		for j in 206:
			var f:=float(j)/205.
			var u:=lerpf(arc_span.x,arc_span.y,f)
			var pos:=at(u,-float(m)*14.)
			var opacity:=smoothstep(.0,.124,f)*(1.-smoothstep(.84,1.,f))
			if u<-.57 and home>.001:
				opacity*=lerpf(1.,smoothstep(-1.,13.,pos.distance_to(deck.hub)-deck.radius),home)
			var acquired:=1.-smoothstep(.0,.246,absf(u-focus))
			var travel:=1.-smoothstep(.0,.19,absf(u-phase_scan))
			var signal_:=pulse*(1.-smoothstep(.0,.105,absf(absf(u-deck.fan_angle)-arc_wave)))
			var hot:=acquired*.63+travel*.36+signal_
			var shade:=.48 if m==0 else .166
			route.append(pos)
			ink.append(Color(HAIR.lerp(PEARL,minf(1.,hot)),opacity*k*minf(1.,shade+hot*.71)))
		draw_polyline_colors(route,ink,1.63 if m==0 else 1.13,true)
	# The tiny rollers advance independently along the orbit.
	for j in 8:
		var u:=fposmod(time*.024+j*reach/8.,reach)+span.x
		var a:=at(u)
		var f:=minf(smoothstep(0.,.37,u-span.x),smoothstep(0.,.43,span.y-u))
		f*=k*ready*(1.-smoothstep(.34,.65,home)*float(u<-.65 and a.distance_to(deck.hub)<deck.radius))
		if f<.01:continue
		var n:=(at(u,-15.)-a).normalized()
		draw_line(a+n*6.,a+n*14.,Color(HAIR,.69*f),1.2,true)
		dot(a,Color(Ink,f),5.1)
		arc(a,3.8,.0,TAU,Color(PEARL,f),1.45)
		if j%3==0:dot(a+n*14.,Color(PEARL,f),2.2)
	if pulse>.01:
		for side:float in [-1.,1.]:
			var s:float=deck.fan_angle+side*arc_wave
			if s<arc_span.x or s>arc_span.y:continue
			var pos:=at(s)
			draw_line(pos,at(s,-15.),Color(PEARL,pulse*k),2.1,true)
			shine(pos,Color(CYAN,k*pulse),3.46)
	var q:Vector2=deck.detent_point(focus)
	var amount:float=clampf(velocity+deck.gate*.72,0.,1.)
	var glow:=k*(.81+.19*amount)
	var rim:float=54.+amount*39.-8.*deck.pressure
	if deck.chart_id=="home" and deck.chosen==0:rim+=8.
	if deck.chart_id=="mission" and deck.aim_angle>.8:rim+=23.
	for side:float in [-1.,1.]:
		# A short run of vernier marks rides along with the lock.
		for j in 8:
			var a:=focus+side*(.106+float(j)*.014)
			var p:=at(a,-13.)
			var n:=(at(a,-24.)-p).normalized()
			draw_line(p+n*4.,p+n*(11. if j%4==0 else 7.),Color(HAIR,glow*(.78-.082*j)),1.53,true)
	if amount>.012:
		for j in 3:
			var t:float=TAU*j/3.+2.42*deck.focus_travel+time*.18
			arc(q,rim,t,t+1.36,Color(CYAN,k*amount*.86),2.06)
			var n:=Vector2.from_angle(t)
			draw_line(q+n*(rim-7.),q+n*(rim+7.),Color(PEARL,k*amount),2.2,true)
		shine(q,Color(PEARL,amount*glow),4.5)
	elif deck.page=="home" and deck.chosen>=deck.primary_count():
		arc(q,11.,.0,TAU,Color(CYAN,glow),1.85)
		shine(q,Color(PEARL,glow),3.3)

# While the labels are retracted, keep the original contact in sight.
# Thin moving arcs part from it and settle onto their new bearings.
func _unfold() -> void:
	var t:float=deck.camera_travel
	if t<.012 or t>.998:return
	var page:String=deck.chart_id
	var count:int=0
	match page:
		"home":count=deck.primary_count()
		"solo":count=5
		"db":count=3
		"multi","profile","confirm":count=2
		"mission":
			if deck.mode==deck.Voyage.Mode.RUSH:return
			count=deck.stops()
	var a:float=deck.focus_angle
	var glow:=sin(PI*t)
	for i in count:
		var goal:float=deck.angle_at(page,i)
		var f:=smoothstep(.024+.059*i,.648+.082*i,t)
		var u:=lerpf(a,goal,f)
		var strength:=smoothstep(0.,.216,f)*(1.-smoothstep(.67,.997,f))
		if strength<.001:continue
		var p:=at(u)
		var b:=at(lerpf(a,goal,smoothstep(.0,1.,f*f)))
		beam(b,p,2.2,Color(CYAN,0.),Color(PEARL,strength*.84))
		var r:=9.+22.*f
		for j in 2:
			var theta:=PI*j+1.64*f+u
			arc(p,r,theta,theta+1.83,Color(PEARL,strength*.9),1.98)
		dot(p,Color(PEARL,strength),3.6)
	var origin:Vector2=deck.detent_point(a)
	var angle:=a+3.36*t
	for i in 3:
		var axis:=Vector2.from_angle(angle+i*TAU/3.)
		draw_line(origin+axis*15.,origin+axis*(25.+13.*glow),Color(PEARL,glow),2.13,true)

func _receiver(alpha:float) -> void:
	var c:Vector2=deck.hub
	var r:float=deck.radius
	arc(c,r+21.,-2.856,-1.67,Color(HAIR,alpha*.52),1.27)
	arc(c,r+21.,-1.53,-.19,Color(PEARL,alpha*.39),1.21)
	var polar:float=deck.roll_tilt-.42
	draw_set_transform(c,polar)
	var major:=r*1.084
	var minor:=r*.295
	var edge:=acos(sqrt(clampf((r*r-minor*minor)/(major*major-minor*minor),0.,1.)))
	ellipse(Vector2.ZERO,major,minor,-edge,PI+edge,Color(HAIR,alpha*.48),1.27,222)
	var phase:=fposmod(.062*time+.89,PI)
	var sat:=Vector2.from_angle(phase)*Vector2(major,minor)
	arc(sat,6.,0.,TAU,Color(PEARL,alpha),1.45)
	shine(sat,Color(CYAN,alpha),2.7)
	draw_set_transform(Vector2.ZERO)

func _catalog(k:float) -> void:
	var c:Vector2=deck.hub
	var focus:=Vector2(0.,149.)
	for j in 3:
		var tilt:=.0 if deck.prefs.steady else 3.5*sin(time*.83+j)
		var y:=focus.y+tilt+j*12.
		var a:=242.-j*36.
		ellipse(c+Vector2(0,y),a,a*.196,-.35,PI+.36,Color(HAIR,k*(.57-.16*j)),1.48,94)
		ellipse(c+Vector2(0,y),a,a*.196,PI+.36,TAU-.35,Color(HAIR,k*.142),1.28,94)
	for s:int in [-1,1]:
		var at_:Vector2=c+Vector2(308.*s,0.)
		beam(at_-Vector2(0,217),at_,1.6,Color(HAIR,0.),Color(HAIR,.5*k))
		beam(at_,at_+Vector2(0,188),1.6,Color(HAIR,.5*k),Color(HAIR,.0))
		var pos:=at_+Vector2(0,145.*sin(time*.55))
		draw_line(pos-Vector2(8.,0.),pos+Vector2(8.,0.),Color(PEARL,k*.65),1.8,true)

func _alert(k:float) -> void:
	# Each step lights an additional transponder on the visible horizon.
	var c:Vector2=deck.hub
	var r:float=deck.radius+24.
	var a:float=deck.solar_angle
	var hue:Color=deck.SECTOR_COLORS[deck.category]
	var gap:=minf(143./r,(acos(clampf((1862.-c.x)/r,-1.,1.))*(-1.)-a-.106)*.5)
	arc(c,r,a-.32,a+.106+gap*2.41,Color(HAIR,k*.39),1.2)
	for i in 3:
		var t:=a+.106+float(i)*gap
		var p:=c+Vector2.from_angle(t)*r
		var on:bool=i<=deck.category
		var ink:=Color(hue if on else HAIR,k*(.94 if on else .42))
		arc(p,10.,0.,TAU,ink,2.2)
		if on:
			shine(p,ink,4.9)
			if not deck.prefs.steady:
				var pulse:=fposmod(time*.68-i*.13,1.)
				arc(p,12.+pulse*36.,0.,TAU,Color(hue,k*(1.-pulse)*.65),1.64)

func discharge_path() -> PackedVector2Array:
	var roster:bool=deck.shows_trials(deck.page)
	var start:Vector2=deck.trial_pin(deck.flow.session.selection) if roster else deck.difficulty_stop(deck.category)
	var end:Vector2=deck.anchor_star()
	var path:=PackedVector2Array()
	var a:=start+Vector2(246.,-119.)
	var b:=end+Vector2(-205.,90.)
	if roster:
		a=start+Vector2(0.,(end.y-start.y)*.64)
		b=end-Vector2(0.,(end.y-start.y)*.29)
	for j in 80:
		path.append(start.bezier_interpolate(a,b,end,j/79.))
	return path

func _relay() -> void:
	var t:float=deck.camera_travel
	var k:=sin(t*PI)
	if k<.002:return
	var pos:Vector2=deck.taken
	if deck.path_pair!="catalog":
		pos=deck.origin_key.lerp(Vector2(730.,589.),1.-t if deck.chart_id=="home" else t)
	for j in 3:
		var a:=j*TAU/3.+t*.56
		arc(pos,62.+125.*k,a,a+1.49,Color(PEARL,k*.82),1.58)
