extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const CampaignText := preload("res://src/ui/CampaignText.gd")

const StackTable := preload("StackTable.gd")

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("StarChart.gd")
const Type := preload("bridge/Type.gd")
const Plate := preload("ModulePlate.gd")
const Inlay := preload("ModuleArt.gd")
const Forecast := preload("DockForecast.gd")
const PortFX := preload("DockLight.gd")
var art := Inlay.new()
var lights := PortFX.new()
var orders := preload("DockStrategy.gd").new()
var radar := preload("IncomingFleet.gd").new()
var hangar := preload("HangarArt.gd").new()
var award := preload("DiscoveryArt.gd").new()
var insignia := preload("res://src/render/bosses/Heraldry.gd").new()
const METHODS := preload("BanPanel.gd").METHODS
const EffectText := preload("res://src/ui/EffectText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const D := Run.DATA
# Effects whose own physical position is checked by DockRun or ModuleFX.
# An item type alone never restricts placement. Pair conditions still apply.
const ICON := preload("res://src/render/FactionBadges.gd").BADGES
const FREE_MARK := preload("res://assets/Free.svg")
const FONT := Type.MEDIUM
const BG := Color("060d17")
const PANEL := Color("102030")
const LINE := Color("334d63")
const TEXT := Color("ecf6ff")
const DIM := Color("a3b9ca")
const AQUA := Color("8ad7ff")
const YELLOW := Color("ffc16b")
var flow: Control
var r: Run
var read_only := false
var drafting := false
var reward_index := 0
var keyboard_choice := -1
var promotion_slot := -1
var arrival := preload("Arrival.gd").new()
var ship := preload("res://src/render/Starfighter.gd").new()
var zones := []
var pointer := Vector2.ZERO
var selected := -1
var offer := -1
var focus := -1
var options := []
var modal := ""
var current := 0
var archive_tags := []
var pressed := ""
var drag_from := -1
var drag_badge := Control.new()
var origin := Vector2.ZERO
var armed_id := 0
var show_all := false
var show_terms := false
const Effects := preload("PactEffects.gd")
const Atlas := preload("PactAtlas.gd")
var offset := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(lights)
	add_child(radar)
	add_child(arrival)
	arrival.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	arrival.hull = ship
	arrival.latched.connect(_dock_latched)
	add_child(ship)
	drag_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_badge.draw.connect(draw_drag)
	add_child(drag_badge)
	# Leave clearance between the wing tips and the outer mounts.
	ship.showroom = true
	arrival.place()
	hide()

func _dock_latched() -> void:
	if flow and flow.dock==self and visible:
		flow.lab.audio.notify("ui_clasp",0.86)

func open(run: Run, returning := false) -> void:
	r = run
	drafting = not r.burden.choices.is_empty() or (returning and r.pending.size()>0 and not r.burden.history.is_empty() and r.burden.history[-1].wave==r.wave)
	reward_index = 0
	keyboard_choice = -1
	promotion_slot = -1
	draft_age = 0.0
	if not returning:
		r.enter()
	r.rebuild()
	selected = -1
	offer = -1
	armed_id = 0
	show_all = false
	show_terms = false
	drag_from = -1
	modal = ""
	focus = -1
	options.clear()
	pressed = ""
	# The handbook renders a still example in a one-shot viewport.
	var animate: bool = flow!=null and flow.dock==self and not flow.lab.steady
	ship.set_process(not drafting and animate)
	lights.begin(animate,r.frozen)
	show()
	if returning or (r.uses_defense() and r.wave==15): arrival.finish()
	else: arrival.begin(r,animate)
	checkpoint()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()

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

func btn(x: float,y: float,w: float,h: float,s: String,key: String,ink := TEXT,on := false) -> void:
	var rect := Rect2(x,y,w,h)
	var lit := zone(rect,key)
	if key in ["dispatch","bans","exit","ledger","receipt","all","up","lock"]:
		hangar.key(rect,ink,on,lit)
	else: Chart.control(self,rect,ink,on,lit)
	mid(x,y+h/2+8,w,s,22,TEXT if on else ink)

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

# Start at twelve o'clock and illuminate one equal length of the rim per piece.
func progress_badge(t: int, center: Vector2, side: float) -> void:
	var count := r.p.count_for(t)
	if not count:
		icon(t,center.x-side/2,center.y-side/2,side,Color("58697b"))
		return
	var active := r.p.active(t)
	var accent := Color(EffectText.ACCENT[t])
	var c := accent if active else accent.lerp(DIM,0.72).darkened(0.20)
	if r.p.advanced(t): Chart.glow(self,center,Vector2.ONE*side*0.89,Color(accent,0.24))
	icon(t,center.x-side/2,center.y-side/2,side,c)
	if active or t==P.SOLO: return
	var path := PackedVector2Array()
	if t<6:
		for j in 7:
			path.append(center+Vector2.from_angle(-PI/2+j*PI/3)*side*0.535)
	else:
		for v: Vector2 in [Vector2(0,-1),Vector2(0.76,-1),Vector2(1,-0.76),Vector2(1,0.76),Vector2(0.76,1),Vector2(0,1),Vector2(-0.76,1),Vector2(-1,0.76),Vector2(-1,-0.76),Vector2(-0.76,-1),Vector2(0,-1)]:
			path.append(center+v*side*0.469)
	var length := 0.0
	for j in range(1,path.size()): length += path[j-1].distance_to(path[j])
	var left: float = length*count/r.p.required(t)
	for j in range(1,path.size()):
		var dist := path[j-1].distance_to(path[j])
		draw_line(path[j-1],path[j-1].move_toward(path[j],minf(dist,left)),accent,maxf(2.2,side*0.052),true)
		left -= dist
		if left<=0.01: break

func faction_order(all := false) -> Array[int]:
	var list: Array[int] = []
	for t in 18:
		if r.p.active(t): list.append(t)
	list.sort_custom(func(a: int,b: int) -> bool:
		if r.p.layers[a]==r.p.layers[b]: return a<b
		return r.p.layers[a]>r.p.layers[b])
	for t in 18:
		if not r.excluded_major(t) and (all or show_all or r.p.count_for(t) or r.p.layers[t]) and not r.p.active(t): list.append(t)
	return list

func available_factions() -> void:
	var row := 0
	var count := 0
	for i in 6:
		if not r.excluded_major(i): count += 1
	var step := minf(149.0,562.0/maxi(1,count))
	label(58,207,Msg.dock_core_factions,19,DIM)
	for i in 6:
		if i in r.bans: continue
		var accent := Color(EffectText.ACCENT[i])
		var b := Rect2(49,224+step*row,274,step-8)
		var y := b.get_center().y
		var over := zone(b,"tag %d"%i)
		hangar.manifest_line(b,accent,over,false)
		var h := 75.0 if step>110 else 63.0
		var p := Vector2(99,y)
		Chart.glow(self,p,Vector2(61,64),Color(accent,0.24 if over else 0.15))
		icon(i,p.x-h/2,p.y-h/2,h,accent)
		label(147,y-13,P.NAMES[i],23,TEXT)
		label(147,y+17,L.t(METHODS[i]).replace("  ·  "," · "),17,accent,167)
		if step>110:
			label(147,y+47,L.msg("dock_active_upgrade")%[r.p.required(i),r.p.required(i,true)],17,DIM,167)
		row += 1
	hangar.observatory()

func faction_rows(preview := -1) -> void:
	label(49,148,Msg.dock_factions,25)
	btn(215,116,97,42,Msg.dock_less if show_all else Msg.dock_all,"all",DIM)
	var list := faction_order()
	draw_line(Vector2(47,168),Vector2(317,168),LINE)
	if list.is_empty():
		available_factions()
		return
	var step := minf(89,792.0/list.size())
	var key_y := minf(997,213+step*list.size())
	if key_y<797: hangar.observatory()
	var index := preview if preview>=0 else offer
	var slot := inspect_slot(preview)
	var n := inspected_module(slot,index)
	for i in list.size():
		var t: int = list[i]
		var active := r.p.active(t)
		var y := 178+i*step
		var rect := Rect2(48,y,278,step-4)
		var over := zone(rect,"tag %d"%t)
		var linked: bool = n>0 and (r.belongs(slot,t) if slot>=0 else t in r.offer_tags(index))
		if slot>=0 and n in [73,82,152]: linked = t==r.config.get(n,-1)
		var accent := Color(EffectText.ACCENT[t])
		var c := accent if active else DIM
		hangar.manifest_line(rect,c,over or focus==t,linked)
		var center := rect.get_center().y
		var sz := minf(59,step-11)
		progress_badge(t,Vector2(89,center),sz)
		var large := step>=63
		label(132,center+(-3 if large else 7),P.NAMES[t],23 if large else 20,TEXT if active or linked else DIM,98)
		if large:
			var goal: int = r.p.required(t,true) if P.SECOND[t] else r.p.required(t)
			var filled := goal if r.p.advanced(t) else r.p.count_for(t)
			for k in goal:
				draw_rect(Rect2(133+k*16,center+13,12,5),c if k<filled and (active or t!=P.SOLO) else LINE)
		var summary := L.msg("build_panel_stacks")%r.p.layers[t] if t not in [15,17] else "%d/%d"%[r.p.count_for(t),r.p.required(t)]
		if not active:
			summary = L.msg("dock_bank")%r.p.layers[t] if r.p.layers[t] else L.msg("dock_pattern")%[r.p.count_for(t),r.p.required(t)]
		var stacks := active and t not in [P.SEAT,P.SOLO]
		if stacks:
			Plate.seal(self,Vector2(243,center),Msg.modules_stacks,c)
			summary = str(r.p.layers[t])
		var span := 53 if stacks else 78
		label(311-span,center+7,summary,L.fitted(FONT,summary,span,21),YELLOW if r.p.advanced(t) else c,span,HORIZONTAL_ALIGNMENT_RIGHT)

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

func departure() -> void:
	var b := PortFX.ACTION
	var hover := zone(b,"launch")
	lights.ready_to_launch = hover
	var held := hover and pressed=="launch"
	hangar.release_key(b,hover,held)
	var title := Msg.dock_endless if r.fitting else (Msg.dock_finale if r.wave==15 else Msg.dock_launch)
	if r.cooperative: title = Msg.dock_ready
	var subtitle := Lex.legend("endless") if r.fitting else (Lex.legend("flt_02d")%r.wave)
	var y := b.get_center().y+(4.0 if held else 0.0)
	mid(b.position.x+89,y+1,b.size.x-178,title,32,TEXT)
	hangar.stamp_id(Vector2(b.position.x+89,y+28),subtitle,17,AQUA,b.size.x-178,HORIZONTAL_ALIGNMENT_CENTER)

func market_gauges() -> void:
	var x := 770
	for n: int in [40,7]:
		if not r.eligible_economy(n): continue
		var ticks := 6 if n==40 else 3-r.quality(7)
		var done := int(r.progress.get("ledger" if n==40 else "7:",0))
		var label_span := 59 if n==40 and L.english else 42
		label(x,661,Msg.dock_refund if n==40 else Msg.dock_free,17,DIM,label_span-5)
		for i in ticks:
			draw_rect(Rect2(x+label_span+10*i,647,7,15),YELLOW if i<done else LINE)
		x += label_span+13+10*ticks
	for n: int in [73,82,152]:
		if not r.eligible_economy(n): continue
		var t: int = r.config.get(n,-1)
		if t<0: continue
		var ready := r.p.active(t) and not r.p.free
		var ink := Color(EffectText.ACCENT[t]) if ready else DIM
		icon(t,x,641,27,ink)
		if n==73:
			for j: int in D[n].cap:
				var point := Vector2(x+32+9*j,660)
				draw_line(point,point+Vector2(4,-12),ink if j<D[n].cap-int(r.uses.get(n,0)) else LINE,4,true)
			x += 32
		x += 37

const MONEY := Vector2(1100,654)
const MARKET_Y := 704.0

static func offer_rect(index: int,count: int) -> Rect2:
	var span := 1104.0/count
	return Rect2(365+index*span,MARKET_Y,span-12,284)

static func offer_center(index: int,count: int) -> Vector2:
	var rect := offer_rect(index,count)
	return Vector2(rect.get_center().x-20,rect.position.y+88)

static func shelf_label(n: int,shown: Array) -> String:
	if n==Run.TRANSFER and shown.size(): return L.t(P.NAMES[shown[0]])
	if Run.EFFECT_SLOT.has(n): return L.fmt(Msg.dock_slot,[Run.PART[Run.EFFECT_SLOT[n]]])
	return L.t(D[n].kind)

func refresh_button() -> void:
	var box := Rect2(1302,627,155,52)
	var hover := zone(box,"roll")
	var count := r.p.free
	var mint := Color("75f5d3")
	hangar.key(box,mint if count else TEXT,count>0,hover)
	var hub := Vector2(1340 if count else 1352,653)
	var ink := mint if count else TEXT
	draw_arc(hub,12,-0.3,4.7,30,ink,2.5,true)
	stroke_at(hub,[-4,-18,2,-12,-4,-6],ink)
	if not count:
		coin(Vector2(1397,653),YELLOW)
		label(1417,661,"1",21,YELLOW)
		return
	var mark := Rect2(1364,636,70,35)
	Chart.glow(self,mark.get_center(),Vector2(56,28),Color(mint,0.18 if hover else 0.1))
	draw_texture_rect(FREE_MARK,mark,false)
	var digits := str(count)
	var width := 25+10*(digits.length()-1)
	var corner := box.position+Vector2(box.size.x+5,-8)
	var left := corner-Vector2(width,0)
	var edge := Vector2(-5,21)
	var badge := PackedVector2Array([left,corner,corner+edge,left+edge])
	draw_colored_polygon(badge,mint)
	badge.append(left)
	draw_polyline(badge,Chart.INK,1.5,true)
	mid(left.x-2.5,left.y+17,width,digits,17,Chart.INK)

func shelf() -> void:
	label(364,665,Msg.dock_market,28)
	rank_marks(505,654,r.tier,YELLOW)
	if r.tier<6 and not r.upgraded:
		btn(590,627,164,52,"","up",YELLOW)
		var coin_x := 703 if L.english else 687
		label(612,661,Msg.dock_upgrade,21,YELLOW,coin_x-630)
		coin(Vector2(coin_x,653),YELLOW)
		label(coin_x+20,661,str(r.cost),22,YELLOW)
	elif r.tier<6: label(596,661,Msg.dock_upgraded,19,DIM)
	market_gauges()
	coin(MONEY,YELLOW)
	label(MONEY.x+22,665,"%02d"%r.p.funds,32,YELLOW,65)
	btn(1190,627,100,52,"","lock",AQUA,r.frozen)
	var ice := Color("e1f7ff") if r.frozen else AQUA
	var hub := Vector2(1242,653)
	for i in 6:
		var v := Vector2.from_angle(i*TAU/6-PI/2)
		draw_line(hub,hub+v*16,ice,2,true)
		for side: int in [-1,1]:
			draw_line(hub+v*8,hub+v*12+v.orthogonal()*side*4,ice,2,true)
	refresh_button()
	for j in r.offers.size():
		var rect := offer_rect(j,r.offers.size())
		var x := rect.position.x
		var y := rect.position.y
		var w := rect.size.x
		var n := r.offers[j]
		if not n:
			hangar.rack(rect,Color.TRANSPARENT,false)
			mid(x,y+153,w,Msg.dock_sold,21,DIM)
			continue
		var d: Dictionary = D[n]
		var shown := r.offer_tags(j)
		var armed := offer==j and armed_id==n
		var lit := (zone(rect,"offer %d"%j) and drag_from<0) or armed
		hangar.rack(rect,art.fleet(shown),lit)
		Inlay.Marks.rank(self,d.tier,Vector2(x+w-32,y+26))
		if d.get("stored",false): label(x+10,y+32,Msg.dock_run_cargo,18,YELLOW,65)
		elif d.get("instant",false): label(x+10,y+32,Msg.dock_instant,18,YELLOW,65)
		elif d.cargo: Inlay.cargo_mark(self,Vector2(x+23,y+25))
		var center := offer_center(j,r.offers.size())
		art.paint(self,offset,n,center,94,shown)
		var side := 26.0 if shown.size()>2 else 32.0
		for k in shown.size():
			fleet_icon(shown[k],x+w*0.5+33,center.y+(k-(shown.size()-1)*0.5)*(side+2)-side/2,side)
		mid(x+5,y+168,w-10,d.name,25)
		var mark := Vector2(x+w/2,y+197)
		if Run.EFFECT_SLOT.has(n) or n==Run.TRANSFER or lit:
			mid(x+6,y+205,w-12,shelf_label(n,shown),18,DIM)
		elif d.kind==Msg.modules_stacks: Chart.stack_mark(self,mark,DIM)
		elif d.kind==Msg.modules_combat: part_mark(0,mark,DIM)
		elif d.kind==Msg.modules_trade: coin(mark,DIM)
		else: mid(x+6,y+205,w-12,shelf_label(n,shown),18,DIM)
		var traded_elite: bool = r.tactics.get("traded",{}).get(j,{}).get("elite",false)
		var own := 0 if traded_elite else r.triple_parts(n).size()
		lights.market.cards.append(rect)
		lights.market.copies.append(own)
		var price := r.price(j)
		var ink := YELLOW if price<=r.p.funds else DIM
		var info := ""
		if traded_elite: info = L.msg("build_panel_elite")
		elif j in r.keep: info = Msg.dock_keep
		elif r.receipts.has(j): info = {21:Msg.dock_hold,4:Msg.dock_chart,9:Msg.dock_order,28:Msg.dock_recast,82:Msg.dock_target}[r.receipts[j]]
		elif r.base_price(n)>price: info = L.msg("dock_pattern_2")%(r.base_price(n)-price)
		if j in r.keep or r.receipts.get(j,0)==21:
			draw_line(Vector2(x+w-61,y-10),Vector2(x+w-61,y+11),YELLOW,4.2,true)
		if r.has(36) and r.echoes.has(n) and r.receipts.get(j,0)!=21:
			label(x+8,y+100,"%03d"%n,14,AQUA)
		if r.has(58) and r.frequency.has(d.tier):
			for p in 3:
				draw_rect(Rect2(x+w*0.5-13+10*p,y+286,6,5),YELLOW,r.receipts.get(j,0)!=21)
		if armed:
			var enough := price<=r.p.funds
			var band := (YELLOW if own==2 else Plate.MINT) if enough else Color("e0af87")
			draw_rect(Rect2(x-4,y+232,w+8,52),band.darkened(0.04))
			info = Msg.dock_select_faction if n==82 else Msg.dock_buy
			if not enough: info = Msg.dock_run_not_enough_credits
			ink = BG
		if info!="":
			label(x+8,y+265,info,19,BG if armed else AQUA,w-78)
		var anchor := x+w-42 if info!="" else x+w/2
		coin(Vector2(anchor-14,y+258),ink)
		label(anchor+6,y+266,str(price),22,ink)
	if not lights.is_processing(): lights.market.draw_shelf(self,0,true)

static func slot_rect(i: int) -> Rect2:
	if i>=8: return Rect2(365+(i-8)*110,493,102,104)
	var part := i>>1
	return Rect2(365+(part%2)*705+(i%2)*199,191+(part>>1)*148,189,96)

func delivery_slot() -> int:
	if not armed_id or offer<0 or r.offers[offer]!=armed_id: return -1
	if D[armed_id].get("instant",false) or r.price(offer)>r.p.funds: return -1
	var same := [] if r.tactics.get("traded",{}).get(offer,{}).get("elite",false) else r.triple_parts(armed_id)
	if same.size()>=2: return same[0]
	var dest := r.space()
	return dest if dest>=8 else -1

func placement(preview := -1) -> int:
	var n := inspected_module(inspect_slot(preview),preview if preview>=0 else offer)
	return Run.EFFECT_SLOT.get(n,-1)

func fittings(preview := -1) -> void:
	label(365,137,Msg.dock_loadout,27)
	var resources := Rect2(1112,101,345,49)
	if resources.has_point(pointer):
		label(1070,137,L.msg("dock_armor_shields_fuel")%[r.p.armor,r.p.shield,r.p.fuel],20,AQUA,387,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		var hub := Vector2(1148,129)
		stroke_at(hub,[-12,-6,0,-12,12,-6,12,6,0,12,-12,6,-12,-6],AQUA)
		stroke_at(hub,[-6,4,-2,-5,2,-5,6,4],AQUA,3)
		part_mark(2,hub+Vector2(111,0),AQUA)
		stroke_at(hub+Vector2(217,0),[0,-13,8,-1,9,5,6,10,0,12,-6,10,-9,5,-8,-1,0,-13],AQUA)
		label(1171,137,"%d"%r.p.armor,21,TEXT,71)
		label(1281,137,"%d"%r.p.shield,21,TEXT,61)
		label(1388,137,"%d"%r.p.fuel,21,TEXT,70)
	var dragging := r.at(drag_from)
	var part_hint := placement(preview)
	if part_hint>=0: label(508,137,L.fmt(Msg.build_panel_fit_in_slot,[Run.PART[part_hint]]),19,YELLOW,237)
	arrival.place()
	ship.visible = not modal_open()
	var fitted := PackedByteArray()
	for i in 8: fitted.append(int(r.at(i)!=0 and i!=drag_from))
	hangar.drydock(PortFX.CENTER,fitted)
	var delivery := delivery_slot()
	var pairing := delivery>=0 and r.at(delivery)!=0
	for i in 18:
		var cargo := i>=8
		var part := i>>1
		var rect := slot_rect(i)
		var x := rect.position.x
		var y := rect.position.y
		var w := rect.size.x
		if not cargo and i%2==0:
			var similar := part_hint==part
			part_mark(part,Vector2(x+13,y-19),YELLOW if similar else DIM)
			var name_ := L.t(Run.PART[part])
			var guide := Vector2(x+54+EffectText.text_width(name_,20),y-18)
			label(x+36,y-12,name_,20,YELLOW if similar else DIM)
			if similar:
				draw_dashed_line(guide,Vector2(x+387,y-18),YELLOW,2.3,9.0)
			else: draw_line(guide,Vector2(x+387,y-18),LINE,1.2)
			var joint := Vector2(x+193,y-18)
			if r.has(37) and r.group(part,true).size()>=2 and r.stack_target(37)>=0:
				var mixed := r.group(part,true)
				for k in 2: draw_arc(joint,7,k*PI,(k+1)*PI-0.1,12,Color(EffectText.ACCENT[mixed[k]]),4,true)
			if r.has(62) and (r.slots[i].get("elite",false) or r.slots[i+1].get("elite",false)):
				stroke_at(joint+Vector2(34,0),[-7,4,0,-5,7,4],YELLOW)
			if part==2 and r.has(8):
				for j in 2:
					draw_circle(joint+Vector2(63+j*16,0),4.6,YELLOW,r.at(i+j)>0,1.5 if not r.at(i+j) else -1,true)
		var hot := zone(rect,"slot %d"%i) or (selected==i and not dragging)
		var dropping := dragging!=0 and drag_from!=i and hot
		if dropping:
			Chart.frame(self,rect.grow(3),Plate.MINT,13,3.1)
			if not cargo:
				var aim := rect.get_center()
				var axis := PortFX.CENTER.direction_to(aim)
				var p := PortFX.CENTER+axis*119
				var q := aim-axis*91
				draw_line(p,q,Color(AQUA,0.42),5.0,true)
				draw_line(p,q,Plate.WHITE,1.9,true)
				Chart.flare(self,p,10,Plate.MINT)
		var n := r.at(i)
		var receive := delivery==i and not pairing
		var merging: bool = pairing and n==armed_id and not r.slots[i].elite
		if not n or drag_from==i:
			hangar.socket(rect,cargo,hot,receive)
			var pt := rect.get_center()
			if cargo and not hot and not receive:
				mid(x,pt.y+7,w,"%02d"%(i-7),19,Color("53636d"))
			if receive and not dropping:
				var outline := Chart.outline(rect,11)
				for j in outline.size():
					draw_dashed_line(outline[j-1],outline[j],Color(AQUA,0.64),1.8,8,true,true)
			if hot or receive:
				draw_line(pt-Vector2(9,0),pt+Vector2(9,0),AQUA,2)
				draw_line(pt-Vector2(0,9),pt+Vector2(0,9),AQUA,2)
			if dropping:
				Chart.glow(self,pt,rect.size*0.54,Color(AQUA,0.19))
			continue
		var d: Dictionary = D[n]
		var elite: bool = r.slots[i].elite
		var tags := r.tags(i)
		hangar.mounted(rect,cargo,art.fleet(tags),elite,hot)
		if merging:
			Chart.frame(self,rect.grow(-4),Plate.GOLD,10,2.5)
			Chart.flare(self,Vector2(x+w*0.5,y+2),8,Plate.GOLD)
		if selected==i and not dragging: Plate.focus(self,rect)
		if elite:
			Chart.frame(self,rect.grow(-1.5),Plate.GOLD,11,3.2)
			lights.elite.append(rect)
		if receive or dropping:
			Chart.frame(self,rect.grow(2),AQUA,14,2.3)
		if cargo:
			art.paint(self,offset,n,Vector2(x+w/2,y+39),62,tags)
			if r.slots[i].has("added"): label(x+w-19,y+21,"+",18,YELLOW)
			mid(x+2,y+91,w-4,d.name,L.fitted(FONT,L.t(d.name),w-4,19),TEXT)
		else:
			art.paint(self,offset,n,Vector2(x+39,y+44),65,tags)
			mid(x+72,y+39,w-76,d.name,L.fitted(FONT,L.t(d.name),w-76,21),TEXT)
			strip(n,x+71,y+50,w-79,28,tags)
			if not r.owns_slot(i): label(x+24,y+86,Msg.build_panel_dupe,15,DIM)
		if n in [73,82,152] and r.owns_slot(i) and r.config.has(n) and not r.fitting:
			var t: int = r.config[n]
			var medallion := Vector2(x+16,y+13)
			var ready := r.eligible_economy(n) and r.p.active(t)
			var hue := Color(EffectText.ACCENT[t]) if ready else DIM
			draw_circle(medallion,16,BG)
			draw_arc(medallion,15,0,TAU,24,Color(hue,0.65),1.5,true)
			icon(t,medallion.x-11,medallion.y-11,22,hue)
		elif r.has(36) and r.echoes.has(n):
			label(x+8,y+16,"%03d"%n,13,AQUA)
	lights.overflow = not r.waiting.is_empty()
	var alert := Color("ff8272")
	label(365,473,L.msg("dock_cargo")%(10-r.slots.slice(8).count({})),23,alert if lights.overflow else TEXT)
	var review: bool = not r.fitting and not read_only and flow!=null and flow.dock==self and flow.last_report!=null
	if lights.overflow:
		Chart.frame(self,Rect2(361,489,1100,112),alert,15,2)
		label(566,473,L.msg("dock_pending_make_room_to_collect")%r.waiting.size(),21,alert,530 if review else 705)
	if not r.fitting and not read_only:
		if review: btn(1114,442,164,43,Msg.dock_battle_report,"receipt",AQUA)
		btn(1292,442,165,43,Msg.dock_ledger,"ledger",YELLOW)
	var key := key_at(pointer)
	var hint := ""
	if dragging and key.begins_with("slot "):
		hint = Forecast.refit(r,drag_from,key.get_slice(" ",1).to_int())
	elif key=="strategy" and r.strategy:
		var plan: Dictionary = Run.Strategy.CARDS[r.strategy]
		hint = plan.upgrade if r.tactics.get("flipped",false) else plan.effect
	elif key=="roll": hint = Forecast.roll_hint(r)
	elif key=="lock" and not r.frozen and lights.market.elapsed>=0.55: hint = Msg.dock_frozen_until_next_dock
	elif key.begins_with("slot "):
		var index := key.get_slice(" ",1).to_int()
		if index>=8 and r.at(index):
			var counted := PackedStringArray()
			for t: int in r.tags(index):
				if t in Run.CARGO_PACTS: counted.append(L.t(P.NAMES[t]))
			if counted.size(): hint = L.msg("dock_cargo_counts")+L.list(counted)
	if lights.overflow and not hint and r.note.is_empty():
		var names := PackedStringArray()
		for reward in r.waiting: names.append(L.t(D[reward.id].name))
		label(365,1026,L.msg("dock_waiting")+L.list(names),20,alert,1080)
		return
	if not hint: hint = r.note
	if hint: label(365,1026,hint,20,AQUA,1080)
	elif r.frozen and not r.fitting and not read_only: label(365,1026,Msg.dock_frozen_until_next_dock,20,AQUA,1080)

# Show receivers for this exact card, with the current partner and any
# added badges. Use the same snapshot as award(), never a separate rule.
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
	Chart.plate(drag_badge,Rect2(x,dim),PANEL,Plate.MINT,12,2.4)
	art.paint(drag_badge,Vector2.ZERO,n,x+Vector2(37,39),60,r.tags(drag_from))
	L.draw(drag_badge,FONT,x+Vector2(72,33),D[n].name,HORIZONTAL_ALIGNMENT_LEFT,126,20,TEXT)
	L.draw(drag_badge,FONT,x+Vector2(72,61),caption,HORIZONTAL_ALIGNMENT_LEFT,126,17,AQUA)

func inspect_slot(preview := -1) -> int:
	if preview>=0: return -1
	return drag_from if drag_from>=0 else selected

func inspected_module(slot: int,index: int) -> int:
	if slot>=0: return r.at(slot)
	return r.offers[index] if index>=0 else 0

# Hover never arms a purchase or changes the selected fitting.
func preview_offer() -> int:
	if r.fitting or drag_from>=0 or modal_open(): return -1
	for j in r.offers.size():
		if r.offers[j] and offer_rect(j,r.offers.size()).has_point(pointer): return j
	return -1

func inspector(preview := -1) -> void:
	var x := 1508
	var index := preview if preview>=0 else offer
	var slot := inspect_slot(preview)
	var n := inspected_module(slot,index)
	if not n:
		var contact := false
		if not r.fitting and not modal_open():
			contact = radar.plot(self,r,flow.session.encounters() if flow else {},pointer)
		if not contact:
			label(x,148,Msg.dock_ship_stats,25,TEXT)
			hangar.rule(x+125,141,220,hangar.RIM)
			hangar.flush()
			var stats := [
				[Msg.dock_fitted,"%d / 8"%(8-r.slots.slice(0,8).count({}))],
				[Msg.dock_gun_damage,"%.1f"%(r.p.shot(false))],
				[Msg.dock_fire_rate,L.msg("dock_s")%(P.BASE_HZ*r.p.fire_rate(false))],
				[Msg.dock_crit_chance,"%.1f%%"%(100*r.p.crit)],
				[Msg.dock_trail_damage,"%.1f"%r.p.trail],
				[Msg.dock_shield_regen,L.msg("dock_s_2")%r.p.shield_regen],
				[Msg.dock_overdrive,L.msg("dock_s_3")%(r.p.duration/60.0)]]
			for j in stats.size():
				var y := 189+40*j
				hangar.gauge(Vector2(x+13,y-7),j)
				label(x+42,y,stats[j][0],21,DIM)
				label(x+132,y,stats[j][1],22,TEXT,214,HORIZONTAL_ALIGNMENT_RIGHT)
		draw_line(Vector2(1510,455),Vector2(1864,455),LINE)
		if r.fitting:
			label(x,575,Msg.dock_run_stats,23,AQUA)
			label(x,634,L.msg("dock_bosses")%r.ledger.bosses,22,TEXT)
			label(x,685,L.msg("dock_damage_dealt")%r.ledger.dealt,22,TEXT)
			label(x,736,L.msg("dock_damage_taken")%r.ledger.taken,22,TEXT)
			return
		if r.cooperative and r.voyage.boss_key!="":
			label(x,782,Msg.dock_shared_boss_hp_locks_at_launch,20,YELLOW,356)
			label(x,819,Msg.dock_seconds_for_guards_and_boss,18,TEXT,356)
		elif r.burden.history.size():
			label(x,778,L.msg("dock_ordeals")%r.burden.history.size(),19,Color("ff9d89"))
			label(x,818,CampaignText.summary(r.burden),17,TEXT)
		return
	var d: Dictionary = D[n]
	var elite: bool = slot>=0 and r.slots[slot].elite
	var a: Array = r.tags(slot) if slot>=0 else r.offer_tags(index)
	Inlay.Marks.rank(self,d.tier,Vector2(x+21,138),24)
	label(x,198,d.name,33)
	art.paint(self,offset,n,Vector2(1822,163),88,a)
	var cols := 2 if a.size()<=4 else (3 if a.size()<=9 else 4)
	var side := 36 if cols==2 else (24 if cols==3 else 18)
	for j in a.size():
		var pos := Vector2(x+(j%cols)*(354.0/cols),224+floori(j/float(cols))*(side+4))
		var added: bool = slot>=0 and a[j] not in d.tags
		fleet_icon(a[j],pos.x,pos.y,side)
		label(pos.x+side+5,pos.y+side*0.78,P.NAMES[a[j]],20 if cols==2 else (16 if cols==3 else 12),YELLOW if added else TEXT)
	draw_line(Vector2(x,317),Vector2(1864,317),LINE)
	var mark := YELLOW if elite else AQUA
	draw_line(Vector2(x,330),Vector2(x,351),mark,3.6)
	var grade := L.t(Msg.dock_single_use if (not Run.Catalog.has_elite(d)) else (Msg.build_panel_elite if elite else Msg.standard))
	var usage := EffectText.usage(d)
	label(x+13,350,grade if usage.is_empty() else grade+"    /    "+usage,19,mark)
	effect_text(x,383,354,n,elite,19)
	var spent: bool = slot<0 and n in DIRECTED and r.uses.get(n,0)>=d.cap
	if slot>=0 and n==73 and not r.fitting:
		label(x,493,L.msg("dock_left_this_dock")%(d.cap-int(r.uses.get(n,0))),18,DIM)
		if r.gains.get(n,0): label(x,493,L.msg("dock_stacks")%r.gains[n],20,YELLOW,352,HORIZONTAL_ALIGNMENT_RIGHT)
	elif Run.Catalog.has_elite(d):
		label(x,493,Msg.dock_used_up_here if spent else EffectText.limits(d,r.trigger_limit(n) if slot>=0 and not d.has("elite_cap") else -1,elite),18,YELLOW if spent else DIM)
	draw_line(Vector2(x,510),Vector2(1864,510),LINE)
	if Run.Catalog.has_elite(d):
		var other := AQUA if elite else YELLOW
		draw_line(Vector2(x,526),Vector2(x,547),other,3.6)
		label(x+13,546,Msg.standard if elite else Msg.build_panel_elite,19,other)
		if d.has("elite_cd") or d.has("elite_cap"):
			label(x+75,546,EffectText.limits(d,-1,not elite),18,DIM,277,HORIZONTAL_ALIGNMENT_RIGHT)
		effect_text(x,579,354,n,not elite,19)
	if slot<0:
		var note_y := 550 if (not Run.Catalog.has_elite(d)) else 706
		var notes := EffectText.effect_lines(L.module_text(n,"note"),352,17)
		for i in notes.size(): label(x,note_y+i*22,notes[i],17,DIM)
	if read_only or (preview>=0 and preview!=offer): return
	if slot>=0:
		if n in [28,Run.TRANSFER]:
			label(x,717,Msg.dock_select_use_then_choose_a_target,18,AQUA,352)
		elif not r.fitting and drag_from<0 and Rect2(x,789,168,50).has_point(pointer):
			var lines := EffectText.effect_lines("\n".join(Forecast.sale(r,slot)),352,17)
			for k in mini(5,lines.size()): label(x,687+k*21,lines[k],17,AQUA if not k else TEXT)
		else: _slot_status(x,slot,n,d)
	if drag_from>=0:
		mid(x,820,350,Msg.dock_drag_to_fit,20,AQUA)
	elif selected>=0 and not r.fitting:
		btn(x,789,168,50,L.msg("dock_sell")%r.sell_value(selected),"sell",YELLOW)
		if r.at(selected) in [28,Run.TRANSFER]:
			btn(x+182,789,170,50,Msg.dock_use,"use_token",AQUA)
		else: btn(x+182,789,170,50,Msg.dock_details,"info",AQUA)
	else:
		btn(x,789,352,50,Msg.dock_details,"info",AQUA)

# Keep the two full rules aligned. Only actionable orders, live counters
# and income appear below. The module dossier owns notes and examples.
func _slot_status(x: float,slot: int,n: int,d: Dictionary) -> void:
	var owner: int = r.owners.get(n,-1)
	if r.fitting and d.kind in [Msg.modules_trade,Msg.modules_stacks,Msg.modules_utility]:
		label(x,717,Msg.build_panel_faction_bonuses_remain,19,DIM)
	elif d.get("when","")=="obtain":
		label(x,717,CampaignText.trigger_status(r,n),19,TEXT,352)
	elif owner>=0 and owner!=slot:
		label(x,717,L.fmt(Msg.dock_active_copy,[berth(owner)]),19,AQUA,352)
	elif n in DIRECTED and drag_from<0:
		var state := Forecast.dispatch_status(r,n)
		var target := Forecast.target_name(r,n)
		var ready := r.can_assign(n) and (target!="" or not r.dispatch_targets(n).is_empty())
		var inset := 0
		if target and n in [73,82,152]:
			fleet_icon(r.config[n],x,674,34)
			inset = 43
		elif target and n==21:
			for item: int in r.keep:
				art.paint(self,offset,r.offers[item],Vector2(x+19+inset,692),38,r.offer_tags(item))
				inset += 46
		label(x+inset,700,state,19,AQUA if target else DIM,352-inset)
		if ready:
			var verb := Msg.dock_pick_target if not target else Msg.dock_change_target
			if n==59: verb = Msg.dock_pick_source
			btn(x,718,352,53,verb,"config %d"%n,AQUA,true)
	elif d.kind==Msg.modules_trade and owner==slot:
		var profit := int(r.income.get(d.name,0))
		if n==7: label(x,706,L.msg("dock_free_rolls_gained")%r.uses.get(n,0),19,TEXT,352)
		elif n!=50: label(x,706,L.msg("dock_credits")%profit,19,TEXT,352)
		label(x,706 if n==50 else 743,Forecast.economy(r,n),18,AQUA,352)
	elif d.has("target") and owner==slot:
		label(x,702,CampaignText.trigger_status(r,n),19,TEXT,352)
		var targets := L.msg("dock_target_2")+receivers(n)
		if n==118: targets = Forecast.yard(Forecast.departure(r))
		var lines := EffectText.effect_lines(targets,352,17)
		if lines.size()<=2:
			for i in lines.size(): label(x,735+22*i,lines[i],17,AQUA)
		else:
			label(x,735,Msg.dock_target_3,17,AQUA)
			var badges := r.stack_targets(n)
			for i in badges.size(): icon(badges[i],x+86+(i%8)*32,714+31*(i>>3),27,AQUA)

# The trigger and the outcome use the same words in every view.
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
	return modal!="" or r.pending.size()>0

func option(text: String, key: String, n := 0) -> void:
	options.append([text,key,n])

func select_transfer(j: int) -> void:
	var targets := r.transfer_targets(j)
	if targets.is_empty():
		r.note = Msg.dock_no_fitted_module_can_take_this
		return
	current = Run.TRANSFER
	options.clear()
	var t: int = r.slots[j].badge
	modal = L.fmt(Msg.dock_add_pick_a_fitted_module,[P.NAMES[t]])
	for i: int in targets:
		var id := r.at(i)
		var text := berth(i)+"    "+L.t(D[id].name)
		if r.slots[i].elite: text += "    ·    "+L.msg("build_panel_elite")
		if not r.owns_slot(i): text += L.msg("dock_dupe")
		option(text,"transfer %d"%i,id)

func select_recast(j: int) -> void:
	var targets := r.recast_targets()
	if targets.is_empty():
		r.note = Msg.dock_no_standard_module_to_copy
		return
	current = 28
	options.clear()
	modal = L.msg("dock_recast_order_choose_a_standard_module")
	for i: int in targets:
		var id := r.at(i)
		option(berth(i)+"    "+L.t(D[id].name),"recast %d"%i,id)

const DIRECTED := Run.DIRECTED

# Only a live action gets a hit target. Show the same conditions that
# previously filtered unavailable protocols out of this panel altogether.
func unavailable(n: int) -> String:
	if n in r.blocked: return Msg.dock_out_of_pool
	if not r.has(n): return Msg.dock_fit_first if r.normals(n).size() else Msg.dock_not_owned
	if not r.can_assign(n): return Msg.dock_used_up_here
	return ""

func protocols() -> void:
	var available := DIRECTED.duplicate()
	available.sort_custom(func(a: int,b: int) -> bool:
		var left := 0 if r.has(a) else (2 if a in r.blocked else 1)
		var right := 0 if r.has(b) else (2 if b in r.blocked else 1)
		return left<right if left!=right else a<b)
	for i in available.size():
		var n: int = available[i]
		var data: Dictionary = D[n]
		var reason := unavailable(n)
		var assigned := Forecast.target_name(r,n)
		if not reason and not assigned and r.dispatch_targets(n).is_empty():
			reason = Forecast.dispatch_status(r,n)
		var ready := reason.is_empty()
		var b := Rect2(297,213+i*741.0/available.size(),1322,741.0/available.size()-6)
		var hot := ready and zone(b,"config %d"%n)
		var tone := art.fleet(data.tags,art.NEUTRAL)
		var ink := AQUA if ready else DIM
		Chart.row(self,b,AQUA,ready,hot)
		var c := b.get_center()
		var center := Vector2(369,c.y)
		var side := minf(67,b.size.y-12)
		if ready: Plate.dial(self,center,side*0.53,tone)
		art.paint(self,offset,n,center,side,data.tags)
		if not ready: draw_rect(Rect2(center-Vector2.ONE*side/2,Vector2.ONE*side),Color(BG,0.46))
		label(439,c.y-4,data.name,24,TEXT if ready else DIM,194)
		var tier := Msg.build_panel_elite if r.quality(n)==2 else L.msg("build_panel_tier")%L.ROMAN[data.tier]
		label(439,c.y+24,tier,18,YELLOW if r.quality(n)==2 else DIM)
		var lines := EffectText.effect_lines(L.effect(n,r.quality(n)==2),710,20)
		for j in lines.size():
			label(650,c.y+7+(j-(lines.size()-1)*0.5)*(22 if lines.size()>2 else 27),lines[j],20,TEXT if ready else DIM)
		if ready:
			var button := Rect2(1390,c.y-28,198,56)
			Chart.control(self,button,ink,not assigned.is_empty(),hot)
			mid(1395,c.y+8,188,assigned if assigned else (Msg.dock_pick_source if n==59 else Msg.dock_target_4),19,ink)
		else:
			var status := EffectText.effect_lines(reason,206,18)
			for k in status.size(): mid(1386,c.y+6+(k-(status.size()-1)*0.5)*25,206,status[k],18,ink)

func no_target() -> void:
	var line := ""
	if current in DIRECTED and modal==D[current].name:
		var card: Dictionary = D[current]
		var center := Vector2(960,410)
		Plate.dial(self,center,115,art.fleet(card.tags,art.NEUTRAL))
		art.paint(self,offset,current,center,163,card.tags)
		line = Forecast.dispatch_status(r,current)
	mid(295,669,1320,line if line else Msg.strategy_orders_no_valid_target,30,TEXT)

func configure(n: int) -> void:
	current = n
	options.clear()
	modal = D[absi(n)].name
	var targets := r.dispatch_targets(n)
	var assigned: int = r.config.get(n,-1)
	# Keep a resting target in the picker so it can still be changed.
	if r.can_assign(n) and assigned>=0 and assigned not in targets:
		if (n in [73,82,152] and assigned<P.NAMES.size()): targets.push_front(assigned)
	if n==137: option(L.msg("faction_stats_volley"),"set -1",137)
	for j: int in targets:
		match n:
			18: option(L.t(Msg.faction_stats_carapace if j==0 else Msg.dock_former_partner),"set %d"%j,n)
			137:
				var id := r.at(j)
				option(berth(j)+"    "+L.t(D[id].name),"set %d"%j,id)
			21:
				var id := r.offers[j]
				option("%02d    %s"%[j+1,L.t(D[id].name)],"keep "+str(j),id)
			59:
				var id := r.at(j)
				var key := "trade "
				option(berth(j)+"    "+L.t(D[id].name),key+str(j),id)
			73: option(L.t(P.NAMES[j])+"    ·    "+L.msg("build_panel_stacks")%r.p.layers[j],"set %d"%j)
			82,152: option(L.t(P.NAMES[j]),"set %d"%j)

func picked(key: String) -> bool:
	var j := key.get_slice(" ",1).to_int()
	if key.begins_with("keep "): return j in r.keep
	return key.begins_with("set ") and j==r.config.get(current,0 if current==18 else -1)

const CHOICE_BADGE_Y := 465
const CHOICE_BADGE_SIZE := 34
var hover_lift := PackedFloat32Array()
var sparkle := 0.0
var draft_age := 0.0

func choice_hit(j: int,columns: int) -> Rect2:
	var w := minf(548,1590.0/columns)
	return Rect2(960+(j-columns*0.5)*w+9,137,w-18,722)

func _process(dt: float) -> void:
	if not visible or not r or not lights.is_processing(): return
	if r.pending.is_empty():
		if drafting and draft_age<1.1 and not modal_open():
			draft_age += dt
			queue_redraw()
		return
	var count: int = r.pending[0].choices.size()
	hover_lift.resize(count)
	sparkle += dt
	var repaint := sparkle<1.02
	for j in count:
		var hot := keyboard_choice==j if keyboard_choice>=0 else choice_hit(j,count).has_point(pointer)
		var h := move_toward(hover_lift[j],1.0 if hot else 0.0,dt*7)
		repaint = repaint or hot or h!=hover_lift[j]
		hover_lift[j] = h
	if repaint: queue_redraw()

static func choice_inset(columns: int) -> float:
	return 33.0 if columns<=3 else 16.0

func choice_baseline(sz: int) -> float:
	return CHOICE_BADGE_Y+CHOICE_BADGE_SIZE+32+FONT.get_ascent(sz)

func choice_size(columns: int,n: int) -> int:
	var width := choice_hit(0,columns).size.x-2*choice_inset(columns)
	var sz := 25 if columns<=3 else 20
	while sz>16:
		var rows := EffectText.effect_lines(L.effect(n),width,sz).size()
		var end := choice_baseline(sz)+(rows-1)*(sz+8)+FONT.get_descent(sz)
		if end<=684.0: break
		sz -= 1
	return sz

# Announce existing synergies, never a projected activation. A new copy may
# land in cargo, replace a duplicate or merge, each with different results.
func reward_badges(n: int,x: float,y: float,w: float) -> void:
	if n==Run.TRANSFER:
		mid(x+8,y+22,w-16,Msg.dock_random_faction_when_stocked,19,YELLOW)
		return
	var tags := r.available_tags(n)
	if tags.is_empty(): return
	var size_px := 19 if w>350 else 17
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

func discovery(j: int) -> void:
	var hit := choice_hit(j,options.size())
	var x := hit.position.x
	var w := hit.size.x
	var mid_x := hit.get_center().x
	var task: int = r.pending[0].type
	var n: int = options[j][2]
	var d: Dictionary = D[n]
	var wide := options.size()<=3
	var over := zone(hit,options[j][1])
	var hot := keyboard_choice==j if keyboard_choice>=0 else over
	var age := maxf(0,sparkle-j*0.057) if lights.is_processing() else 1.0
	var lift := smoothstep(0.0,1.0,hover_lift[j]) if j<hover_lift.size() else float(hot)
	var center := Vector2(mid_x,273-lift*14+21*(1.0-smoothstep(0,0.35,age)))
	var ink := YELLOW if hot else DIM
	var inset := choice_inset(options.size())
	var width := w-2*inset
	if j>0:
		draw_line(Vector2(x-9,459),Vector2(x-9,748),LINE,1.5)
	award.projector(hit,center,hot,false,age,lift)
	art.paint(self,offset,n,center,minf(227,w*0.63),r.available_tags(n))
	label(x+inset,190,"%02d"%(j+1),34 if wide else 29,ink)
	Inlay.Marks.rank(self,d.tier,Vector2(hit.end.x-inset-22,178),32 if wide else 24)
	if d.cargo and Run.Catalog.has_elite(d): Inlay.cargo_mark(self,Vector2(x+inset+14,214))
	mid(x+8,456,w-16,d.name,36 if wide else 28,YELLOW if hot else TEXT)
	reward_badges(n,x,CHOICE_BADGE_Y,w)
	draw_line(Vector2(x+inset,519),Vector2(hit.end.x-inset,519),LINE,1.5)
	if hot: draw_line(Vector2(mid_x-42,519),Vector2(mid_x+42,519),YELLOW,3)
	var sz := choice_size(options.size(),n)
	# A single baseline across the bay makes different lengths comparable.
	effect_text(x+inset,choice_baseline(sz),width,n,false,sz)
	var use := EffectText.usage(d)
	var limits := EffectText.limits(d)
	if use.is_empty():
		label(x+inset,711,limits,20,DIM,width)
	else:
		label(x+inset,711,use,20,DIM,width)
		if wide: label(x+inset,711,limits,20,DIM,width,HORIZONTAL_ALIGNMENT_RIGHT)
		else: label(x+inset,746,limits,18,DIM,width)
	if read_only: return
	var action := Msg.dock_take if task==0 else Msg.dock_trade
	if task in [4,9]:
		action = L.t(Msg.dock_stock if task==4 else Msg.dock_order)+L.msg("dock_est_credits")%r.quoted(n,int(task==4))
	award.selector(hit,hot,false)
	if hot:
		var span := minf(w*0.84,408)-100
		var fs := L.fitted(FONT,L.t(action),span,25)
		mid(mid_x-span/2,815,span,action,fs,BG)
	elif task in [4,9]: mid(x+5,848,w-10,action,19,DIM)
	else:
		var idle := minf(w*0.48,170)
		draw_rect(Rect2(mid_x-idle*0.5,782,idle,48),Color("0a1117"))
		mid(mid_x-idle*0.5,814,idle,action,22,DIM)

func discovery_header(title: String,task: int) -> void:
	var ink := YELLOW if task==0 else AQUA
	award.c = self
	award.stage(Rect2(-offset,size),ink,sparkle if lights.is_processing() else 1.0)
	var heading := L.t(title).split("  /  ")
	label(227,71,heading[0],46,TEXT,473)
	if heading.size()>1: label(711,66,heading[1],24,AQUA,605)
	elif task==0:
		var left: int = r.pending.front().left
		label(645,66,L.msg("dock_picks_remaining")%left,24,YELLOW,575)
	if task==59: btn(1550,26,213,54,Msg.relay_console_back,"reselect",DIM)
	if task==0 and promotion_slot>=0 and r.slots[promotion_slot].get("elite",false):
		var promoted := L.fmt(Msg.dock_promoted_to_elite,[D[r.at(promotion_slot)].name,berth(promotion_slot)])
		label(953,959,promoted,22,YELLOW,812,HORIZONTAL_ALIGNMENT_RIGHT)

func popup() -> void:
	zones.clear()
	var choices := r.pending.size()>0
	if not choices: draw_rect(Rect2(-offset,size),Color(BG,0.94))
	var title := modal
	if choices:
		var task: Dictionary = r.pending[0]
		title = {0:Msg.port_view_discovery,4:Msg.dock_star_chart_pick_the_next_offer,9:L.msg("dock_next_reroll_pick_more")%task.left,59:Msg.dock_cargo_trade}[task.type]
		options.clear()
		for i: int in task.choices.size():
			var n: int = task.choices[i]
			option(D[n].name,"choice %d"%i,n)
		discovery_header(title,task.type)
	else:
		if modal==Msg.dock_battle_report and flow.last_report:
			var data: StackTable.Stacks = flow.last_report
			var lines := maxi(data.modules.size(),data.factions.size())
			var height := clampf(138.0+lines*60,325,667)
			var y := 540-(height+179)*0.5
			Chart.console(self,Rect2(238,y,1444,height+179),103)
			label(295,y+73,title,34,AQUA,310)
			label(670,y+72,L.msg("port_view_wave")%data.wave,26,DIM,720,HORIZONTAL_ALIGNMENT_RIGHT)
			btn(1450,y+27,163,54,Msg.ban_panel_close,"close")
			StackTable.paint(self,Rect2(281,y+141,1358,height),data)
			return
		Chart.console(self,Rect2(238,99,1444,882),103)
		label(295,174,title,34,AQUA)
		btn(1450,130,163,54,Msg.relay_console_back if focus>=0 else Msg.ban_panel_close,"close")
	if modal==Msg.dock_strategy:
		orders.draw(self)
		return
	if modal==Msg.dock_orders:
		protocols()
		return
	if modal==Msg.dock_ledger:
		ledger()
		return
	if modal==Msg.port_view_module_file:
		var d: Dictionary = D[current]
		var shown: Array = archive_tags if archive_tags.size() else d.tags
		Plate.dial(self,Vector2(416,370),111,tint(current,shown))
		art.paint(self,offset,current,Vector2(416,370),171,shown)
		mid(270,555,292,d.name,38)
		strip(current,270,588,292,49,shown)
		label(601,253,EffectText.limits(d) if (not Run.Catalog.has_elite(d)) else L.msg("dock_standard")+EffectText.limits(d),23,DIM)
		effect_text(601,300,970,current,false,23)
		if Run.Catalog.has_elite(d):
			label(601,453,Msg.build_panel_elite,23,YELLOW)
			if d.has("elite_cd") or d.has("elite_cap"): label(700,453,EffectText.limits(d,-1,true),23,DIM)
			effect_text(601,500,970,current,true,23)
		elif current==Run.TRANSFER and shown.size():
			label(601,453,L.t(Msg.dock_possible if focus>=0 else Msg.dock_added)+L.t(P.NAMES[shown[0]]),23,YELLOW)
		var names := EffectText.terms(d)
		if names.size():
			btn(309,685,216,52,Msg.dock_notes if show_terms else Msg.dock_glossary,"terms",AQUA,show_terms)
		if show_terms:
			for i in names.size():
				label(601,696+i*33,names[i],21,AQUA,129)
				label(735,696+i*33,EffectText.TERMS[names[i]],21,TEXT,830)
		else:
			label(601,642,Msg.dock_notes,22,AQUA)
			draw_line(Vector2(679,634),Vector2(1574,634),LINE,1.4)
			var notes := EffectText.effect_lines(EffectText.rule_text(current),970,21)
			for i in notes.size(): label(601,686+i*31,notes[i],21,TEXT)
			var status := Forecast.mode(r,current)
			if current==72 and not r.has(72): status = Forecast.spark_preview(r,false)
			if status and not r.fitting:
				label(601,699+notes.size()*31,status,20,DIM,970)
		para(300,871,1270,L.module_text(current,"story"),23,AQUA)
		return
	if options.is_empty():
		no_target()
		return
	if choices:
		for j in options.size(): discovery(j)
		if r.pending[0].type in [4,9]:
			label(1040,959,L.msg("dock_balance")%r.p.funds,23,YELLOW,726,HORIZONTAL_ALIGNMENT_RIGHT)
		if r.pending[0].type==59:
			var idx: int = r.pending[0].slot
			var spent := L.msg("dock_remove")+L.t(D[r.at(idx)].name)
			var badges := Forecast.lost_badges(r,idx)
			label(933,959,spent+("    ·    "+badges if badges else ""),21,YELLOW,833,HORIZONTAL_ALIGNMENT_RIGHT)
		return
	var active := 0
	for j in options.size():
		if picked(options[j][1]):
			active = j
			break
	for j in options.size():
		var assigned := picked(options[j][1])
		if options.size()<=3 or (options.size()==4 and options[j][1].get_slice(" ",0) in ["keep","set"]):
			var entry: Array = options[j]
			var id: int = entry[2]
			var part: int = entry[1].get_slice(" ",1).to_int()
			var width := minf(598,1315.0/options.size())
			var tile := Rect2(960+(j-0.5*options.size())*width+12,249,width-24,389)
			var hue := tint(id) if id else Color(EffectText.ACCENT[part])
			var over := zone(tile,entry[1])
			if over: active = j
			Chart.row(self,tile,YELLOW if assigned else AQUA,assigned,over)
			var center := tile.get_center()-Vector2(0,41)
			Plate.dial(self,center,86 if options.size()==4 else 111,hue)
			if id: art.paint(self,offset,id,center,164,r.offer_tags(part) if id==Run.TRANSFER else r.available_tags(id))
			else: icon(part,center.x-65,center.y-65,130,hue)
			mid(tile.position.x+9,562,tile.size.x-18,entry[0],22 if options.size()==4 else 24,TEXT)
			var action := (Msg.dock_clear if over else Msg.strategy_orders_selected) if assigned else Msg.dock_pick_target
			if assigned and ((current==137 and part==-1) or (current==18 and part==0)): action = Msg.dock_default
			if entry[1].begins_with("trade"): action = Msg.dock_view_options
			if entry[1].begins_with("direct"): action = Msg.dock_reroll_now
			if over or assigned: mid(tile.position.x,606,tile.size.x,action,20,YELLOW if assigned else hue)
			continue
		var entry: Array = options[j]
		var id: int = entry[2]
		var part: int = entry[1].get_slice(" ",1).to_int()
		var rows := ceili(options.size()/2.0)
		var step := 445.0/rows
		var tile := Rect2(300+666*(j%2),225+(j>>1)*step,624,step-15)
		var over := zone(tile,entry[1])
		if over: active = j
		var shown: Array = r.offer_tags(part) if id==Run.TRANSFER else (D[id].tags if id else [])
		var hue := tint(id,shown) if id else Color(EffectText.ACCENT[part])
		var rim := YELLOW if assigned else (AQUA if over else hue)
		Chart.row(self,tile,rim,assigned,over)
		var side := minf(112,tile.size.y-15)
		var cy := tile.get_center().y
		var center := Vector2(tile.position.x+side+9,cy)
		if side>72: Plate.dial(self,center,side*0.52,hue)
		if id: art.paint(self,offset,id,center,side,shown)
		else: icon(part,center.x-side*0.39,cy-side*0.39,side*0.78,hue)
		var x := center.x+side*0.94+14
		var end := tile.end.x
		var tag := L.msg("dock_clear") if assigned and over else ""
		label(x,cy+8,entry[0],24 if side>72 else 21,TEXT,end-x-(116 if tag else 50))
		if assigned:
			if tag: label(end-130,cy+7,tag,17,YELLOW,111,HORIZONTAL_ALIGNMENT_RIGHT)
			else: Plate.seal(self,Vector2(end-36,cy),Msg.modules_utility,YELLOW)
		elif over:
			stroke_at(Vector2(end-37,cy),[-4,-8,4,0,-4,8],AQUA)

	var parts: PackedStringArray = options[active][1].split(" ")
	if parts[0] in ["transfer","recast","trade","set","keep"]:
		var lines := Forecast.option(r,current,parts[0],parts[1].to_int(),selected if parts[0]=="transfer" else offer)
		var frame := Rect2(300,696,1290,234)
		draw_rect(frame,BG)
		draw_line(frame.position,frame.position+Vector2(frame.size.x,0),LINE,2)
		var n: int = options[active][2] if options[active][2] else current
		var at := Vector2(433,812)
		var target := parts[1].to_int()
		var faction := parts[0]=="set" and current in [73,82,152]
		var hue := Color(EffectText.ACCENT[target]) if faction else tint(n)
		Plate.dial(self,at,73,hue)
		if faction: icon(target,at.x-46,at.y-46,92,hue)
		else: art.paint(self,offset,n,at,104,r.offer_tags(target) if n==Run.TRANSFER else r.available_tags(n))
		if parts[0]!="transfer" or EffectText.text_width(lines[1],26)<508:
			label(590,824,lines[0],31,TEXT,372)
			if not lines[1] and not lines[2]: return
			draw_line(Vector2(987,754),Vector2(987,872),Color(hue,0.53),1.5)
			label(1035,806 if lines[2] else 822,lines[1],26,hue,524)
			if lines[2]: label(1035,856,lines[2],22,YELLOW,524)
			return
		for k in 3:
			var sz := 28 if k==0 else 22
			var rows := EffectText.effect_lines(lines[k],973,sz)
			for idx in rows.size():
				label(553,758+63*k+idx*28,rows[idx],sz,[AQUA,TEXT,YELLOW][k])

func _draw() -> void:
	if not visible or not r: return
	offset = (size-Vector2(1920,1080))/2
	draw_set_transform(offset)
	hangar.c = self
	if not drafting and r.pending.is_empty(): hangar.bridge(Rect2(-offset,size))
	drag_badge.visible = drag_from>=0 and not modal_open() and not drafting
	if drag_badge.visible: drag_badge.queue_redraw()
	radar.position = offset
	radar.hide()
	lights.position = offset
	lights.visible = lights.is_processing() and not drafting and not modal_open()
	lights.elite.clear()
	lights.market.reset(r.frozen)
	if arrival.visible and (drafting or not r.pending.is_empty()): arrival.finish()
	if not r.pending.is_empty():
		ship.hide()
		popup()
		return
	zones.clear()
	hover_lift.clear()
	sparkle = 0
	if drafting:
		award.c = self
		var age := draft_age if lights.is_processing() else 1.1
		award.stage(Rect2(-offset,size),YELLOW,age,true)
		if r.voyage and not r.voyage.boss_key.is_empty():
			insignia.c = self
			insignia.cartouche(r.voyage.boss_key,Vector2(116,51),39,YELLOW,0.74*smoothstep(0,0.68,age))
			insignia.flush()
		if r.endless: challenges()
		else: ordeals()
		if modal==Msg.build_panel_exit_run: exit_popup()
		elif modal_open(): popup()
		return
	label(83,61,Msg.dock_final_refit if r.fitting else Msg.port_view_port,29 if r.fitting else 33)
	if r.bans.size(): btn(211,19,120,54,Msg.factions_this_run,"bans",DIM)
	orders.header(self)
	if r.fitting:
		label(365,57,Msg.dock_wave_cleared,28,AQUA)
	else:
		if not r.endless: hangar.route(r.wave,Run.Voyage.BOSS)
		label(365,46 if not r.endless else 57,L.fmt(Msg.dock_wave,[r.wave,CampaignText.title(r.voyage)]),27,TEXT,406)
		if not r.strategy or not r.cooperative:
			var left := 1015 if r.strategy else 790
			if not r.strategy or r.burden.history.is_empty(): label(left,57,L.msg("dock_groups")%r.voyage.battle_groups().size(),20,DIM,115)
			if r.burden.history.size(): label(1015,57,L.msg("dock_ordeals_2")%r.burden.history.size(),20,Color("ff9d89"),118)
		btn(1484,19,218,54,Msg.dock_orders,"dispatch",AQUA)
	if r.cooperative:
		var left: int = ceili(flow.coop.party.room.remaining()/1000.0)
		label(1008,57,CampaignText.reserve(r),22,AQUA,215,HORIZONTAL_ALIGNMENT_RIGHT)
		label(1220,61,"%02d:%02d"%[left/60,left%60],35,Color("ff9d89") if left<=10 else YELLOW,232,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		label(1120,57,Run.Voyage.LEVELS[r.difficulty],21,DIM,145,HORIZONTAL_ALIGNMENT_RIGHT)
		label(1266,58,L.msg("dock_pts")%r.ledger.score,23,AQUA,185,HORIZONTAL_ALIGNMENT_RIGHT)
	btn(1716,19,174,54,Msg.relay_console_leave_room if r.cooperative else Msg.pilot_flow_return,"exit",DIM)
	var preview := preview_offer()
	faction_rows(preview)
	if r.fitting: staging()
	else: shelf()
	fittings(preview)
	inspector(preview)
	departure()
	var expiring := r.expiring_rewards()
	if expiring:
		mid(1484,1018,406,L.msg("squad_art_launching_forfeits_rewards")%expiring,20,Color("ff8272"))
	elif not r.waiting.is_empty():
		mid(1484,1018,406,L.msg("dock_pending_tokens_carry_over"),19,AQUA)
	elif not r.fitting and key_at(pointer)=="launch":
		var loss := int(Forecast.departure(r).events.balance)
		var summary := CampaignText.reserve(r)
		if loss>0: summary += L.msg("dock_lose_at_launch")%loss
		mid(1484,1018,406,summary,19,DIM)
	elif r.cooperative:
		var crew: Array = flow.coop.party.room.active()
		var ready_count := 0
		for member: int in crew:
			if flow.coop.state.pilots[member].ready: ready_count += 1
		mid(1484,1017,406,L.msg("dock_crew_ready")%[ready_count,crew.size()],20,AQUA)
	elif not r.fitting:
		if r.uses_defense() or Rect2(1484,987,406,55).has_point(pointer):
			mid(1484,1018,406,CampaignText.reserve(r),20,AQUA if r.uses_defense() else DIM)
		else:
			var life := Vector2(1643,1010)
			draw_circle(life,12,DIM,false,3,true)
			for i in 4:
				var v := Vector2.from_angle(PI/4+i*PI/2)
				draw_line(life+v*6,life+v*15,AQUA,5,true)
			for i in Run.RESCUES:
				draw_rect(Rect2(1677+i*31,1003,24,14),AQUA if i<r.rescues else LINE)
	if modal==Msg.dock_factions: faction_popup()
	elif modal==Msg.build_panel_exit_run: exit_popup()
	elif modal_open(): popup()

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
	draw_rect(Rect2(295,214,1326,527),Color("0e171d"))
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
	var top := 841-21*int(maxi(0,r.changes.size()-1)/6.0)
	label(322,841,Msg.dock_last_wave_gains,22,AQUA)
	if r.changes.is_empty(): label(519,841,Msg.dock_no_new_stacks,21,DIM)
	for i in r.changes.size():
		label(519+i%6*183,top+42*int(i/6.0),L.fmt("%s +%d",[P.NAMES[r.changes[i].x],r.changes[i].y]),20,TEXT,175)
	draw_line(Vector2(298,902),Vector2(1620,902),LINE,1.5)
	label(316,948,Msg.dock_bounties_are_spent_first_remaining_funds if r.cooperative else Msg.dock_ordeal_credits_are_spent_first_remaining,21,DIM)

func exit_popup() -> void:
	zones.clear()
	draw_rect(Rect2(-offset,size),Color(BG,0.81))
	var rect := Rect2(596,351,728,378)
	Chart.console(self,rect)
	var center := Vector2(690,454)
	draw_circle(center,46,Color(AQUA,0.07))
	draw_arc(center,43,-2.6,2.6,64,Color(AQUA,0.45),2,true)
	stroke_at(center,[17,-17,17,15,-20,15],AQUA,3)
	stroke_at(center,[-7,2,-20,15,-7,28],AQUA,3)
	label(769,436,Msg.squad_art_leave_room if r.cooperative else Msg.dock_return_to_title,37)
	label(769,481,CampaignText.title(r.voyage) if r.endless else L.fmt(Msg.dock_wave_2,[r.wave,CampaignText.title(r.voyage)]),22,AQUA)
	if r.cooperative: label(646,560,Msg.dock_you_cannot_rejoin_after_leaving,24,TEXT)
	draw_line(Vector2(646,596),Vector2(1274,596),LINE)
	btn(646,625,288,65,Msg.relay_console_leave_room if r.cooperative else Msg.pilot_flow_save_exit_to_title,"title",AQUA)
	btn(953,625,321,65,Msg.relay_console_back if drafting or r.fitting else Msg.dock_stay,"close",AQUA,true)

func faction_summary(t: int) -> Array[String]:
	return Effects.describe(r.p,t)

func faction_popup() -> void:
	zones.clear()
	zone(Rect2(-offset,size),"close")
	zone(Rect2(92,64,1736,952),"")
	draw_rect(Rect2(-offset,size),Color(BG,0.92))
	Atlas.draw(self,focus)

func key_at(pt: Vector2) -> String:
	for j in range(zones.size()-1,-1,-1):
		if zones[j][0].has_point(pt): return zones[j][1]
	return ""

func seal_market() -> void:
	# Discard half a click or drag. Only committed orders travel with the ship.
	arrival.finish()
	modal = ""
	options.clear()
	pressed = ""
	drag_from = -1
	armed_id = 0
	keyboard_choice = -1
	pointer = Vector2.INF
	selected = -1
	offer = -1
	focus = -1
	r.finish_orders()
	queue_redraw()

func _locked() -> bool:
	return read_only or (r and r.cooperative and flow and flow.dock==self and flow.coop.port_locked())

func handle(event: InputEvent) -> void:
	if _locked(): return
	if arrival.visible:
		arrival.handle(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if modal==Msg.dock_strategy and pressed=="":
			orders.key(self,event.keycode)
			return
		if event.keycode==KEY_ESCAPE and pressed=="" and not modal_open():
			flow.builds.open()
			return
		if not r.pending.is_empty() and pressed=="":
			var count: int = r.pending.front().choices.size()
			if count and event.keycode in [KEY_LEFT,KEY_RIGHT]:
				var step := 1 if event.keycode==KEY_RIGHT else -1
				if keyboard_choice<0:
					for j in count:
						if choice_hit(j,count).has_point(pointer): keyboard_choice = j
				if keyboard_choice<0: keyboard_choice = 0 if step==1 else count-1
				else: keyboard_choice = posmod(keyboard_choice+step,count)
				if flow: flow.lab.audio.notify("ui_detent")
				queue_redraw()
				return
			if event.keycode in [KEY_ENTER,KEY_KP_ENTER] and keyboard_choice>=0 and keyboard_choice<count:
				execute("choice %d"%keyboard_choice)
				return
		if modal==Msg.dock_factions and event.keycode in [KEY_LEFT,KEY_RIGHT]:
			var factions := faction_order(true)
			execute("tag %d"%factions[posmod(factions.find(focus)+(1 if event.keycode==KEY_RIGHT else -1),factions.size())])
			return
		if drafting and not modal_open():
			if event.keycode in [KEY_LEFT,KEY_RIGHT]:
				reward_index = posmod(active_station()+(1 if event.keycode==KEY_RIGHT else -1),3)
				pointer = Vector2.INF
				flow.lab.audio.notify("ui_detent")
				queue_redraw()
			elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]: execute("claim %d"%active_station())
			return
		if modal==Msg.build_panel_exit_run and event.keycode in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
			execute("close")
			return
		if event.keycode==KEY_ESCAPE and pressed!="":
			pressed = ""
			drag_from = -1
			queue_redraw()
			return
		if event.keycode==KEY_ESCAPE and not r.pending.is_empty() and r.pending.front().type==59: execute("reselect")
		elif event.keycode==KEY_ESCAPE and not r.pending.size(): execute("close")
		elif pressed=="" and not modal_open() and flow:
			if flow.lab.preferences.matches("roll",event): execute("roll")
			elif flow.lab.preferences.matches("freeze",event): execute("lock")
		return
	if event is InputEventMouse:
		keyboard_choice = -1
		pointer = event.position-offset
		queue_redraw()
	if event is InputEventMouseMotion and pressed.begins_with("slot ") and pointer.distance_to(origin)>6:
		var i := pressed.get_slice(" ",1).to_int()
		if r.at(i): drag_from = i
	if not event is InputEventMouseButton: return
	var key := key_at(pointer)
	if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and not modal_open():
		if pressed!="" or drag_from>=0: return
		armed_id = 0
		show_terms = false
		if key.begins_with("reward "):
			execute(key)
			return
		if key.begins_with("slot ") or key.begins_with("offer "):
			var i := key.get_slice(" ",1).to_int()
			current = r.at(i) if key.begins_with("slot ") else r.offers[i]
			archive_tags = r.tags(i) if key.begins_with("slot ") else r.offer_tags(i)
			if current:
				modal = Msg.port_view_module_file
				flow.lab.audio.notify("ui_page")
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	if event.pressed:
		origin = pointer
		pressed = key
		if key!="offer %d"%offer: armed_id = 0
		return
	if drag_from>=0:
		if key.begins_with("slot "):
			var dest := key.get_slice(" ",1).to_int()
			if dest!=drag_from:
				r.exchange(drag_from,dest)
				if dest<8 and r.at(dest):
					lights.pulse(slot_rect(dest),tint(r.at(dest),r.tags(dest)))
				elif drag_from<8 and r.at(drag_from):
					lights.pulse(slot_rect(drag_from),tint(r.at(drag_from),r.tags(drag_from)))
				checkpoint()
				flow.lab.audio.notify("fit" if dest<8 else "ui_clasp",1.0 if dest<8 else 0.81)
			selected = dest
			offer = -1
			focus = -1
	elif key!="" and key==pressed: execute(key)
	drag_from = -1
	pressed = ""

func checkpoint() -> void:
	if flow and flow.dock==self:
		if r.cooperative: flow.coop.publish_port()
		else: flow.session.dock_changed()

static func berth(i: int) -> String:
	return L.fmt("%s %d",[Run.PART[i>>1],i%2+1]) if i<8 else L.msg("dock_cargo_2")%(i-7)

func execute(key: String) -> void:
	if _locked(): return
	if key=="terms" and modal==Msg.port_view_module_file:
		show_terms = not show_terms
		flow.lab.audio.notify("ui_detent")
		queue_redraw()
		return
	show_terms = false
	# A purchased card or a discovery can itself form a triple. Show the
	# actual winning slot after any chained discovery dialogs have closed.
	keyboard_choice = -1
	var before := r.triples
	var previous: Array = flow.assistant.port_state(r) if flow and flow.dock==self else []
	var slots := r.slots.duplicate()
	var discovery: bool = key.begins_with("choice ") and not r.pending.is_empty() and r.pending[0].type==0
	_action(key)
	if not previous.is_empty(): flow.assistant.port_change(r,previous)
	if not r.pending.is_empty() and key.get_slice(" ",0) =="choice":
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
	if visible and flow:
		match key.get_slice(" ",0):
			"ledger","receipt","dispatch","bans","info","model","config","tag","reward","trade":
				flow.lab.audio.notify("ui_page")
			"close","reselect": flow.lab.audio.notify("ui_page",0.86)
			"slot","all": flow.lab.audio.notify("ui_detent",1.0 if selected>=0 else 0.84)
			"keep","set": flow.lab.audio.notify("ui_clasp")
			"lock": flow.lab.audio.notify("freeze" if r.frozen else "thaw")
	if visible and key.get_slice(" ",0) in ["offer","direct","claim","set","keep","transfer","choice","trade","reselect","recast","lock","roll","up","sell","order_apply","order_clear"]:
		checkpoint()

func _action(key: String) -> void:
	var a := key.split(" ")
	var j := a[1].to_int() if a.size()>1 else -1
	if drafting and a[0] not in ["exit","close","title","reward","claim","take","choice"]: return
	if r.fitting and a[0] not in ["strategy","exit","close","title","info","model","slot","tag","all","launch","bans"]: return
	if r.endless and a[0] not in ["exit","close","title","claim","reward"]: return
	queue_redraw()
	if a[0]=="strategy" or a[0].begins_with("order_"):
		armed_id = 0
		focus = -1
		orders.action(self,a[0],j)
		return
	if a[0]=="close" and modal==Msg.port_view_module_file and focus>=0:
		modal = Msg.dock_factions
		return
	modal = ""
	if a[0]!="offer": armed_id = 0
	match a[0]:
		"reward":
			if r.endless:
				if j>=0 and j<3: reward_index = j
				return
			if not drafting or j<0 or j>=r.burden.choices.size(): return
			reward_index = j
			current = r.burden.choices[j].id
			archive_tags = draft_tags(r.burden.choices[j])
			modal = Msg.port_view_module_file
		"claim":
			if r.endless:
				if drafting and r.next_challenge(j):
					flow.lab.audio.notify("upgrade")
					hide()
					flow.launch(r.voyage)
			elif drafting: begin_claim(j)
			return
		"exit":
			modal = Msg.build_panel_exit_run
		"bans":
			if not r.cooperative: flow.dissolve(0.14)
			flow.bans.open(r)
		"title":
			if r.cooperative: flow.coop.leave()
			else: flow.title()
			return
		"ledger": modal = Msg.dock_ledger
		"receipt": modal = Msg.dock_battle_report
		"dispatch": modal = Msg.dock_orders
		"config": configure(j)
		"model":
			if focus<0: return
			current = j
			archive_tags = [focus] if j==Run.TRANSFER else r.available_tags(j)
			modal = Msg.port_view_module_file
		"info":
			current = r.at(selected) if selected>=0 else r.offers[offer]
			archive_tags = r.tags(selected) if selected>=0 else r.offer_tags(offer)
			modal = Msg.port_view_module_file
		"set":
			r.dispatch(current,j)
			if r.config.has(current):
				lights.deliver(slot_rect(r.owners[current]))
		"keep":
			r.toggle_mark(j)
			if r.keep.size()<r.quality(21): configure(current)
			else:
				for k: int in r.keep: lights.send(slot_rect(r.owners[21]).get_center(),offer_center(k,r.offers.size()))
		"trade":
			r.trade(j)
			if r.pending.is_empty(): lights.deliver(slot_rect(j))
		"reselect":
			if r.back_from_trade(): configure(59)
		"use_token":
			if r.at(selected)==Run.TRANSFER: select_transfer(selected)
			elif r.at(selected)==28: select_recast(selected)
		"direct":
			if r.direct_buy(offer,j):
				offer = -1
				flow.lab.audio.notify("buy")
		"transfer":
			if r.transfer(selected,j):
				r.note = L.fmt(Msg.dock_gained,[D[r.at(j)].name,P.NAMES[r.slots[j].added.back()]])
				lights.deliver(slot_rect(j))
				flow.lab.audio.notify("upgrade")
				selected = j
				offer = -1
		"recast":
			if r.recast(selected,j):
				selected = -1
				flow.lab.audio.notify("buy")
				lights.deliver(slot_rect(j))
			offer = -1
		"choice":
			var task: Dictionary = r.pending.front()
			var dest: int = task.get("slot",-1)
			r.choose(j)
			keyboard_choice = -1
			if task.type!=0: flow.lab.audio.notify("ui_clasp",1.18)
			if task.type==59 and dest>=0: lights.deliver(slot_rect(dest))
			if task.type==4 and dest>=0:
				lights.stock(offer_rect(dest,r.offers.size()))
			if drafting:
				finish_draft()
				return
		"all": show_all = not show_all
		"tag":
			focus = j
			modal = Msg.dock_factions
		"close":
			focus = -1
		"offer":
			selected = -1
			if j==offer and armed_id!=0 and armed_id==r.offers[j]:
				if armed_id==82:
					current = 82
					options.clear()
					for t: int in r.direct_choices(): option(L.t(P.NAMES[t]),"direct %d"%t)
					if options.size(): modal = L.msg("dock_relic_hunt_choose_a_faction_to")
					else: r.note = Msg.dock_activate_a_faction_first
				else:
					r.buy(j)
					if r.offers[j]!=armed_id:
						flow.lab.audio.notify("buy")
						if armed_id in DIRECTED: selected = r.owners.get(armed_id,-1)
					offer = -1
				armed_id = 0
			else:
				flow.lab.audio.notify("cursor")
				offer = j
				armed_id = r.offers[j]
			focus = -1
		"slot":
			focus = -1
			offer = -1
			selected = -1 if selected==j else j
		"lock": r.frozen = not r.frozen
		"roll":
			offer = -1
			var prior := r.rolls
			var coupons := int(r.uses.get(7,0))
			var awarded := int(r.gains.get(73,0))
			var stamps := {}
			for n: int in [21,82]:
				if r.eligible_economy(n): stamps[n] = slot_rect(r.owners[n]).get_center()
			r.refresh()
			if not r.at(selected): selected = -1
			if r.rolls>prior:
				# These cards have just arrived. Never shatter the old ice over them.
				lights.market.reset(false)
				lights.market.elapsed = 1.0
				flow.lab.audio.notify("ui_ratchet")
				for k in r.offers.size():
					var source: int = r.receipts.get(k,0)
					if stamps.has(source): lights.send(stamps[source],offer_center(k,r.offers.size()),YELLOW)
					if source==21 or not r.offers[k]: continue
					lights.stock(offer_rect(k,r.offers.size()))
				if r.uses.get(7,0)>coupons: lights.send(Vector2(910,654),Vector2(1417,654),AQUA)
				if int(r.gains.get(73,0))>awarded:
					var t: int = r.config[73]
					var rows := faction_order()
					var step := minf(89,792.0/rows.size())
					var emblem := Vector2(89,176+(rows.find(t)+0.5)*step)
					lights.send(slot_rect(r.owners[73]).get_center(),emblem,Color(EffectText.ACCENT[t]))
		"up":
			var prior := r.tier
			r.upgrade()
			if r.tier>prior: flow.lab.audio.notify("upgrade")
		"sell":
			if selected>=0 and r.at(selected):
				flow.lab.audio.notify("ui_refund")
				var from := slot_rect(selected).get_center()
				lights.send(from,MONEY)
				var extras := r.sale_sources(selected)
				for n: int in extras: lights.send(slot_rect(r.owners[n]).get_center(),MONEY,AQUA,0.1)
				if r.at(selected)!=70 and D[r.at(selected)].tier>=3 and r.stack_target(70)>=0 and r.eligible_economy(70):
					lights.send(from,slot_rect(r.partner(70)).get_center(),AQUA)
			r.sell(selected)
			selected = -1
		"launch":
			if r.pending.size(): return
			arrival.finish()
			if r.cooperative:
				flow.coop.toggle_ready()
				return
			if r.fitting:
				if not r.seal(): return
			else: r.leave()
			hide()
			flow.launch(r.voyage,true)
			return
	r.rebuild()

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
		hit.size.y = 770
		if hit.has_point(pointer): return j
	return reward_index

func claim_button(i: int,box_: Rect2,caption: String,hot: bool) -> void:
	var b := Rect2(box_.position.x,825,box_.size.x,78)
	zone(b,"claim %d"%i)
	award.selector(b,hot,i==reward_index,863.0)
	if hot:
		mid(b.get_center().x-151,872,302,caption,25,BG)
	else:
		draw_rect(Rect2(b.get_center().x-154,834,308,58),Color("15232c"))
		mid(b.get_center().x-144,872,288,caption,23,TEXT)

func ordeals() -> void:
	ship.hide()
	if r.burden.choices.is_empty(): return
	var warm := Color("ffa287")
	var rank: int = r.burden.TIER[r.wave]
	label(185,66,L.msg("dock_ordeal")%(1+r.burden.history.size()),35,TEXT,465)
	label(676,63,L.msg("dock_choose_a_tier_module_and_ordeal")%L.ROMAN[rank],21,DIM,865)
	btn(1562,25,207,55,Msg.pilot_flow_return,"exit",DIM)
	for i in 3:
		var rect := choice_hit(i,3)
		rect.size.y = 678
		var x := rect.position.x
		var w := rect.size.x
		var choice := r.burden.choices[i]
		var n: int = choice.id
		var d: Dictionary = D[n]
		var a := draft_tags(choice)
		var ink := tint(n,a)
		zone(rect,"reward %d"%i)
		var hot := i==active_station()
		var age := maxf(0,draft_age-i*0.065) if lights.is_processing() else 1.1
		var center := Vector2(rect.get_center().x,267+19*(1.0-smoothstep(0,0.32,age)))
		award.projector(rect,center,hot,false,age,float(hot))
		Inlay.Marks.rank(self,d.tier,Vector2(rect.end.x-55,176),32)
		if n==Run.TRANSFER: label(x+30,183,Msg.dock_badge,20,TEXT)
		elif not Run.Catalog.has_elite(d): label(x+30,183,EffectText.usage(d,true),20,YELLOW)
		elif d.cargo: Inlay.cargo_mark(self,Vector2(x+44,176))
		art.paint(self,offset,n,center,211,a)
		for k in a.size():
			var t: int = a[k]
			var mark := center+Vector2((-183 if k%2==0 else 145),-20+floori(k/2.0)*42)
			icon(t,mark.x,mark.y,40,Color(EffectText.ACCENT[t]))
			if r.p.active(t):
				var tick := mark+Vector2(38,37)
				draw_circle(tick,12,BG)
				Chart.check_mark(self,tick,AQUA)
		if i>0: draw_line(Vector2(x-9,442),Vector2(x-9,800),LINE,1.5)
		mid(x,454,w,d.name,34,YELLOW if hot else TEXT)
		var names := PackedStringArray()
		for tag: int in a: names.append(L.t(P.NAMES[tag]))
		var caption := L.list(names)
		if Rect2(x,459,w,57).has_point(pointer):
			caption = reward_affiliations(a,a.filter(func(t: int) -> bool: return r.p.active(t)))
		mid(x+17,493,w-34,caption,20,ink.lerp(TEXT,0.24))
		draw_line(Vector2(x+30,516),Vector2(x+w-30,516),LINE)
		effect_text(x+36,552,w-72,n,false,20)
		label(x+36,671,EffectText.limits(d),18,DIM)
		draw_rect(Rect2(x+11,696,w-22,56),Color(warm,0.087))
		mid(x+23,733,w-46,L.fmt("%s   %s     ·     %s",[r.burden.KINDS[choice.kind],["I","II","III"][choice.grade],CampaignText.ordeal(choice)]),21,warm)
		var bonus := Vector2(x+w/2-107,787)
		coin(bonus,YELLOW)
		label(bonus.x+24,796,"+%d"%(choice.grade+1),25,YELLOW)
		Chart.trophy(self,bonus+Vector2(120,0),YELLOW)
		label(bonus.x+148,796,"+%d%%"%r.burden.bonus(choice.grade),25,YELLOW)
		var select := Msg.dock_take_module
		if choice.id==Run.TRANSFER: select = Msg.dock_claim_certificate
		elif not r.can_receive(choice.id): select = Msg.dock_hold_until_launch
		claim_button(i,rect,select,hot)
		if r.triple_parts(n).size()>=2:
			for j in 3: Chart.flare(self,Vector2(center.x-32+j*32,829),9,YELLOW)
	label(184,978,L.msg("dock_ordeals_3")+CampaignText.summary(r.burden),21,warm,884)
	label(1124,978,L.fmt(Msg.dock_score_multiplier,[r.ledger.score,r.ledger.multiplier(r.burden.score_rate)]),22,AQUA,610,HORIZONTAL_ALIGNMENT_RIGHT)

func begin_claim(i: int) -> void:
	if i<0 or i>=r.burden.choices.size(): return
	reward_index = i
	if r.burden.accept(r,i):
		flow.lab.audio.notify("upgrade")
		options.clear()
		finish_draft()

func finish_draft() -> void:
	if not drafting or r.burden.choices.size() or r.pending.size(): return
	drafting = false
	flow.rest()

func staging() -> void:
	var warm := Color("ffa28b")
	draw_rect(Rect2(365,627,1092,370),PANEL)
	label(405,689,Msg.dock_endless_2,37,AQUA)
	label(405,743,Msg.dock_last_chance_to_refit,26,TEXT)
	label(405,785,Msg.dock_loadout_locks_at_launch,22,DIM)
	label(405,825,Msg.dock_choose_a_burden_after_each_boss,22,DIM)
	draw_line(Vector2(405,863),Vector2(1416,863),LINE)
	var armor := minf(r.p.armor,r.transition.armor)
	var shield := minf(r.p.shield,r.transition.shield)
	label(405,911,L.msg("dock_carry_over_armor_shields_fuel")%[armor,shield,minf(r.p.fuel,r.transition.fuel)],22,YELLOW)
	label(405,954,L.msg("dock_ordeals_3")+CampaignText.summary(r.burden),20,warm)

func challenges() -> void:
	ship.hide()
	var warm := Color("ffa186")
	label(185,66,Msg.dock_endless_ordeal_boss_down,35,TEXT,470)
	label(676,63,L.fmt(Msg.dock_gain_total_score,[r.ledger.last_award(),r.ledger.score,r.ledger.multiplier(r.burden.score_rate)]),23,YELLOW,865)
	btn(1562,25,207,55,Msg.pilot_flow_return,"exit",DIM)
	for i in r.burden.choices.size():
		var rect := choice_hit(i,r.burden.choices.size())
		rect.size.y = 678
		var x := rect.position.x
		var w := rect.size.x
		var entry := r.burden.choices[i]
		zone(rect,"reward %d"%i)
		var hot := i==active_station()
		var age := maxf(0,draft_age-i*0.065) if lights.is_processing() else 1.1
		var color: Color = [AQUA,YELLOW,warm][i]
		var center := Vector2(rect.get_center().x,264)
		award.projector(rect,center,hot,false,age,float(hot))
		for j in range(1+i):
			var a := center+Vector2(0,35-j*39)
			var h := 68.0-j*6.0
			stroke_at(a,[-h,22,0,-9,h,22],color,14)
			stroke_at(a,[-h,15,0,-16,h,15],TEXT,2.6)
		if i>0: draw_line(Vector2(x-9,442),Vector2(x-9,800),LINE,1.5)
		mid(x,466,w,L.msg("dock_frenzy")+["I","II","III"][i],34,color)
		mid(x,574,w,L.msg("dock_stacks")%entry.layers,43,TEXT)
		draw_rect(Rect2(x+11,687,w-22,66),Color(warm,0.09))
		mid(x,729,w,L.msg("dock_enemy_damage")%entry.percent,27,warm)
		mid(x,796,w,L.msg("dock_boss_score")%entry.score,25,YELLOW)
		claim_button(i,rect,Msg.dock_take_go,hot)
	label(184,969,Msg.dock_all_active_stackable_factions_gain_stacks,23,TEXT,1550)
