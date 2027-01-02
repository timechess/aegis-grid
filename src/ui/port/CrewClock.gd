extends "Glass.gd"

# The room owns the deadline. Both the ordinary instrument and the warning
# above open sheets use the same coordinates and the same clock.
const Rules := preload("res://src/coop/Routes.gd")
const Dial := preload("../DefenseDial.gd")

func _stamp(ms: int) -> String:
	var seconds := ceili(ms*.001)
	return "%02d:%02d"%[seconds/60,seconds%60]

func _hand(center: Vector2,radius: float,left: float,hue: Color) -> void:
	var start := -PI*.5
	var end := start+clampf(left,.0,1.)*TAU
	arc(center,radius,start,start+TAU,Color(hue,.26),2.)
	arc(center,radius,start,end,hue,2.9)
	var tip := center+Vector2.from_angle(end)*radius
	dot(tip,3.15,WHITE)

func face(p: Vector2,ms: int,still: bool,compact: bool,duration := Rules.PORT_MS,warning := Rules.PORT_WARN_MS) -> void:
	var urgent := ms<=warning
	var hue := Dial.timer_ink(ms) if duration==Rules.PORT_MS else (RED if urgent else MINT)
	var beat := .0 if still or not urgent else smoothstep(.69,1.,posmod(ms-1,1000)*.001)
	var size := 30 if compact else 42
	var radius := 17. if compact else 24.
	var step := ceili(ms*.001)*1000 if still else ms
	var span := warning if urgent else duration
	var ink := Color(DEEP,.93)
	var right := p+X*(146. if compact else 177.)
	if urgent or compact:
		var height := 52. if compact else 68.
		beam(p-X*58.,p,height,Color(ink,0.),ink)
		beam(p,right,height,ink,Color(ink,0.))
	halo(p,148.,91.,Color(hue,.11+.18*beat))
	_hand(p,radius,float(step)/span,hue)
	line(p,p-Y*(radius*.57),hue,1.85)
	line(p,p+Vector2(.39,.22)*radius,hue,1.85)
	if urgent:
		arc(p,radius+4.+3.*beat,.1,TAU-.1,Color(hue,.36+.32*beat))
		beam(p+Vector2(21.,radius+6.),right+Y*(radius+6.),1.8,hue,Color(hue,0.))
	num(p+Vector2(radius+15.,size*.35),_stamp(ms),size,139.,hue if urgent else WHITE)

func display(host: Control,crew: Control,ms: int) -> void:
	c = host
	var flow: Control = crew.flow
	var dock: Control = flow.dock
	var steady: bool = crew.lab.steady
	if crew.port_locked():
		_sealed(mini(ms,Rules.PORT_LOCK_MS),steady)
		return
	if dock.arrival.visible and ms>Rules.PORT_WARN_MS: return
	if dock.wing.seat:
		face(Vector2(1190.,72.),ms,steady,false)
		return
	if crew.state.pilots[crew.me].ready:
		face(Vector2(1589.,265.),ms,steady,false)
		return
	# Sheets reserve the gap immediately before the radio and Back controls.
	if flow.bans.visible or dock.modal_open() or flow.builds.visible or crew.confirm_leave:
		var point := Vector2(1301.,46.)
		if flow.bans.visible: point = Vector2(1077.,55.)
		elif not dock.r.pending.is_empty(): point = Vector2(1344.,55.)
		face(point,ms,steady,true)
		return
	var at := Layout.CREW_TIME.position+Vector2(35.,41.)
	if dock.drag_from>=8 and dock.part<0 and dock.shop_open:
		at.x -= 214. # Leave the nose clear while the exchange counter is out.
	face(at,ms,steady,false)
	var ready := 0
	var pilots: Array = crew.party.room.active()
	for id: int in pilots:
		if crew.state.pilots[id].ready: ready += 1
	var hue := MINT if ready else DIM
	seal(at+X*211.,"intel",hue)
	num(at+Vector2(234.,10.),"%d / %d"%[ready,pilots.size()],28,90.,hue)

func _sealed(ms: int,steady: bool) -> void:
	var k := 1.-float(ms)/Rules.PORT_LOCK_MS
	var catch_ := 1. if steady else smoothstep(.0,.24,k)
	var p := Vector2(1444.,491.)
	var at := p+Y*(14.*(1.-catch_))
	halo(p,918.,662.,Color(DEEP,.88))
	halo(p,384.,306.,Color(AMBER,.093))
	var r_ := 68.+22.*(1.-catch_)
	_hand(at,r_,.0 if steady else 1.-k,AMBER)
	for side: int in [-1,1]:
		var a := at+X*side*(r_+19.)
		beam(a,a+X*side*168.,1.65,AMBER,Color(AMBER,0.))
		trace(a,[Vector2(side*7,-9),Vector2.ZERO,Vector2(side*7,9)],GOLD,2.)
	# The two leaves meet before the last seconds are handed to flight.
	var top := at-Y*(12.+24.*(1.-catch_))
	arc(top,15.,PI,TAU,WHITE,3.)
	for s: int in [-1,1]:
		line(top+X*s*15.,top+X*s*15.+Y*12.,WHITE,3.)
	trace(at,[Vector2(-23,-4),Vector2(23,-4),Vector2(23,21),Vector2(16,28),Vector2(-23,28),Vector2(-23,-4)],GOLD,2.8)
	dot(at+Y*10.,3.8,GOLD)
	line(at+Y*10.,at+Y*18.,GOLD,3.)
	title(at+Vector2(-267.,149.),Msg.port_sealed,46,534.,WHITE,MID)
	num(at+Vector2(-150.,211.),_stamp(ms),39,300.,GOLD,MID)
