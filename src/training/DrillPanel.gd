extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("res://src/ui/FlightText.gd")
const Type := preload("res://src/ui/bridge/Type.gd")
const Text := preload("res://src/ui/EffectText.gd")
const Book := preload("res://src/training/DrillBook.gd")
const Scope := preload("res://src/training/DrillScope.gd")
const Marks := preload("res://src/ui/PortConsole.gd")
const TAB := Rect2(516,13,405,76)
const FIELD := Rect2(958,302,726,292)
const TRACK := Rect2(963,619,626,40)
const PLAY := Rect2(1612,609,71,58)
const ICE := Color("e7f7ff")
const DIM := Color("96b3cb")
const BEAM := Color("81d4ff")
const VOID := Color("050e1b")
const INDEX_TIME := 0.35
const FOCUS_FRAME := [31,91,66,107,42,6]
var scope := Scope.new()
var marks := Marks.new()
var choice := 0
var selecting := false
var steady := false
var paused := false
var scrubbing := false
var clock := 0.0
var pointer := Vector2.ZERO
var highlights := preload("res://src/ui/HoverRegions.gd").new()
var indexed := INDEX_TIME

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	get_window().focus_exited.connect(_end_scrub)
	get_window().mouse_exited.connect(_end_scrub)
	scope.position=FIELD.position
	scope.size=FIELD.size
	add_child(scope)
	scope.hide()
	size=Vector2(1728,1000)

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var p := get_local_mouse_position()
	if pointer!=p:
		pointer=p
		if scrubbing: scrub(p.x)
		if highlights.changed(p): queue_redraw()
	if selecting and indexed<INDEX_TIME:
		indexed = minf(INDEX_TIME,indexed+delta)
		queue_redraw()
	if selecting and not paused:
		var before := clock
		clock=fposmod(clock+delta*60,Scope.PERIOD)
		var switched := choice==Scope.FORMATION and (before<Scope.CHANGEOVER)!=(clock<Scope.CHANGEOVER)
		if switched or floori(before/2)!=floori(clock/2): queue_redraw()

func select(index: int) -> void:
	choice=posmod(index,Book.ROSTER.size())
	clock=FOCUS_FRAME[choice] if steady else 0.0
	indexed = INDEX_TIME if steady else 0.0
	paused=steady
	scrubbing=false
	queue_redraw()

func flip(value: bool) -> void:
	scrubbing=false
	selecting=value
	scope.visible=value
	if value: select(choice)
	queue_redraw()

func row(i: int) -> Rect2:
	return Rect2(0,146+i*124,395,116)

func scrub(x: float) -> void:
	var frame := roundf(clampf((x-TRACK.position.x)/TRACK.size.x,0.0,1.0)*(Scope.PERIOD-1))
	if paused and frame==clock: return
	paused=true
	clock=frame
	queue_redraw()

func _end_scrub() -> void:
	scrubbing=false

# Handled before faction editing. Escape from the scope returns to the
# same loadout, and Enter always belongs to the desk's launch action.
func handle(event: InputEvent,at: Vector2) -> bool:
	if event is InputEventKey and event.pressed:
		var key: int=event.keycode
		if key==KEY_TAB:
			if not event.echo: flip(not selecting)
			return true
		if not selecting: return false
		match key:
			KEY_UP,KEY_DOWN: select(choice+(1 if key==KEY_DOWN else -1))
			KEY_LEFT,KEY_RIGHT:
				paused=true
				clock=posmod(floori(clock)+(1 if key==KEY_RIGHT else -1),Scope.PERIOD)
			KEY_SPACE:
				if not event.echo: paused=not paused
			KEY_ESCAPE:
				if not event.echo: flip(false)
			KEY_ENTER,KEY_KP_ENTER: return false
		queue_redraw()
		return true
	if event is InputEventMouseButton:
		if not event.pressed:
			if event.button_index==MOUSE_BUTTON_LEFT: _end_scrub()
			return selecting
		if event.button_index==MOUSE_BUTTON_LEFT and TAB.has_point(at):
			flip(not selecting)
			return true
		if not selecting: return false
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			select(choice+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1))
		elif event.button_index==MOUSE_BUTTON_LEFT:
			for i in Book.ROSTER.size():
				if row(i).has_point(at): select(i)
			if PLAY.has_point(at) or FIELD.has_point(at): paused=not paused
			if TRACK.grow(5).has_point(at):
				scrubbing=true
				scrub(at.x)
			if at.y>=905: return false
			queue_redraw()
		return true
	return selecting

func text(x: float,y: float,s: String,pt: int,tint: Color,width := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face := Type.display() if pt>=28 else Type.body()
	L.draw(self,face,Vector2(x,y),s,align,width,pt,tint)

func thumbnail(index: int,p: Vector2,s: float) -> void:
	if index==5:
		for i in 2:
			var offset := Vector2(26,-27)*(1 if i==0 else -1)
			scope.hull(self,1+i*2,p+offset*s,s*0.64,-0.30,-1)
	else: scope.hull(self,index,p,s,-0.28,-1)

func _tab() -> void:
	var over := highlights.over(TAB)
	marks.key(TAB,BEAM,true,over)
	var center := Vector2(590,50)
	var title := Msg.drill_panel_loadout if selecting else Msg.drill_panel_target
	if selecting:
		for i in 3:
			var p := center+Vector2(0,i*12-12)
			marks.edge(p-Vector2(21,0),p+Vector2(21,0),BEAM,2)
			marks.tick(p+Vector2([-8,12,2][i],0),5,6,ICE)
		marks.flush()
		text(649,59,title,25,ICE,208)
	else:
		thumbnail(choice,center,0.54)
		text(649,44,title,18,BEAM,190)
		text(649,73,Book.NAMES[choice],24,ICE,192)
	for j in 2:
		var p := Vector2(866+12*j,50)
		var arm := Vector2(-8 if not selecting else 8,10)
		marks.edge(p,p+arm,BEAM if over or j else DIM,2)
		marks.edge(p,p+Vector2(arm.x,-arm.y),BEAM if over or j else DIM,2)
	marks.flush()

func _list() -> void:
	for i in Book.ROSTER.size():
		var box := row(i)
		var on := i==choice
		var lit := on or highlights.over(box)
		var y := box.get_center().y
		var tint := BEAM if lit else DIM
		var opacity := 0.24 if on else (0.13 if lit else 0.055)
		marks.film(box,Color(BEAM,opacity),Color(BEAM,0.0),true)
		marks.rule(0,box.end.y-1,box.size.x,Color(tint,0.54 if lit else 0.23))
		if on:
			marks.frame_light(Vector2(0,y-51),Vector2(0,y+51),BEAM)
			marks.tick(Vector2(0,y),6,9,ICE)
			marks.halo(Vector2(6,y),36,Color(BEAM,0.52))
			marks.lamp(Vector2(382,y-13),Vector2(395,y),BEAM)
			marks.lamp(Vector2(382,y+13),Vector2(395,y),BEAM)
		marks.flush()
		thumbnail(i,Vector2(70,y),0.80 if i else 0.62)
		text(134,y-2,Book.NAMES[i],28,ICE if lit else Color("c2d6df"),194)
		text(134,y+33,Book.THEMES[i],20,tint,204)
		marks.stamp_id(Vector2(323,y+8),"%02d"%(i+1),21,tint,45,HORIZONTAL_ALIGNMENT_RIGHT)

func _header(tone: Color) -> void:
	marks.film(Rect2(432,149,1296,729),Color("142b41"),VOID)
	marks.film(Rect2(432,149,1296,729),Color(VOID,0.64),Color(VOID,0.06),true)
	marks.frame_light(Vector2(432,149),Vector2(1728,149),marks.EDGE)
	marks.frame_light(Vector2(432,878),Vector2(1728,878),marks.EDGE)
	for x: int in [449,1711]:
		marks.screw(Vector2(x,168))
		marks.screw(Vector2(x,859))
	marks.rule(475,248,1209,Color(tone,0.43))
	marks.edge(Vector2(475,248),Vector2(475+232*smoothstep(0.,INDEX_TIME,indexed),248),tone,2.0)
	marks.flush()
	text(477,219,Book.NAMES[choice],40,ICE,342)
	text(856,217,Book.THEMES[choice],26,tone,343)
	var value := Msg.drill_panel_passive if choice==0 else Msg.drill_panel_ships
	if choice in [1,2,3,4]:
		value=L.msg("drill_panel_hull")%Book.HULLS[Book.ROSTER[choice]][1]
	text(1256,216,value,24,DIM,422,HORIZONTAL_ALIGNMENT_RIGHT)

func _model(tone: Color) -> void:
	var mid := Vector2(691,477)
	var phase := smoothstep(0.,INDEX_TIME,indexed)
	marks.collar(mid,184,tone,-0.66*(1.-phase),80)
	marks.edge(Vector2(913,286),Vector2(913,660),Color(marks.EDGE,0.73),1.3)
	marks.flush()
	if choice==Scope.FORMATION:
		var start := 0 if clock<Scope.CHANGEOVER else 2
		for j in 2:
			var index := Book.ROSTER.find(Book.ROSTER[5][start+j])
			scope.hull(self,index,mid+Vector2(51,-71)*(1-j*2),1.52,-0.34,-1)
	else:
		var scale_ := 2.36 if choice==0 else 2.76
		var angle := -0.25 if choice!=2 else -0.12
		scope.hull(self,choice,mid,scale_,angle,clock/60)

func _project(tone: Color) -> void:
	var mouse := highlights.over(FIELD)
	var tint := tone if mouse else Color(tone,0.56)
	text(960,285,Msg.drill_panel_attack_demo,22,tone,165)
	text(1147,285,scope.phase(),23,ICE,250)
	text(1432,285,"%.2f   /   %.2f s"%[floori(clock)/60.0,Scope.PERIOD/60.0],21,DIM,249,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(FIELD,VOID)
	for i in 18:
		var p := FIELD.position+Vector2(3+i*42,1)
		marks.edge(p,p+Vector2(0,290),Color(marks.EDGE,0.22),1.2)
	for i in 7:
		var p := FIELD.position+Vector2(1,20+i*42)
		marks.edge(p,p+Vector2(724,0),Color(marks.EDGE,0.23),1.2)
	for j in 4:
		var s := Vector2(1 if j%2 else -1,1 if j<2 else -1)
		var p := FIELD.get_center()+s*FIELD.size/2
		marks.edge(p,p-Vector2(18*s.x,0),tint,2.5)
		marks.edge(p,p-Vector2(0,18*s.y),tint,2.5)
	var from := TRACK.position+Vector2(0,20)
	var to := from+Vector2(TRACK.size.x,0)
	var at := from.lerp(to,floorf(clock)/(Scope.PERIOD-1.0))
	marks.edge(from,to,marks.EDGE,4)
	marks.edge(from,at,tone,4.5)
	for i in 8:
		var p := from.lerp(to,i/7.0)
		marks.edge(p-Vector2(0,6),p+Vector2(0,6),DIM,1.9)
	for event: int in scope.impacts():
		var point := from.lerp(to,event/float(Scope.PERIOD-1))
		marks.tick(point-Vector2(0,13),4.8,5.1,ICE)
	marks.tick(at,8.7,12.6,ICE if highlights.over(TRACK) else tone)
	marks.halo(at,38,Color(tone,0.58))
	marks.flush()
	marks.key(PLAY,tone,paused,highlights.over(PLAY))
	var center := PLAY.get_center()
	if paused:
		marks.tri(center+Vector2(-8,-12),center+Vector2(12,0),center+Vector2(-8,12),tone,ICE,tone)
	else:
		for j: int in [-1,1]:
			var p := center+Vector2(j*6,0)
			marks.edge(p-Vector2(0,11),p+Vector2(0,11),ICE,5.1)
	marks.flush()

func _notes(tone: Color) -> void:
	marks.rule(473,697,1211,Color(tone,0.35))
	marks.flush()
	for i in 2:
		var y := 749+i*60
		var title := (Msg.drill_panel_test if choice==0 else (Msg.drill_panel_formation if choice==5 else Msg.drill_panel_attack)) if i==0 else (Msg.drill_panel_adjust if choice==0 else Msg.drill_panel_tactic)
		text(480,y,title,22,tone if not i else ICE,108)
		var words := Text.effect_lines(Book.MOVE[choice] if not i else Book.COUNTER[choice],1067,25)
		for j in words.size():
			text(608,y-10*(words.size()-1)+j*30,words[j],25,ICE,1067)

func _draw() -> void:
	highlights.begin(pointer)
	marks.c=self
	_tab()
	var tone := Color(Book.TONES[choice]).lerp(BEAM,0.78)
	if not selecting: return
	scope.sample(choice,floori(clock),steady)
	_list()
	_header(tone)
	_model(tone)
	_project(tone)
	_notes(tone)
