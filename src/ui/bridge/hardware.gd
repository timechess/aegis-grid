extends "res://src/ui/bridge/optics.gd"

const SIGNAL:=Color("ff883d")
const TEAL:=Color("8ae5ff")
const COURSE_LEVELS:=[Msg.bridge_sector_1,Msg.bridge_sector_2,Msg.bridge_sector_3]
const SECTOR_COLORS:=[Color("69e3f8"),Color("ffac5b"),Color("ff6947")]
const ROMAN:=["I","II","III"]
const INDEX_CODES:={
	"solo":"SOLO", "multi":"CO-OP", "db":"ARCHIVE",
	"m0":Eng.game_name,"m1":"EXPEDITION","m2":"AUTOPILOT","m3":"ACE TRIAL","m4":"PROVING GROUND",
	"plugins":"MODULES","factions":"PROTOCOLS","enemies":"HOSTILES",
	"resume":"RESUME","new":"NEW SORTIE","first":"01","second":"02",
	"level0":"SECTOR  I","level1":"SECTOR  II","level2":"SECTOR  III",
}
var index_font:=Faces.caption(3)
var deck_english:=Faces.caption(1)
var figures:=Faces.caption(0,true)
const LOCK_TIME:=.23
var launching_at:=-100.

func ignition_depth() -> float:
	if locked:return smoothstep(.0,LOCK_TIME,tick-launching_at)
	return .0
func stops() -> int:
	return Voyage.LEVELS.size()

const Formation:=preload("res://src/ui/bridge/TrialFormation.gd")
var trial:=Formation.new()
var spread_at:=-100.
var lock_at:=-100.

func shows_trials(target:String) -> bool:
	return target=="mission" and mode==Voyage.Mode.RUSH and not flow.session.trial_builds.is_empty()

func trial_count() -> int:
	return trial.emblems.size()

func trial_pin(slot:int) -> Vector2:
	return trial.centers[slot]+near_plane()

func load_trials() -> void:
	buttons.clear()
	trial.arrange(flow.session.trial_builds)
	disarm_trial()
	spread_at=tick

func select_trial(index:int,vertical:=false) -> void:
	if not vertical:trial.column=INF
	var n:int=flow.session.trial_builds.size()
	if n==0:return
	index=posmod(index,n)
	if index==flow.session.selection:return
	disarm_trial()
	flow.session.selection=index
	sfx.play("step",-.8,1.+.028*(index%4))
	trace=tick
	hot=""

func disarm_trial() -> void:
	flow.session.trial_lock=""
	lock_at=-100.

func trial_latched() -> bool:
	return flow.session.trial_lock!=""

func lock_depth() -> float:
	if not trial_latched():
		return 1. if locked and lock_at>0. else 0.
	return 1. if prefs.steady else smoothstep(0.,.22,tick-lock_at)

func detent(i:int) -> void:
	i=clampi(i,0,stops()-1)
	if category==i:return
	category=i
	flow.session.selection=i
	sfx.play("lock",-2.1,.938+.065*i)
	trace=tick

func follow_pointer(pointer:Vector2) -> void:
	var closest:=0
	var best:=INF
	for j in stops():
		var err:=absf(difficulty_stop(j).y-pointer.y)
		if err<best:
			best=err
			closest=j
	detent(closest)

# Local coordinates on the operator's side of the combiner.
func near_plane() -> Vector2:
	return (view*Vector2(5.,3.)).round()

# An inclined ring on the visor. Angles are measured from its leftmost
# point. The same projection places the artwork, the glass and each hit area.
const HOME_RING:=Vector4(1505.,552.,915.,362.)
const FLIGHT_RING:=Vector4(1347.,528.,767.,522.)
const SECTOR_RING:=Vector4(1260.,535.,701.,427.)
const SECTOR_STOPS:=[-.467,.081,.662]
const HOME_STOPS:={"solo":-.493,"multi":.074,"db":.64,"settings":-.86,"window":1.02,"quit":1.83}
const SOLO_STOPS:=[-.69,-.322,-.019,.303,.679]
var ring:=HOME_RING
var bank:=.046
var ring_opacity:=1.
var source_ring:=ring
var source_bank:=bank
var source_alpha:=1.
var armed_angle:float=HOME_STOPS.solo
var limits:=Vector2(-1.8,2.42)
var source_limits:=limits
var focus_angle:=armed_angle
var aim_angle:=armed_angle
var focus_from:=armed_angle
var detent_at:=-100.
var focus_travel:=1.
var engaged:=0.
var fan_angle:=armed_angle
var pressure:=0.
var key_offset:=0.
var preflight:=0.
var source_preflight:=0.

func angle_at(target:String,i:int) -> float:
	match target:
		"home":
			if OS.has_feature("web"):
				if i<2:return -.338+.693*i
				i+=1
			return HOME_STOPS[HOME[i][2]]
		"solo":return SOLO_STOPS[i]
		"multi":return -.283+.593*i
		"db":return [-.453,.031,.517][i]
		"mission":
			if mode==Voyage.Mode.RUSH:return .081
			return SECTOR_STOPS[i]
		"profile","confirm":return .053+.376*i
	return 0.

func ring_point(t:float,depth:=0.) -> Vector2:
	var stem:=Vector2(-(ring.z+depth)*cos(t),(ring.w+depth)*sin(t))
	return Vector2(ring.x,ring.y)+stem.rotated(bank)

func detent_point(t:float) -> Vector2:
	# Moving the lens never moves an entire label out from under the pointer.
	var shift:=key_offset*exp(-8.*(t-focus_angle)*(t-focus_angle))
	return (ring_point(t)+Vector2.from_angle(bank-t)*shift).round()

func contact(i:int) -> Vector2:
	return detent_point(angle_at(page,i))

func difficulty_stop(index:int) -> Vector2:
	return detent_point(angle_at("mission",index))

func thumb_sector(i:int) -> Rect2:
	var a:=difficulty_stop(i)
	return row_region(a).grow(9.)

func row_region(pin:Vector2,primary:=false) -> Rect2:
	var height:=166. if primary else 128.
	var left:=maxf(78.,pin.x-(554. if primary else 421.))
	return Rect2(left,pin.y-.5*height,pin.x-left+(69. if primary else 63.),height)

func mount_snapshot() -> void:
	source_limits=limits
	source_ring=ring
	source_bank=bank
	source_alpha=ring_opacity
	source_preflight=preflight
	fan_angle=focus_angle

func _focus_target(target:String,index:int) -> float:
	if target=="mission":index=category
	return angle_at(target,index)

func aim_mount(target:String,index:int,f:float,dt:float) -> void:
	var glass:=HOME_RING
	var roll:=.046
	var lens:=float(target=="mission")
	match target:
		"solo":glass=FLIGHT_RING;roll=-.028
		"multi":glass=Vector4(1304.,545.,663.,452.);roll=-.072
		"db":glass=Vector4(1298.,529.,691.,441.);roll=.033
		"mission","profile","confirm":glass=SECTOR_RING;roll=.086
		_:if target not in NAV:
			glass=Vector4(hub.x,hub.y,radius,radius)
			roll=0.
	var extent:=Vector2(-1.8,2.42)
	match target:
		"solo":extent=Vector2(-1.07,1.14)
		"multi":extent=Vector2(-.82,.91)
		"db":extent=Vector2(-.96,1.03)
		"mission":
			extent=Vector2(-.98,1.19)
			if mode==Voyage.Mode.RUSH:extent=Vector2(-.54,.68)
		"profile","confirm":extent=Vector2(-.81,.89)
	limits=source_limits.lerp(extent,f)
	var dest:=_focus_target(target,index)
	var move:=not prefs.steady
	if dest!=aim_angle:
		focus_from=focus_angle
		aim_angle=dest
		detent_at=tick-dt
	var shift:=clampf((tick-detent_at)/.217,0.,1.) if move else 1.
	var landing:=f if path_pair!="" else smoothstep(.0,1.,shift)
	focus_travel=landing
	focus_angle=lerpf(focus_from,dest,landing)
	var hand:=1. if not move else 1.-exp(-14.*dt)
	preflight=lerpf(source_preflight,lens,f)
	pressure=lerpf(pressure,float(armed!="" and armed not in ["globe","wheel","turn","dismiss"]),hand)
	var follow:=1. if not move else 1.-exp(-23.*dt)
	engaged=lerpf(engaged,clampf(focus_angle,-.81,.86),follow)
	# Under the reticle a slight turn of the glass moves the other bearings.
	# A new focal detent changes inclination even if the mouse is stationary.
	roll+=(view.y*.022+view.x*.023+.029*engaged)*float(move)
	glass.x+=view.x*16.+11.*engaged
	glass.y+=view.y*9.
	glass.z+=5.*engaged
	var lift_out:=sin(PI*f) if path_pair!="" and move else .0
	ring=source_ring.lerp(glass,f)+Vector4(32.,-27.,-70.,51.)*lift_out
	bank=lerpf(source_bank,roll,f)+.114*lift_out
	ring_opacity=lerpf(source_alpha,float(target in NAV or (target=="mission" and not shows_trials(target))),f)
	key_offset=(8.*pressure-7.*float(move)-6.*sin(shift*PI))*ring_opacity

# The name is etched just clear of its orbital contact. The collet opens
# under focus, and the two opposed jaws turn and draw in under pressure.
func _inscription(pin:Vector2,row:Array,i:int,k:float,on:bool,primary:=false,opacity:=1.) -> void:
	if opacity<=.002:return
	var id:String=row[2]
	var level:=id.begins_with("level")
	var angle:=angle_at(page,i)
	var w:=float(armed==id)
	var down:=float(active(id))*pressure
	var tint:Color=SECTOR_COLORS[i] if level else SIGNAL
	var lock:=clampf(k,0.,1.)
	var ink:=Color(Color("b4cadc").lerp(Frost,lock),opacity)
	var dry:=Color(Color("6b96ad").lerp(TEAL,lock),opacity)
	var accent:=Color(tint,opacity)
	var p:=pin+Vector2(1.,1.)*down
	var main:=page=="home"
	# Main legends have more mass than the instrument controls. Keep the
	# type optically centred when the orbital aperture opens or recedes.
	var size_:=(90. if primary else (51. if main else 42.))+lock*(10. if primary else 13.)
	var caption:String=row[1].to_upper() if Copy.english else row[0]
	var face:Font=deck_english if Copy.english else Faces.legend(caption)
	var r:=(39. if primary else 30.)+lock*10.-5.*down
	var gap:=r+40.+11.*lock-8.*down
	var space:=minf(438. if primary else 323.,pin.x-gap-93.)
	var pt:=Copy.fitted(face,caption,space,roundi(size_))
	var span:=face.get_string_size(caption,0,-1,pt).x
	var code:String=INDEX_CODES.get(id,"").to_upper()
	if level:code="SECTOR"
	if id in ["first","second"]:
		match confirmation:
			"new":code="KEEP" if i==0 else "RESTART"
			"rescue":code="RETRY" if i==0 else "RETURN"
			_:code="PRACTICE" if i==0 else "PROCEED"
	var age:=1. if prefs.steady else clampf((tick-enter_time-i*.026)/.232,0.,1.)
	if main:age=opacity
	var sign_:=1. if level else -1.
	var reach:=smoothstep(.0,.9,age)
	var pitch:=clampf(-angle*.057+view.y*.008,-.044,.044)
	var reveal:=lock if not main else .53+.47*lock
	var center:=p+Vector2(-gap+19.*(1.-reach)+down*5.,-reveal*(14. if primary else 10.))
	var foot:=pt*.5+26.
	var number:String=ROMAN[i] if level else "%02d"%(i+1)
	draw_set_transform(center,pitch,Vector2.ONE)
	var title_y:=pt*(.35 if Copy.english else .40)
	draw_string(face,Vector2(-span,title_y+down*2.).round(),caption,0,-1,pt,ink)
	if reveal>.005:
		var tint_code:=Color(tint,reveal*opacity)
		var pos:=Vector2(-span+1.,foot).round()
		var ht:=25 if primary else 21
		draw_string(figures,pos,number,0,-1,ht+2,tint_code)
		var start:=pos.x+39.
		if not Copy.english:
			var size_code:=Copy.fitted(index_font,code,span-36.,ht-2)
			draw_string(index_font,Vector2(start,foot).round(),code,0,-1,size_code,Color(Lit,reveal*opacity))
			start+=index_font.get_string_size(code,0,-1,size_code).x+15.
		if lock>.008:
			var end:=Vector2(14.,foot-7.)
			var target:=(p-center).rotated(-pitch)+Vector2(-r+4.,r*.43)
			var active_ink:=Color(tint,opacity*lock)
			if start<end.x:
				var begin:=end.lerp(Vector2(start,end.y),reach)
				beam(begin,end,1.68,Color(Lit,.18*opacity*lock),Color(Lit,.87*opacity*lock))
			draw_line(end,target,active_ink,1.81,true)
			dot(end,active_ink,2.9)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	var contact_angle:=-angle+bank
	var plate:=Color("061524",.94*opacity)
	dot(p,plate,r+5.)
	dot(p,Color("103752",(.41+.12*lock)*opacity),r-1.)
	if on:
		var reflected:=Color(tint,opacity*(.055+.109*down))
		dot(p,reflected,r-1.)
	var clock_:=anim*.168+angle+sign_*lock*.82
	arc(p,r-1.,0.,TAU,Color(dry,opacity*(.33+.37*lock)),1.57)
	var close:=.13+.255*(1.-lock)+.334*down
	for m in 2:
		var t:=contact_angle+PI*m+close-.71
		arc(p,r+4.,t,t+1.01+lock*.46,Color(ink,.67*opacity+.3*lock*opacity),2.27)
		var nose:=Vector2.from_angle(t-(.29-.18*lock))
		draw_line(p+nose*(r+.37),p+nose*(r+7.+3.*lock),accent if on else dry,2.4,true)
		if lock>.018:
			var a:=clock_+m*PI-down*.73
			arc(p,r-6.,a,a+.69,Color(accent,opacity*lock),2.42)
			var b:=Vector2.from_angle(a)
			dot(p+b*(r-6.),Color(Frost,opacity*lock),1.76)
	var zoom:=((1.07 if primary else .764)+lock*.25-w*.086)
	glyph(p,id,accent if level and on else ink,zoom,lock)

# All symbols share a 48-unit grid. Reduce or enlarge the stroke with the
# artwork, and always finish in screen coordinates for the next label.
func glyph(p:Vector2,id:String,ink:Color,zoom:=1.,focus:=0.) -> void:
	draw_set_transform(p,.0,Vector2.ONE*zoom)
	const W:=2.7
	var k:=clampf(focus,0.,1.)
	match id:
		"solo":
			stroke([-19,18,0,-22,19,18,0,10,-19,18],ink,W)
			line(0,-13,0,19,ink,W)
			line(-6.,23.,6.,23.,ink,W)
		"multi":
			for side:int in [-1,0,1]:
				var x:=side*16
				var y:=-9.+absi(side)*(20.-k*4.)
				stroke([x-8,y+10,x,y-11,x+8,y+10,x,y+6,x-8,y+10],ink,W)
		"db":
			for j in 3:
				var t:=-13.+j*(10.+k*2.)
				if j==0:stroke([-22,t,0,t-10,22,t],ink,W)
				stroke([-22,t,0,t+10,22,t],ink,W)
		"settings":
			for j in 3:
				var y:=-15.+15.*j
				var x:=(1. if j==1 else -1.)*(9.-k*5.)
				line(-22.,y,x-7.,y,ink,W)
				line(x+7.,y,22.,y,ink,W)
				stroke([x-6,y,x,y-6,x+6,y,x,y+6,x-6,y],ink,W)
		"procedures","book":
			stroke([-21,-17,-11,-17,0,-12,11,-17,21,-17,21,15,11,15,0,20,-11,15,-21,15,-21,-17],ink,W)
			line(0,-12,0,20,ink,W)
		"lesson":
			stroke([-16,-21,7,-21,18,-10,18,21,-16,21,-16,-21],ink,W)
			stroke([6,-21,6,-10,17,-10],ink,W)
			stroke([-6,-6,8,3,-6,12,-6,-6],ink,W)
		"window":
			for side:int in [-1,1]:
				var x:=side*22.
				stroke([x,-6,x,-10,x*.7,-17,x*.32,-17],ink,W)
				stroke([x,6,x,10,x*.7,17,x*.32,17],ink,W)
			arc(Vector2(0,17.-4.*k),20.,-2.57,-.57,ink,W)
			dot(Vector2(7.,-9.-3.*k),ink,2.41)
		"quit":
			arc(Vector2(0,2),19.,-.99,PI+.99,ink,W)
			line(0,-22.-3.*k,0,3.,ink,W)
		"back":
			stroke([-5,-15,-21,0,-5,15],ink,W)
			line(-21,0,21+5*k,0,ink,W)
		"records":
			stroke([-18,-16,-18,17,23,17],ink,W)
			for j in 3:
				var x:=-7.+10.*j
				line(x,9.,x,2.-8.*j-k*4.,ink,4.)
		"first","resume":
			arc(Vector2.ZERO,19.,-.36,5.23,ink,W)
			stroke([2,-22,10,-15,0,-12],ink,W)
			stroke([-5,-9,8,0,-5,9,-5,-9],ink,W)
		"second","new":
			diamond(Vector2.ZERO,23,ink,false)
			line(-10,0,10,0,ink,W)
			line(0,-10,0,10,ink,W)
		"level0","level1","level2":
			var index:=int(id.right(1))
			for m in index+1:
				var y:=4.+index*5.-m*10.
				stroke([-13.,y,0.,y-8.,13.,y],ink,W+.36)
		"root":
			arc(Vector2(0.,3.),18.,-PI+.21,-.21,ink,W)
			stroke([-22,7,-17,15,17,15,22,7],ink,W)
			stroke([-6,4,0,-6-k*4.,6,4],ink,W)
		"m0":
			arc(Vector2.ZERO,15.,-.12,2.26,ink,W)
			arc(Vector2.ZERO,15.,PI-.12,PI+2.26,ink,W)
			stroke([-22,10,22,-10],ink,W)
			dot(Vector2(-19.,8.6),ink,3.92)
		"m1":
			for j in 3:
				var y:=-12.+12.*j
				line(-22.,y,-10.+4.*float(j==1),y,ink,W)
			stroke([-4,19,21,0,-4,-19,4,0,-4,19],ink,W)
		"m2":
			stroke([-17,0,-10,-16,10,-16,17,0,10,16,-10,16,-17,0],ink,W)
			diamond(Vector2.ZERO,6.,ink)
			for s:int in [-1,1]:
				for y:int in [-9,0,9]:line(s*14.,y,s*23.,y,ink,W)
		"m3":
			stroke([-22,-12,-12,10,12,10,22,-12,9,-3,0,-20,-9,-3,-22,-12],ink,W)
			line(-11,17,11,17,ink,W)
		"m4":
			arc(Vector2.ZERO,16.,.0,TAU,ink,W)
			diamond(Vector2.ZERO,4.5,ink)
			for j in 4:
				var d:=Vector2.from_angle(j*PI*.5)
				draw_line(d*11,d*24,ink,W,true)
		"plugins":
			for m:float in [11.,22.]:
				var chain:=PackedVector2Array()
				for j in 7:chain.append(Vector2.from_angle(TAU*j/6.-PI*.5)*float(m))
				draw_polyline(chain,ink,W,true)
			for j in 3:
				var n:=Vector2.from_angle(j*TAU/3.+PI*.5)
				draw_line(n*11,n*22,ink,W,true)
		"factions":
			for i in 3:
				var theta:=i*TAU/3.-PI*.5+.21*k
				arc(Vector2.from_angle(theta)*11.,12.,theta-2.63,theta+2.63,ink,W)
			dot(Vector2.ZERO,ink,3.)
		"enemies":
			stroke([-24,-14,-13,8,0,21,13,8,24,-14,11,-4,0,-9,-11,-4,-24,-14],ink,W)
			diamond(Vector2(0,4),6.,ink)
	draw_set_transform(Vector2.ZERO)
