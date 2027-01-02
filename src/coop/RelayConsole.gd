extends "res://src/ui/bridge/art.gd"

const Lex := preload("res://src/ui/locale/Catalog.gd")

# A local transceiver, not a second lobby. The crew panel only reads the
# current directory, transport and room. CoopSession owns all network actions.
const Fighter := preload("res://src/render/Starfighter.gd")
const Routes := preload("Routes.gd")
const VIEW := Vector2(1920,1080)
const HUB := Vector2(682,542)
const FIELDS := [Rect2(1289,219,489,69),Rect2(1187,430,202,73),
	Rect2(1187,641,387,72),Rect2(1600,641,178,72)]
const TX := Rect2(108,390,176,178)
const RX := Rect2(108,568,176,182)
const HOST := Rect2(1415,423,363,89)
const JOIN := Rect2(1187,768,591,92)
const BACK := Rect2(1640,33,210,70)
const QUIT := BACK
const COPY := Rect2(1602,214,176,70)
const PREVIOUS := Rect2(533,782,74,48)
const NEXT := Rect2(757,782,74,48)
const SEATS := [Vector2(0,-181),Vector2(-204,-2),Vector2(204,-2),Vector2(0,181)]
const WAIT := Color("7795ae")
var c: Variant
var scene := ""
var receiving := false
var dragging := false
var relay_k := 0.0
var switch_at := -10.0
var shutter_at := -10.0
var last_clock := 0.0
var pointer_axis := -0.21
var anim := 0.0
var sky: ColorRect:
	get: return c.sky.stage
var overlay := preload("../ui/port/Exhibit.gd").new()
var globe: ColorRect
var ships: Array[Fighter] = []
var locks := {}
var page_keys := []
var quiet := false

func _ready() -> void:
	hide()
	size = VIEW
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true

# Single-player runs never allocate the extra display or ship renderers.
func _mount() -> void:
	overlay.c = self
	globe = ColorRect.new()
	globe.show_behind_parent = true
	globe.mouse_filter = MOUSE_FILTER_IGNORE
	globe.size = Vector2.ONE*416.
	globe.material = ShaderMaterial.new()
	globe.material.shader = preload("res://src/ui/bridge/map.gdshader")
	add_child(globe)
	globe.position = HUB-globe.size*0.5
	globe.material.set_shader_parameter("ink",1.0)
	for j in Routes.CAPACITY:
		var ship := Fighter.new()
		ship.showroom = true
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://src/ui/bridge/hull.gdshader")
		ship.material = finish
		ship.hide()
		add_child(ship)
		ship.set_process(false)
		ships.append(ship)

func reset() -> void:
	receiving = false
	dragging = false
	last_clock = 0.0
	switch_at = -10.0
	shutter_at = -10.0
	pointer_axis = -0.21
	relay_k = 0.0
	scene = ""
	locks.clear()
	page_keys.clear()
	hide()

func channel(rx: bool) -> void:
	if c.party: return
	if receiving!=rx:
		receiving = rx
		switch_at = c.clock
		c.lab.audio.notify("ui_page",1.11 if rx else 0.89)
	c.focus = "join" if rx else "host"

func drag(event: InputEvent) -> bool:
	if c.party or not event is InputEventMouse: return false
	var pt: Vector2 = event.position-c.offset
	if event is InputEventMouseMotion:
		if not dragging: return false
		if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			dragging = false
			return false
		if pt.y<549 or pt.y>587: channel(pt.y>568)
		return true
	if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
	if not event.pressed: return false
	if TX.has_point(pt) or RX.has_point(pt):
		var field: LineEdit = c.focused_field()
		if field: field.release_focus()
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging = true
			channel(RX.has_point(pt))
		elif event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			channel(event.button_index==MOUSE_BUTTON_WHEEL_DOWN)
		else: return false
		return true
	if event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP] and pt.distance_to(HUB)<418:
		c._turn_page(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
		return true
	return false

func _page() -> String:
	if not c.party: return "search"
	if c.party.closing or c.party.problem!="" or not c.party.joined(): return "link"
	return "seats" if c.state.stage=="lobby" else ""

func present() -> bool:
	var page := _page()
	if scene!=page:
		scene = page
		dragging = false
		shutter_at = c.clock
		locks.clear()
	if page.is_empty():
		if visible: hide()
		return false
	if not globe: _mount()
	position = c.offset
	c.project_sky(true)
	if not visible: show()
	var dt := clampf(c.clock-last_clock,0,0.1)
	last_clock = c.clock
	quiet = c.lab.steady
	anim = 0.0 if quiet else c.clock
	relay_k = lerpf(relay_k,float(receiving),1.0 if quiet else 1.0-exp(-dt*21))
	var bearing := lerpf(-0.19,0.43,relay_k)
	if page=="seats": bearing = 0.56 if c.state.pilots[c.me].ready else 0.11
	if page=="link": bearing = 0.0
	pointer_axis = lerpf(pointer_axis,bearing,1.0 if quiet else 1.0-exp(-dt*19))
	var sweep := anim*0.82+relay_k*PI
	globe.visible = scene=="link" or (scene=="search" and c.directory.rooms.is_empty())
	globe.material.set_shader_parameter("phase",0.24 if scene=="search" and c.directory.rooms else 1.0)
	globe.material.set_shader_parameter("mission",2.0 if c.automatic else 0.0)
	globe.material.set_shader_parameter("t",anim)
	globe.material.set_shader_parameter("sweep",sweep+0.335)
	if page=="search":
		# Keep both link directions operable. The toggle is also moved by
		# native field focus, so paste and IME never pass through a fake editor.
		c.zones["host"] = HOST
		c.zones["join"] = JOIN
		c.zones["back"] = BACK
		var first: int = c.room_page*c.PAGE_SIZE
		page_keys = c.directory.rooms.keys().slice(first,first+c.PAGE_SIZE)
		for i in page_keys.size():
			var key: String = page_keys[i]
			if c.directory.rooms[key].count<Routes.CAPACITY: c.zones["room "+key] = _row(i)
		if c.room_page>0: c.zones["earlier"] = PREVIOUS
		if c.room_page<c.last_page(): c.zones["later"] = NEXT
	if page=="seats":
		var state: Dictionary = c.state
		var host: bool = c.party.captain()
		for id: int in locks.keys():
			if id not in state.pilots or not state.pilots[id].ready: locks.erase(id)
		for id: int in state.order:
			if state.pilots[id].ready and not locks.has(id): locks[id] = c.clock
		if c.party.ready_links():
			c.zones["ready"] = _ready_key(host)
			if host and state.order.size()>1 and c.party.room.ready(): c.zones["start"] = _start_key()
		if host:
			for i in Routes.Voyage.LEVELS.size(): c.zones["difficulty %d"%i] = _level(i)
		if c.party.radio.invite!="": c.zones["copy"] = COPY
		c.zones["exit"] = QUIT
	if page=="link" and not c.party.closing: c.zones["back"] = JOIN
	queue_redraw()
	return true

func _row(i: int) -> Rect2:
	return Rect2(HUB.x-243,523+92*(i-(page_keys.size()-1)*.5),486,85)

func _level(i: int) -> Rect2:
	return Rect2(1187+201*i,674,189,68)

func _ready_key(host: bool) -> Rect2:
	return Rect2(1187,789,273 if host else 591,88)

func _start_key() -> Rect2:
	return Rect2(1482,789,296,88)

func _elapsed(start: float,span: float) -> float:
	return 1.0 if quiet else smoothstep(0.0,span,c.clock-start)

func _text(x: float,y: float,text: String,pt: int,tone: Color,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := Faces.display() if pt>=30 else Faces.body()
	tag(x,y,text,Language.fitted(font,text,w,pt),tone,w,align,font)

func _draw() -> void:
	if scene!=_page() or not visible: return
	if scene!="seats":
		for ship in ships: ship.hide()
	halo(Vector2(1550.,562.),1273.,1658.,Color(Ink,.77))
	halo(HUB,1076.,998.,Color(iceblue,.069))
	_orbit()
	var name_ := Lex.line("bridge_multi",Lex.english)
	overlay.title(Vector2(133.,92.),name_,51,426.)
	var origin := Vector2(88.,73.)
	var cut := .82
	for side: int in [0,1]:
		for j in 2:
			arc(origin,13.+8.*j,PI*side-cut,PI*side+cut,Ice,2.5)
	dot(origin,Frost,4.5)
	var mode := Lex.line("voyage_autopilot" if c.automatic else "game_name",Lex.english)
	var caption_x := 148.+(overlay.english.get_string_size(name_.to_upper(),0,-1,51).x if Lex.english else Faces.legend(name_).get_string_size(name_,0,-1,51).x)
	overlay.write(Vector2(minf(588.,caption_x)+17.,86.),mode,23,370.,Lit)
	if scene=="seats":
		_berths()
		_crew()
	elif scene=="search":
		if page_keys.is_empty(): _beacon()
		else: _directory()
		_radio()
	else:
		_beacon()
		_link()

# A directional sweep follows the same handoff as the channel switch.
# In the lobby each sector reports an actual occupied / locked berth.
func _orbit() -> void:
	var deploy := _elapsed(shutter_at,.51)
	var spread := 343.+18.*(1.-deploy)
	var count := Routes.CAPACITY
	var seats := scene=="seats"
	var angle := -PI*.5 if seats else pointer_axis*.49+anim*.022
	var gap := .092 if seats else .024
	for j in count:
		var a := angle+PI*.5*(j-.5)
		var b := a+PI*.5
		var ink := Ice
		var live := not seats
		var locked := false
		if seats:
			var i: int = [0,2,3,1][j]
			live = i<c.state.order.size()
			if live:
				var id: int = c.state.order[i]
				locked = locks.has(id)
				ink = c.art.COLORS[id-1]
		arc(HUB,spread,a+gap,b-gap,Color(ink,.58 if live else .17),1.58)
		arc(HUB,spread+8.,a+.15,b-.15,Color(ink,.19 if live else .09),1.28)
		var bearing := (a+b)*.5
		var strike := .53 if locked else (.14 if live else .031)
		arc(HUB,spread,bearing-strike,bearing+strike,Color(ink,.94 if live else .4),2.8)
		if live: shine(HUB+Vector2.from_angle(bearing)*spread,ink,3.15 if locked else 2.14)
		if seats or not page_keys.is_empty(): continue
		arc(HUB,spread-46.,a+.16,b-.16,Color(Lit,.19),1.26)
		if j%2==0:
			var hand := pointer_axis+PI*j*.5
			arc(HUB,spread-32.,hand-.37,hand+.37,Color(Ice,.83),2.02)
			shine(HUB+Vector2.from_angle(hand)*(spread-32.),Frost,3.08)
	if not seats: return
	var p := HUB+Vector2.DOWN*416.
	overlay.num(p-Vector2(83.,.0),"%02d"%c.state.order.size(),36,61.,Frost,2)
	line(p.x-6,p.y+4,p.x+6,p.y-24,Dim,1.7)
	overlay.num(p+Vector2(26.,.0),"%02d"%Routes.CAPACITY,29,62.,Dim)

func _beacon() -> void:
	var a := anim*.82+relay_k*PI
	for k in 4:
		var t := fposmod(anim*.24+k*.25,1.)
		if receiving: t = 1.-t
		arc(HUB,152.+t*133.,.0,TAU,Color(Ice,sin(PI*t)*.32),1.4)
	for j in 39:
		var u := Vector2.from_angle(a-.012*j)
		var v := Vector2.from_angle(a-.012*(j+1))
		var ink := Color(iceblue,.28*(39.-j)/39.)
		draw_polygon(PackedVector2Array([HUB,HUB+u*289.,HUB+v*289.]),PackedColorArray([Color(Ice,.0),ink,ink]))
	var p := HUB+Vector2.from_angle(a)*289.
	beam(HUB,p,1.82,Color(Ice,.07),Lit)
	shine(p,Ice,3.3)
	var home := HUB+Vector2(65.,-42.)
	halo(home,44.,43.,Color(Ice,.52))
	var k := fposmod(anim*.8,1.)
	dot(home,Frost,5.)
	arc(home,8.+k*25.,.0,TAU,Color(Ice,1.-k),2.2)
	var point := home+Vector2(128.,-141.)
	beam(home+Vector2(9.,-10.),point,1.23,Frost,Color(Ice,.39))
	overlay.seal(point,"intel",Frost)
	if scene=="link": return
	var status := Lex.line("relay_console_listening_for_lan_games" if c.directory.listener else "relay_console_lan_scan_unavailable",Lex.english)
	overlay.write(HUB+Vector2(-289.,420.),status,24,578.,Lit,1)

func _transceiver() -> void:
	var center := Vector2(196.,568.)
	var anchor := center+Vector2(65.,(relay_k-.5)*178.)
	beam(center+Vector2(65.,-118.),center+Vector2(65.,118.),1.5,Color(Ice,.43),Color(Ice,.29))
	var contact := HUB-Vector2.from_angle(lerpf(.24,-.36,relay_k))*343.
	beam(anchor,contact,1.63,Color(Ice,.84),Color(Ice,.13))
	shine(contact,Ice,2.6)
	shine(anchor,Frost,3.8)
	for j in 2:
		var p := (TX if j==0 else RX).get_center()-Vector2(15.,18.)
		var chosen := j==int(receiving)
		var over := (TX if j==0 else RX).has_point(c.cursor-c.offset)
		var ink := Frost if chosen else (Lit if over else Dim)
		var dir := -1 if j==0 else 1
		if chosen: halo(p,155.,153.,Color(Ice,.17))
		for i in 3:
			var y := (17.-7.*i)*dir
			var size_ := 18.-5.*i
			stroke([p.x-size_,p.y+y-5*dir,p.x,p.y+y,p.x+size_,p.y+y-5*dir],Color(ink,1.-.16*i),2.46)
		line(p.x-17,p.y-12*dir,p.x+17,p.y-12*dir,ink,2.28)
		_text(p.x-70,p.y+59,Lex.line("relay_console_transmit" if j==0 else "relay_console_receive",Lex.english),24,ink,140,1)

func _spectrum(x:float,y:float,w:float) -> void:
	var r := (.36+.29*sin(anim*1.73)) if receiving else .74
	var z := fposmod(anim*.47,1.)
	for j in 99:
		var u := j/98.
		var amp := exp(-pow((u-r)*6.5,2.))
		var edge := exp(-absf(u-z)*18.)
		var a := .25+.36*amp+.27*edge
		var value := absf(sin(5.46*j+anim*1.95)+sin(3.07*j-anim*3.8))
		var h := 2.0+value*(2.0+amp*8.0+edge*3.0)
		var p := x+u*w
		line(p,y-h,p,y+h,Color(Ice,a),2.1)
		if j%7==0: line(p,y+19,p,y+23,Line,1.3)
	line(x-3,y,x+w,y,Color(Lit,.32))
	var tip := Vector2(x+w*z,y)
	shine(tip,Ice,2.7)
	line(tip.x,y-20,tip.x,y+20,Color(Ice,.67),1.96)


func _key(b: Rect2,key: String,caption: String,primary := false) -> void:
	var enabled: bool = key in c.zones
	var hot: bool = enabled and key==c.focus
	var tint := Frost if hot else (Lit if enabled and primary else (Pale if enabled else WAIT))
	var p := b.get_center()
	if key=="earlier" or key=="later":
		overlay.nav_mark(p,"page",tint,36.,hot,key=="earlier")
		return
	if b==BACK:
		overlay.nav_mark(p-Vector2(63.,0.),"back",tint,41.,hot)
		overlay.write(p+Vector2(-30.,8.),caption,24,147.,tint)
		if hot: rule(b.position.x+19,p.y+23,181,Ice)
		return
	if key=="copy":
		for j in 2:
			var q := p+Vector2(-62.+6.*j,-5.+7.*j)
			draw_rect(Rect2(q-Vector2(8,9),Vector2(16.,19.)),Ink)
			draw_rect(Rect2(q-Vector2(8,9),Vector2(16.,19.)),tint,false,1.6,true)
		overlay.write(p+Vector2(-31.,8.),caption,23,125.,tint)
		return
	if key.begins_with("difficulty"):
		var hue := overlay.AMBER if primary else tint
		if primary or hot: overlay.focus_mark(p,78.,hue,hot)
		overlay.title(p+Vector2(-68.,10.),caption,30 if primary else 26,136.,hue,1)
		return
	var tone := overlay.AMBER if key=="start" and enabled else Ice
	if primary or hot:
		halo(p,b.size.x*1.46,136.,Color(tone,.2 if hot else .097))
		overlay.beam(p-Vector2(b.size.x*.45,0.),p+Vector2(b.size.x*.48,0.),b.size.y*.85,Color(tone,.0),Color(tone,.11))
	var q := Vector2(b.end.x-44.,p.y)
	var r := 29. if hot else 32.
	arc(q,r,-.98,3.86,Color(tint,.73),1.72)
	arc(q,r,-.68,.41,tone if enabled else WAIT,2.62)
	var mark := "launch"
	if key=="back": mark = "back"
	elif key=="exit": mark = "close"
	elif key=="ready": mark = "apply" if primary else "close"
	overlay.nav_mark(q,mark,tint,40.,hot)
	var x := b.position.x+12.
	overlay.title(Vector2(x,p.y+12.),caption,36 if primary else 31,b.size.x-119.,Frost if primary and enabled else tint,2)
	if hot: shine(q+Vector2.from_angle(-.68)*r,Frost,2.46)

func _well(i: int,box: LineEdit) -> void:
	var b: Rect2 = FIELDS[i]
	var hot: bool = box.has_focus() or b.has_point(c.cursor-c.offset)
	var tone := Lit if hot else Dim
	var a := Vector2(b.position.x,b.end.y)
	var z := b.end
	overlay.beam(b.position+Vector2(0,b.size.y*.5),b.end-Vector2(0,b.size.y*.5),b.size.y,Color(Ice,.107 if hot else .048),Color(Ice,.0))
	overlay.beam(a,z,1.65,Color(tone,.94),Color(tone,.32))
	line(a.x,a.y-11,a.x,a.y,tone,2.2)
	if hot: shine(a,Ice,2.7)

func _radio() -> void:
	_transceiver()
	_key(BACK,"back",Lex.line("relay_console_back",Lex.english))
	_text(1187,264,Lex.line("coop_session_callsign",Lex.english),25,Lit,99)
	for i in FIELDS.size(): _well(i,[c.input_name,c.host_port,c.input_ip,c.join_port][i])
	_text(1187,405,Lex.line("relay_console_host_port",Lex.english),21,Lit.lerp(Dim,relay_k),208)
	_key(HOST,"host",Lex.line("relay_console_open_to_lan",Lex.english),not receiving)
	_text(1415,547,Lex.line("relay_console_public_lan_no_password",Lex.english),20,Dim,353,2)
	_key(JOIN,"join",Lex.line("relay_console_join_by_ip",Lex.english),receiving)

func _directory() -> void:
	var count: int = c.directory.rooms.size()
	var paging: bool = c.last_page()>0
	var label_y := _row(0).position.y-51.
	overlay.title(Vector2(HUB.x-240.,label_y),Lex.line("relay_console_lan_games_2",Lex.english),32,377.,Pale)
	overlay.num(Vector2(HUB.x+148.,label_y),"%02d"%count,30,88.,Lit,2)
	for i in page_keys.size():
		var id: String = page_keys[i]
		if not c.directory.rooms.has(id): continue
		var entry: Dictionary = c.directory.rooms[id]
		var b := _row(i)
		var hot: bool = c.focus=="room "+id
		var full: bool = entry.count>=Routes.CAPACITY
		var tint := Dim if full else (Frost if hot else Lit)
		var y := b.get_center().y
		var x := b.position.x
		overlay.channel(b,Ice,hot,false)
		_text(x+15,y-3,entry.name,25,tint,234)
		tag(x+15,y+27,"%s:%d"%[entry.ip,entry.port],18,Dim,244,0,tech)
		_text(x+253,y-5,Language.t(Routes.Voyage.LEVELS[entry.difficulty]),22,tint,116,1)
		tag(x+253,y+26,"%d / %d"%[entry.count,Routes.CAPACITY],18,Ice,116,1,mono)
		if full: _text(x+375,y+8,Lex.line("relay_console_full",Lex.english),20,WAIT,96,1)
		else: overlay.nav_mark(Vector2(x+433.+(3. if hot else 0.),y),"launch",tint,37.,hot)
	if paging:
		_key(PREVIOUS,"earlier","")
		_key(NEXT,"later","")
		tag(HUB.x-57,813,"%02d / %02d"%[1+c.room_page,1+c.last_page()],18,Lit,114,1,mono)


func _problem_text(issue: String) -> String:
	var message := Lex.line("relay_console_check_the_lan_connection_host_ip",Lex.english)
	match issue:
		"unsupported": message = Lex.line("relay_console_use_a_desktop_build_with_the",Lex.english)
		"version": message = Lex.line("relay_console_version_or_mode_mismatch",Lex.english)
		"listen": message = Lex.line("relay_console_port_unavailable_try_a_different_port",Lex.english)
		"missing","invalid": message = Lex.line("relay_console_room_not_found_check_the_host",Lex.english)
		"closed","in_use": message = Lex.line("relay_console_the_room_is_full_closed_or",Lex.english)
		"timeout": message = Lex.line("relay_console_timed_out_check_the_host_address",Lex.english)
	return message

func _link() -> void:
	var issue: String = c.party.problem
	var closing: bool = c.party.closing!=0
	var title := Lex.line("relay_console_connecting_to_crew",Lex.english)
	if closing: title = Lex.line("relay_console_leaving_room",Lex.english)
	elif not issue.is_empty(): title = Lex.line("relay_console_connection_failed",Lex.english)
	var tone := overlay.RED if issue else Lit
	overlay.title(Vector2(1187.,463.),title,48,591.,Frost)
	if not issue.is_empty():
		var msg := _problem_text(issue)
		draw_multiline_string(Faces.body(),Vector2(1187,572),msg,0,591,26,-1,tone)
	else: _spectrum(1188,553,588)
	if not closing: _key(JOIN,"back",Lex.line("relay_console_back" if issue else "relay_console_cancel",Lex.english),true)

# A lock travels only after the authoritative room marks that pilot ready.
# The ring positions follow the actual seat order, even after a captain swap.
func _berths() -> void:
	var state: Dictionary = c.state
	var n: int = state.order.size()
	for j in Routes.CAPACITY:
		var id: int = state.order[j] if j<n else 0
		var active := id!=0
		var self_ship: bool = active and c.me==id
		var ready := locks.has(id)
		var age := _elapsed(shutter_at+0.055*j,0.44)
		var pos: Vector2 = HUB+SEATS[j]*lerpf(0.72,1.0,age)
		var ship := ships[j]
		if not active: ship.hide()
		var col: Color = c.art.COLORS[id-1] if active else WAIT
		var sync := _elapsed(locks[id],0.32) if ready else 0.0
		var axis := HUB.direction_to(pos)
		var anchor := HUB+axis*35
		var end := pos-axis*68
		beam(anchor,end,1.4,Color(Ice,0.62 if active else 0.21),Color(Ice,0.23))
		if ready:
			beam(end,end.lerp(anchor,sync),2.0,Lit,Ice)
			var phase := sync if sync<1.0 else fposmod(anim*0.71+0.23*j,1.0)
			shine(end.lerp(anchor,phase),Ice,2.9)
		for k in 3:
			var theta := anim*0.135+PI*0.25*j+TAU*k/3.0
			arc(pos,64,theta,theta+1.55,Color(col,0.53 if active else 0.36),1.4)
			dot(pos+Vector2.from_angle(theta)*64,col,1.9)
		if active:
			var pulse := sin(PI*sync)
			var angle := 0.22+0.23*sync
			for k in 4:
				var heading := 0.785+PI*k*0.5
				var r := 75.0+7.0*(1.0-sync)-3.0*pulse
				arc(pos,r,heading-angle,heading+angle,Color(Ice,0.29+0.69*sync),1.7+sync)
				if ready: arc(pos,r+4,heading-0.089,heading+0.089,Color(Lit,sync),1.6)
			halo(pos,106,110,Color(iceblue,0.27+0.46*sync+0.15*pulse))
			if pulse>0.02: arc(pos,62+33*sync,0,TAU,Color(Lit,0.82*pulse),2.0)
			ship.visible = not c.flow.comms.sticker(self,id,pos,119)
			if ship.visible:
				ship.position = pos+Vector2(0,4+2.6*sin(anim*1.8+j))
				ship.scale = Vector2.ONE*1.63
				ship.set_preview(anim,0.25-0.22*sync)
				ship.material.set_shader_parameter("opacity",0.38+0.62*age)
				ship.material.set_shader_parameter("line_phase",anim)
			if self_ship: overlay.focus_mark(pos,83.,Frost,true)
		else:
			var glow := 0.37+0.22*cos(anim*1.64+j*0.78)
			cross(pos,11,Color(Ice,glow+0.34))
			arc(pos,38+(1-glow)*12,0,TAU,Color(Ice,glow*0.43))
		if active:
			var label := pos+Vector2(0.,-103. if j==0 else 116.)
			overlay.num(label-Vector2(30.,0.),"%02d"%(j+1),23,60.,col,1)
	for i in 2:
		arc(HUB,25.,PI*i+.21,PI*i+2.92,Color(Lit,.46),1.64)
	shine(HUB,Frost,3.1+locks.size()*.48)
	_key(QUIT,"exit",Lex.line("relay_console_leave_room",Lex.english))

func _crew() -> void:
	var party: Variant = c.party
	var radio: Variant = party.radio
	var state: Dictionary = c.state
	var host: bool = party.captain()
	var ready: bool = state.pilots[c.me].ready
	if radio.invite:
		tag(1187,256,radio.invite,Language.fitted(mono,radio.invite,390.,28),Lit,390,0,mono)
		_key(COPY,"copy",Lex.line("relay_console_copy",Lex.english))
		if radio.invite.begins_with("127."):
			_text(1187,303,Lex.line("relay_console_local_connections_only",Lex.english),20,Ice,590)
		elif c.focus=="copy":
			var others := PackedStringArray()
			for ip: String in radio.candidates:
				if ip!=radio.invite.get_slice(":",0): others.append(ip)
			var text := "    ".join(others.slice(0,3))
			if text: tag(1187,303,text,Language.fitted(tech,text,591,20),Dim,591,0,tech)
	for i in Routes.CAPACITY:
		var y := 364.+i*78.
		var p := Vector2(1187.,y)
		var active: bool = i<state.order.size()
		var id: int = state.order[i] if active else 0
		var ink: Color = c.art.COLORS[id-1] if active else WAIT
		overlay.num(p+Vector2(.0,11.),"%02d"%(i+1),29,52.,ink)
		rule(p.x,p.y+33,594,Color(ink,.46 if active else .21))
		if not active:
			cross(p+Vector2(92.,0.),8.,Color(WAIT,.76))
			continue
		if id==c.me:
			overlay.channel(Rect2(p-Vector2(11.,33.),Vector2(450.,63.)),ink,true,false)
		var name_: String = state.pilots[id].name
		_text(p.x+76,y+10,name_,29,Pale,254)
		if id==state.host: _text(p.x+339,y+8,Lex.line("relay_console_host",Lex.english),20,overlay.GOLD,118)
		var locked := locks.has(id)
		var status := Lex.line("relay_console_ready" if locked else "relay_console_standby",Lex.english)
		_text(p.x+428,y+8,status,22,overlay.MINT if locked else Dim,125,2)
		if locked: Chart.check_mark(self,p+Vector2(581.,0.),overlay.MINT)
		else: arc(p+Vector2(581.,0.),6.,0.,TAU,Dim,1.7)
	for level in Routes.Voyage.LEVELS.size():
		if not host and level!=state.difficulty: continue
		var label := Language.t(Routes.Voyage.LEVELS[level])
		if host: _key(_level(level),"difficulty %d"%level,label,level==state.difficulty)
		else: overlay.title(Vector2(1187.,715.),label,31,555.,Lit,2)
	_key(_ready_key(host),"ready",Lex.line("relay_console_unready" if ready else "relay_console_ready_2",Lex.english),not ready)
	if host: _key(_start_key(),"start",Lex.line("relay_console_launch",Lex.english),true)
	var linked: bool = party.ready_links()
	if not linked or state.order.size()<2:
		var note := Lex.line("relay_console_establishing_direct_links" if not linked else "relay_console_waiting_for_a_second_ship",Lex.english)
		_text(1187,929,note,22,Dim,591,2)
