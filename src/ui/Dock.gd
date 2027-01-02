extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const CampaignText := preload("res://src/ui/CampaignText.gd")

const StackTable := preload("StackTable.gd")

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("StarChart.gd")
const Type := preload("bridge/Type.gd")
const Plate := preload("ModulePlate.gd")
const PortMarks := preload("PortMarks.gd")
const Inlay := preload("ModuleArt.gd")
const Forecast := preload("DockForecast.gd")
const PortFX := preload("DockLight.gd")
var art := Inlay.new()
var lights := PortFX.new()
var orders := preload("DockStrategy.gd").new()
var radar := preload("IncomingFleet.gd").new()
var award := preload("DiscoveryArt.gd").new()
const METHODS := preload("BanPanel.gd").METHODS
const EffectText := preload("res://src/ui/EffectText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const D := Run.DATA
# Effects whose own physical position is checked by DockRun or ModuleFX.
# An item type alone never restricts placement. Pair conditions still apply.
const ICON := preload("res://src/render/FactionBadges.gd").BADGES
const FONT := Type.MEDIUM
const T := preload("AegisTokens.gd")
const BG := T.SURFACE_RECESS_WELL
const PANEL := T.SURFACE_PANEL_L1
const LINE := T.RIM_HAIRLINE_DIM
const TEXT := T.TEXT_WARM_PRIMARY
const DIM := T.TEXT_COOL_SECONDARY
const AQUA := T.ACCENT_ICE_CYAN
const YELLOW := T.ACCENT_BRASS_GOLD
const META := T.TEXT_MUTED_META
const FROST := T.ACCENT_FROST_ICE
const JADE := T.ACCENT_INSTANT_JADE
const Layout := preload("port/Layout.gd")
const MONEY := Layout.MONEY
var lens := preload("port/Mooring.gd").new()
var wing := preload("port/Wing.gd").new()
var shop := preload("port/Market.gd").new()
var readout := preload("port/Readout.gd").new()
var sight := preload("bridge/sight.gd").new()
var captured := false
var exposure := ShaderMaterial.new()
var panel_age := 1.
var inspected_elite := false
var inspected_slot := -1
var previous_sheet := -1
var shop_open: bool:
	get: return lens.shop_open
var part: int:
	get: return lens.part
var sky := preload("PortSky.gd").new()
var projection: Run
var destination := -1
var flow: Control
var r: Run
var tide_action := ""
var read_only := false
var drafting := false
var arrived_before_draft := false
var approaching_room := false
var reward_index := 0
var keyboard_choice := -1
var promotion_slot := -1
var arrival := preload("Arrival.gd").new()
var ship := preload("port/Projection.gd").new()
var zones := []
var pointer := Vector2.ZERO
var selected := -1
var offer := -1
var focus := -1
const Dialog := preload("DockDialog.gd")
const Kind := Dialog.Kind
var dialog := Dialog.new()
var modal: String:
	get: return dialog.title()
var pressed := ""
var drag_from := -1
var drag_badge := Control.new()
var origin := Vector2.ZERO
var armed_id := 0
const Effects := preload("PactEffects.gd")
const Atlas := preload("PactAtlas.gd")
var offset := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(sky)
	add_child(arrival)
	arrival.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arrival.hull = ship
	arrival.latched.connect(_dock_latched)
	arrival.powered.connect(_power)
	arrival.settled.connect(_docked)
	add_child(ship)
	add_child(radar)
	add_child(lights)
	lights.thawed.connect(queue_redraw)
	wing.c = self
	award.c = self
	lens.reset(self,true)
	readout.mount(self,lens)
	shop.mount(self,lens)
	exposure.shader = preload("briefing_ink.gdshader")
	material = exposure
	drag_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_badge.draw.connect(draw_drag)
	add_child(drag_badge)
	add_child(sight)
	visibility_changed.connect(_visibility)
	resized.connect(_align)
	get_window().mouse_exited.connect(_release_eye)
	_align()
	hide()

func _align() -> void:
	offset = ((size-Layout.FRAME)*.5).round()
	if r and visible: lens.animate(0.)
	queue_redraw()

func _visibility() -> void:
	if visible: return
	if arrival.visible: arrival.finish()
	sight.leave()
	_release_eye()
	set_process(false)

func _release_eye() -> void:
	if captured:
		captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _eye() -> void:
	if not flow or read_only or flow.dock!=self or r.cooperative: return
	var top: bool = visible and not (flow.bans.visible or flow.settings.visible or flow.builds.visible or flow.approach.visible)
	if not top:
		sight.hide()
		if not flow.bans.visible: _release_eye()
		return
	if not captured and get_tree().current_scene==flow.lab and pointer.is_finite():
		captured = true
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	sight.kind = "select" if key_at(pointer) else "arrow"
	sight.follow(sky.clock,lens.low_motion,top and pointer.is_finite() and not arrival.visible)

func _power(cue: String) -> void:
	if not flow or flow.dock!=self or not visible: return
	var sfx: Node = flow.bridge.panel.sfx
	sfx.clock = flow.clock
	if cue=="link": sfx.play(cue,-7.,.82 if arrival.first else 1.)
	elif cue=="seat": sfx.play(cue,-5.,.81)
	else: sfx.play(cue,0. if arrival.first else -5.,1. if arrival.first else 1.09)

func _docked() -> void:
	sky.clear_flight()
	if flow and flow.dock==self:
		flow.bridge.panel.sfx.stop_passage()
		if flow.gate.mode==flow.gate.RELEASE: flow.gate.finish()
	queue_redraw()


func _dock_latched() -> void:
	if flow and flow.dock==self and visible:
		if arrival.first: _power("seat")
		else: flow.lab.audio.notify("ui_clasp",0.86)

# While the room synchronises its lanes there is no stock to display yet.
# Fly the same hull, but do not call enter, issue credit or expose hit zones.
func on_course(run: Run,flight: Transform2D,interval: float) -> void:
	r = run
	approaching_room = true
	drafting = false
	dialog.close()
	cancel_pointer()
	zones.clear()
	lens.reset(self,flow.lab.steady)
	sky.configure(flow.bridge,flow.lab.economy)
	lights.begin(not flow.lab.steady)
	show()
	set_process(true)
	arrival.clock_origin = sky.clock
	arrival.begin(run,not flow.lab.steady,flight,interval)
	lens.animate(0.)
	queue_redraw()

func open(run: Run, returning := false,flight := Transform2D.IDENTITY,approaching := false,moored := false) -> void:
	r = run
	wing.seat = 0
	approaching_room = false
	arrived_before_draft = approaching
	drafting = not r.burden.choices.is_empty() or (returning and r.pending.size()>0 and not r.burden.history.is_empty() and r.burden.history[-1].wave==r.wave)
	reward_index = 0
	keyboard_choice = -1
	promotion_slot = -1
	draft_age = 0.0
	var kept := r.offers.duplicate() if r.frozen else []
	if not returning:
		r.enter()
	r.rebuild()
	selected = -1
	offer = -1
	dialog.close()
	focus = -1
	zones.clear()
	cancel_pointer()
	# The handbook renders a still example in a one-shot viewport.
	var animate: bool = flow!=null and flow.dock==self and not flow.lab.steady
	lens.reset(self,not animate)
	var briefing: Control = flow.bans.sky if flow and flow.dock==self and r.wave==1 and not returning else null
	sky.configure(flow.bridge if flow else null,flow.lab.economy if flow else true,briefing)
	lights.begin(animate,r.frozen)
	panel_age = 1.
	previous_sheet = -1
	inspected_elite = false
	inspected_slot = -1
	show()
	set_process(animate or (flow!=null and flow.dock==self))
	if (returning and not approaching) or moored: arrival.finish()
	else:
		arrival.clock_origin = sky.clock
		arrival.begin(r,animate,flight)
	lens.animate(0.)
	queue_redraw()
	if not returning and flow and flow.dock==self:
		flow.assistant.stock_arrived(r,kept)
	checkpoint()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func label(x: float,y: float,s: String,sz := 22,c := TEXT,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := Type.display() if sz>=27 else Type.body()
	L.draw(self,font,Vector2(x,y),s,align,w,sz,c)

func mid(x: float,y: float,w: float,s: String,sz := 22,c := TEXT) -> void:
	label(x,y,s,sz,c,w,HORIZONTAL_ALIGNMENT_CENTER)

func para(x: float,y: float,w: float,s: String,sz := 21,c := TEXT) -> void:
	draw_multiline_string(FONT,Vector2(x,y),L.t(s),HORIZONTAL_ALIGNMENT_LEFT,w,sz,-1,c,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)

func box(rect: Rect2,c := PANEL,edge := LINE) -> void:
	Chart.plate(self,rect,c,edge,15 if rect.size.y>130 else 9,1.5)

func zone(rect: Rect2,key: String) -> bool:
	zones.append([rect,key])
	return rect.has_point(pointer)

func btn(x: float,y: float,w: float,h: float,s: String,key: String,ink := TEXT,on := false,enabled := true) -> void:
	var rect := Rect2(x,y,w,h)
	var over := zone(rect,key if enabled else "")
	_key_face(rect,s,ink if enabled else DIM.darkened(0.25),on,over and enabled,22,key)

func _key_face(rect: Rect2,caption: String,ink: Color,on: bool,over: bool,pt := 22,_key := "") -> void:
	var held := over and pressed!=""
	lens.channel(rect,ink,on,over)
	mid(rect.position.x+5.,rect.get_center().y+pt*.34+int(held)*2.,rect.size.x-10.,caption,pt,lens.WHITE if over else ink)

func digits(x: float,y: float,w: float,value: String,pt: int,ink: Color,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := T.make_tabular_mono()
	draw_string(font,Vector2(x,y),value,align,w,L.fitted(font,value,w,pt),ink)

func badge(t: int,p: Vector2,radius: float) -> void:
	for scale_: float in [1.0,0.81]:
		var path := PackedVector2Array()
		for i in 7: path.append(p+Vector2.from_angle(PI/3*i-PI/2)*radius*scale_)
		draw_polyline(path,T.RIM_COLD_SILVER if scale_==1.0 else LINE,1.5,true)
	icon(t,p.x-radius*0.59,p.y-radius*0.59,radius*1.18,Color(EffectText.ACCENT[t]))

func icon(t: int,x: float,y: float,size_px: float,c := TEXT) -> void:
	draw_texture_rect(ICON[t],Rect2(x,y,size_px,size_px),false,c)

func active_mark(at: Vector2) -> void:
	draw_circle(at,7,Color("081928"),true,-1,true)
	var v := Vector2(0,5.8)
	var h := Vector2(4.7,0)
	draw_polygon(PackedVector2Array([at-v,at+h,at+v,at-h]),PackedColorArray([Color.WHITE,AQUA,Plate.MINT,AQUA]))

func fleet_icon(t: int,x: float,y: float,w: float) -> void:
	var lit := r.p.active(t)
	var accent := Color(EffectText.ACCENT[t])
	icon(t,x,y,w,accent if lit else accent.lerp(DIM,0.82).darkened(0.23))
	if lit and w>=21: active_mark(Vector2(x+w-3,y+w-4))

func tint(n: int, shown: Array = []) -> Color:
	var a: Array = shown if shown.size() else D[n].tags
	return art.fleet(a,art.NEUTRAL)

func strip(n: int,x: float,y: float,w: float,sz: float,shown: Array = []) -> void:
	var a: Array = shown if shown.size() else r.available_tags(n)
	if a.is_empty(): return
	sz = minf(sz,(w-8)/a.size()-4)
	x += (w-(sz+4)*a.size()+4)/2
	for t: int in a:
		fleet_icon(t,x,y,sz)
		x += sz+4

func faction_order(all := false) -> Array[int]:
	var list: Array[int] = []
	for t in 18:
		if r.p.active(t): list.append(t)
	list.sort_custom(func(a: int,b: int) -> bool:
		if r.p.layers[a]==r.p.layers[b]: return a<b
		return r.p.layers[a]>r.p.layers[b])
	for t in 18:
		if not r.excluded_major(t) and (all or r.p.count_for(t) or r.p.layers[t]) and not r.p.active(t): list.append(t)
	return list

func forecast_drop() -> void:
	projection = null
	destination = -1
	if drag_from<0: return
	for i in 18:
		if i<8 and part>=0 and i>>1!=part: continue
		if i==drag_from or not slot_rect(i).has_point(pointer): continue
		destination = i
		var q := Forecast.preview(r)
		if q.exchange(drag_from,i): projection = q
		break

func stroke_at(center: Vector2, pts: Array, c: Color, width := 2.2) -> void:
	var path := PackedVector2Array()
	for i in range(0,pts.size(),2):
		path.append(center+Vector2(pts[i],pts[i+1]))
	draw_polyline(path,c,width,true)

func coin(center: Vector2, c: Color) -> void:
	Chart.coin(self,center,c)

func part_mark(part: int, center: Vector2, c: Color) -> void:
	match part:
		0:
			draw_circle(center,9,c,false,2,true)
			for v: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
				draw_line(center+v*5,center+v*13,c,2,true)
		1:
			for dy: int in [-4,4]: stroke_at(center+Vector2(0,dy),[-10,4,0,-3,10,4],c)
		2: stroke_at(center,[0,-11,10,-7,8,4,0,12,-8,4,-10,-7,0,-11],c)
		3:
			stroke_at(center,[0,-12,10,-6,10,6,0,12,-10,6,-10,-6,0,-12],c)
			draw_circle(center,4,c)
		4: stroke_at(center,[-10,-8,10,-8,10,8,-10,8,-10,-8,0,0,10,-8],c)

func rank_marks(x: float,y: float,tier: int,c: Color) -> void:
	for i in 6:
		draw_line(Vector2(x+i*10,y+6),Vector2(x+i*10+4,y-6),c if i<tier else Color(c,0.17),5,true)

static func offer_rect(index: int,count: int) -> Rect2:
	return Layout.offer(index,count)

static func offer_center(index: int,count: int) -> Vector2:
	return Layout.emblem(index,count)

static func shelf_label(n: int,shown: Array) -> String:
	if n==Run.TRANSFER and shown.size(): return L.t(P.NAMES[shown[0]])
	if Run.EFFECT_SLOT.has(n): return L.fmt(Msg.dock_slot,[Run.PART[Run.EFFECT_SLOT[n]]])
	return L.t(D[n].kind)

func cargo_blocked(j: int) -> bool:
	var n := r.offers[j]
	return n!=0 and not D[n].get("instant",false) and r.space()<8 and (r.offer_elite(j) or r.triple_parts(n).size()<2)

func market_rect(j: int) -> Rect2:
	return offer_rect(j,r.offers.size())

func slot_rect(i: int) -> Rect2:
	return lens.slot(i)

func has_receipt() -> bool:
	return not read_only and flow!=null and flow.dock==self and flow.last_report!=null

func delivery_slot() -> int:
	if not armed_id or offer<0 or r.offers[offer]!=armed_id: return -1
	if D[armed_id].get("instant",false) or r.price(offer)>r.p.funds: return -1
	var same := [] if r.offer_elite(offer) else r.triple_parts(armed_id)
	if same.size()>=2: return same[0]
	var dest := r.space()
	return dest if dest>=8 else -1

func placement(preview := -1) -> int:
	var n := inspected_module(inspect_slot(preview),preview if preview>=0 else offer)
	return Run.EFFECT_SLOT.get(n,-1)

# Prefer a word boundary. For a single long identifier, split at the
# nearest character boundary that leaves both halves legible.
static var _cargo_cache := {}

static func cargo_lines(text: String) -> PackedStringArray:
	if _cargo_cache.has(text): return _cargo_cache[text]
	var font := Type.body()
	var width := T.MIN_HIT_CARGO_720P.x*T.UNIT-6
	if font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<=width:
		return PackedStringArray([text])
	font = T.compact()
	var best := INF
	var lines := PackedStringArray([text])
	for i in range(1,text.length()):
		var a := text.left(i).strip_edges()
		var b := text.substr(i).strip_edges()
		var span := maxf(font.get_string_size(a,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x,font.get_string_size(b,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)
		var cost := span
		if span<=width and (text[i]==" " or text[i-1]=="-"): cost -= width
		if cost<best:
			best = cost
			lines = PackedStringArray([a,b])
	_cargo_cache[text] = lines
	return lines

func receivers(n: int) -> String:
	var names := PackedStringArray()
	for t: int in r.stack_targets(n):
		names.append(L.t(P.NAMES[t])+("" if r.p.active(t) else L.msg("dock_banked")))
	return L.list(names) if names.size() else Msg.dock_no_eligible_faction

# The cursor card is a sibling above the ship. It must remain readable as it
# crosses the hangar, and should never cover the actual drop point.
func draw_drag() -> void:
	if not r or drag_from<0: return
	var n := r.at(drag_from)
	if not n: return
	var sale := lens.sale().has_point(pointer)
	var target := lens.receiver() if sale else (slot_rect(destination).get_center() if destination>=0 else pointer)
	var start := slot_rect(drag_from).get_center()
	var bend := (target+start)*0.5+Vector2.UP*minf(96,start.distance_to(target)*0.23)
	var tint_ := (YELLOW if sale else AQUA) if destination<0 or projection else T.ACCENT_ALERT_CRIMSON
	var prev := start
	for i in range(1,25):
		var u := i/24.0
		var pt := start.lerp(bend,u).lerp(bend.lerp(target,u),u)
		if sale and pt.distance_to(target)<(66. if part<0 and shop_open else 25.): break
		drag_badge.draw_line(offset+prev,offset+pt,Color(tint_,0.15+u*0.8),3,true)
		prev = pt
	if sale: return
	var dim := Vector2(202,78)
	var pos := pointer+Vector2(17,17)
	if pos.x+dim.x>1920: pos.x = pointer.x-dim.x-17
	if pos.y+dim.y>1080: pos.y = pointer.y-dim.y-17
	var x := offset+pos
	var to := key_at(pointer)
	var caption := L.t(Msg.build_panel_works_in_cargo if D[n].cargo else Msg.dock_fit_in_any_slot)
	if to.begins_with("slot "):
		var slot := to.get_slice(" ",1).to_int()
		if slot!=drag_from:
			caption = L.t(Msg.dock_swap if r.at(slot) else Msg.dock_move)+"  ·  "+L.t(Run.PART[mini(4,slot>>1)])
	Chart.glow(drag_badge,x+dim*.5,dim*1.64,Color(lens.DEEP,.9))
	drag_badge.draw_rect(Rect2(x,dim),Color(lens.DEEP,.93))
	drag_badge.draw_line(x,x+Vector2(dim.x,0.),tint_,1.63,true)
	if destination>=0 and not projection: caption = L.msg("port_invalid")
	PortMarks.paint(drag_badge,n,x+Vector2(37,39),60.)
	L.draw(drag_badge,FONT,x+Vector2(72,33),D[n].name,HORIZONTAL_ALIGNMENT_LEFT,126,20,TEXT)
	L.draw(drag_badge,FONT,x+Vector2(72,61),caption,HORIZONTAL_ALIGNMENT_LEFT,126,17,tint_)

func inspect_slot(preview := -1) -> int:
	if preview>=0: return -1
	return drag_from if drag_from>=0 else selected

func inspected_module(slot: int,index: int) -> int:
	if slot>=0: return r.at(slot)
	return r.offers[index] if index>=0 else 0

# Hover never arms a purchase or changes the selected fitting.
func preview_offer() -> int:
	if drag_from>=0 or modal_open() or not shop_open or part>=0 or lens.spread>.05: return -1
	if read_only and offer>=0 and offer<r.offers.size() and r.offers[offer]: return offer
	for j in r.offers.size():
		if r.offers[j] and market_rect(j).has_point(pointer): return j
	return -1

func effect_text(x: float,y: float,w: float,n: int,elite: bool,sz: int,measure := false) -> float:
	var body := L.effect(n,elite)
	var lines := EffectText.effect_lines(body,w,sz)
	while w<=354 and lines.size()>4 and sz>16:
		sz -= 1
		lines = EffectText.effect_lines(body,w,sz)
	for line: String in lines:
		if not measure:
			EffectText.amounts(self,Vector2(x,y),line,sz,TEXT,YELLOW if elite else AQUA)
		y += sz+8
	return y+9

func modal_open() -> bool:
	return dialog.kind!=Kind.NONE or not r.pending.is_empty()

const DIRECTED := Run.DIRECTED

const CHOICE_BADGE_SIZE := 34
var hover_lift := PackedFloat32Array()
var sparkle := 0.0
var draft_age := 0.0

func choice_hit(j: int,columns: int) -> Rect2:
	return award.station(j,columns)

func _process(dt: float) -> void:
	if not visible or not r: return
	lens.animate(dt)
	panel_age += dt
	_eye()
	if not lights.is_processing(): return
	queue_redraw()
	var contract := drafting and r.pending.is_empty()
	if contract and not modal_open() and not arrival.visible: draft_age += dt
	if not contract and r.pending.is_empty(): return
	var count: int = r.burden.choices.size() if contract else r.pending[0].choices.size()
	hover_lift.resize(count)
	if not contract: sparkle += dt
	var current := active_station() if contract else keyboard_choice
	if current<0:
		current = 0
		for i in count:
			if choice_hit(i,count).has_point(pointer): current = i
	for i in count: hover_lift[i] = move_toward(hover_lift[i],float(current==i),dt*6.8)

# Highlight actual synergies, without predicting the result of a triple.
func reward_badges(n: int,x: float,y: float,w: float,tags: Array) -> void:
	if n==Run.TRANSFER and tags.is_empty():
		mid(x+8,y+22,w-16,Msg.dock_random_faction_when_stocked,19,YELLOW)
		return
	if tags.is_empty(): return
	var size_px := 22 if w>350 else 19
	var used := -8.0
	var labels := PackedStringArray()
	for t: int in tags:
		var text := L.t(P.NAMES[t])
		labels.append(text)
		used += EffectText.text_width(text,size_px)+54
	if used>w-14:
		strip(n,x,y,w,CHOICE_BADGE_SIZE,tags)
		return
	var left := x+(w-used)*0.5
	for j in tags.size():
		var t: int = tags[j]
		var active := r.p.active(t)
		var c := Color(EffectText.ACCENT[t])
		var width := EffectText.text_width(labels[j],size_px)+46
		if active: Chart.glow(self,Vector2(left+22,y+17),Vector2(52,38),Color(c,0.22))
		icon(t,left+4,y+3,28,c if active else DIM)
		if active:
			var tick := Vector2(left+29,y+27)
			draw_circle(tick,11,BG)
			Chart.check_mark(self,tick,AQUA)
		label(left+42,y+24,labels[j],size_px,TEXT if active else Color("bed1e1"))
		left += width+8

func popup() -> void:
	zones.clear()
	if not r.pending.is_empty():
		award.draw(false)
		return
	if dialog.kind==Kind.STATS:
		readout.stats()
		return
	if dialog.kind==Kind.REPORT and has_receipt():
		readout.review(flow.last_report)
		return
	if dialog.kind==Kind.INTEL:
		radar.show()
		radar.plot(self,r,flow.session.encounters() if flow else {},pointer)
		return
	if dialog.kind==Kind.MODULE:
		readout.module_page(dialog.module_id,inspected_slot,inspected_elite)
		return
	if dialog.kind in [Kind.CONFIGURE,Kind.TRANSFER,Kind.RECAST,Kind.DIRECT]:
		readout.target_page()
		return
	lens.page(modal)
	match dialog.kind:
		Kind.STRATEGY: orders.draw(self)
		Kind.LEDGER: ledger()

func _draw() -> void:
	if not visible or not r: return
	if lens.low_motion: lens.animate(.0)
	draw_set_transform(offset)
	exposure.set_shader_parameter("origin",offset)
	if wing.seat and (not flow or not flow.coop.state.get("pilots",{}).has(wing.seat)):
		wing.set_seat(0)
	var page := int(dialog.kind)+32*int(part>=0)+64*int(drafting)+128*int(not r.pending.is_empty())
	if wing.seat: page = 512+wing.seat
	elif not page and shop_open: page = 256
	if previous_sheet>=0 and previous_sheet!=page and not lens.low_motion:
		exposure.set_shader_parameter("keep_hold",previous_sheet in [0,32,256] and page in [0,32,256])
		panel_age = 0.
	previous_sheet = page
	var fade := clampf((panel_age+.02)/.23,0.,1.)
	if arrival.visible: exposure.set_shader_parameter("keep_hold",false)
	if arrival.visible: fade = minf(fade,arrival.seat)
	exposure.set_shader_parameter("reveal",fade)
	drag_badge.visible = drag_from>=0 and not modal_open() and not drafting
	if drag_badge.visible: drag_badge.queue_redraw()
	radar.position = offset
	radar.hide()
	lights.position = offset
	lights.visible = not drafting and not modal_open() and not arrival.visible
	# Spectators share the full-window sky already projected by the crew deck.
	sky.visible = not read_only
	if wing.seat:
		zones.clear()
		lights.hide()
		ship.modulate.a = 1.
		ship.show()
		wing.draw(flow.coop)
		return
	var waiting := waiting_for_crew()
	var display := not waiting and lens.market_visible() and not modal_open() and not drafting
	var hull := 1.
	if display:
		hull = 1.-smoothstep(.0,.53,arrival.seat) if arrival.visible else 0.
	elif not waiting and not shop_open and part<0 and drag_from<0 and not modal_open():
		hull = smoothstep(.0,.51,lens.spread)
	ship.modulate.a = hull
	ship.visible = hull>0. and not drafting and (not modal_open() or dialog.kind==Kind.STATS)
	zones.clear()
	if approaching_room or waiting:
		# No hidden shop, launch or fitting targets under a ready/locked fleet.
		drag_badge.hide()
		ship.show()
		lights.hide()
		return
	if arrival.visible and (arrival.seat<=0. or drafting or not r.pending.is_empty()):
		ship.show()
		return
	if not r.pending.is_empty():
		ship.hide()
		popup()
		return
	zones.clear()
	hover_lift.clear()
	sparkle = 0
	if drafting:
		if dialog.kind==Kind.EXIT:
			exit_popup()
			return
		if modal_open():
			popup()
			return
		award.draw(true)
		return
	if dialog.kind==Kind.FACTIONS:
		faction_popup()
		return
	if dialog.kind==Kind.EXIT:
		exit_popup()
		return
	if modal_open():
		popup()
		return
	forecast_drop()
	if lens.zoom>0.: readout.shadow(smoothstep(.0,.74,lens.zoom))
	if part>=0:
		readout.part_page()
	elif lens.zoom<.56:
		lens.header()
		lens.protocols()
		if not display: lens.mounts()
		shop.panel()
		lens.depart()
	lens.hold()
	if drag_from>=8: shop.receive_cargo()
	readout.preview()
	if arrival.visible: zones.clear()

# The sector chart and the statement share the same ordered receipt.
# Dividends credited during a refit are not recorded in the arrival ledger.
func income_sources() -> Dictionary:
	var lines := r.income.duplicate()
	var balance := r.p.funds+r.spent
	for amount: int in lines.values(): balance -= amount
	if balance>0: lines[Msg.dock_dividend] = balance
	return lines

func account_pair(y: int,caption: String,value: String,ink := TEXT) -> void:
	label(998,y,caption,21,DIM)
	label(1270,y,value,22,ink,314,HORIZONTAL_ALIGNMENT_RIGHT)

func ledger() -> void:
	const SOURCE_COLORS := {Msg.dock_run_grant:AQUA,Msg.dock_run_sale:Color("c9d8e2"),
		Msg.dock_run_dividend:YELLOW,Msg.dock_dividend:Color("d8b376"),Msg.dock_run_ordeal:Color("de9d83"),Msg.dock_run_bounty:YELLOW}
	var lines := income_sources()
	var total := r.p.funds+r.spent
	label(538,173,L.msg("port_view_wave")%r.wave,22,DIM)
	label(757,173,L.msg("dock_income")%total,24,TEXT)
	label(951,173,L.msg("dock_spent")%r.spent,24,TEXT)
	coin(Vector2(1178,163),YELLOW)
	label(1208,174,L.msg("dock_balance")%r.p.funds,29,YELLOW)
	draw_line(Vector2(955,238),Vector2(955,717),LINE,1.5)
	label(327,265,Msg.dock_sources,25,AQUA)
	draw_line(Vector2(328,290),Vector2(910,290),LINE,1.5)
	var p := Vector2(456,510)
	Chart.glow(self,p,Vector2(308,298),Color("337b993e"))
	draw_arc(p,111,0,TAU,96,Color("7093a9"),1.5,true)
	for tick in 60:
		var axis := Vector2.from_angle(TAU*tick/60)
		draw_line(p+axis*116,p+axis*(125 if tick%5==0 else 120),DIM if tick%5==0 else LINE,1.5,true)
	mid(353,497,206,Msg.dock_income_2,21,DIM)
	mid(353,554,206,str(total),45,TEXT)
	var angle := -PI*0.5
	var row := 0
	var pitch := minf(51.0,376.0/maxi(1,lines.size()-1))
	for key: String in lines:
		var hue: Color = SOURCE_COLORS.get(key,Color("87aeda"))
		var arc: float = TAU*lines[key]/maxi(total,1)
		var gap := minf(arc*0.08,0.017) if lines.size()>1 else 0.0
		draw_arc(p,95,angle+gap,angle+arc-gap,maxi(3,ceili(arc*22)),hue,10,true)
		var y := 517+(row-(lines.size()-1)*0.5)*pitch
		Chart.flare(self,Vector2(620,y-8),6,hue)
		label(646,y,Msg.dock_last_dividend if key==Msg.dock_run_dividend else key,21,TEXT)
		label(796,y,"+%d"%lines[key],22,hue,110,HORIZONTAL_ALIGNMENT_RIGHT)
		row += 1
		angle += arc
	label(998,265,Msg.dock_transactions,25,AQUA)
	draw_line(Vector2(998,290),Vector2(1587,290),LINE,1.5)
	account_pair(335,Msg.dock_modules_and_dividends,"+%d"%r.earnings(),AQUA)
	account_pair(382,Msg.dock_discounts_and_free_rolls,str(r.refunds))
	account_pair(429,Msg.dock_rerolls,L.msg("dock_paid")%[r.rolls,r.paid_rolls])
	account_pair(476,Msg.dock_free_rolls_left,L.msg("build_panel_pattern")%r.p.free)
	var report := Forecast.departure(r)
	label(998,544,Msg.dock_on_launch,25,YELLOW)
	draw_line(Vector2(998,562),Vector2(1587,562),LINE,1.5)
	account_pair(604,Msg.dock_before_launch,str(r.p.funds))
	account_pair(650,Msg.dock_expires_on_launch,str(report.events.balance),YELLOW)
	if r.has(118): account_pair(696,D[118].name,Forecast.yard(report),AQUA)
	elif r.has(8): account_pair(696,D[8].name,Forecast.economy(r,8),AQUA)

func exit_popup() -> void:
	zones.clear()
	var a := Vector2(649.,492.)
	lens.num(a-Vector2(165.,-3.),"%02d"%r.wave,72,110.,lens.AMBER)
	lens.title(a,Msg.squad_art_leave_room if r.cooperative else Msg.dock_return_to_title,58,916.)
	lens.write(a+Vector2(0,73),Msg.dock_you_cannot_rejoin_after_leaving if r.cooperative else CampaignText.title(r.voyage),27,935.,lens.RED if r.cooperative else lens.PALE)
	lens.beam(Vector2(488.,605.),Vector2(1520.,605.),1.63,Color(lens.ICE,.58),Color(lens.ICE,0.))
	lens.button(Rect2(641.,635.,385.,81.),"title",Msg.relay_console_leave_room if r.cooperative else Msg.pilot_flow_save_exit_to_title,"close" if r.cooperative else "save",lens.GOLD,27)
	lens.button(Rect2(1092.,635.,316.,81.),"close",Msg.relay_console_back if drafting else Msg.dock_stay,"back",lens.PALE,27)

func faction_summary(t: int) -> Array[String]:
	return Effects.describe(r.p,t)

func faction_popup() -> void:
	zones.clear()
	zone(Rect2(-offset,size),"close")
	zone(Rect2(92,64,1736,952),"")
	Atlas.draw(self,focus)

func key_at(pt: Vector2) -> String:
	for j in range(zones.size()-1,-1,-1):
		if zones[j][0].has_point(pt): return zones[j][1]
	return ""

func cancel_pointer() -> void:
	pressed = ""
	drag_from = -1
	armed_id = 0
	pointer = Vector2.INF
	queue_redraw()

func waiting_for_crew() -> bool:
	if read_only or wing.seat or not r.cooperative or not flow or flow.dock!=self: return false
	var crew: Control = flow.coop
	return crew.in_session() and crew.state.stage=="dock" and (crew.sealed or crew.state.pilots[crew.me].ready)

func seal_market() -> void:
	wing.seat = 0
	# Discard half a click or drag. Only committed orders travel with the ship.
	if arrival.visible: arrival.finish()
	if part>=0: lens.focus(-1)
	if shop_open: lens.toggle()
	queue_redraw()
	dialog.close()
	cancel_pointer()
	zones.clear()
	projection = null
	destination = -1
	keyboard_choice = -1
	selected = -1
	offer = -1
	focus = -1
	r.finish_orders()

func _locked() -> bool:
	return read_only or wing.seat!=0 or approaching_room or (r and r.cooperative and flow and flow.dock==self and flow.coop.port_locked())

func handle(event: InputEvent) -> void:
	if _locked() or arrival.visible: return
	sight.handle(event)
	if event is InputEventKey and event.pressed and not event.echo:
		_key_pressed(event)
	elif event is InputEventMouse:
		_pointer_input(event)
	_eye()

func _back_dialog() -> void:
	if not r.pending.is_empty():
		if r.pending.front().type==59: execute("reselect")
	elif dialog.kind==Kind.STRATEGY:
		orders.key(self,KEY_ESCAPE)
	elif dialog.kind==Kind.MODULE and dialog.show_terms:
		execute("terms")
	else:
		execute("close")

func _key_pressed(event: InputEventKey) -> void:
	var key := event.keycode
	if pressed!="" or drag_from>=0:
		if key==KEY_ESCAPE: cancel_pointer()
		return
	if dialog.kind==Kind.STRATEGY:
		orders.key(self,key)
		return
	if key==KEY_ESCAPE and not modal_open():
		if part>=0:
			execute("overview")
			return
		flow.builds.open()
		return
	if not r.pending.is_empty() and _choice_key(key): return
	if dialog.kind==Kind.FACTIONS and key in [KEY_LEFT,KEY_RIGHT]:
		var factions := faction_order(true)
		execute("tag %d"%factions[posmod(factions.find(focus)+(1 if key==KEY_RIGHT else -1),factions.size())])
		return
	if drafting and not modal_open():
		if r.burden.choices.is_empty(): return
		if key in [KEY_LEFT,KEY_RIGHT]:
			reward_index = posmod(active_station()+(1 if key==KEY_RIGHT else -1),r.burden.choices.size())
			pointer = Vector2.INF
			flow.lab.audio.notify("ui_detent")
			queue_redraw()
		elif key in [KEY_ENTER,KEY_KP_ENTER]: execute("claim %d"%active_station())
		return
	if dialog.kind==Kind.EXIT and key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
		execute("close")
	elif key==KEY_ESCAPE:
		_back_dialog()
	elif not modal_open() and flow:
		if part>=0: return
		if r.cooperative and key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: execute("launch")
		elif shop_open and flow.lab.preferences.matches("roll",event): execute("roll")
		elif shop_open and flow.lab.preferences.matches("freeze",event): execute("lock")

func _choice_key(key: Key) -> bool:
	var count: int = r.pending.front().choices.size()
	if count and key in [KEY_LEFT,KEY_RIGHT]:
		var step := 1 if key==KEY_RIGHT else -1
		if keyboard_choice<0:
			for j in count:
				if choice_hit(j,count).has_point(pointer): keyboard_choice = j
		if keyboard_choice<0: keyboard_choice = 0 if step==1 else count-1
		else: keyboard_choice = posmod(keyboard_choice+step,count)
		if flow: flow.lab.audio.notify("ui_detent")
		queue_redraw()
		return true
	if key in [KEY_ENTER,KEY_KP_ENTER] and keyboard_choice>=0 and keyboard_choice<count:
		execute("choice %d"%keyboard_choice)
		return true
	return false

func _pointer_input(event: InputEventMouse) -> void:
	# A report can open this screen on mouse down. Its release must not
	# move a keyboard selection or finish an unrelated port gesture.
	if event is InputEventMouseButton and not event.pressed:
		if event.button_index!=MOUSE_BUTTON_LEFT or (pressed=="" and drag_from<0): return
		if event.is_canceled():
			cancel_pointer()
			return
	keyboard_choice = -1
	pointer = event.position-offset
	queue_redraw()
	if event is InputEventMouseMotion and pressed.begins_with("slot ") and pointer.distance_to(origin)>6:
		var i := pressed.get_slice(" ",1).to_int()
		if r.at(i): drag_from = i
	if not event is InputEventMouseButton: return
	var key := key_at(pointer)
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
		if pressed!="" or drag_from>=0:
			cancel_pointer()
			return
		if modal_open():
			_back_dialog()
			return
		armed_id = 0
		if key.begins_with("reward "):
			execute(key)
			return
		if key.begins_with("slot ") or key.begins_with("offer "):
			var i := key.get_slice(" ",1).to_int()
			if _inspect(i,key.begins_with("slot ")):
				flow.lab.audio.notify("ui_page")
				return
		if part>=0: execute("overview")
		elif shop_open and not drafting: execute("shop")
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	if event.pressed:
		origin = pointer
		pressed = key
		if key!="offer %d"%offer: armed_id = 0
		return
	if drag_from>=0:
		if lens.sale().has_point(pointer):
			selected = drag_from
			offer = -1
			_commit("sell",-1)
		else:
			# A drag can cross the market and be released before the next
			# draw. Only the displayed sockets and the sale area are targets.
			forecast_drop()
			var dest := destination
			if dest>=0 and r.exchange(drag_from,dest):
				if dest<8 and r.at(dest):
					lights.pulse(slot_rect(dest),tint(r.at(dest),r.tags(dest)))
				elif drag_from<8 and r.at(drag_from):
					lights.pulse(slot_rect(drag_from),tint(r.at(drag_from),r.tags(drag_from)))
				checkpoint()
				flow.lab.audio.notify("fit" if dest<8 else "ui_clasp",1.0 if dest<8 else 0.81)
				selected = dest
				offer = -1
				focus = -1
	elif key!="" and key==pressed:
		if key.begins_with("slot ") and int(key.get_slice(" ",1))<8:
			var index := int(key.get_slice(" ",1))
			if part<0: execute("part %d"%(index>>1))
			elif selected>=8 and r.at(selected) not in [0,28,Run.TRANSFER]: execute("fit %d"%index)
			else: execute(key)
		else: execute(key)
	elif key=="" and pressed=="" and not modal_open():
		selected = -1
		offer = -1
	drag_from = -1
	pressed = ""

func checkpoint() -> void:
	# Eligibility simulates a whole departure. Resolve it once per port
	# transaction, not on every animation frame of the module details.
	tide_action = Dialog.slot_action(r,r.owners[79]) if r and r.has(79) else ""
	if flow and flow.dock==self:
		if r.cooperative: flow.coop.publish_port()
		else: flow.session.dock_changed()

func _inspect(i: int, fitted: bool) -> bool:
	if i<0 or i>=(r.slots.size() if fitted else r.offers.size()): return false
	var n := r.at(i) if fitted else r.offers[i]
	if not n: return false
	inspected_slot = i if fitted else -1
	inspected_elite = readout._current(i) if fitted else r.offer_elite(i)
	var grant: int = r.slots[i].get("badge",-1) if fitted else r.badges.get(i,-1)
	dialog.open(Kind.MODULE,n,r.tags(i) if fitted else r.offer_tags(i),grant)
	if not fitted: dialog.offer = i
	return true

func execute(key: String) -> void:
	if _locked(): return
	var op := key.get_slice(" ",0)
	if op=="terms":
		if dialog.kind==Kind.MODULE:
			dialog.show_terms = not dialog.show_terms
			flow.lab.audio.notify("ui_detent")
			queue_redraw()
		return
	var j := key.get_slice(" ",1).to_int() if key.contains(" ") else -1
	if drafting and op not in ["exit","close","title","reward","claim","choice"]: return
	if op=="set" and dialog.kind!=Kind.CONFIGURE: return
	if op=="tide":
		if modal_open() and (dialog.kind!=Kind.MODULE or inspected_slot!=j or dialog.module_id!=79): return
		if r.at(j)!=79 or not r.owns_slot(j): return
		_commit(op,j)
		queue_redraw()
		return
	if op in ["part","shop","overview","fit","stats","receipt","intel"] and modal_open(): return
	if op in ["configure","use_token"]:
		var slot := inspected_slot if dialog.kind==Kind.MODULE else (j if op=="configure" else selected)
		if modal_open() and (dialog.kind!=Kind.MODULE or r.at(slot)!=dialog.module_id): return
		if Dialog.slot_action(r,slot)!=key: return
		selected = slot
		offer = -1
		focus = -1
	if op=="redeem":
		if dialog.kind!=Kind.MODULE or j!=dialog.offer or j<0 or j>=r.offers.size(): return
		if r.offers[j]!=dialog.module_id or not D[dialog.module_id].get("instant",false): return
	if op=="receipt" and not has_receipt(): return
	if op=="shop" and part>=0: return
	queue_redraw()
	keyboard_choice = -1
	if op=="strategy" or op.begins_with("order_"):
		armed_id = 0
		focus = -1
		if op in ["order_clear","order_apply"]: _commit(op,j)
		else: orders.action(self,op,j)
		return
	if op=="close" and dialog.kind==Kind.MODULE and focus>=0:
		dialog.open(Kind.FACTIONS)
		flow.lab.audio.notify("ui_page",0.86)
		return
	var source := dialog.module_id
	dialog.close()
	if op!="offer": armed_id = 0
	match op:
		"reward":
			if j<0 or j>=r.burden.choices.size(): return
			reward_index = j
			if not drafting: return
			var reward: Dictionary = r.burden.choices[j]
			inspected_slot = -1
			inspected_elite = reward.get("elite",false)
			dialog.open(Kind.MODULE,reward.id,r.available_tags(reward.id),reward.get("tag",-1) if reward.id==Run.TRANSFER else -1)
		"exit":
			dialog.open(Kind.EXIT)
		"bans":
			flow.bans.open(r)
		"title":
			if r.cooperative: flow.coop.leave()
			else: flow.title()
			return
		"intel": dialog.open(Kind.INTEL)
		"stats": dialog.open(Kind.STATS)
		"shop":
			lens.toggle()
			flow.lab.audio.notify("ui_page",1.07 if shop_open else .91)
		"part","overview":
			if op=="part" and (j<0 or j>=4): return
			lens.focus(j)
			flow.lab.audio.notify("ui_page",.84 if j<0 else 1.08)
		"configure": dialog.configure(r,r.at(selected))
		"redeem":
			selected = -1
			_confirm_offer(j)
		"ledger": dialog.open(Kind.LEDGER)
		"receipt": dialog.open(Kind.REPORT)
		"model":
			if focus<0: return
			if not D.has(j): return
			inspected_slot = -1
			inspected_elite = false
			dialog.open(Kind.MODULE,j,r.available_tags(j))
		"info":
			if not _inspect(selected if selected>=0 else offer,selected>=0): return
		"use_token": dialog.use_token(r,selected)
		"tag":
			focus = j
			dialog.open(Kind.FACTIONS)
		"close":
			focus = -1
		"slot":
			focus = -1
			offer = -1
			selected = -1 if selected==j else j
		"offer": _select_offer(j)
		"launch":
			if arrival.visible or r.pending.size(): return
			if r.cooperative:
				flow.coop.toggle_ready()
				return
			r.leave()
			hide()
			flow.launch(r.voyage,true)
			return
		_: _commit(op,j,source)
	if not visible or not flow: return
	if op in ["configure","redeem","use_token","roll","offer","up","trade","set","order_apply","direct","transfer","recast"]:
		lens.note(r.note)
	match op:
		"ledger","receipt","configure","stats","intel","bans","info","model","use_token","tag","reward","trade": flow.lab.audio.notify("ui_page")
		"close","reselect": flow.lab.audio.notify("ui_page",0.86)
		"slot","all": flow.lab.audio.notify("ui_detent",1.0 if selected>=0 else 0.84)
		"set": flow.lab.audio.notify("ui_clasp")
		"lock": flow.lab.audio.notify("freeze" if r.frozen else "thaw")

func _select_offer(j: int) -> void:
	if j<0 or j>=r.offers.size() or not r.offers[j]: return
	selected = -1
	focus = -1
	if cargo_blocked(j):
		offer = j
		armed_id = 0
		return
	if j!=offer or armed_id!=r.offers[j]:
		flow.lab.audio.notify("cursor")
		offer = j
		armed_id = r.offers[j]
		return
	_confirm_offer(j)

func _confirm_offer(j: int) -> void:
	armed_id = 0
	if r.offers[j]==82:
		offer = j
		dialog.direct(r)
		return
	offer = -1
	_commit("offer",j)

# Navigation never copies the loadout, rebuilds stats or publishes a checkpoint.
# Only a successful transaction can change the assistant or promotion display.
func _commit(op: String,j: int,source := 0) -> void:
	var wave := r.wave
	var before := r.triples
	var previous: Array = flow.assistant.port_state(r) if flow and flow.dock==self else []
	var slots := r.slots.duplicate()
	var discovery: bool = op=="choice" and not r.pending.is_empty() and r.pending[0].type==0
	if not _change(op,j,source): return
	# Opening the next dock or launching combat publishes its own checkpoint.
	if not visible or r.wave!=wave: return
	if not previous.is_empty(): flow.assistant.port_change(r,previous)
	if not r.pending.is_empty() and op=="choice":
		sparkle = 0.0
		hover_lift.clear()
	if r.triples>before:
		flow.lab.audio.notify("ui_discovery")
		for i in slots.size():
			if r.slots[i].get("elite",false) and not slots[i].get("elite",false):
				promotion_slot = i
				lights.promote(slot_rect(i))
				break
	elif discovery:
		flow.lab.audio.notify("ui_clasp",1.20)
		for i in slots.size():
			if slots[i].is_empty() and r.at(i):
				lights.deliver(slot_rect(i))
				break
	checkpoint()

func _change(op: String,j: int,source: int) -> bool:
	match op:
		"tide":
			if not r.toggle_tide(): return false
			flow.lab.audio.notify("ui_detent")
		"order_clear","order_apply": return orders.action(self,op,j)
		"fit":
			if j<0 or j>=8 or part<0 or j>>1!=part: return false
			if selected<8 or selected>=18 or not r.at(selected): return false
			if not r.exchange(selected,j): return false
			flow.lab.audio.notify("fit")
			lights.pulse(slot_rect(j),AQUA)
			selected = j
			offer = -1
		"offer":
			var id := r.offers[j]
			if not r.buy(j): return false
			flow.lab.audio.notify("buy")
			if id in DIRECTED: selected = r.owners.get(id,-1)
		"claim":
			if not drafting: return false
			return begin_claim(j)
		"set":
			if not r.dispatch(source,j): return false
			if r.config.has(source): lights.deliver(slot_rect(r.owners[source]))
		"trade":
			if not r.trade(j): return false
			if r.pending.is_empty(): lights.deliver(slot_rect(j))
		"reselect":
			if not r.back_from_trade(): return false
			dialog.configure(r,59)
		"direct":
			if not r.direct_buy(offer,j): return false
			offer = -1
			flow.lab.audio.notify("buy")
		"transfer":
			if not r.transfer(selected,j): return false
			r.note = L.fmt(Msg.dock_gained,[D[r.at(j)].name,P.NAMES[r.slots[j].added.back()]])
			lights.deliver(slot_rect(j))
			flow.lab.audio.notify("upgrade")
			selected = j
			offer = -1
		"recast":
			offer = -1
			if not r.recast(selected,j): return false
			selected = -1
			flow.lab.audio.notify("buy")
			lights.deliver(slot_rect(j))
		"choice":
			if r.pending.is_empty(): return false
			var task: Dictionary = r.pending.front()
			var dest: int = task.get("slot",-1)
			if not r.choose(j): return false
			if task.type!=0: flow.lab.audio.notify("ui_clasp",1.18)
			if task.type==59 and dest>=0: lights.deliver(slot_rect(dest))
			if task.type==4 and dest>=0: lights.stock(market_rect(dest))
			if drafting: finish_draft()
		"lock": r.frozen = not r.frozen
		"roll": return _roll()
		"up":
			if not r.upgrade(): return false
			flow.lab.audio.notify("upgrade")
		"sell": return _sell()
		_: return false
	return true

func _roll() -> bool:
	offer = -1
	var coupons := int(r.uses.get(7,0))
	var awarded := int(r.gains.get(73,0))
	if not r.refresh(): return false
	lights.market.reset(false)
	lights.market.elapsed = 1.0
	if not r.at(selected): selected = -1
	# These cards have just arrived. Never shatter the old ice over them.
	flow.lab.audio.notify("ui_ratchet")
	for k in r.offers.size():
		if r.offers[k]: lights.stock(market_rect(k))
	if r.uses.get(7,0)>coupons: lights.send(MONEY,Layout.ROLL.get_center(),AQUA)
	if int(r.gains.get(73,0))>awarded:
		var t: int = r.config[73]
		var rows := faction_order()
		var emblem := Layout.protocol(maxi(0,rows.find(t)),rows.size()).get_center()
		lights.send(slot_rect(r.owners[73]).get_center(),emblem,Color(EffectText.ACCENT[t]))
	return true

func _sell() -> bool:
	var from: Vector2 = lens.receiver() if drag_from>=8 else slot_rect(selected).get_center()
	var till := MONEY
	var sale := r.sell(selected)
	if not sale: return false
	flow.lab.audio.notify("ui_refund")
	lights.send(from,till)
	for i: int in sale.bonus_slots: lights.send(slot_rect(i).get_center(),till,AQUA,0.1)
	for i: int in sale.clearance_slots: lights.send(from,slot_rect(i).get_center(),AQUA)
	selected = -1
	return true

# A choice and its enemy modifier are one atomic transaction. A target
# picker is reversible, including the replacement of an item in full cargo.
func draft_tags(choice: Dictionary) -> Array:
	return [choice.tag] if choice.id==Run.TRANSFER else r.available_tags(choice.id)

# Group the status once even for three-tag cards. Leave enough padding
# for the longest combination of two minor names and a major.
static func reward_affiliations(a: Array, active: Array) -> String:
	var ready := PackedStringArray()
	var other := PackedStringArray()
	for t: int in a:
		if t in active: ready.append(L.t(P.NAMES[t]))
		else: other.append(L.t(P.NAMES[t]))
	var groups := PackedStringArray()
	if ready.size(): groups.append(L.msg("dock_active") + L.list(ready))
	if other.size(): groups.append(L.msg("dock_inactive") + L.list(other))
	return "     ".join(groups)

# In a solo boss draft, clicking the display still opens the dossier. Only
# the lower lever commits a choice. Direction keys retain their own focus.
func active_station() -> int:
	for j in r.burden.choices.size():
		var hit := choice_hit(j,r.burden.choices.size())
		if hit.has_point(pointer): return j
	return reward_index

func begin_claim(i: int) -> bool:
	if not r.burden.accept(r,i): return false
	reward_index = i
	flow.lab.audio.notify("upgrade")
	finish_draft()
	return true

func finish_draft() -> void:
	if not drafting or r.burden.choices.size() or r.pending.size(): return
	drafting = false
	flow.rest(arrived_before_draft)
