extends "Glass.gd"

const Fighter := preload("Projection.gd")
const Lock := preload("../StrategyMarks.gd")
const Dial := preload("../DefenseDial.gd")
const Entry := Layout.ENTRY
var shop_open := true
var part := -1
var spread := 0.
var zoom := 0.
var sheet := 0.
var refocus := 1.
var previous_pose := Transform2D.IDENTITY
var gaze := Vector2.ZERO
var afloat := 1.
var standby := .0
var roll := 0.
var deposit := 0.
var trade_focus := PackedFloat32Array([0.,0.,0.,0.,0.,0.])
var lit := PackedFloat32Array([0.,0.,0.,0.])
var hover := ""
var dwell := .0
var selected_part := -1
var low_motion := false
var flash := ""
var flash_time := 0.

func reset(host: Control,reduced: bool) -> void:
	c = host
	low_motion = reduced
	shop_open = true
	part = -1
	selected_part = -1
	spread = 0.
	zoom = 0.
	refocus = 1.
	flash_time = 0.
	sheet = 0.
	gaze = Vector2.ZERO
	afloat = 1.
	standby = .0
	roll = 0.
	deposit = 0.
	trade_focus.fill(0.)
	lit.fill(0.)
	flash = ""
	clear_hover()

func clear_hover() -> void:
	hover = ""
	dwell = 0.

func in_detail() -> bool:
	return part>=0

func toggle() -> void:
	shop_open = not shop_open
	c.offer = -1
	c.armed_id = 0
	clear_hover()
	c.zones.clear()
	if low_motion: spread = 0. if shop_open else 1.

func focus(index: int) -> void:
	if zoom>0. and index>=0 and index!=selected_part and not low_motion:
		previous_pose = c.ship.transform
		refocus = 0.
	else:
		refocus = 1.
	part = index
	if index>=0: selected_part = index
	clear_hover()
	c.zones.clear()
	c.armed_id = 0
	if index<0 or c.selected<8: c.selected = -1
	c.offer = -1
	c.focus = -1
	if low_motion: zoom = float(index>=0)

# Lifting cargo temporarily restores direct mounting. Only the counter on
# the right sells a module, never the space occupied by the product array.
func market_visible() -> bool:
	return not c.wing.seat and shop_open and part<0 and c.drag_from<0

func sale() -> Rect2:
	if c.drag_from<8 or c.read_only or r.locked_port() or not r.at(c.drag_from): return Rect2()
	return Layout.TRADE if part<0 and shop_open else Layout.TRADE_TAB

func receiver() -> Vector2:
	return Layout.TRADE.get_center()-Y*80. if part<0 and shop_open else Layout.TRADE_TAB.get_center()-X*157.

func slot(i: int) -> Rect2:
	if i<8 and part>=0 and i>>1==part: return Layout.fitted(i)
	return Layout.slot(i,smoothstep(0.,1.,spread),smoothstep(.0,1.,zoom))

func mount(i: int) -> Rect2:
	return Layout.mount(i,smoothstep(0.,1.,spread))

func current_part() -> int:
	var mark := c.key_at(c.pointer) as String
	if mark.begins_with("part "): return mark.get_slice(" ",1).to_int()
	if mark.begins_with("slot "):
		var i := mark.get_slice(" ",1).to_int()
		if i<8: return i>>1
	return -1

func note(msg: String) -> void:
	if not msg: return
	flash = L.t(msg)
	flash_time = 2.

func animate(dt: float) -> void:
	if flash_time>0.:
		flash_time = maxf(0.,flash_time-dt)
		if flash_time==0.: c.queue_redraw()
	refocus = move_toward(refocus,1.,dt*2.93)
	var instant := low_motion
	var target_gaze := Vector2.ZERO
	if c.pointer.is_finite() and not instant and not c.arrival.visible:
		target_gaze = ((c.pointer-Layout.FRAME*.5)/(Layout.FRAME*.5)).clamp(-Vector2.ONE,Vector2.ONE)
	gaze = gaze.lerp(target_gaze,1.-exp(-minf(dt,.08)*7.))
	spread = move_toward(spread,0. if shop_open and not c.wing.seat else 1.,1. if instant else dt*2.44)
	standby = move_toward(standby,float(c.waiting_for_crew()),1. if instant else dt*2.97)
	zoom = move_toward(zoom,float(part>=0),1. if instant else dt*2.04)
	sheet = move_toward(sheet,float(c.modal_open() or c.drafting),1. if instant else dt*3.37)
	var hot: String = c.key_at(c.pointer)
	if hot!=hover:
		if not (hot.begins_with("offer ") and hover.begins_with("offer ")): dwell = 0.
		hover = hot
	dwell += dt
	for j in trade_focus.size():
		var selected: bool = market_visible() and hot=="offer %d"%j and not c.modal_open()
		trade_focus[j] = move_toward(trade_focus[j],float(selected),1. if instant else dt*9.4)
	var index := current_part()
	for i in 4:
		lit[i] = move_toward(lit[i],float(i==index and not c.modal_open()),1. if instant else dt*6.6)
	deposit = move_toward(deposit,float(sale().has_point(c.pointer)),1. if instant else dt*7.6)
	roll = move_toward(roll,float(hot=="launch" and not c.modal_open()),1. if instant else dt*4.)
	if c.arrival.visible:
		afloat = 0.
		c.sky.passage(dt,c.arrival)
		return
	afloat = move_toward(afloat,1.,dt*2.5)
	var close := smoothstep(0.,1.,zoom)
	var room := smoothstep(0.,1.,spread)
	c.sky.project(0. if instant else dt,target_gaze,1.,1.-room,close,sheet)
	var drift := Vector2.ZERO if instant else Vector2(3.8*sin(now*.48),5.*sin(now*.81))*smoothstep(0.,1.,afloat)
	var facing := Entry.ATTITUDE+.07*room+.022*gaze.x-.04*roll
	var size := Entry.PARKED.x+.32*room+.12*roll
	var position := Entry.BERTH+Vector2(168.,-8.)*room+drift+gaze*Vector2(17.,11.)
	if c.wing.seat:
		position = Vector2(1010.,487.)+drift+gaze*14.
		size = 7.43
		facing = .77+.018*gaze.x
	if close>.0 and selected_part>=0:
		facing = lerp_angle(facing,Fighter.ANGLES[selected_part],close)
		size = lerpf(size,17.8,close)
		var socket: Vector2 = Fighter.MOUNTS[selected_part]
		var frame := Layout.CENTRE+drift*.63+gaze*12.
		position = position.lerp(frame-socket.rotated(facing)*size,close)
	if c.dialog.kind==Dialog.Kind.STATS:
		position = position.lerp(Vector2(569.,513.)+drift+gaze*13.,smoothstep(.0,1.,sheet))
		facing = lerp_angle(facing,.29,sheet)
		size = lerpf(size,9.65,sheet)
	if refocus<1.:
		var u := smoothstep(0.,1.,refocus)
		position = (previous_pose.origin-c.offset).lerp(position,u)
		facing = lerp_angle(previous_pose.get_rotation(),facing,u)
		size = lerpf(previous_pose.get_scale().x,size,u)-sin(u*PI)*1.8
	if standby>.0:
		var mix := smoothstep(.0,1.,standby)
		position = position.lerp(Vector2(644.,513.)+drift,mix)
		size = lerpf(size,9.12,mix)
		facing = lerp_angle(facing,.56,mix)
	c.ship.position = c.offset+position
	c.ship.rotation = facing
	c.ship.scale = Vector2.ONE*size
	c.ship.expose(now,1.,selected_part,close,gaze)

func header() -> void:
	if not c.read_only:
		var origin := Vector2(72.,77.)
		num(origin,"%02d"%r.wave,30,45.,AMBER)
		line(origin+Vector2(52.,10.),origin+Vector2(65.,-26.),Color(DIM,.8),1.7)
		title(origin+Vector2(86.,5.),Msg.port_view_port,49,188.)
	if not c.read_only and r.voyage:
		button(Layout.INTEL,"intel",Flight.title(r.voyage),"intel")
	if r.strategy:
		var b := Layout.STRATEGY
		if c.read_only: b.position.x = 72.
		var p := b.position+Vector2(30.,36.)
		var over: bool = not c.read_only and c.zone(b,"strategy")
		var active: bool = not c.read_only and c.orders.active(r)
		var hue := Lock.color(r.strategy).lerp(WHITE,.26)
		arc(p,26.,.0,TAU,Color(hue,.45),1.25)
		c.draw_texture_rect(Lock.seal(r.strategy),Rect2(p-Vector2(19,19),Vector2(38,38)),false,WHITE if over else hue)
		write(p+Vector2(44.,9.),Run.Strategy.CARDS[r.strategy].name,24,163.,WHITE if over else PALE)
		if active and not r.actions.options().is_empty() and r.actions.assignment() not in r.actions.options():
			spark(p+Vector2(18,-18),AMBER,1.24)
		if over: beam(p+Vector2(42,24),p+Vector2(190,24),1.6,hue,Color(hue,0.))
	if c.read_only: return
	if r.bans.size(): button(Layout.PROTOCOLS,"bans",Msg.factions_this_run,"bans")
	if c.has_receipt(): button(Rect2(1107.,26.,183.,72.),"receipt",Msg.port_stacks,"receipt")
	button(Layout.STATS,"stats",Msg.dock_ship_stats,"stats")
	button(Layout.BACK,"exit",Msg.relay_console_leave_room if r.cooperative else Msg.ban_panel_bridge,"exit",PALE,23)

func _path(part_id: int,at: Vector2,hit: Vector2,k: float,ink: Color) -> void:
	var right := part_id>=2
	var dir := X*(-1. if right else 1.)
	var branch := at+dir*91.
	var elbow := branch+dir*minf(87.,absf(hit.x-branch.x)*.4)
	var arm := (hit-elbow).normalized()
	var end := hit-arm*(13.+4.*k)
	var inner := at-dir*86.
	beam(inner,branch,1.48,Color(ink,.11),ink)
	var trace_color := Color(ink,.64+.36*k)
	line(branch,elbow,trace_color)
	line(elbow,end,Color(DEEP,.78),4.6)
	line(elbow,end,trace_color,1.6)
	var pos := fposmod(now*.453+.32*part_id,1.)
	if not low_motion and pos<.64:
		var along := lerpf(.93,.12,pos/.64)
		var tip := end.lerp(elbow,along)
		beam(tip-arm*31.,tip,1.87,Color(ink,0.),Color(WHITE,sin(PI*pos/.64)*.94))
	var radius := 11.5+k*4.
	dot(hit,radius,Color(DEEP,.71))
	arc(hit,radius,0.,TAU,Color(WHITE,.82),1.38)
	dot(hit,3.7,ink)
	if k>.001:
		for i in 2:
			var sector := i*PI+now*.76
			arc(hit,radius+5.,sector,sector+1.85,Color(ink,k),1.76)

func reading_offer() -> int:
	var j: int = c.preview_offer()
	if j<0 or not (low_motion or c.offer==j or (hover.begins_with("offer ") and dwell>.105)): return -1
	return j

func mounts() -> void:
	var delivery: int = c.delivery_slot()
	var part_hint: int = c.placement(c.preview_offer())
	for i in 4:
		var pos := mount(i).get_center()+Vector2(0.,28.5)
		var hit: Vector2 = c.ship.anchor(i)-c.offset
		var over: bool = c.zone(mount(i),"part %d"%i)
		c.zone(Rect2(hit-Vector2(25,25),Vector2(50,50)),"part %d"%i)
		var k := smoothstep(0.,1.,lit[i])
		var ink := Color("81cde8").lerp(AMBER,k)
		if part_hint==i: ink = AMBER
		if c.drag_from>=0 and c.destination>=0 and c.destination>>1==i:
			ink = MINT if c.projection else RED
		_path(i,pos,hit,k,ink)
		var caption := L.t(Run.PART[i])
		var width := minf(133.,(english if L.english else Face.legend(caption)).get_string_size(caption,LEFT,-1,36).x+6.)
		var left := pos-X*(width+35.)*.5
		c.part_mark(i,left+Vector2(12.,-27.),ink)
		title(left+Vector2(39.,-15.),caption,36,width,AMBER if over else WHITE)
		for n in 2:
			var j := i*2+n
			var rect := slot(j)
			var p := rect.get_center()
			var active: bool = c.zone(rect,"slot %d"%j)
			var fill: bool = r.at(j)!=0 and c.drag_from!=j
			var metal: Color = c.tint(r.at(j),r.tags(j)).lerp(ICE,.5) if fill else ink
			var expected: bool = j==delivery or (delivery>=0 and fill and r.at(j)==c.armed_id and not r.slots[j].elite)
			var dropping: bool = c.destination==j
			var color := WHITE if active else (AMBER if expected else metal)
			if dropping: color = ink
			var bold: bool = active or expected or dropping or c.selected==j
			if fill and r.slots[j].elite: color = GOLD
			var radius := 33.+1.45*k
			if bold or k>.01: halo(p,99.,99.,Color(color,.21 if bold else .07*k))
			dot(p,radius,Color(DEEP,.69 if fill else .37))
			arc(p,radius,.0,TAU,Color(color,.54 if fill or bold else .32))
			for q in 2:
				var a := q*PI+.55+k*1.59
				arc(p,radius+2.,a-.21-k*.19,a+.21+k*.19,Color(color,.97 if fill or bold else .69),2.24)
			if fill:
				Marks.paint(c,r.at(j),p,64.)
				if r.slots[j].elite: seal(p+Y*31.,"up",GOLD)
				if not r.owns_slot(j):
					line(p+Vector2(16,24),p+Vector2(29,11),RED,3.2)
			else:
				line(p-X*8.,p+X*8.,Color(color,.86),1.55)
				line(p-Y*8.,p+Y*8.,Color(color,.86),1.55)

func protocols() -> void:
	var list: Array[int] = c.faction_order()
	if c.projection:
		for t in P.NAMES.size():
			if c.projection.p.count_for(t) and t not in list: list.append(t)
	if list.is_empty():
		for t in 6:
			if not r.excluded_major(t): list.append(t)
	var index: int = c.preview_offer()
	if index<0: index = c.offer
	var source: int = c.inspect_slot(c.preview_offer())
	var module: int = c.inspected_module(source,index)
	for i in list.size():
		var t := list[i]
		var rect := Layout.protocol(i,list.size())
		var hot: bool = c.zone(rect,"tag %d"%t)
		var linked := false
		if module:
			linked = r.belongs(source,t) if source>=0 else t in r.offer_tags(index)
			if source>=0 and module==73: linked = t==r.config.get(73,-1)
		var count := r.p.count_for(t)
		var after: int = c.projection.p.count_for(t) if c.projection else count
		var active := r.p.active(t)
		var tint := Color(Effects.ACCENT[t])
		var limit := r.p.required(t,active and P.SECOND[t]!=0)
		var live := active or hot or linked
		var change := count!=after
		var hue := (MINT if after>count else RED) if change else (tint if live else SOFT)
		var y := rect.get_center().y
		var base := rect.position.x
		var tall := rect.size.y>51
		var tall_label := 23 if tall else 19
		var p := Vector2(base+28,y)
		var w := minf(53.,rect.size.y*.82)
		if hot or linked or change:
			halo(p+X*17.,177.,rect.size.y,Color(tint,.18))
			beam(p+Vector2(36.,19.),p+Vector2(210.,19.),1.7,tint,Color(tint,0.))
		badge(t,p,w,1. if live or count else .61)
		write(Vector2(base+66.,y+(1. if tall else 2.)),P.NAMES[t],tall_label,121.,WHITE if live else DIM)
		# Pieces always live on the rail. Even during a projected refit the
		# number at the right has exactly one meaning: banked layers.
		var pitch := minf(20.,106./maxi(1,limit))
		for j in limit:
			var a := Vector2(base+67.+j*pitch,y+(15. if tall else 10.))
			var color := tint if after>j else Color(SOFT,.36)
			if change and (count>j)!=(after>j): color = hue
			line(a,a+X*(pitch-4.),color,3.5 if tall else 2.5)
		var amount := r.p.layers[t]
		if amount and t not in [P.SEAT,P.SOLO]:
			num(Vector2(base+181.,y+9.),str(amount),29 if tall else 23,72.,tint if active else DIM,RIGHT)

func hold() -> void:
	var used := 10-r.slots.slice(8).count({})
	var density := Color(ICE,.5)
	var from := Vector2(73.,871.)
	var to := Vector2(1423.+430.*smoothstep(.0,1.,zoom),871.)
	beam(from,from+X*747.,1.6,density,Color(ICE,.13))
	beam(from+X*747.,to,1.6,Color(ICE,.13),density)
	title(Vector2(65.,946.),Msg.dock_run_cargo,32,103.,WHITE,MID)
	num(Vector2(66.,989.),"%02d / 10"%used,25,99.,AMBER if used==10 else DIM,MID)
	var delivery: int = c.delivery_slot()
	for j in 10:
		var i := j+8
		var b := slot(i)
		var hot: bool = c.zone(b,"slot %d"%i)
		var id := r.at(i)
		var p := b.get_center()-Y*21.
		var empty: bool = id==0 or c.drag_from==i
		var merging: bool = not empty and delivery>=0 and r.at(delivery)!=0 and id==c.armed_id and not r.slots[i].elite
		var selected: bool = c.selected==i or c.drag_from==i
		var target: bool = c.destination==i or delivery==i
		var lit_: bool = hot or selected or target or merging
		var elite: bool = not empty and r.slots[i].elite
		var ink := GOLD if (merging or selected or elite) else ICE
		if target and c.destination==i and not c.projection: ink = RED
		var start := Vector2(p.x,871.)
		if lit_:
			halo(p,158.,157.,Color(ink,.215))
			beam(start,start+Y*131.,103.,Color(ink,.113),Color(ink,0.))
			line(start-X*44.,start+X*44.,ink,2.4)
			spark(start,ink,1.02)
		elif not empty:
			line(start-X*33.,start+X*33.,Color(c.tint(id,r.tags(i)),.73),2.)
		else: line(start-Y*3.,start+Y*3.,SOFT)
		if empty:
			var reach := 26. if not hot else 29.
			for side: int in [-1,1]:
				var a := p+X*side*reach
				line(a-Y*14.,a+Y*14.,Color(ink,.29 if not hot else .86))
				for k: int in [-1,1]:
					line(a+Y*k*14.,a+Y*k*21.-X*side*6.,Color(ink,.29 if not hot else .86))
			if lit_:
				line(p-X*9.,p+X*9.,ink,1.6)
				line(p-Y*9.,p+Y*9.,ink,1.6)
			else: dot(p,2.4,Color(SOFT,.65))
			continue
		Marks.paint(c,id,p-Y*(4. if hot else 0.),89.+zoom*8.)
		if elite:
			seal(p+Vector2(36.,-30.),"up",GOLD)
		if r.slots[i].has("added"): dot(p+Vector2(-38.,-28.),3.6,GOLD)
		var name_ := L.t(DATA[id].name)
		var lines: PackedStringArray = c.cargo_lines(name_) if L.english else PackedStringArray([name_])
		for k in lines.size():
			var y := (60. if lines.size()==2 else 71.)+k*21.
			write(Vector2(b.position.x,p.y+y),lines[k],20 if L.english else 22,b.size.x,GOLD if elite else (WHITE if lit_ else PALE),MID)
	if c.read_only: return
	var selected: int = c.selected
	var dragged: int = c.drag_from
	var n := r.at(selected)
	var bench := Rect2(Layout.ACTION.position+X*roundf(430.*smoothstep(.0,1.,zoom)),Layout.ACTION.size)
	var hover_sale := sale().has_point(c.pointer)
	if dragged<0 and n: button(bench,"info",Msg.dock_details,"",ICE,21)
	var hint := ""
	if dragged>=0:
		if hover_sale:
			var preview := Forecast.sale(r,dragged)
			if preview.size()>1: hint = "   ".join(preview.slice(1)).strip_edges().replace("\n","   ")
		elif c.projection: hint = Forecast.pact_changes(r,c.projection)
		elif c.destination>=0: hint = L.t(Msg.port_invalid)
	elif not r.waiting.is_empty():
		hint = L.msg("dock_pending_make_room_to_collect")%r.waiting.size()
	elif flash_time>0.: hint = flash
	if hint: write(Vector2(76,849),hint,20,835.,GOLD if hover_sale else ICE)

func defense(hub: Vector2,value: int) -> void:
	var tone := RED if value<=10 else MINT
	Dial.beacon(c,hub,fade(tone),1.52)
	num(hub+Vector2(35.,15.),str(value),43,78.,tone if value<=10 else WHITE)

func depart() -> void:
	if c.read_only: return
	var b := Layout.LAUNCH
	var hot: bool = c.zone(b,"launch")
	var action := Msg.dock_finale if r.wave==15 else Msg.port_launch
	if r.cooperative: action = Msg.dock_ready
	var down: bool = hot and c.pressed=="launch"
	var p := b.end-Vector2(60.,b.size.y*.5)
	var ink := GOLD if hot else AMBER
	var k := smoothstep(0.,1.,roll)
	var a := p+Vector2(-67.,36.)
	if hot: halo(p,296.,193.,Color(AMBER,.17))
	beam(a-X*265.,a,1.6,Color(ink,0.),ink)
	line(a,p+Vector2(-37.,16.),ink,1.55)
	var span := .54+.39*k
	for half: float in [0.,PI]:
		arc(p,42.+4.*k-float(down)*5.,half-span,half+span,ink,2.25)
		arc(p,37.,half+span+.12,half+PI-span-.12,Color(WHITE,.73),1.5)
	var tip := p+X*(5.*k+float(down)*2.)
	c.draw_colored_polygon(PackedVector2Array([tip+Vector2(-8,-16),tip+Vector2(16,0),tip+Vector2(-8,16),tip-X]),WHITE)
	title(p+Vector2(-281.,14.),action,46,191.,WHITE,RIGHT)
	if r.uses_defense() and r.defense_limit()>0:
		defense(Vector2(Layout.MONEY.x,849.),r.defense)
	var hint := ""
	var tone := DIM
	if r.expiring_rewards():
		hint = L.msg("squad_art_launching_forfeits_rewards")%r.expiring_rewards()
		tone = RED
	elif hot:
		var lost := int(Forecast.departure(r).events.balance)
		if lost: hint = L.msg("dock_lose_at_launch")%lost
	if not hint and not r.uses_defense(): hint = Flight.reserve(r)
	if hint: write(Vector2(1481.,912.),hint,21,368.,tone,RIGHT)
