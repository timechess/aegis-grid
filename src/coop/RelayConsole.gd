extends "res://src/ui/bridge/art.gd"

const Lex := preload("res://src/ui/locale/Catalog.gd")

# A local transceiver, not a second lobby. The crew panel only reads the
# current directory, transport and room. CoopSession owns all network actions.
const ScaleDial := preload("res://src/ui/bridge/DialScale.gd")
const Fighter := preload("res://src/render/Starfighter.gd")
const Routes := preload("Routes.gd")
const StarFields := preload("res://src/ui/bridge/StarFields.gd")
const VIEW := Vector2(1920,1080)
const HUB := Vector2(730,589)
const FIELDS := [Rect2(1302,332,441,64),Rect2(1187,498,191,75),
	Rect2(1187,684,366,72),Rect2(1577,684,166,72)]
const TX := Rect2(108,390,176,178)
const RX := Rect2(108,568,176,182)
const HOST := Rect2(1403,496,340,79)
const JOIN := Rect2(1187,802,556,92)
const BACK := Rect2(112,881,191,62)
const QUIT := Rect2(108,792,180,70)
const COPY := Rect2(1590,324,153,63)
const PREVIOUS := Rect2(589,785,74,48)
const NEXT := Rect2(797,785,74,48)
const SEATS := [Vector2(0,-164),Vector2(-166,-1),Vector2(166,-1),Vector2(0,153)]
const WAIT := Color("6a859a")
const FRAME := Color("13273b")
const LIGHT := Color("8cceff")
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
var matte: ColorRect
var sky: ColorRect
var glass: ColorRect
var globe: ColorRect
var ships: Array[Fighter] = []
var locks := {}
var page_keys := []
var quiet := false

func _plate(shader: Shader,span: Vector2) -> ColorRect:
	var plate := ColorRect.new()
	plate.size = span
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.show_behind_parent = true
	if shader:
		var coat := ShaderMaterial.new()
		coat.shader = shader
		plate.material = coat
	else: plate.color = Color.BLACK
	add_child(plate)
	return plate

func _ready() -> void:
	hide()
	size = VIEW
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true

# Single-player runs never allocate the extra display or ship renderers.
func _mount() -> void:
	matte = _plate(null,VIEW)
	var window := c.flow.bridge.stage.material as ShaderMaterial
	sky = _plate(window.shader,VIEW)
	sky.material.set_shader_parameter("world_phase",window.get_shader_parameter("world_phase"))
	sky.material.set_shader_parameter("sky_id",window.get_shader_parameter("sky_id"))
	sky.material.set_shader_parameter("focus",1.0)
	sky.material.set_shader_parameter("zoom",1.034)
	glass = _plate(preload("res://src/ui/bridge/glass.gdshader"),VIEW)
	glass.material.set_shader_parameter("keys",0)
	glass.material.set_shader_parameter("tilt",1.0)
	glass.material.set_shader_parameter("center",HUB)
	globe = _plate(preload("res://src/ui/bridge/map.gdshader"),Vector2.ONE*371.52)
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
	if not sky: _mount()
	position = c.offset
	# Expand-mode windows can expose the flight behind the fixed glass.
	matte.visible = c.size!=VIEW
	matte.position = -position
	matte.size = c.size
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
	var centre := Vector2(1527+sin(anim*0.24)*9,1030+cos(anim*0.33)*6) if not quiet else Vector2(1530,1030)
	sky.material.set_shader_parameter("time_s",5.0 if quiet else anim)
	sky.material.set_shader_parameter("centre",centre)
	glass.material.set_shader_parameter("sunlight",StarFields.sunlight(c.flow.bridge.sky_index,centre,1.034))
	glass.material.set_shader_parameter("time",anim)
	glass.material.set_shader_parameter("heading",pointer_axis)
	glass.material.set_shader_parameter("rotor",-pointer_axis*0.34)
	glass.material.set_shader_parameter("rimlight",0.0 if quiet else sin(PI*_elapsed(shutter_at,0.51))*0.42)
	globe.visible = scene!="seats"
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
	return Rect2(514,547+83*(i-(page_keys.size()-1)*0.5),432,76)

func _level(i: int) -> Rect2:
	return Rect2(1187+190*i,686,176,61)

func _ready_key(host: bool) -> Rect2:
	return Rect2(1187,784,260 if host else 556,84)

func _start_key() -> Rect2:
	return Rect2(1471,784,272,84)

func _elapsed(start: float,span: float) -> float:
	return 1.0 if quiet else smoothstep(0.0,span,c.clock-start)

func _text(x: float,y: float,text: String,pt: int,tone: Color,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := Faces.display() if pt>=30 else Faces.body()
	tag(x,y,text,Language.fitted(font,text,w,pt),tone,w,align,font)

func _draw() -> void:
	if scene!=_page() or not visible: return
	if scene!="seats":
		for ship in ships: ship.hide()
	ScaleDial.paint(self,HUB,393.0,-0.34*pointer_axis,anim)
	var kick := sin(PI*_elapsed(switch_at,0.28))
	ScaleDial.rail(self,HUB,393.0,pointer_axis,kick,kick)
	logo(Vector2(147,253),36)
	tag(201,248,Lex.legend("aegis"),25,Frost,-1,0,heavy)
	tag(202,273,Lex.legend("grid"),15,Lit,-1,0,head)
	var title := Lex.line("voyage_autopilot",Lex.english) if c.automatic else Lex.line("game_name",Lex.english)
	var legend := Lex.legend("local_02_04")
	if scene=="seats": legend = Lex.legend("wing_02d_of_04")%c.state.order.size()
	elif scene=="link": legend = Lex.legend("relay_07")
	tag(1188,235,legend,17,Ice,-1,0,head)
	_text(1187,291,title,40,Pale,499)
	rule(1187,310,565,Color(Dim,0.72))
	shine(Vector2(1187,310),Ice,1.82)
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

func _beacon() -> void:
	var origin := HUB
	var a := anim*0.82+relay_k*PI
	for k in 4:
		var t := fposmod(anim*.24+k*.25,1.)
		if receiving:t=1.-t
		var alpha := sin(PI*t)
		arc(origin,145.+t*91.,.0,TAU,Color(Ice,alpha*.28),1.42)
	for j in 6:
		var dir_ := Vector2.from_angle(TAU*j/6.)
		draw_line(origin+dir_*153,origin+dir_*235,Color(Ice,.21),1.,true)
		diamond(origin+dir_*221,4.,Dim,false)
	for j in 35:
		var u := Vector2.from_angle(a-.011*j)
		var v := Vector2.from_angle(a-.011*(j+1))
		var k := (35.-j)/35.
		draw_polygon(PackedVector2Array([origin,origin+u*235,origin+v*235]),PackedColorArray([Color(Ice,.006),Color(iceblue,k*.397),Color(iceblue,k*.397)]))
	var p := origin+Vector2.from_angle(a)*237.
	beam(origin,p,2.,Color(Ice,.11),Lit)
	shine(p,Ice,4.)
	var me := origin+Vector2(63,-39)
	halo(me,38,33,Color(Ice,.57))
	diamond(me,9.3,Frost)
	diamond(me,14.+fposmod(anim*31.,21.),Color(Ice,1.-fposmod(anim*31.,21.)/21.),false)
	stroke([me.x+11,me.y,me.x+66,me.y-61,me.x+121,me.y-61],Lit,1.3)
	tag(me.x+65,me.y-71,Lex.legend("local"),16,Frost,-1,0,mono)
	tag(origin.x-162,origin.y-231,Lex.legend("relay_07_alt"),17,Lit,324,1,small)
	var status := Lex.line("relay_console_listening_for_lan_games",Lex.english) if c.directory.listener else Lex.line("relay_console_lan_scan_unavailable",Lex.english)
	if scene=="link": status = Lex.line("relay_console_fleet_relay",Lex.english)
	_text(origin.x-205,origin.y+238,status,21,Ice,410,HORIZONTAL_ALIGNMENT_CENTER)

func _transceiver() -> void:
	var origin := Vector2(195.,568.)
	var k := relay_k
	var ice := Color("64ccff")
	var n := Color("040d19")
	var s := Color("34546c")
	var light := Color("94cafa")
	for side: int in [-1,1]:
		var x := origin.x+side*57
		stroke([x-15*side,461,x,476,x,660,x-15*side,675],s,1.6)
	for j in 2:
		var p := origin+Vector2(0,-52+104*j)
		var focus := j==int(receiving)
		var over := (TX if j==0 else RX).has_point(c.cursor-c.offset)
		var col := Pale if focus else (Lit if over else Dim)
		_text(112,p.y+(-100.0 if j==0 else 124.0),Lex.line("relay_console_transmit",Lex.english) if j==0 else Lex.line("relay_console_receive",Lex.english),24,col,166,HORIZONTAL_ALIGNMENT_CENTER)
		if j==0:
			for m in 3:
				stroke([origin.x-8,p.y+6.-11*m,origin.x,p.y-2.-11*m,origin.x+8,p.y+6.-11*m],Color(col,.8-.14*m),2.)
		else:
			for m in 3:
				stroke([origin.x-8,p.y-6.+11*m,origin.x,p.y+2.+11*m,origin.x+8,p.y-6.+11*m],Color(col,.8-.14*m),2.)
	for side:int in [-1,1]:
		var x := origin.x+side*31.
		line(x,origin.y-93,x,origin.y+93,n,15.)
		line(x,origin.y-93,x,origin.y+93,s,3.)
		line(x-2,origin.y-93,x-2,origin.y+93,Dim,1.)
		for j in 15:
			line(x+side*34.,origin.y-80+j*11.,x+side*(46 if j%7==0 else 39),origin.y-80+j*11,Color(Dim,.55))
	draw_set_transform(origin+Vector2(0.,-50.+k*100.))
	halo(Vector2.ZERO,97,100,Color(iceblue,.34))
	slab([-68,-26,-52,-44,53,-44,69,-26,69,27,54,44,-52,44,-68,27],[s,light,s,n,n,s,s,n])
	slab([-63,-24,-50,-38,50,-38,63,-24,63,23,50,36,-50,36,-63,23],[s,s,s,Seal,n,n,Seal,n])
	stroke([-65,-24,-52,-39,51,-39,65,-24],Lit,1.5)
	for j in 5:
		var y := -11+j*6
		line(-53,y,-32,y,n,2.)
		line(34,y,53,y,n,2.)
		line(-53,y+1.5,-32,y+1.5,s,1.)
		line(34,y+1.5,53,y+1.5,s,1.)
	line(-25,-26,25,-26,ice,2.8)
	tag(-38,11,Lex.legend("tx") if k<.5 else Lex.legend("rx"),29,Frost,76,1,heavy)
	draw_set_transform(Vector2.ZERO)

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


func _key(b: Rect2,key: String,caption: String,primary := false,foot := "") -> void:
	var enabled: bool = key in c.zones
	var on: bool = enabled and key==c.focus
	var lit := on or (enabled and primary)
	var x := b.position.x
	var y := b.position.y
	var x2 := b.end.x
	var y2 := b.end.y
	var h := b.get_center().y
	var cut := 11.0 if b.size.y<70 else 19.0
	var high := Color("2c536f") if on else (Color("17324c") if lit else FRAME)
	var edge := Lit if on else (LIGHT if lit else Line)
	var base := Ink if enabled else Color("08101a")
	var text := Frost if on else (Lit if lit else (Color("acc2d1") if enabled else WAIT))
	slab([x,y+cut,x+cut,y,x2,y,x2,y2-cut,x2-cut,y2,x,y2],[high,high,high,base,base,base])
	stroke([x,y2,x,y+cut,x+cut,y,x2,y,x2,y2-cut,x2-cut,y2,x,y2],edge,1.7)
	beam(Vector2(x+cut,y+3),Vector2(x2-4,y+3),1.6,edge,Color(edge,0.04))
	for side: int in [-1,1]:
		var margin := x+14 if side<0 else x2-14
		line(margin,h-13,margin,h+13,Ink,6.0)
		line(margin,h-13,margin,h+13,edge,2.4)
		if lit: halo(Vector2(margin,h),18,38,Color(iceblue,0.71))
	if b.size.x>200:
		for k in 3:
			var shift := x+25+k*7
			line(shift,h-12,shift-5,h+12,Color(edge,0.74-0.18*k),2.1)
	if caption in ["<",">"]:
		var dx := 5 if caption=="<" else -5
		var center := b.get_center().x
		stroke([center+dx,h-7,center-dx,h,center+dx,h+7],text,2.1)
		return
	var subtitle := not foot.is_empty()
	var pt := 29 if subtitle else 22
	var gap := 45 if b.size.x>200 else 18
	_text(x+gap,h+(2 if subtitle else 8),caption,pt,text,b.size.x-2*gap,HORIZONTAL_ALIGNMENT_CENTER)
	if subtitle: tag(x+gap,h+25,foot,14,edge if lit else (Dim if enabled else WAIT),b.size.x-2*gap,1,small)

func _well(i: int,box: LineEdit) -> void:
	var b: Rect2 = FIELDS[i]
	var on: bool = box.has_focus() or b.has_point(c.cursor-c.offset)
	var tone := Ice if on else Color(Line,0.91)
	var x := b.position.x
	var y := b.position.y
	var r := b.end.x
	var v := b.end.y
	var top := Color("03080f")
	var base := Color("11283c") if on else Color("0a1726")
	slab([x,y,r,y,r,v-9,r-9,v,x,v],[top,top,base,base,base])
	stroke([x,y,x,v,r-9,v,r,v-9,r,y],tone,1.32)
	if on: beam(Vector2(x,v),Vector2(r-10,v),1.8,Lit,Color(Ice,0.16))

func _radio() -> void:
	_transceiver()
	_text(112,837,Lex.line("relay_console_lan_games",Lex.english),24,Lit,166,HORIZONTAL_ALIGNMENT_CENTER)
	_key(BACK,"back",Lex.line("relay_console_back",Lex.english))
	_text(1187,373,Lex.line("coop_session_callsign",Lex.english),22,Dim,105)
	for i in FIELDS.size(): _well(i,[c.input_name,c.host_port,c.input_ip,c.join_port][i])
	var tx := Lit.lerp(Dim,relay_k)
	var rx := Dim.lerp(Lit,relay_k)
	tag(1187,434,Lex.legend("tx_lan_beacon"),17,tx,-1,0,head)
	tag(1444,434,Lex.legend("tag_142_80_mhz"),18,tx,299,2,mono)
	_spectrum(1187,462,556)
	_key(HOST,"host",Lex.line("relay_console_open_to_lan",Lex.english),not receiving,Lex.legend("open_channel"))
	_text(1187,603,Lex.line("relay_console_host_port",Lex.english),19,tx,191,HORIZONTAL_ALIGNMENT_CENTER)
	_text(1403,603,Lex.line("relay_console_public_lan_no_password",Lex.english),19,tx,340,HORIZONTAL_ALIGNMENT_CENTER)
	tag(1187,659,Lex.legend("rx_direct_link"),17,rx,-1,0,head)
	tag(1444,659,Lex.legend("tag_137_40_mhz"),18,rx,299,2,mono)
	_key(JOIN,"join",Lex.line("relay_console_join_by_ip",Lex.english),receiving,Lex.legend("direct_link"))

func _directory() -> void:
	var count: int = c.directory.rooms.size()
	var paging: bool = c.last_page()>0
	var center_y := 0.5*(_row(0).position.y-347)+347
	var label_y := minf(414,center_y+2)
	_text(580,label_y,Lex.line("relay_console_lan_games_2",Lex.english),28,Pale,300,HORIZONTAL_ALIGNMENT_CENTER)
	tag(610,label_y+27,Lex.legend("rx_02d_contacts")%count,15,Ice,240,1,mono)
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
		var bg := Color("19364c") if hot else Color("081527e6")
		var r := b.end.x
		var rim := Color(Ice,0.56 if hot else 0.21)
		slab([x,y-26,x+12,y-38,r,y-38,r,y+25,r-13,y+38,x,y+38],[bg,bg,bg,Ink,bg,bg])
		stroke([x,y+35,x,y-26,x+12,y-38,x+68,y-38],tint,2.0)
		stroke([x+3,y+38,r-13,y+38,r,y+25,r,y-36],rim,1.4)
		line(r-78,y-19,r-78,y+19,rim,1.3)
		if hot:
			shine(Vector2(x,y),Ice,2.4)
			line(r,y-12,r,y+12,tint,2.6)
		_text(x+16,y-4,entry.name,22,tint,227)
		tag(x+16,y+23,"%s:%d"%[entry.ip,entry.port],18,Dim,231,0,tech)
		_text(x+251,y-4,Language.t(Routes.Voyage.LEVELS[entry.difficulty]),19,tint,103,HORIZONTAL_ALIGNMENT_CENTER)
		tag(x+251,y+23,"%d / %d"%[entry.count,Routes.CAPACITY],18,Ice,103,1,mono)
		_text(x+354,y+9,Lex.line("relay_console_full",Lex.english) if full else Lex.line("relay_console_join",Lex.english),20,WAIT if full else tint,70,HORIZONTAL_ALIGNMENT_CENTER)
	if paging:
		_key(PREVIOUS,"earlier","<")
		_key(NEXT,"later",">")
		tag(673,816,"%02d / %02d"%[1+c.room_page,1+c.last_page()],18,Lit,114,1,mono)
	else:
		var y := minf(803,_row(page_keys.size()-1).end.y+76)
		_spectrum(623,y,214)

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
	_text(1188,486,title,34,Pale,550)
	_spectrum(1187,555,556)
	if not issue.is_empty():
		var msg := _problem_text(issue)
		var font := Faces.body()
		draw_multiline_string(font,Vector2(1187,645),msg,0,550,25,-1,Lit)
	if not closing: _key(JOIN,"back",Lex.line("relay_console_back",Lex.english) if issue else Lex.line("relay_console_cancel",Lex.english),true,Lex.legend("return") if issue else Lex.legend("disconnect"))

# A lock travels only after the authoritative room marks that pilot ready.
# The ring positions follow the actual seat order, even after a captain swap.
func _berths() -> void:
	var state: Dictionary = c.state
	var n: int = state.order.size()
	_text(111,423,Lex.line("relay_console_berths",Lex.english),23,Ice,168,HORIZONTAL_ALIGNMENT_CENTER)
	for j in Routes.CAPACITY:
		var id: int = state.order[j] if j<n else 0
		var active := id!=0
		var self_ship: bool = active and c.me==id
		var ready := locks.has(id)
		var age := _elapsed(shutter_at+0.055*j,0.44)
		var pos: Vector2 = HUB+SEATS[j]*lerpf(0.72,1.0,age)
		var ship := ships[j]
		if not active: ship.hide()
		var col := Pale if self_ship else (Lit if active else WAIT)
		var sync := _elapsed(locks[id],0.32) if ready else 0.0
		var signal_pos := Vector2(241,492+57*j)
		tag(135,signal_pos.y+6,"0%d"%(j+1),18,col,-1,0,mono)
		line(172,signal_pos.y,253,signal_pos.y,Color(Dim,0.42),1.3)
		if ready: shine(signal_pos,Lit,3.8)
		elif active: diamond(signal_pos,5.5,Ice,false)
		else: dot(signal_pos,Line,2.0)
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
		var status := Lex.legend("open")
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
				ship.scale = Vector2.ONE*1.45
				ship.set_preview(anim,0.25-0.22*sync)
				ship.material.set_shader_parameter("opacity",0.38+0.62*age)
				ship.material.set_shader_parameter("line_phase",anim)
			status = Lex.legend("host") if id==state.host else (Lex.legend("ready") if ready else Lex.legend("pilot"))
			if self_ship:
				diamond(pos+Vector2(-70,0),6.0,Frost)
				diamond(pos+Vector2(70,0),6.0,Frost)
		else:
			var glow := 0.37+0.22*cos(anim*1.64+j*0.78)
			cross(pos,11,Color(Ice,glow+0.34))
			arc(pos,38+(1-glow)*12,0,TAU,Color(Ice,glow*0.43))
		tag(pos.x-72,pos.y+(-80 if j==0 else 91),"0%d  "%(j+1)+status,15,col,144,1,mono)
	logo(HUB,29+4.0*locks.size()/Routes.CAPACITY,true)
	_key(QUIT,"exit",Lex.line("relay_console_leave_room",Lex.english))

func _crew() -> void:
	var party: Variant = c.party
	var radio: Variant = party.radio
	var state: Dictionary = c.state
	var host: bool = party.captain()
	var ready: bool = state.pilots[c.me].ready
	var linked: bool = party.ready_links()
	tag(1187,368,radio.invite,28,Lit,385,0,mono)
	_key(COPY,"copy",Lex.line("relay_console_copy",Lex.english))
	if radio.invite.begins_with("127."):
		_text(1187,418,Lex.line("relay_console_local_connections_only",Lex.english),20,Ice,550)
	else:
		var others := PackedStringArray()
		for ip: String in radio.candidates:
			if ip!=radio.invite.get_slice(":",0): others.append(ip)
		if others.is_empty():
			_text(1187,418,Lex.line("relay_console_fleet_beacon_open_to_lan",Lex.english),20,Dim,542)
		else:
			_text(1187,417,Lex.line("relay_console_same_port",Lex.english),17,Dim,91)
			var text := "   ".join(others.slice(0,3))
			tag(1289,417,text,Language.fitted(tech,text,450,19),Dim,450,2,tech)
	for i in Routes.CAPACITY:
		var id: int = state.order[i] if i<state.order.size() else 0
		var y := 468+i*48
		var active := id!=0
		var own: bool = id==c.me
		var status := Lex.line("relay_console_open",Lex.english)
		if active: status = Lex.line("relay_console_ready",Lex.english) if locks.has(id) else Lex.line("relay_console_standby",Lex.english)
		rule(1187,y+16,577,Color(Line,0.71))
		tag(1187,y,"0%d"%(i+1),19,Ice if active else Line,48,0,mono)
		if active:
			var role := Lex.line("relay_console_host",Lex.english) if id==state.host else Lex.line("relay_console_wing",Lex.english)
			_text(1234,y,role,20,Ice if id==state.host else Dim,60)
			_text(1307,y,state.pilots[id].name,24,Pale if own else Lit,246)
			if own: _text(1559,y,Lex.line("relay_console_you",Lex.english),18,Ice,62)
		_text(1633,y,status,20,Lit if locks.has(id) else (Dim if active else WAIT),110,HORIZONTAL_ALIGNMENT_RIGHT)
	_text(1187,665,Lex.line("relay_console_difficulty",Lex.english),20,Dim,218)
	if host:
		for level in Routes.Voyage.LEVELS.size():
			_key(_level(level),"difficulty %d"%level,Language.t(Routes.Voyage.LEVELS[level]),level==state.difficulty)
	else:
		_text(1187,727,Language.t(Routes.Voyage.LEVELS[state.difficulty]),26,Lit,555)
	_key(_ready_key(host),"ready",Lex.line("relay_console_unready",Lex.english) if ready else Lex.line("relay_console_ready_2",Lex.english),not ready,Lex.legend("stand_down") if ready else Lex.legend("ready"))
	if host: _key(_start_key(),"start",Lex.line("relay_console_launch",Lex.english),true,Lex.legend("launch"))
	var note := Lex.line("relay_console_the_captain_launches_when_all_pilots",Lex.english)
	if not linked: note = Lex.line("relay_console_establishing_direct_links",Lex.english)
	elif state.order.size()<2: note = Lex.line("relay_console_waiting_for_a_second_ship",Lex.english)
	elif party.room.ready(): note = Lex.line("relay_console_formation_ready",Lex.english)
	_text(1187,914,note,21,Ice if linked and state.order.size()>=2 else Dim,556,HORIZONTAL_ALIGNMENT_CENTER)
