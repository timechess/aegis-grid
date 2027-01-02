extends "../archive/ArchiveScreen.gd"

const Graph := preload("TrialGraph.gd")
const Rules := Graph.Rules
const Mode := preload("res://src/campaign/Voyage.gd").Mode
const PER_PAGE := 8
const ROWS := 5
const ENGAGE := Rect2(1440,945,410,106)
const DETAIL := Rect2(1340,27,250,80)
const GOLDEN := Color("ffbc72")
var chart := Graph.new()
var fit := {}
var preview := false
var readonly := false
var clear_armed := false
var expanded := false
var list_start := 0
var sheet := 0
var best := -1
var recorded_grade := -1
var selected := {}
var collected := {}
var pressed := ""
var anchor := Vector2.INF
var last := Vector2.ZERO
var dragging := false
var inspecting := false
var stored_zoom := 1.
var stored_origin := Vector2.ZERO

func _ready() -> void:
	super()
	add_child(chart)
	resized.connect(_layout)

func _layout() -> void:
	chart.position = Vector2(0,offset.y+122.)
	chart.size = Vector2(offset.x+1242 if expanded else size.x,size.y-2.*offset.y-262)
	chart.zoom = maxf(chart.zoom,chart.fit_scale())
	chart.pan(Vector2.ZERO)

func _process(delta: float) -> void:
	if not visible: return
	super(delta)
	if not preview and not glass.steady:
		chart.time = glass.time
		chart.queue_redraw()

func present(build: Dictionary) -> void:
	fit = build
	readonly = false
	preview = false
	expanded = false
	selected = {}
	recorded_grade = -1
	clear_armed = false
	list_start = 0
	_show_panel()
	chart.selected = selected
	chart.collected = collected
	chart.steady = glass.steady
	chart.show()
	_layout()
	chart.reset()

func inspect_run(picks: Dictionary,grade := -1) -> void:
	if not Rules.valid(picks): return
	readonly = true
	fit = {}
	preview = true
	chart.hide()
	selected = picks.duplicate()
	recorded_grade = grade
	_show_panel()

func _show_panel() -> void:
	_cancel()
	inspecting = false
	sheet = 0
	var profile: Variant = flow.session.profile(Mode.RUSH)
	collected = profile.trial_collection
	best = profile.best_risk
	open()
	glass.sky.selection = Vector2(80,302)
	glass.sky.terminator = -1.62
	glass.sky.travel(1 if preview else 2,true)

func _cancel() -> void:
	dragging = false
	anchor = Vector2.INF
	pressed = ""

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT: _cancel()

func close() -> void:
	_cancel()
	if readonly:
		hide()
		flow.last_mouse = flow.get_local_mouse_position()
	elif preview:
		preview = false
		chart.show()
		hits.clear()
		pointer = Vector2.INF
		glass.sky.travel(2,glass.steady)
		queue_redraw()
	else:
		fit = {}
		super()

func _toggle_info() -> void:
	expanded = not expanded
	_layout()
	if expanded: chart.locate(chart.focus_id,chart.focus_tier)
	queue_redraw()

func _overview() -> void:
	if is_equal_approx(chart.zoom,chart.fit_scale()):
		chart.origin = stored_origin
		chart.zoom = maxf(stored_zoom,chart.fit_scale())
		chart.pan(Vector2.ZERO)
	else:
		stored_origin = chart.origin
		stored_zoom = chart.zoom
		chart.magnify(chart.fit_scale(),chart.size*.5)

func _action(p: Vector2) -> String:
	for key: String in hits:
		if hits[key].has_point(p): return key
	return chart.at(p+offset-chart.position) if not preview else ""

func _wheel(p: Vector2,step: int) -> void:
	if preview:
		choose("next" if step<0 else "prev")
	elif expanded and p.x>=1242:
		list_start = clampi(list_start-step,0,maxi(0,selected.size()-ROWS))
	else:
		chart.magnify(chart.zoom*pow(1.15,step),p+offset-chart.position)

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_cancel()
		pointer = Vector2.INF
		if event.keycode==KEY_ESCAPE: close()
		else: key_pressed(event.keycode)
	elif event is InputEventMagnifyGesture and not preview:
		chart.magnify(chart.zoom*event.factor,event.position-chart.position)
	elif event is InputEventPanGesture and not preview:
		chart.pan(-event.delta*21.)
	elif event is InputEventMouse:
		pointer = event.position-offset
		var action := _action(pointer)
		var on_map := not preview and chart.get_rect().has_point(event.position)
		if event is InputEventMouseMotion:
			if anchor.is_finite() and not preview:
				if not dragging and anchor.distance_squared_to(pointer)>36.:
					dragging = true
					inspecting = false
				if dragging: chart.pan(pointer-last)
				last = pointer
			elif on_map:
				inspecting = not action.is_empty()
				if inspecting: chart.hover(action)
		elif event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed: close()
			elif event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
				_wheel(pointer,1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
			elif event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
				if event.pressed:
					pressed = action
					anchor = pointer if on_map else Vector2.INF
					last = pointer
					dragging = false
				else:
					var clicked: bool = not dragging and not action.is_empty() and action==pressed and event.button_index==MOUSE_BUTTON_LEFT
					_cancel()
					if clicked:
						if action=="back": close()
						else: choose(action)
	queue_redraw()

func key_pressed(key: Key) -> void:
	clear_armed = false
	if preview:
		match key:
			KEY_RIGHT,KEY_DOWN,KEY_TAB,KEY_PAGEDOWN: choose("next")
			KEY_UP,KEY_LEFT,KEY_PAGEUP: choose("prev")
			KEY_ENTER,KEY_KP_ENTER: choose("launch")
		return
	inspecting = true
	match key:
		KEY_UP: chart.move(Vector2.UP)
		KEY_DOWN: chart.move(Vector2.DOWN)
		KEY_LEFT: chart.move(Vector2.LEFT)
		KEY_RIGHT: chart.move(Vector2.RIGHT)
		KEY_TAB: choose("info")
		KEY_HOME: choose("reset")
		KEY_F,KEY_END: choose("fit")
		KEY_MINUS,KEY_KP_SUBTRACT: choose("out")
		KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: choose("in")
		KEY_PAGEUP: chart.pan(Vector2(0,chart.size.y*.78))
		KEY_PAGEDOWN: chart.pan(Vector2(0,-chart.size.y*.78))
		KEY_ENTER,KEY_KP_ENTER: choose("tier "+chart.focus_id+" "+str(chart.focus_tier))
		KEY_SPACE: choose("review")

func _select(action: String) -> void:
	chart.hover(action)
	inspecting = true
	var id := chart.focus_id
	if chart.zoom<.55:
		chart.locate(id,chart.focus_tier)
		return
	if not Rules.toggle(selected,id,chart.focus_tier):
		if pointer==Vector2.INF and chart.parent()!="": chart.locate(chart.parent())
		flow.lab.audio.notify("ui_detent")
		return
	flow.lab.audio.notify("ui_page")
	chart.flash_id = id
	chart.flash = chart.time
	var row := selected.keys().find(id)
	if row>=0 and (row<list_start or row>=list_start+ROWS): list_start = row
	list_start = mini(list_start,maxi(0,selected.size()-ROWS))

func choose(action: String) -> void:
	var part := action.get_slice(" ",0)
	if preview:
		match part:
			"launch":
				if not readonly and Rules.valid(selected): flow.begin_rush(fit,selected,true)
			"next","prev": sheet = posmod(sheet+(1 if part=="next" else -1),_pages())
		queue_redraw()
		return
	if part!="clear": clear_armed = false
	var id := action.get_slice(" ",1)
	match part:
		"review":
			preview = true
			chart.hide()
			sheet = 0
			hits.clear()
			pointer = Vector2.INF
			glass.sky.travel(1,glass.steady)
		"info": _toggle_info()
		"reset": chart.reset()
		"fit": _overview()
		"in","out": chart.magnify(chart.zoom*(1.2 if part=="in" else 1./1.2),chart.size*.5)
		"clear":
			if clear_armed:
				selected.clear()
				list_start = 0
			clear_armed = not clear_armed
		"prior","following":
			list_start = clampi(list_start+(ROWS if part=="following" else -ROWS),0,maxi(0,selected.size()-ROWS))
		"locate": chart.locate(id)
		"parent":
			if chart.parent()!="": chart.locate(chart.parent())
		"tier","label": _select(action)
	chart.queue_redraw()
	queue_redraw()

func _pages() -> int:
	return maxi(1,ceili(float(selected.size())/PER_PAGE))

func _draw() -> void:
	if not visible: return
	if preview:
		_review()
		return
	hits.clear()
	glass.screen()
	glass.halo(Vector2(868,14),2604.,275.,Color("010815",.82))
	glass.num(Vector2(78,84),"%02d"%Rules.risk(selected),59,93.,GOLDEN,UI.RIGHT)
	glass.line(Vector2(181,98),Vector2(206,37),Color(DIM,.89),1.7)
	glass.title(Vector2(227,87),Msg.ace_label,52,309.)
	glass.write(Vector2(88,111),Msg.ace_total,18,82.,DIM,UI.RIGHT)
	glass.write(Vector2(555,78),Msg.ace_collection,23,158.,UI.PALE)
	glass.num(Vector2(710,79),"%d / %d"%[collected.size(),Rules.tier_count()],29,131.,GOLD)
	glass.write(Vector2(875,78),Msg.ace_best,23,178.,DIM)
	glass.num(Vector2(1057,79),str(best) if best>=0 else "–",29,69.,WHITE)
	if not selected.is_empty():
		_link(Rect2(1115,28,217,79),"clear",Msg.ace_clear_warning if clear_armed else Msg.ace_clear)
	var over := hot(DETAIL,"info")
	var point := Vector2(1373,68)
	glass.nav_mark(point,"fold" if expanded else "index",WHITE if over else COOL,38.,over)
	glass.write(Vector2(1405,77),Msg.ace_hide if expanded else Msg.ace_details,24,183.,WHITE if over else UI.PALE)
	glass.return_link(BACK,hot(BACK,"back"))
	if expanded: _sidebar()
	_footer()

func _link(box: Rect2,action: String,label: String) -> void:
	var active := hot(box,action)
	var p := box.position+Vector2(0,box.size.y*.5+8)
	glass.write(p,label,23,box.size.x,WHITE if active else UI.PALE,UI.MID)
	if active:
		glass.beam(p+Vector2(6,13),p+Vector2(box.size.x-8,13),1.6,Color(COOL,0),COOL)

func _footer() -> void:
	var base := Vector2(111,993)
	for i in 2:
		var p := base+Vector2(i*172.,0)
		var over := hot(Rect2(p-Vector2.ONE*29,Vector2.ONE*58),"out" if i==0 else "in")
		var color := WHITE if over else DIM
		glass.arc(p,19.,.18,TAU-.18,color)
		glass.line(p-Vector2(9,0),p+Vector2(9,0),color,1.9)
		if i: glass.line(p-Vector2(0,9),p+Vector2(0,9),color,1.9)
	glass.num(base+Vector2(31,10),str(roundi(chart.zoom*100.))+"%",30,111.,WHITE,UI.MID)
	_link(Rect2(324,959,113,70),"fit",Msg.ace_returnmap if is_equal_approx(chart.zoom,chart.fit_scale()) else Msg.ace_fit)
	_link(Rect2(452,959,102,70),"reset",Msg.ace_reset)
	if inspecting and not expanded:
		var id := chart.focus_id
		var tier := chart.focus_tier
		var missed := chart.missing()
		var body := Graph.effect(id,tier)
		var grade: int = Rules.COST[id][tier-1]
		var color := GOLD if selected.get(id)==tier else COOL
		var rows := mini(3,EffectText.effect_lines(body,715.,22,true).size())
		var y := 1001.-(rows-1)*15.
		if not missed.is_empty():
			y += 14.
			glass.write(Vector2(674,y-32),L.t(Msg.ace_requires)+"  "+missed,21,715.,GOLD)
		glass.num(Vector2(578,1007),"+%d"%grade,36,74.,color,UI.RIGHT)
		_copy(body,Vector2(674,y),715.,22,3,UI.PALE)
	var b := Rect2(1426,944,419,106)
	glass.launch(b,L.fmt(Msg.ace_active,[selected.size()])+"   "+L.t(Msg.ace_ready),hot(b,"review"),"apply")

func _sidebar() -> void:
	var id := chart.focus_id
	var tier := chart.focus_tier
	var price: int = Rules.COST[id][tier-1]
	var on: bool = selected.get(id)==tier
	var valid := Rules.available(id,selected)
	var tone := GOLD if on else (COOL if valid else UI.RED)
	glass.halo(Vector2(1630,484),1082,1360,Color("020918",.89))
	glass.beam(Vector2(1241,155),Vector2(1241,906),1.3,Color(COOL,.42),Color(COOL,.01))
	var label := Msg.ace_on if on else (Msg.ace_activate if valid else Msg.ace_locked)
	glass.write(Vector2(1311,190),label,24,270.,tone)
	var earned := collected.has(Rules.stamp(id,tier))
	glass.write(Vector2(1581,190),Msg.ace_earned if earned else Msg.ace_uncleared,22,266.,GOLD if earned else DIM,UI.RIGHT)
	glass.title(Vector2(1302,270),Graph.short_name(id),54,428.,WHITE)
	glass.num(Vector2(1747,268),"+%d"%price,54,96.,tone,UI.RIGHT)
	if not Graph.Marks.CUTS.has(id):
		glass.write(Vector2(1311,315),Graph.Stats.caption(Rules.BOSS.find_key(id)),25,420.,COOL)
	_copy(Graph.effect(id,tier),Vector2(1311,362 if not Graph.Marks.CUTS.has(id) else 334),537.,25,5,WHITE)
	var parent := chart.parent()
	if not parent.is_empty():
		var over := hot(Rect2(1298,515,554,70),"parent")
		glass.write(Vector2(1310,557),L.t(Msg.ace_requires)+"   "+chart.missing(),23,360.,GOLD)
		glass.write(Vector2(1670,557),Msg.ace_follow,22,172.,WHITE if over else COOL,UI.RIGHT)
	glass.beam(Vector2(1308,600),Vector2(1848,600),1.5,Color(COOL,.61),Color(COOL,.06))
	glass.spark(Vector2(1311,600),COOL,.71)
	glass.title(Vector2(1310,652),L.fmt(Msg.ace_active,[selected.size()]),27,266.)
	var over := hot(Rect2(1624,609,224,64),"review")
	glass.write(Vector2(1624,650),Msg.ace_review,22,224.,WHITE if over else COOL,UI.RIGHT)
	if selected.is_empty():
		glass.write(Vector2(1307,746),Msg.ace_none,22,538.,DIM,UI.MID)
		return
	var order := selected.keys()
	for j in mini(selected.size()-list_start,ROWS):
		var key: String = order[list_start+j]
		var y := 704+j*43
		var hover := hot(Rect2(1300,y-31,550,42),"locate "+key)
		Graph.symbol(self,key,Vector2(1328,y-9),38,WHITE)
		glass.write(Vector2(1366,y),Graph.heading(key),22,400.,WHITE if hover or key==id else UI.PALE)
		glass.num(Vector2(1771,y),"+%d"%Rules.COST[key][selected[key]-1],26,76.,GOLD,UI.RIGHT)
	if selected.size()>ROWS:
		page_arrow(Vector2(1400,923),"prior",-1)
		page_arrow(Vector2(1736,923),"following",1)
		var label_range := "%02d–%02d / %02d"%[list_start+1,list_start+ROWS,selected.size()]
		glass.num(Vector2(1475,930),label_range,21,188.,DIM,UI.MID)

func _copy(body: String,at: Vector2,width: float,pt: int,rows: int,ink: Color) -> void:
	var lines := EffectText.effect_lines(body,width,pt,true)
	while lines.size()>rows and pt>15:
		pt -= 1
		lines = EffectText.effect_lines(body,width,pt,true)
	for i in lines.size():
		glass.write(at+Vector2(0,i*(pt+9)),lines[i],pt,width,ink)

func _review() -> void:
	background(Msg.ace_selection if readonly else Msg.ace_confirm)
	var grade := recorded_grade if recorded_grade>=0 else Rules.risk(selected)
	glass.title(Vector2(710,88),L.fmt(Msg.ace_risk_line,[grade,selected.size()]),34,533.,GOLDEN,UI.MID)
	var order := selected.keys()
	if order.is_empty():
		glass.title(Vector2(335,525),Msg.ace_none if not readonly else Msg.ace_empty,40,1250.,DIM,UI.MID)
	for i in mini(PER_PAGE,order.size()-sheet*PER_PAGE):
		var id: String = order[sheet*PER_PAGE+i]
		var tier: int = selected[id]
		var at := Vector2(97+903*(i%2),151+184*(i/2))
		glass.line(at,at+Vector2(818,0),Color(COOL,.34))
		Graph.symbol(self,id,at+Vector2(38,65),69,WHITE)
		glass.num(at+Vector2(0,134),"+%d"%Rules.COST[id][tier-1],33,76.,GOLDEN,UI.MID)
		glass.module_title(at+Vector2(103,49),Graph.title_of(id),29,516.,WHITE)
		if collected.has(Rules.stamp(id,tier)):
			glass.write(at+Vector2(621,48),Msg.ace_earned,19,196.,GOLD,UI.RIGHT)
		_copy(Graph.effect(id,tier),at+Vector2(103,88),714.,23,3,UI.PALE)
	if _pages()>1:
		page_arrow(Vector2(798,917),"prev",-1)
		page_arrow(Vector2(1122,917),"next",1)
		glass.num(Vector2(858,927),"%02d / %02d"%[sheet+1,_pages()],30,204.,WHITE,UI.MID)
	if not readonly:
		var warn: String = flow.session.warning()
		if not warn.is_empty(): glass.write(Vector2(90,1006),warn,23,1360.,GOLD)
		glass.launch(ENGAGE,Msg.ace_launch,hot(ENGAGE,"launch"))
