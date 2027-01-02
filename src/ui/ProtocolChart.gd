extends RefCounted

# The positions belong to the six core orbits and the secondary groups,
# not to fixed faction IDs. The same calculation drives hit testing.
const L := preload("FlightText.gd")
const Msg := L.Msg
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const E := preload("EffectText.gd")
const Marks := preload("ModuleMarks.gd")
const Chart := preload("StarChart.gd")
const CORES := 6
const ORIGIN := Vector2(652,1635)
const RADIUS := 1386.
const STEP := .287
const COL_X := 79.
const PITCH := 254.
const W := 238.
const BODY := 348.
const FAINT := Color("91adc3")
const ICE := Color("a3e5fa")
const PAPER := Color("ecf8ff")
const CUT := Color("ff947b")

var major: Array[int] = []
var silent: Array[int] = []
var secondary: Array[int] = []
var limited: Array[int] = []
var position := {}
var bays := {}
var stock := {}
var focus := -1
var pinned := -1
var item := 0
var age := 0.

var projectors: Array[TextureRect] = []

func mount(c: Control) -> void:
	for i in range(CORES-Run.Stock.MAJOR_BANS):
		var plate := TextureRect.new()
		plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.material = ShaderMaterial.new()
		plate.material.shader = preload("protocol_seal.gdshader")
		plate.hide()
		c.add_child(plate)
		projectors.append(plate)

func project(c: Variant,active: bool,phase: float,retirement: float) -> void:
	for i in projectors.size():
		var plate := projectors[i]
		plate.visible = active and i<major.size()
		if not plate.visible: continue
		var t := major[i]
		var p: Vector2 = position[t]
		var lead := .45*clampf(.76*(p.y-78.)/872.+.24*p.x/1920.,0.,1.)
		var k := smoothstep(lead,lead+.55,phase)
		var glow := _pulse(c,t)
		var angle := (p-Vector2(960,540))/Vector2(865,430)
		var side := 266.+glow*19.
		plate.texture = c.ICON[t]
		plate.size = Vector2.ONE*side
		plate.position = c.offset+p-plate.size*.5+Vector2.DOWN*(22.*(1.-k)-16.*retirement)
		plate.material.set_shader_parameter("sight",angle+c.sky.gaze*.87)
		plate.material.set_shader_parameter("time_s",t*.613+(0. if c.steady else .67*c.sky.clock))
		plate.material.set_shader_parameter("spectrum",Color(E.ACCENT[t]))
		plate.material.set_shader_parameter("accent",glow)
		plate.material.set_shader_parameter("displayed",k*(1.-retirement))

func arrange(run: Run) -> void:
	major.clear()
	silent.clear()
	secondary.clear()
	limited.clear()
	stock.clear()
	bays.clear()
	position.clear()
	for t in P.NAMES.size():
		var group: Array
		if t<CORES: group = silent if t in run.bans else major
		else: group = limited if t in run.bans else secondary
		group.append(t)
		stock[t] = []
	for n: int in Run.DATA:
		if run.in_supply(n):
			for t: int in run.available_tags(n): stock[t].append(n)
	for i in major.size():
		var p := (ORIGIN+Vector2.from_angle(-PI*.5+(i-(major.size()-1.)*.5)*STEP)*RADIUS).round()
		place(major[i],p,Vector2(178,115),Vector2(356,364))
	for i in silent.size():
		var p := Vector2(1501.-28.*i,242.+98.*i)
		place(silent[i],p,Vector2(58,44),Vector2(1850.-p.x+58.,88))
	for i in secondary.size():
		var dx := (i-3.5)*142.
		var p := Vector2(652.+dx,666.+dx*dx*.000312).round()
		place(secondary[i],p,Vector2(69,67),Vector2(138,187))
	for i in limited.size():
		var p := Vector2(1445.+7.*i*i,594.+81.*i)
		place(limited[i],p,Vector2(44,37),Vector2(1850.-p.x+44.,74))

func place(t: int,p: Vector2,grip: Vector2,span: Vector2) -> void:
	position[t] = p
	bays[t] = Rect2(p-grip,span)

func clear_focus() -> void:
	focus = -1
	pinned = -1
	item = 0
	age = 0.

func advance(dt: float) -> void:
	age += dt

func _roll(c: Variant,t: int) -> void:
	if t!=focus:
		focus = t
		age = 0.
		if t>=0 and c.flow: c.flow.lab.audio.notify("ui_detent")

func _point(c: Variant,p: Vector2) -> int:
	if c.details:
		var col := floori((p.x-COL_X)/PITCH)
		if col>=0 and col<c.run.bans.size() and p.y>=228. and p.y<=904.: return c.run.bans[col]
	else:
		for t: int in bays:
			if bays[t].has_point(p): return t
	return -1

func _height(entries: Array) -> float:
	return minf(41.,517./maxi(1,entries.size()))

func aim(c: Variant,p: Vector2) -> void:
	item = 0
	var t := _point(c,p)
	_roll(c,t)
	if not c.details or t<0: return
	var items: Array = c.run.excluded[t]
	var row := floori((p.y-BODY)/_height(items)+.5)
	if row>=0 and row<items.size(): item = items[row]

func inspect(c: Variant,p: Vector2) -> void:
	var t := _point(c,p)
	if not c.details and pinned>=0 and p.y>=914. and p.x<1333.:
		return
	if t<0:
		clear_focus()
	elif not c.details and t in c.run.bans:
		c.toggle()
		pinned = t
		_roll(c,t)
	else:
		pinned = -1 if pinned==t else t
		_roll(c,t)
		c.flow.lab.audio.notify("ui_clasp")
	c.queue_redraw()

func _neighbor(t: int,key: Key) -> int:
	var step := -1 if key in [KEY_LEFT,KEY_UP] else 1
	var horizontal := key in [KEY_LEFT,KEY_RIGHT]
	var out := t in silent or t in limited
	var core := t<CORES
	var row := major if core else secondary
	var side := silent if core else limited
	if not horizontal:
		if out:
			var column := silent+limited
			return column[posmod(column.find(t)+step,column.size())]
		return _nearest(t,secondary if core else major,Vector2.AXIS_X)
	if out: return row[0] if step>0 else row[-1]
	var index := row.find(t)+step
	if index<0 or index>=row.size():
		return _nearest(t,side,Vector2.AXIS_Y)
	return row[index]

func _nearest(t: int,candidates: Array[int],axis: int) -> int:
	var near := t
	var distance := INF
	for id in candidates:
		var d := absf(position[id][axis]-position[t][axis])
		if d<distance:
			distance = d
			near = id
	return near

func navigate(c: Variant,key: Key,wheel := false) -> void:
	if key not in [KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP]: return
	var order: Array = c.run.bans if c.details else major+secondary+silent+limited
	if order.is_empty(): return
	var step := -1 if key in [KEY_LEFT,KEY_UP] else 1
	var old := order.find(focus if focus>=0 else pinned)
	if c.details and old>=0 and key in [KEY_UP,KEY_DOWN]:
		var entries: Array = c.run.excluded[order[old]]
		if not entries.is_empty():
			var index := entries.find(item)
			var row := posmod(index+step,entries.size()) if index>=0 else (0 if step==1 else entries.size()-1)
			item = entries[row]
			pinned = order[old]
			_roll(c,pinned)
			c.queue_redraw()
			return
	item = 0
	if old<0: pinned = order[0] if step>0 else order[-1]
	elif c.details or wheel: pinned = order[posmod(old+step,order.size())]
	else: pinned = _neighbor(order[old],key)
	_roll(c,pinned)
	c.queue_redraw()

func _pulse(c: Variant,t: int) -> float:
	if t==pinned and focus!=t and not c.details: return .66
	if focus!=t and (focus>=0 or pinned!=t): return 0.
	return 1. if c.steady else smoothstep(.0,.14,age)

func _orbit(c: Variant) -> void:
	var time: float = c.sky.clock if not c.steady else 0.
	var k := 1. if c.steady else smoothstep(.15,.74,c.elapsed)
	c.label(86.,182.,Msg.faction_core,25,ICE,262.)
	if k>0.:
		for j in 2:
			var r := RADIUS+j*14.
			var start := -PI*.5-.418*k
			var end := -PI*.5+.418*k
			for t in major:
				var a: float = (position[t]-ORIGIN).angle()
				if a-.073>start: c.arc(ORIGIN,r,start,minf(end,a-.073),Color(ICE,.57 if j==0 else .21),1.3)
				start = maxf(start,a+.073)
				if start>=end: break
			if start<end: c.arc(ORIGIN,r,start,end,Color(ICE,.57 if j==0 else .21),1.3)
	for i in 3:
		var angle := -PI*.5-.38+fmod(time*.059+i*.253,.76)
		var p := ORIGIN+Vector2.from_angle(angle)*RADIUS
		c.shine(p,Color(ICE,k*.88),2.4)
	for t in major:
		var p: Vector2 = position[t]
		var glow := _pulse(c,t)
		var hue := Color(E.ACCENT[t])
		var light := hue.lerp(PAPER,.28)
		c.halo(p,533.,442.,Color(hue,.169+.186*glow))
		if glow>.0:
			for j: float in [0.,PI]:
				c.arc(p,133.,j-.49*glow,j+.49*glow,Color(light,glow*.96),2.)
		c.legend(p+Vector2(-190.,182.),P.NAMES[t],51,380.,PAPER,1)
		c.label(p.x-185.,p.y+227.,c.METHODS[t],23,light,370.,1)
		_stock(c,p+Vector2(105.,99.),t,light,24)
		if t==pinned: c.dot(p+Vector2.UP*114.,PAPER,4.)

func _stock(c: Variant,p: Vector2,t: int,ink: Color,size: int) -> void:
	Chart.stack_mark(c,p,ink)
	c.number(p+Vector2(21.,8.),str(c.remaining[t]),size,56.,ink)

func _muted(c: Variant) -> void:
	if silent.is_empty(): return
	c.label(1461.,171.,Msg.ban_panel_offline,26,CUT,215.)
	c.rule(1630.,161.,202.,Color(CUT,.8))
	for t in silent:
		var p: Vector2 = position[t]
		var active := _pulse(c,t)
		var ink := FAINT.lerp(CUT,active)
		if active>0.: c.halo(p,289.,165.,Color(CUT,.195*active))
		c.badge(t,p,82.+7.*active,ink)
		c.draw_line(p+Vector2(-28,33),p+Vector2(28,-33),Color("06111e"),6.,true)
		c.draw_line(p+Vector2(-28,33),p+Vector2(28,-33),CUT,2.5,true)
		c.label(p.x+64.,p.y+10.,P.NAMES[t],27,PAPER if active>0. else Color("c3d6e4"),147.)
		c.label(1684.,p.y+8.,L.msg("ban_panel_discarded")%c.run.excluded[t].size(),21,CUT,152.,2)

func _secondaries(c: Variant) -> void:
	c.label(86.,599.,Msg.faction_allied,25,ICE,323.)
	if not limited.is_empty():
		c.label(1405.,533.,Msg.strategy_panel_restricted_allied_factions,25,CUT,355.)
		c.rule(1761.,524.,84.,Color(CUT,.71))
	var track := PackedVector2Array()
	for j in 99:
		var dx := lerpf(-558.,558.,float(j)/98.)
		track.append(Vector2(652.+dx,590.+dx*dx*.000312))
	c.draw_polyline(track,Color(ICE,.29),1.4,true)
	for t: int in secondary+limited:
		var p: Vector2 = position[t]
		var glow := _pulse(c,t)
		var hue := Color(E.ACCENT[t])
		var cut := t in limited
		var tint := CUT if cut else ICE
		var radius := 40. if cut else 62.
		if glow>0.:
			c.halo(p,220.,165.,Color(hue,.31*glow))
			for j: float in [0.,PI]:
				c.arc(p,radius+2.,j-.43*glow,j+.43*glow,Color(tint,glow),2.4)
		var empty: bool = not c.remaining[t]
		var light := hue.lerp(PAPER,.1+.32*glow)
		c.badge(t,p,(65. if cut else 99.)+glow*10.,Color(light,.46 if empty else 1.))
		if cut:
			c.label(p.x+54.,p.y+10.,P.NAMES[t],25,PAPER,115.)
			var state: String = Msg.ban_panel_none_available if empty else L.msg("ban_panel_available")%c.remaining[t]
			c.label(1684.,p.y+8.,state,21,CUT if empty else ICE,152.,2)
		else:
			c.label(p.x-68.,p.y+77.,P.NAMES[t],25,PAPER,136.,1)
			_stock(c,p+Vector2(-19.,103.),t,FAINT,22)
			c.dot(p+Vector2.UP*76.,hue,2.45)
		if t==pinned: c.dot(p+Vector2.UP*(radius+3.),PAPER,3.)

func _manifest(c: Variant) -> void:
	c.legend(Vector2(86,188),Msg.ban_panel_removed,37,196.)
	c.number(Vector2(308,187),"%02d"%c.run.excluded_count(),42,99.,CUT)
	var col := 0
	for t: int in c.run.bans:
		var x := COL_X+col*PITCH
		var entries: Array = c.run.excluded[t]
		var active := _pulse(c,t)
		var ink := CUT if t<CORES else Color("efc390")
		if active>0.:
			c.halo(Vector2(x+91,298),381.,235.,Color(ink,.23*active))
			c.beam(Vector2(x+109,309),Vector2(x+109,877),226.,Color(ink,.1*active),Color(ink,0.))
		c.badge(t,Vector2(x+29,263),58.+active*5.,Color(E.ACCENT[t]).lerp(ink,.28))
		c.label(x+69.,272.,P.NAMES[t],26,PAPER,166.)
		c.rule(x+3.,306.,W-16.,Color(ink,.64+active*.35))
		var pitch := _height(entries)
		if t>=CORES:
			if entries.is_empty(): c.label(x+4.,BODY+10.,Msg.ban_panel_none_removed,19,FAINT,W)
			var y := minf(874.,BODY+maxi(1,entries.size())*pitch+27.)
			if c.remaining[t]: c.label(x+4.,y,L.msg("ban_panel_available")%c.remaining[t],20,ICE,W)
			else: c.label(x+4.,y,Msg.ban_panel_none_available,20,CUT,W)
		for i in entries.size():
			var n: int = entries[i]
			var pt := Vector2(x+22.,roundf(BODY+pitch*i))
			var picked := t==focus and n==item
			if picked:
				c.beam(pt+Vector2(-20,0),pt+Vector2(213,0),pitch,Color(ink,.27),Color(ink,0.))
				c.dot(pt+Vector2(-32,0),ink,3.)
			Marks.paint(c,n,pt,minf(36.,pitch-2.))
			c.label(x+48.,pt.y+7.,L.module_text(n,"name"),21,PAPER if picked else Color("d1e0ea"),137.)
			Marks.rank(c,Run.DATA[n].tier,Vector2(x+207,pt.y),18.)
		col += 1

func _readout(c: Variant,manifest: bool) -> void:
	# The team radio can occupy the lower left in port.
	var x := 284. if c.run.cooperative and c.run.wave>0 else 86.
	var end := 1333.
	var t := pinned if not manifest and pinned>=0 else (focus if focus>=0 else pinned)
	c.beam(Vector2(x,914),Vector2(end,914),1.4,Color(ICE,.68),Color(ICE,0.))
	if t<0:
		c.label(x,962.,Msg.ban_panel_run_pool,24,ICE,248.)
		c.label(x,1003.,L.msg("ban_panel_modules_available")%(Run.DATA.size()-c.run.excluded_count()),22,PAPER,279.)
		var dx := (end-x-297.)/6.
		for tier in range(1,7):
			var at := Vector2(x+326.+dx*(tier-1),977.)
			Marks.rank(c,tier,at,30.)
			c.number(at+Vector2(39,10),"%02d"%c.counts[tier],33,69.,PAPER)
		return
	if manifest and item:
		Marks.paint(c,item,Vector2(x+30,979),63.)
		c.label(x+80.,989.,L.module_text(item,"name"),26,PAPER,188.)
		var body := L.effect(item)
		var pt := 22
		var lines := E.effect_lines(body,end-x-303.,pt)
		while lines.size()>3 and pt>16:
			pt -= 1
			lines = E.effect_lines(body,end-x-303.,pt)
		for i in lines.size():
			E.amounts(c,Vector2(x+297.,986.+(i-.5*(lines.size()-1))*(pt+8)),lines[i],pt,PAPER,ICE)
		return
	var cut: bool = t in c.run.bans
	var info := L.msg("ban_panel_modules_available")%c.remaining[t]
	if cut: info = L.msg("ban_panel_out_available")%[c.run.excluded[t].size(),c.remaining[t]]
	c.label(x,962.,P.NAMES[t],25,CUT if cut else ICE,259.)
	c.label(x,1003.,info,22,PAPER,279.)
	var removed: bool = cut and stock[t].is_empty()
	var slots: Array = c.run.excluded[t] if removed else stock[t]
	var gap := minf(64.,(end-x-293.)/maxi(1,slots.size()))
	var sample := 0
	for i in slots.size():
		var a := Vector2(x+293.+(i+.5)*gap,959. if pinned==t and not manifest else 975.)
		var bay := Rect2(a-Vector2(gap*.5,38.),Vector2(gap,76.))
		if not manifest and pinned==t and bay.has_point(c.pointer):
			sample = slots[i]
			a.y -= 8.
			c.halo(a,135.,97.,Color(ICE,.29))
			c.dot(a+Vector2.DOWN*39.,PAPER,2.2)
		Marks.paint(c,slots[i],a,minf(gap-2.,53.))
		if removed: c.draw_line(a+Vector2(-17,21),a+Vector2(17,-21),CUT,1.8,true)
	if sample:
		c.label(x,1040.,L.module_text(sample,"name"),23,ICE,240.)
		var size := 23
		var body := L.effect(sample)
		var lines := E.effect_lines(body,end-x-253.,size)
		while lines.size()>2 and size>15:
			size -= 1
			lines = E.effect_lines(body,end-x-253.,size)
		for i in lines.size():
			E.amounts(c,Vector2(x+253.,1033.+(i-.5*(lines.size()-1))*(size+5)),lines[i],size,PAPER,ICE)

func draw(c: Variant,manifest: bool) -> void:
	if manifest:
		_manifest(c)
	else:
		_orbit(c)
		_muted(c)
		_secondaries(c)
	_readout(c,manifest)
