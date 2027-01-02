extends "res://src/ui/bridge/art.gd"

# A local step of the victory report, above the frozen battlefield. No
# launch commands, bridge page or room action is involved in this choice.
const Formation := preload("res://src/ui/bridge/TrialFormation.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Art := preload("res://src/ui/SortieArt.gd")
const T := preload("res://src/ui/AegisTokens.gd")
const Msg: Dictionary = Language.Lex.ZH.messages
const Readout := preload("res://src/ui/bridge/TrialReadout.gd")
const Strategies := preload("res://src/build/Strategies.gd")
const Pennant := preload("res://src/ui/StrategyMarks.gd")
const GOLD := Color("ffcf8c")
const RED := Color("ff986e")
const OFFSET := Vector2(0,48)
const NONE := -1
const SKIP := -2
const SWAP := -3
const SKIP_RECT := Rect2(602,882,316,80)
const REPLACE_RECT := Rect2(1002,882,316,80)

var flow: Control
var grid := Formation.new()
var incoming: Dictionary
var emblem: Formation.Emblem
var selected := 0
var marked := ""
var pressed := NONE
var focus := NONE
var resuming := false
var age := 0.
var seated := -1.
var mark_time := -1.
var warning := ""
var figures := Faces.caption(0,true)
var english := Faces.caption(1)
var origin: Vector2:
	get: return (size*.5-Vector2(960,540)).round()

func _ready() -> void:
	hide()
	mouse_filter = MOUSE_FILTER_IGNORE
	get_window().focus_exited.connect(_cancel_mark)
	get_window().mouse_exited.connect(_release)

func present(on_resume := false) -> void:
	if visible or flow.session.incoming_trial.is_empty(): return
	grid.arrange(flow.session.trial_builds)
	incoming = flow.session.incoming_trial
	emblem = Formation.Emblem.new(incoming)
	selected = 0
	marked = ""
	focus = NONE
	pressed = NONE
	resuming = on_resume
	warning = ""
	seated = -1.
	age = 0.
	show()
	flow.lab.instruments.queue_redraw()
	flow.queue_redraw()
	flow.lab.audio.notify("ui_page")
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()

func advance(dt: float) -> void:
	age += minf(dt,.1)
	if seated>=0. and age-seated>=.36:
		_finish()
		return
	queue_redraw()

func _release() -> void:
	pressed = NONE

func _finish() -> void:
	hide()
	pressed = NONE
	marked = ""
	incoming = {}
	flow.lab.instruments.queue_redraw()
	flow._focus_primary()
	flow.queue_redraw()
	if resuming:
		flow.title()
	else:
		flow.dissolve(.16)

func point(at: Vector2) -> int:
	var p := at-origin
	if SKIP_RECT.has_point(p): return SKIP
	if not marked.is_empty() and REPLACE_RECT.has_point(p): return SWAP
	for i in grid.centers.size():
		var d := (p-grid.centers[i]-OFFSET).abs()
		if d.x+d.y<grid.radius-1.: return i
	return NONE

func select(index: int,vertical := false) -> void:
	if not vertical: grid.column = INF
	index = posmod(index,grid.emblems.size())
	focus = NONE
	if selected==index: return
	selected = index
	marked = ""
	warning = ""
	flow.lab.audio.notify("ui_detent")

func _cancel_mark() -> void:
	focus = NONE
	marked = ""
	pressed = NONE
	warning = ""

func _activate(id: int) -> void:
	if id>=0:
		select(id)
		if marked.is_empty(): mark_time = age
		marked = flow.session.trial_builds[selected].source
		focus = SWAP
		flow.lab.audio.notify("ui_clasp")
		return
	if id!=SKIP and (id!=SWAP or marked.is_empty()): return
	if not flow.session.store_clear(marked if id==SWAP else ""):
		warning = flow.session.warning()
		return
	flow.lab.audio.notify("ui_clasp")
	if id==SKIP or flow.lab.steady:
		_finish()
		return
	grid.emblems[selected] = emblem
	marked = ""
	warning = ""
	focus = NONE
	seated = age

func handle(event: InputEvent) -> void:
	if seated>=0. or not visible: return
	if event is InputEventMouseMotion:
		var id := point(event.position)
		if pressed==NONE:
			if id>=0 and marked.is_empty(): select(id)
			focus = id if id in [SKIP,SWAP] else NONE
	elif event is InputEventMouseButton:
		var id := point(event.position)
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				pressed = id
			else:
				var click := id==pressed and not event.is_canceled()
				_release()
				if click: _activate(id)
		elif event.pressed:
			_release()
			match event.button_index:
				MOUSE_BUTTON_RIGHT: _cancel_mark()
				MOUSE_BUTTON_WHEEL_UP: select(selected-1)
				MOUSE_BUTTON_WHEEL_DOWN: select(selected+1)
	elif event is InputEventKey and event.pressed and not event.echo and not event.is_canceled():
		if event.ctrl_pressed or event.meta_pressed or event.alt_pressed: return
		_release()
		match event.keycode:
			KEY_LEFT: select(selected-1)
			KEY_RIGHT: select(selected+1)
			KEY_UP,KEY_DOWN: select(grid.neighbor(selected,1 if event.keycode==KEY_DOWN else -1),true)
			KEY_ESCAPE:
				if marked.is_empty(): focus = SKIP
				else: _cancel_mark()
			KEY_TAB: focus = SKIP if focus!=SKIP else (SWAP if not marked.is_empty() else NONE)
			KEY_ENTER,KEY_SPACE,KEY_KP_ENTER: _activate(focus if focus!=NONE else selected)
	queue_redraw()


func _title(p: Vector2,value: String,pt: int,width: float,center := false) -> void:
	var text_ := localize(value)
	if Language.english: text_ = text_.to_upper()
	var font: Font = english if Language.english else Faces.legend(text_)
	tag(p.x,p.y,text_,Language.fitted(font,text_,width,pt),Frost,width,1 if center else 0,font)

func _command(b: Rect2,text: String,primary: bool,focused: bool) -> void:
	if primary: T.primary(self,b,focused)
	else: T.key(self,b,focused)
	Language.draw(self,Faces.display(),b.position+Vector2(12,49),text,HORIZONTAL_ALIGNMENT_CENTER,b.size.x-24,27,T.TEXT_WARM_PRIMARY if primary or focused else T.TEXT_COOL_SECONDARY)

func _draw() -> void:
	if not emblem: return
	var o := origin
	var enter := 1. if flow.lab.steady else smoothstep(.0,.27,age)
	var field: bool = not resuming and not flow.coop.visible
	draw_rect(Rect2(Vector2.ZERO,size),Color("040c17",.84 if field else 1.))
	halo(o+Vector2(960,298),1910.,1497.,Color("174365",.44))
	halo(o+Vector2(960,42),1050.,420.,Color(GOLD,.13))
	Art.insignia(self,o+Vector2(960,104.-40.*(1.-enter)),GOLD,false)
	_title(o+Vector2(670,222),Msg.pilot_flow_voyage_complete,51,580.,true)
	label(o.x+714.,o.y+269.,Msg.clear_build_full,26,GOLD,262.,2)
	tag(o.x+997.,o.y+270.,"%02d / %02d"%[grid.emblems.size(),Formation.CAPACITY],30,GOLD,146.,0,figures)
	for i in grid.emblems.size():
		if i!=selected: _cell(i)
	_cell(selected)
	var current: Dictionary = flow.session.trial_builds[selected]
	var slide := roundf(28.*(1.-enter))
	_readout(o+Vector2(105.-slide,189.),incoming,emblem,true)
	_readout(o+Vector2(1411.+slide,189.),current,grid.emblems[selected],false)
	if seated>=0.: return
	if not warning.is_empty():
		label(o.x+486.,o.y+838.,warning,24,RED,948.,1)
	elif marked.is_empty():
		label(o.x+566.,o.y+838.,Msg.clear_build_target,25,Pale,788.,1)
	else:
		_exchange(o+Vector2(960.,830.))
	_command(Rect2(o+SKIP_RECT.position,SKIP_RECT.size),Msg.clear_build_skip,false,focus==SKIP or pressed==SKIP)
	var b := Rect2(o+REPLACE_RECT.position,REPLACE_RECT.size)
	if marked.is_empty():
		T.primary(self,b,false,false,false)
		label(b.position.x,b.position.y+49.,Msg.clear_build_replace,27,Color(Dim,.64),b.size.x,1)
	else:
		_command(b,Msg.clear_build_replace,true,focus==SWAP or pressed==SWAP)

# Read the substitution left to right: the slot's current badge and total
# give way to the incoming badge and total. Neither sum includes inactive pacts.
func _exchange(at: Vector2) -> void:
	var old := grid.emblems[selected]
	var t := 1. if flow.lab.steady else smoothstep(0.,.19,age-mark_time)
	var x := at.x
	var y := at.y
	tag(x-242.,y+10.,"#%02d"%(selected+1),28,RED,78.,2,figures)
	_badge(old,at-Vector2(124.,0.),51.)
	tag(x-91.,y+10.,str(old.total),29,Pale,81.,0,figures)
	var arrow := at+Vector2(20.+44.*t,0.)
	beam(at-Vector2(12.,0.),arrow,2.,Color(Dim,.38),Pale)
	draw_polyline(PackedVector2Array([arrow+Vector2(-9.,-8.),arrow,arrow+Vector2(-9.,8.)]),Frost,2.,true)
	_badge(emblem,at+Vector2(112.,0.),51.)
	tag(x+145.,y+10.,str(emblem.total),29,GOLD,96.,0,figures)

func _badge(e: Formation.Emblem,at: Vector2,side: float,alpha := 1.) -> void:
	if e.lead<0:
		star(at,side*.32,Color(Lit,alpha))
		return
	var rect := Rect2(at-Vector2.ONE*side*.5,Vector2.ONE*side)
	draw_texture_rect(Readout.Badges[e.lead],rect,false,Color(Readout.hue(e.lead),alpha))

func _cell(i: int) -> void:
	var pin := origin+grid.centers[i]+OFFSET
	var e := grid.emblems[i]
	var on := selected==i
	var remove := on and not marked.is_empty()
	var ink := Readout.hue(e.lead)
	if remove: ink = RED
	var f := 1.
	if not flow.lab.steady:
		var stagger := .025*floorf((pin.y-origin.y-370.)/grid.radius)
		f = smoothstep(stagger,stagger+.195,age)
		if on and seated>=0.: f = smoothstep(.0,.28,age-seated)
	var r := (grid.radius-(1. if on else 6.)-float(pressed==i)*5.)*(.74+.26*f)
	var highlight := sin(PI*f) if f<1. else 0.
	var north := pin-Vector2.DOWN*r
	var east := pin+Vector2.RIGHT*r
	var south := pin+Vector2.DOWN*r
	var west := pin-Vector2.RIGHT*r
	var bright := Color("081623").lerp(ink,.67 if on else .24).lerp(Frost,(.5 if on else .085)*highlight)
	draw_polygon(PackedVector2Array([north,east,south,west]),PackedColorArray([bright,bright.darkened(.66),Color("05101d"),bright.darkened(.78)]))
	diamond(pin,r,Color(ink,.99 if on else .56),false)
	if on:
		halo(pin,r*3.,r*2.6,Color(ink,.28))
		for axis: Vector2 in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			var apex := pin+axis*r
			var n := axis.orthogonal()
			draw_polyline(PackedVector2Array([apex-(axis+n)*21.,apex,apex-(axis-n)*21.]),RED if remove else Frost,3.,true)
		if highlight>0.:
			for corner: Vector2 in [east,west]:
				var spark := north.lerp(corner,2.*f) if f<.5 else corner.lerp(south,2.*f-1.)
				shine(spark,Color(Frost,highlight),4.)
	var c := pin-Vector2.DOWN*(r*.14)
	if remove:
		var t := 1. if flow.lab.steady else smoothstep(0.,.13,age-mark_time)
		_badge(e,c,roundf(r*.82),1.-.85*t)
		for d: Vector2 in [Vector2(18,18),Vector2(18,-18)]:
			draw_line(c-d*t,c+d*t,Frost,4.,true)
	else:
		_badge(e,c,roundf(r*.82),f)
	tag(pin.x-42.,pin.y+r*.586,str(e.total),22 if e.total>=10000 else 26,Frost if on else Pale,84.,1,figures)

func _readout(p: Vector2,fit: Dictionary,e: Formation.Emblem,fresh: bool) -> void:
	var deleting := not fresh and not marked.is_empty()
	var color := GOLD if fresh else (RED if deleting else Lit)
	label(p.x,p.y,Msg.clear_build_new if fresh else (Msg.clear_build_old if deleting else Msg.clear_build_saved),28,color,326.)
	if not fresh: tag(p.x+300.,p.y,"#%02d"%(selected+1),29,color,101.,2,figures)
	rule(p.x,p.y+17.,402.,color)
	if fit.strategy:
		Pennant.paint(self,fit.strategy,p+Vector2(35.,74.),70.,Frost,fit.frame)
		_title(p+Vector2(90.,90.),Strategies.CARDS[fit.strategy].name,42,312.)
	else:
		_title(p+Vector2(0.,90.),Msg.bridge_trial_builds,42,402.)
	Readout.protocols(self,p+Vector2(0.,158.),fit,e,Color(color,.54),color,true)
	Readout.equipment(self,p+Vector2(0.,474.),fit,color,true)
