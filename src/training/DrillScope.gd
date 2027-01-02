extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# The projection owns no combat state. Only posed hulls, the warning
# geometry and a small course for a pilot icon live in this viewport.
const Book := preload("res://src/training/DrillBook.gd")
const Zone := preload("res://src/training/DrillZone.gd")
const Model := preload("res://src/training/TrialArt.gd")
const Sight := preload("res://src/training/TrialSignals.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const L := preload("res://src/ui/FlightText.gd")
const Type := preload("res://src/ui/bridge/Type.gd")
const X := Vector2.RIGHT
const Y := Vector2.DOWN
const CYAN := Color("72efee")
const INK := Color("081622")
const STEEL := Color("3b5563")
const LAUNCH := Book.READY
const STOP := LAUNCH+Book.RETURN_TIME
const SHOT := LAUNCH+Book.FIXED
const PERIOD := 210
const FORMATION := 5
const CHANGEOVER := PERIOD/2.0
var _english := false
var _scale := 0.0
var model := Model.new()
var ink := Sight.new()
var id := 0
var tick := 0
var steady := false
var units: Array[Unit] = []
var stock: Array[Unit] = []

func _init() -> void:
	clip_contents=true
	mouse_filter=MOUSE_FILTER_IGNORE
	for key: String in Book.ROSTER:
		var u := Unit.new()
		u.k=key
		u.face=X
		u.hp=1
		u.radius=Book.HULLS[key][3] if key in Book.HULLS else 50
		u.cd=175
		units.append(u)
		var idle := Unit.new()
		idle.k=u.k
		idle.cd=175
		stock.append(idle)

func sample(index: int,at: int,reduced: bool) -> void:
	# The formation contacts are static until the lead flight changes.
	var same_pose := tick==at or (index==FORMATION and (tick<CHANGEOVER)==(at<CHANGEOVER))
	if id==index and steady==reduced and same_pose and _english==L.english \
			and _scale==get_screen_transform().x.length_squared():
		tick=at
		return
	id=index
	tick=at
	steady=reduced
	queue_redraw()
	if id not in [1,2,3,4]: return
	var u := units[id]
	u.p=Vector2.ZERO
	u.prev=-X
	u.face=X
	u.cd=LAUNCH-tick if tick<LAUNCH else PERIOD+LAUNCH-tick
	u.alarm=0
	u.recoil=0.0
	match id:
		1:
			if tick>=LAUNCH: u.alarm=maxi(0,STOP-tick)
		2:
			var fall := Book.DISK_DELAY+2*Book.STAMP_STEP
			u.cd=fall-tick if tick<=fall else PERIOD+fall-tick
		3:
			if tick>=LAUNCH: u.recoil=exp(-0.18*(tick-LAUNCH))
		4:
			var lock := tick>=LAUNCH and tick<=SHOT+2*Book.BURST_STEP
			u.cd=Book.SCAN-9-tick if tick<LAUNCH else PERIOD
			u.load=clampi(tick-LAUNCH+Book.ACQUIRE,0,Book.ACQUIRE) if tick<LAUNCH or lock else 0
			u.face=X.rotated(Book.sweep(1,(tick+9.0)/Book.SCAN)) if tick<LAUNCH else X
			u.exit_point=X*1140
			if lock:
				u.alarm=SHOT+2*Book.BURST_STEP+1-tick
				if tick>=SHOT: u.recoil=exp(-0.26*((tick-SHOT)%Book.BURST_STEP))

func phase() -> String:
	match id:
		0: return Msg.drill_scope_firing
		1:
			if tick<LAUNCH: return Msg.drill_scope_plotting_course
			if tick<STOP: return Msg.drill_scope_outbound if tick<LAUNCH+Book.RETURN_TIME/2.0 else Msg.drill_scope_returning
		2:
			if tick<Book.DISK_DELAY: return Msg.drill_scope_marking
			if tick<Book.DISK_DELAY+2*Book.STAMP_STEP+10: return Msg.drill_scope_striking
		3:
			if tick<LAUNCH: return Msg.drill_scope_opening
			if tick<174: return Msg.drill_scope_advancing
		4:
			if tick<LAUNCH:return Msg.drill_scope_scanning
			if tick<SHOT:return Msg.drill_scope_locked
			if tick<SHOT+Book.BURST_STEP*2+90: return Msg.drill_scope_burst_fire
		FORMATION: return Msg.drill_scope_flight if tick<CHANGEOVER else Msg.drill_scope_flight_2
	return Msg.drill_scope_recovery

# Clip only the miniature range. The caller also uses the very same posed
# hull to draw the close-up outside its bounds, without another camera.
func hull(canvas: CanvasItem,index: int,p: Vector2,scale_: float,angle: float,clock: float) -> void:
	model.c=canvas
	canvas.draw_set_transform(p,angle,Vector2.ONE*scale_)
	model.pixel=clampf(1.0/scale_,0.2,3.1)
	if index==0:
		model.disc(Vector2.ZERO,45,Color("371f28"))
		for r: int in [12,27,42]: model.arc(Vector2.ZERO,r,model.AMBER,3)
		for i in 4:
			var a := maxf(clock,0)+i*PI/2
			var v := Vector2.from_angle(a)
			model.arc(Vector2.ZERO,54,model.BRASS,4,a,a+0.98)
			model.edge(v*48,v*64,model.BRASS,2.5)
		model.glow(Vector2.ZERO,6,model.WHITE)
	else:
		model.hull(stock[index] if clock<0 else units[index],maxf(clock,0))
	model.flush()
	canvas.draw_set_transform(Vector2.ZERO)

func _contact(z: Zone) -> void:
	if z.age<=0: return
	ink.cast(z,false,1.0,steady)
	ink.cast(z,true,1.0,steady)

func _pilot(p: Vector2,dir: Vector2) -> void:
	var n := dir.orthogonal()
	var tail := p-dir*22
	ink.halo(p,93,Color(CYAN,0.41))
	ink.disc(p,49,Color(INK,0.78))
	ink.arc(p,49,CYAN,3.5)
	ink.tri(tail-n*11,tail+n*11,tail-dir*61,CYAN,Color.WHITE,Color(CYAN,0))
	for j: int in [-1,1]:
		ink.tri(p+dir*35,tail+n*j*24,p-dir*8,Color.WHITE,CYAN,STEEL)
	ink.disc(p,6,Color.WHITE)

func _dummy() -> void:
	_pilot(X*1184,-X)
	for i in 6:
		var s := X*fposmod(i*190-tick*19,1140)
		ink.edge(s,s+X*92,CYAN,8)
		ink.edge(s,s+X*52,Color.WHITE,4.5)

func _loop(u: Unit) -> void:
	var z := Zone.scythe(u,X*85,X*1430,-Y*278)
	z.age=tick+1
	_contact(z)
	var pilot := X*1210+Y*lerpf(-174,45,smoothstep(46,84,tick))
	_pilot(pilot,-X)

func _stamps(u: Unit) -> void:
	var path := PackedVector2Array([Vector2(574,-126),Vector2(885,144),Vector2(1226,-103),Vector2(1514,120)])
	for i in 3:
		var z := Zone.seal(u,path[i],i)
		z.age=tick+1-i*Book.STAMP_STEP
		_contact(z)
	var section := mini(2,floori(tick/float(Book.STAMP_STEP)))
	var pilot := path[section].lerp(path[section+1],clampf(tick/float(Book.STAMP_STEP)-section,0,1))
	_pilot(pilot,-X)

func _gate(u: Unit) -> void:
	var step := clampi(tick-LAUNCH,0,119)
	for j: int in [-1,1]:
		var z := Zone.gate(u,X*(106+Book.SLIDE*step),X,j,120)
		z.age=tick+1
		_contact(z)
	var pilot := X*1186
	pilot.y=lerpf(-293,0,smoothstep(6,86,tick))
	_pilot(pilot,-X)

func _watch(u: Unit) -> void:
	var pilot := u.exit_point+Y*245*smoothstep(LAUNCH,SHOT+9,tick)
	ink.watch(u,1.0)
	ink.lock_meter(u,pilot)
	for j in 3:
		var age := tick-SHOT-j*Book.BURST_STEP
		if age>=0:
			var head := X*(65+age*15)
			ink.edge(head-X*31,head,ink.ROSE,13)
			ink.glow(head,16,ink.ROSE)
	_pilot(pilot,-X)

func _formation() -> void:
	var m := int(tick>=CHANGEOVER)
	for i in 2:
		var selected := m==i
		var base := size*Vector2(0.25+0.50*i,0.53)
		var tint := CYAN if selected else Color("7398b3")
		var at := base+Vector2(-92,-15)
		for j in 2:
			var slot := at+Vector2(0,84.*j)
			var key := Book.ROSTER.find(Book.ROSTER[5][i*2+j])
			hull(self,key,slot,.7,-.3,-1)
			draw_arc(slot,39.,-.86,4.58,50,Color(tint,.68 if selected else .27),1.5,true)
			L.draw(self,Type.body(),slot+Vector2(57,9),Book.NAMES[key],HORIZONTAL_ALIGNMENT_LEFT,166,22,Color("e6f2fc") if selected else tint)
		if selected:
			var tip := base-Vector2(0.,60.)
			draw_line(tip-X*27.,tip+X*27.,CYAN,1.7,true)
		L.draw(self,Type.body(),base-Vector2(120,75),Msg.drill_scope_flight if i==0 else Msg.drill_scope_flight_2,HORIZONTAL_ALIGNMENT_CENTER,240,23,tint if selected else Color("abbcd0"))
	ink.arrow(size*0.5+X*9,X,CYAN,18)
	ink.flush()

func _draw() -> void:
	_english = L.english
	_scale = get_screen_transform().x.length_squared()
	ink.c=self
	ink.pixel=1
	if id==FORMATION:
		_formation()
		return
	var origin := Vector2(68,size.y*0.5)
	var zoom := (size.x-95)/1690
	ink.pixel=1.0/zoom
	draw_set_transform(origin,0,Vector2.ONE*zoom)
	match id:
		0: _dummy()
		1: _loop(units[1])
		2: _stamps(units[2])
		3: _gate(units[3])
		4: _watch(units[4])
	ink.flush()
	hull(self,id,origin,0.72,units[id].face.angle(),tick/60.0)

func impacts() -> Array:
	match id:
		1,3: return [LAUNCH]
		2: return [Book.DISK_DELAY,Book.DISK_DELAY+Book.STAMP_STEP,Book.DISK_DELAY+2*Book.STAMP_STEP]
		4: return [SHOT,SHOT+Book.BURST_STEP,SHOT+2*Book.BURST_STEP]
	return []
