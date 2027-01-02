extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("res://src/ui/FlightText.gd")

# A tier is a horizontal orbit. Sparse major factions have room for
# secondary crests, dense minor factions keep the same six baselines.
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Chart := preload("StarChart.gd")
const Text := preload("EffectText.gd")
const Effects := preload("PactEffects.gd")
const Forecast := preload("DockForecast.gd")
const GOLD := Color("f5ce90")
const ICE := Color("91deda")
const DIM := Color("a3b8cd")
const WHITE := Color("edf6ff")
const INK := Color("38516a")

static func draw(d: Control, t: int) -> void:
	var r: Run = d.r
	var tone := Color(Text.ACCENT[t])
	var rows := r.faction_stock(t)
	var total := 0
	var columns := 0
	var held := {}
	for row: Array in rows:
		total += row.size()
		columns = maxi(columns,row.size())
	for i in r.slots.size():
		if r.at(i): held[r.at(i)] = true
	d.lens.beam(Vector2(700.,107.),Vector2(700.,995.),1.36,Color(tone,.53),Color(tone,0.))
	_description(d,r,t,tone)
	d.lens.title(Vector2(762,144),Msg.pact_atlas_run_pool,34,157.,WHITE)
	d.label(924,142,L.msg("pact_atlas_models")%total,21,DIM)
	d.label(1244,141,L.msg("pact_atlas_shop_t")%r.tier,21,ICE)
	Chart.flare(d,Vector2(1436,133),8,GOLD)
	d.label(1454,141,Msg.pact_atlas_owned,20,GOLD)
	d.lens.back()
	var wide := columns<=3
	for j in rows.size():
		var row: Array = rows[j]
		var y := 247.0+135*j
		var open := j<r.tier
		var color := (GOLD if j+1==r.tier else ICE) if open else Color("849bb3")
		d.lens.beam(Vector2(737.,y-68.),Vector2(1802.,y-68.),1.39,Color(color,.4),Color(color,.05))
		d.lens.write(Vector2(748.,y+10.),L.ROMAN[j+1],29,91.,color,HORIZONTAL_ALIGNMENT_CENTER)
		if not open:
			d.draw_arc(Vector2(796,y-41),6,PI,TAU,14,color,2.4,true)
			Chart.plate(d,Rect2(787,y-41,18,13),color,color,3)
		if row.is_empty():
			d.lens.beam(Vector2(881.,y),Vector2(1183.,y),1.4,INK,Color(INK,0.))
			continue
		var step := 926.0/maxi(3,columns) if wide else 926.0/maxi(5,columns)
		for k in row.size():
			var box := Rect2(851+k*step,y-60,step-4,120)
			var n: int = row[k]
			_model(d,n,t,box,wide,open,held.has(n))

static func _description(d: Control, r: Run, t: int, tone: Color) -> void:
	var p := r.p
	var x := 140
	d.lens.orbit(Vector2(400,204),100.,tone,true)
	d.icon(t,325,129,150,tone)
	var factions: Array = d.faction_order(true)
	for side: int in [-1,1]:
		var target: int = factions[posmod(factions.find(t)+side,factions.size())]
		var arrow := Vector2(400+side*229,204)
		var hot: bool = d.zone(Rect2(arrow-Vector2(39,54),Vector2(78,108)),"tag %d"%target)
		d.lens.nav_mark(arrow,"page",tone if hot else DIM,41.,hot,side<0)
	d.lens.title(Vector2(x,367.),P.NAMES[t],45,528.,WHITE,HORIZONTAL_ALIGNMENT_CENTER)
	var status := L.msg("ban_panel_count")%p.count_for(t)
	if t not in [P.SEAT,P.SOLO]: status += L.msg("pact_atlas_stacks")%p.layers[t]
	if t in r.bans: status += L.msg("pact_atlas_limited")
	if t<6 and p.honors(t): status += L.msg("pact_atlas_honor")
	d.mid(x,411,528,status,22,tone)
	if t<6:
		d.mid(x,444,528,L.msg("fit_sources")+"    "+Forecast.split_label(r,t),20,ICE)
	var effects: Array = d.faction_summary(t)
	var y := 482
	for j in (2 if P.SECOND[t] else 1):
		var enabled := p.active(t) if not j else p.advanced(t)
		var accent := (tone if not j else GOLD) if enabled else DIM
		var cap := p.required(t,j==1)
		d.label(x,y,L.t(Msg.training_desk_active_at if not j else Msg.pact_atlas_upgrade_at)%cap,23,accent)
		for k in cap:
			var lit := enabled or (k<p.count_for(t) and t!=P.SOLO)
			var at := Vector2(x+139.+k*18.,y-8.)
			d.lens.line(at,at+Vector2.RIGHT*14.,accent if lit else INK,3.12)
		d.lens.beam(Vector2(x+151.+cap*18.,y-8.),Vector2(x+512.,y-8.),1.24,Color(accent,.52),Color(accent,.08))
		y += 40
		for line in Text.effect_lines(effects[j],528,21):
			d.label(x,y,line,21,WHITE if enabled else DIM)
			y += 32
		y += 37
	var extra := Effects.etch_readout(p) if t==P.ETCH else ""
	if not extra.is_empty():
		for line in Text.effect_lines(extra,528,20):
			d.label(x,y,line,20,ICE)
			y += 30

static func _model(d: Control, n: int, t: int, box: Rect2, wide: bool, open: bool, held: bool) -> void:
	var hot: bool = d.zone(box,"model %d"%n)
	var datum: Dictionary = Run.DATA[n]
	var tags: Array = datum.tags
	var color: Color = d.art.fleet(tags,d.art.NEUTRAL)
	var p := box.get_center()
	var at := Vector2(box.position.x+59,p.y) if wide else p-Vector2(0,15)
	if hot:
		d.lens.channel(box,color,false,true)
		Chart.glow(d,at,Vector2(82,56),Color(color,0.22))
	d.PortMarks.paint(d,n,at,91 if wide else 73)
	if not open and not hot:
		d.draw_circle(at,47 if wide else 38,Color("0c182951"),true,-1,true)
	if held: Chart.flare(d,at+Vector2(40,-35) if wide else at+Vector2(34,-29),9,GOLD)
	var ink := WHITE if open or hot else DIM
	var title: String = datum.name
	if wide:
		d.label(at.x+64,p.y-4,title,23,ink)
		var x := at.x+63
		for other: int in tags:
			if other==t: continue
			d.icon(other,x,p.y+10,32,Color(Text.ACCENT[other]))
			x += 38
		var use := Text.usage(datum,true)
		if not use.is_empty(): d.label(x+3,p.y+33,use,18,DIM)
	else:
		d.mid(box.position.x,p.y+44,box.size.x,title,19,ink)
