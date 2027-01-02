extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("res://src/ui/FlightText.gd")
const Text := preload("res://src/ui/EffectText.gd")
const Book := preload("res://src/training/DrillBook.gd")
const Scope := preload("res://src/training/DrillScope.gd")
const UI := preload("res://src/ui/port/OpticalDesk.gd")
const TABS := [Rect2(395,23,243,76),Rect2(656,23,243,76)]
const FIELD := Rect2(1081,329,726,292)
const TRACK := Rect2(1086,647,626,40)
const PLAY := Rect2(1735,637,71,58)
const ICE := Color("e7f7ff")
const DIM := Color("96b3cb")
const BEAM := Color("81d4ff")
const INDEX_TIME := 0.35
const FOCUS_FRAME := [31,91,66,107,42,6]
var scope := Scope.new()
var glass := UI.new()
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
	size=UI.SIZE
	glass.c=self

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
	return Rect2(135.-sin(PI*i/5.)*54.,161.+i*120.,372.,110.)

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
		if event.button_index==MOUSE_BUTTON_LEFT:
			for index in TABS.size():
				if TABS[index].has_point(at):
					if selecting!=(index==1): flip(index==1)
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

func thumbnail(index: int,p: Vector2,s: float) -> void:
	if index==5:
		for i in 2:
			var offset := Vector2(26,-27)*(1 if i==0 else -1)
			scope.hull(self,1+i*2,p+offset*s,s*0.64,-0.30,-1)
	else: scope.hull(self,index,p,s,-0.28,-1)

func _draw() -> void:
	highlights.begin(pointer)
	glass.steady = steady
	glass.age = indexed
	var tab_names := [Msg.drill_panel_loadout,Msg.drill_panel_target]
	for i in 2:
		var b: Rect2 = TABS[i]
		glass.tab(b,tab_names[i],selecting==(i==1),highlights.over(b),31)
	if not selecting:
		thumbnail(choice,Vector2(1170,971),.61 if choice!=0 else .52)
		return
	var tone := Color(Book.TONES[choice]).lerp(BEAM,.54)
	scope.sample(choice,floori(clock),steady)
	_list()
	_model(tone)
	_project(tone)
	_notes(tone)

func _list() -> void:
	for i in Book.ROSTER.size():
		var box := row(i)
		var on := i==choice
		var lit := highlights.over(box)
		var pivot := box.get_center()-Vector2(121.,0.)
		var ink := Color(Book.TONES[i]).lerp(BEAM,.4)
		var radius := 51. if on else 44.
		if on or lit:
			glass.beam(pivot,pivot+Vector2(289.,0.),83.,Color(ink,.13),Color(ink,0.))
			glass.halo(pivot,107.,108.,Color(ink,.14))
			glass.arc(pivot,radius+5.,2.52,3.97,ink,2.)
			glass.spark(pivot+Vector2.from_angle(2.52)*(radius+5.),ink,.78)
		glass.arc(pivot,radius,0.,TAU,Color(ink,.64 if on or lit else .2))
		thumbnail(i,pivot,(.80 if i else .62)*(1.1 if on else 1.))
		glass.module_title(pivot+Vector2(83.,-2.),Book.NAMES[i],30 if on else 27,211.,ICE if on or lit else UI.PALE)
		glass.write(pivot+Vector2(83.,33.),Book.THEMES[i],21,211.,ink if on else DIM)

func _model(tone: Color) -> void:
	var phase := smoothstep(0.,INDEX_TIME,indexed)
	var hub := Vector2(766,462)
	var a := -.66-.61*(1.-phase)+.12*sin(clock*TAU/Scope.PERIOD)
	glass.sight(hub,193.,tone,a)
	var value := Msg.drill_panel_passive if choice==0 else Msg.drill_panel_ships
	if choice in [1,2,3,4]:
		value=L.msg("drill_panel_hull")%Book.HULLS[Book.ROSTER[choice]][1]
	glass.title(Vector2(509,210),Book.NAMES[choice],46,513.,ICE,UI.MID)
	glass.write(Vector2(575,711),value,24,382.,tone,UI.MID)
	if choice==Scope.FORMATION:
		var start := 0 if clock<Scope.CHANGEOVER else 2
		for j in 2:
			var index := Book.ROSTER.find(Book.ROSTER[5][start+j])
			scope.hull(self,index,hub+Vector2(54,-72)*(1-j*2),1.52,-.34,-1)
	else:
		var scale_ := (2.36 if choice==0 else 2.76)*(.87+.13*phase)
		var angle := -.25 if choice!=2 else -.12
		scope.hull(self,choice,hub,scale_,angle-.17*(1.-phase),clock/60.)

func _project(tone: Color) -> void:
	var hot := highlights.over(FIELD)
	var ink := tone if hot else Color(tone,.61)
	var mid := FIELD.get_center()
	glass.write(Vector2(1082,274),Msg.drill_panel_attack_demo,24,182.,DIM)
	glass.title(Vector2(1259,274),scope.phase(),30,276.,ICE)
	glass.num(Vector2(1534,273),"%.2f   /   %.2f s"%[floori(clock)/60.,Scope.PERIOD/60.],26,267.,DIM,UI.RIGHT)
	glass.halo(mid,533.,264.,Color(tone,.075))
	if choice!=Scope.FORMATION:
		for i in 7:
			var at := mid+Vector2(0.,(i-3)*43.)
			for side: int in [-1,1]:
				glass.beam(at,at+Vector2(side*371.,0.),1.2,Color(ink,.23 if i==3 else .111),Color(ink,0.))
		for j in 16:
			var d := mid+Vector2((j-7.5)*43,0.)
			for k in 5:
				glass.dot(d+Vector2(0.,(k-2)*43.),1.4,Color(ink,.31))
	var start := TRACK.position+Vector2(0,20)
	var end := start+Vector2(TRACK.size.x,0)
	var cursor := start.lerp(end,floorf(clock)/(Scope.PERIOD-1.))
	glass.line(start,end,Color(tone,.31),2.)
	if start!=cursor: glass.line(start,cursor,tone,2.25)
	for event: int in scope.impacts():
		var point := start.lerp(end,event/float(Scope.PERIOD-1))
		glass.line(point-Vector2(0,13),point-Vector2(0,5),UI.AMBER,2.)
	var touch := highlights.over(TRACK)
	glass.spark(cursor,ICE if touch else tone,1.27)
	glass.line(cursor-Vector2(0,9),cursor+Vector2(0,9),ICE,2.5)
	var center := PLAY.get_center()
	var hover := highlights.over(PLAY)
	glass.arc(center,27.,-1.16,4.65,ICE if hover else Color(tone,.62),1.7)
	if hover: glass.halo(center,56,56,Color(tone,.22))
	if paused:
		draw_colored_polygon(PackedVector2Array([center+Vector2(-7,-10),center+Vector2(11,0),center+Vector2(-7,10)]),ICE)
	else:
		for j: int in [-1,1]:
			var p := center+Vector2(j*5,0)
			glass.line(p-Vector2(0,9),p+Vector2(0,9),ICE,4.)

func _notes(tone: Color) -> void:
	var action := Msg.drill_panel_test if choice==0 else (Msg.drill_panel_formation if choice==5 else Msg.drill_panel_attack)
	var tactic := Msg.drill_panel_adjust if choice==0 else Msg.drill_panel_tactic
	for i in 2:
		var y := 792.+i*72.
		glass.write(Vector2(551,y),tactic if i else action,23,127.,tone,UI.RIGHT)
		var words := Text.effect_lines(Book.MOVE[choice] if not i else Book.COUNTER[choice],1067,25)
		for j in words.size():
			glass.write(Vector2(723,y-12.*(words.size()-1)+j*32.),words[j],25,1071.,UI.PALE)
