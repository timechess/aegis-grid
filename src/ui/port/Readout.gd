extends "Glass.gd"

const Mooring := preload("Mooring.gd")
const Table := preload("../StackTable.gd")
const Data := Table.Stacks
var lens: Mooring

func mount(host: Control,screen: Mooring) -> void:
	c = host
	lens = screen

func _current(i: int) -> bool:
	var item := r.at(i)
	return r.slots[i].get("elite",false) or (r.owns_slot(i) and r.quality(item)==2)

func _limits(n: int,i: int,elite: bool) -> String:
	var actual := -1
	if i>=0 and r.owns_slot(i): actual = r.trigger_limit(n)
	return Effects.limits(DATA[n],actual,elite)

func _status(i: int) -> String:
	var n := r.at(i)
	if not n: return ""
	if n==28 and r.slots[i].get("sample",false): return L.msg("sample_gift")
	var owner: int = r.owners.get(n,-1)
	if owner>=0 and owner!=i: return L.fmt(Msg.dock_active_copy,[Dialog.berth(owner)])
	if n==79 and owner==i and r.reserving_tide() and r.p.funds<2: return L.msg("tide_short")
	if Run.EFFECT_SLOT.has(n) and (i>=8 or i>>1!=Run.EFFECT_SLOT[n]):
		return L.fmt(Msg.build_panel_fit_in_slot,[Run.PART[Run.EFFECT_SLOT[n]]])
	if n in Run.DIRECTED:
		if owner<0: return L.msg("dock_fit_first")
		return Forecast.dispatch_status(r,n)
	if i<8:
		if DATA[n].has("target"): return Flight.trigger_status(r,n)
		if DATA[n].kind==Msg.modules_trade: return Forecast.economy(r,n)
	return Effects.usage(DATA[n])

func shadow(peak: float) -> void:
	# Attenuate the hull outside the active cutaway. Cover the entire
	# expanded field, including the text-safe area on a narrow viewport.
	var half: Vector2 = c.size*.5+Vector2(0.,8.)
	var full := half.y*2.
	var p := Vector2(0.,540.)
	var shade := Color(DEEP,.96*peak)
	beam(Vector2(960.,24.),Vector2(960.,161.),half.x*2.,Color(DEEP,.91*peak),Color(DEEP,0.))
	beam(p+X*561.,p+X*995.,full,Color(DEEP,0.),shade)
	beam(p+X*995.,p+X*(960.+half.x),full,shade,Color(DEEP,.75*peak))
	beam(Vector2(960.,742.),Vector2(960.,867.),half.x*2.,Color(DEEP,0.),shade)
	beam(Vector2(960.,867.),Vector2(960.,541.+half.y),half.x*2.,shade,Color(DEEP,.72*peak))

func _target(part: int) -> void:
	var p: Vector2 = c.ship.anchor(part)-c.offset
	var radius := [104.,124.,151.,198.][part] as float
	var hot: bool = c.selected>=8 or c.drag_from>=8
	var ink := GOLD if hot else ICE
	var k := now*.112
	for j in 3:
		var a := TAU*j/3.+k
		arc(p,radius,a+.065,a+2.03,Color(ink,.61),1.32)
		arc(p,radius+7.,a+.21,a+.65,Color(ink,.72),2.)
		dot(p+Vector2.from_angle(a)*radius,2.4,ink)
	var a := Vector2(872.,434.)
	var d := p.direction_to(a)
	var b := p+d*radius
	line(b,b+X*59.,ink)
	beam(b+X*59.,a,1.48,ink,Color(ink,.1))
	spark(b,ink,1.38)

func part_page() -> void:
	var index := lens.part
	_target(index)
	for j in 4:
		var at := Vector2(77.+213.*j,76.)
		var b := Rect2(at-Vector2(15,41),Vector2(201,79))
		var hot: bool = c.zone(b,"part %d"%j)
		var ink := WHITE if index==j or hot else DIM
		c.part_mark(j,at+X*13.,ICE if index==j else ink)
		title(at+Vector2(46.,14. if index==j else 10.),Run.PART[j],48 if index==j else 30,139.,ink)
		if index==j:
			beam(at+Y*43.,at+Vector2(171.,43.),2.1,ICE,Color(ICE,0.))
			spark(at+Vector2(14.,43.),ICE,1.)
	back("overview")
	var incoming: int = c.drag_from if c.drag_from>=8 else c.selected
	var valid := incoming>=8 and r.at(incoming)>0 and r.at(incoming) not in [28,Run.TRANSFER]
	for j in 2:
		var i := index*2+j
		var b := Layout.fitted(i)
		var center := b.get_center()
		var hot: bool = c.zone(b,"slot %d"%i)
		var n := r.at(i)
		var selected: bool = c.selected==i
		var elite := n>0 and _current(i)
		var ink := GOLD if elite or selected else ICE
		if c.destination==i: ink = MINT if c.projection else RED
		var left := center+X*109.
		var w := 683.
		var y := left.y
		if hot or selected: halo(center,207.,207.,Color(ink,.24))
		for side in 2:
			var spin := side*PI+.57
			arc(center,64.,spin+.08,spin+PI-.08,Color(ink,.71 if n or hot else .38))
			arc(center,68.,spin-.29,spin+.29,ink,2.18)
		var label := L.t(DATA[n].name) if n else L.t(Msg.port_empty)
		if n:
			Marks.paint(c,n,center,121.)
			write(left-Y*16.,label,37,479.,GOLD if elite else WHITE,LEFT,Face.display())
			_affiliation(r.tags(i),-1,left+Y*22.,490.,21)
			var point := 24
			while point>18 and c.effect_text(0.,y+79.,w,n,elite,point,true)>y+164.: point -= 1
			var y2: float = c.effect_text(left.x,y+79.,w,n,elite,point)
			var limit := _limits(n,i,elite)
			var status := _status(i)
			if limit and status: limit += "    ·    "
			write(Vector2(left.x,y2+1.),limit+status,19,w,DIM)
		else:
			line(center-X*14.,center+X*14.,ink,1.65)
			line(center-Y*14.,center+Y*14.,ink,1.65)
			title(left+Y*12.,label,32,380.,DIM)
		var key := Rect2(1644.,y-62.,180.,65.)
		if valid and not c.read_only:
			button(key,"fit %d"%i,Msg.port_replace if n else Msg.port_fit,"",GOLD,26)
		elif n and not c.read_only:
			_slot_control(key,i,20)
		if j==0:
			beam(Vector2(948.,441.),Vector2(1838.,441.),1.35,Color(ICE,.55),Color(BLUE,.05))

func _slot_control(b: Rect2,slot: int,pt: int) -> bool:
	if c.read_only: return false
	var action: String = c.tide_action if r.at(slot)==79 and r.owns_slot(slot) else Dialog.slot_action(r,slot)
	if action.is_empty(): return false
	var label := Msg.dock_pick_target
	match r.at(slot):
		18: label = Msg.dock_switch_reward
		59: label = Msg.dock_pick_source
		79: label = Msg.tide_cancel if r.reserving_tide() else Msg.tide_enable
		28,Run.TRANSFER: label = Msg.dock_use
	var over := button(b,action,label,"target",MINT,pt)
	var start := b.position+Vector2(9.,b.size.y*.5+21.)
	if not over: beam(start,start+X*(b.size.x-24.),1.5,Color(MINT,.62),Color(MINT,0.))
	return true

# The badge sealed in a certificate is a grant, never its affiliation.
func _affiliation(tags: Array,grant: int,at: Vector2,width: float,pt: int) -> void:
	if grant>=0:
		write(at+Y*pt*.35,"+",pt+4,25.,MINT)
		roles([grant],at+X*26.,width-26.,pt)
	elif tags.is_empty(): write(at+Y*pt*.35,Msg.squad_art_unaffiliated,pt,width,DIM)
	else: roles(tags,at,width,pt)

# The active model has a fixed optical instrument under the stock. On the
# hull the same instrument folds into a shorter, taller inspection lens.
func _scope(b: Rect2,id: int,tone: Color,wide: bool,rail: float) -> void:
	var middle := b.get_center()
	var left := Vector2(b.position.x,middle.y)
	var right := Vector2(b.end.x,middle.y)
	var p := left+X*(80. if wide else 77.)
	var h := b.size.y
	var ink := Color("040e1d",.86 if wide else .99)
	var tail := Color("07182a",.07 if wide else .978)
	beam(left-X*47.,p,h,Color(ink,0.),ink)
	beam(p,right,h,ink,tail)
	beam(right,right+X*44.,h,tail,Color(tail,0.))
	halo(p,341.,h*1.43,Color(DEEP,.6))
	halo(p,229.,205.,Color(tone,.13))
	var r_ := 62.
	var lock := 0. if lens.low_motion else 1.-smoothstep(.0,.17,lens.dwell)
	var turn := 0. if lens.low_motion else now*.17+lock*.48
	for j in 2:
		var a := PI*j-.91
		var arc_ := a+turn
		arc(p,r_+4.*lock,a+.18,a+PI-.18,Color(tone,.55),1.44)
		arc(p,r_+6.+7.*lock,arc_,arc_+.78,Color(tone,.95),2.1)
		var tip := p+Vector2.from_angle(arc_+.78)*(r_+6.+7.*lock)
		dot(tip,2.25,tone)
	Marks.paint(c,id,p,119.-5.*lock)
	var start := b.position+X*127.
	var end := Vector2(b.end.x,b.position.y)
	beam(start,end,1.5,Color(tone,.81),Color(tone,.0))
	if rail>=0.:
		var at := Vector2(clampf(rail,start.x,end.x-14.),start.y)
		beam(at-X*50.,at,1.8,Color(tone,0.),tone)
		spark(at,tone,.95)
	elif not wide:
		var lower := b.end-X*67.
		beam(lower-X*(b.size.x-173.),lower,1.4,Color(tone,0.),Color(tone,.52))
		line(lower,lower+Vector2(15.,-12.),tone)

func _module(id: int,elite: bool,tags: Array,i: int,b: Rect2,grant := -1,rail := -1.) -> void:
	var wide: bool = lens.market_visible() or c.wing.seat!=0
	var tint := Inlay.fleet(tags,MINT if DATA[id].get("instant",false) else ICE)
	var tone := GOLD if elite else tint
	var x := b.position.x+176.
	var w := b.end.x-x-16.
	var y := b.position.y+(46. if wide else 52.)
	_scope(b,id,tone,wide,rail)
	var title_width := 276. if wide else w-87.
	write(Vector2(x,y),DATA[id].name,32,title_width,GOLD if elite else WHITE,LEFT,Face.display())
	var detail := Msg.build_panel_elite if elite else L.msg("build_panel_tier")%str(DATA[id].tier)
	write(Vector2(x+w-84.,y-3.),detail,21,82.,tone,RIGHT,Face.display())
	if wide:
		var width := minf(title_width,Face.display().get_string_size(L.t(DATA[id].name),LEFT,-1,32).x)
		var margin := width+39.
		_affiliation(tags,grant,Vector2(x+margin,y-11.),w-margin-99.,20)
	else:
		_affiliation(tags,grant,Vector2(x,y+38.),w,20)
	var limits := _limits(id,i,elite)
	var state := _status(i) if i>=0 else Effects.usage(DATA[id])
	if i<0 and Run.EFFECT_SLOT.has(id):
		state = L.fmt(Msg.build_panel_fit_in_slot,[Run.PART[Run.EFFECT_SLOT[id]]])
	var button_: bool = i>=8 and i==c.selected and _slot_control(action_rect(b),i,21)
	var footer := button_ or not limits.is_empty() or not state.is_empty()
	var start := y+(48. if wide else 96.)
	var point := 24
	var last := b.end.y-(67. if footer else 18.)
	while point>17 and c.effect_text(0.,start,w,id,elite,point,true)-(point+17.)>last: point -= 1
	c.effect_text(x,start,w,id,elite,point)
	if button_:
		w -= 161.
		if state and not wide: limits = ""
	if state and limits: state += "    ·    "
	if state or limits: write(Vector2(x,b.end.y-23.),state+limits,20,w,DIM)

func action_rect(b: Rect2) -> Rect2:
	return Rect2(b.end-Vector2(180.,60.),Vector2(163.,56.))

func cargo_box(slot: int) -> Rect2:
	if lens.market_visible(): return Layout.READER
	var x := 121. if lens.part>=0 else 681.
	var w := 704. if lens.part>=0 else 648.
	var h: float = c.effect_text(.0,148.,w-192.,r.at(slot),_current(slot),24,true)+47.
	return Rect2(x,795.-h,w,h)

func offer_box(_j: int) -> Rect2:
	return Layout.READER

func preview() -> void:
	if c.drag_from>=0: return
	var key: String = c.key_at(c.pointer)
	var inspect := lens.low_motion or (key==lens.hover and lens.dwell>.082)
	var watching := key.begins_with("slot ")
	if lens.market_visible() and not watching:
		var j := lens.reading_offer()
		if j<0 and not key.begins_with("offer ") and c.armed_id: j = c.offer
		if j>=0 and j<r.offers.size() and r.offers[j]:
			var id := r.offers[j]
			var at := Layout.emblem(j,r.offers.size())
			_module(id,r.offer_elite(j),r.offer_tags(j),-1,offer_box(j),r.badges.get(j,-1),at.x)
			return
	var slot: int = key.get_slice(" ",1).to_int() if watching and inspect else c.selected
	if slot<0 or not r.at(slot) or (slot<8 and (lens.part>=0 or lens.market_visible())): return
	if key.begins_with("part ") or key.begins_with("offer "): return
	var id := r.at(slot)
	var b := cargo_box(slot)
	var from: Vector2 = c.slot_rect(slot).get_center()
	var tags := r.tags(slot)
	_module(id,_current(slot),tags,slot,b,r.slots[slot].get("badge",-1))
	if slot>=8:
		var tone := Inlay.fleet(tags,ICE)
		var at := Vector2(from.x,871.)
		var end := Vector2(clampf(from.x,b.position.x+4.,b.end.x-4.),b.end.y)
		var start := at-Y*19.
		beam(start,at,2.,tone,Color(tone,.51))
		beam(start,end,1.38,Color(tone,.57),Color(tone,.08))
	else:
		var edge := Vector2(b.position.x if from.x<b.get_center().x else b.end.x,clampf(from.y,b.position.y+1.,b.end.y-1.))
		beam(edge,from+from.direction_to(edge)*43.,1.44,Color(ICE,.36),Color(ICE,.88))


func stats() -> void:
	shadow(1.)
	var x := 1058.
	var w := 698.
	title(Vector2(x,187.),Msg.dock_ship_stats,53,w)
	var stats_ := [
		[Msg.dock_fitted,"%d / 8"%(8-r.slots.slice(0,8).count({}))],
		[Msg.training_desk_armor,"%.0f"%r.p.armor],
		[Msg.pilot_flow_shields,"%.0f"%r.p.shield],
		[Msg.build_panel_max_fuel,"%.0f"%r.p.fuel],
		[Msg.dock_gun_damage,"%.1f"%r.p.shot(false)],
		[Msg.dock_fire_rate,L.msg("dock_s")%(P.BASE_HZ*r.p.fire_rate(false))],
		[Msg.dock_crit_chance,"%.1f%%"%(100*r.p.crit)],
		[Msg.dock_trail_damage,"%.1f"%r.p.trail],
		[Msg.dock_shield_regen,L.msg("dock_s_2")%r.p.shield_regen],
		[Msg.dock_overdrive,L.msg("dock_s_3")%(r.p.duration/60.0)]]
	for i in stats_.size():
		var y := 283.+i*72.
		if i in [0,4,8]: beam(Vector2(x,y-51.),Vector2(x+w,y-51.),1.55,Color(ICE,.68),Color(ICE,.08))
		write(Vector2(x,y),stats_[i][0],26,w*.56,PALE)
		num(Vector2(x+w*.44,y+1.),stats_[i][1],33,w*.56,WHITE,RIGHT)
	back()

func review(data: Data) -> void:
	if not data: return
	var p := Vector2(103,182)
	num(p,"%02d"%data.wave,48,71.,AMBER)
	title(p+X*103.,Msg.port_stacks,51,549.)
	var left := Vector2(347.,523.)
	arc(left,167.,.46,TAU-.46,Color(ICE,.38),1.35)
	arc(left,178.,-2.414,-.38,Color(ICE,.82),1.75)
	spark(left+Vector2.from_angle(-.38)*178.,ICE,1.23)
	num(left+Vector2(-179.,29.),"+%d"%data.combat,96,358.,WHITE,MID)
	write(left+Vector2(-140.,91.),Msg.sortie_report_combat_stacks,24,280.,ICE,MID)
	if data.launch>0:
		write(left+Vector2(-193.,245.),L.msg("sortie_report_on_launch")%data.launch,23,386.,DIM,MID)
	if data.discarded: write(left+Vector2(-204.,287.),Msg.sortie_report_not_carried_over,23,408.,RED,MID)
	if data.combat:
		var width := 558.
		var count := maxi(data.modules.size(),data.factions.size())
		var top := maxf(278.,488.-39.*count)
		for side in 2:
			var modules := side==1
			var rows := data.modules if modules else data.factions
			var x := 632.+side*611.
			title(Vector2(x,top),Msg.sortie_report_by_module if modules else Msg.sortie_report_by_faction,32,width)
			beam(Vector2(x,top+28.),Vector2(x+width,top+28.),1.45,Color(ICE,.63),Color(ICE,.07))
			var row_h := minf(78.,658./maxi(rows.size(),1))
			for j in rows.size():
				Table.gain(c,rows[j],Vector2(x,top+44.+(j+.5)*row_h),width,row_h,modules,data.combat)
			if rows.is_empty(): write(Vector2(x,top+106.),Msg.stack_table_no_module_contributions,22,width,DIM)
	else:
		title(Vector2(711.,511.),Msg.dock_no_new_stacks,43,904.)
		write(Vector2(711.,583.),data.empty_hint(),25,1044.,DIM)
	back()

# Keep the same module in the optic while its file becomes a target list.
func _specimen(id: int, hue: Color) -> void:
	var p := Vector2(450.,461.)
	orbit(p,212.,hue,true)
	Marks.paint(c,id,p,347.)

func _target_mark(id: int, item: Dialog.Option, p: Vector2, w: float, ink: Color) -> void:
	if id==18 and item.target==1:
		# Two linked berths represent the part's original partner.
		for side: int in [-1,1]:
			var a := p + X * side * w*.17
			arc(a,w*.22,.0,TAU,ink,2.4)
			dot(a+X*side*w*.06,w*.055,ink)
	elif id==18: badge(P.REPAIR,p,w*.82)
	elif id==137 and item.target<0: badge(P.VOLLEY,p,w*.82)
	elif item.module_id: Marks.paint(c,item.module_id,p,w)
	else: badge(item.target,p,w*.82)

func _target_row(id: int, item: Dialog.Option, b: Rect2, assigned: bool) -> bool:
	var hot: bool = c.zone(b,item.key)
	var ink := GOLD if assigned else (MINT if hot else ICE)
	var w := minf(b.size.y*.88,93.)
	var p := Vector2(b.position.x+21.+w*.55,b.get_center().y)
	channel(b,ink,assigned,hot)
	if hot or assigned: halo(p,2.*w,1.35*w,Color(ink,.17))
	_target_mark(id,item,p,w,ink)
	var caption := ""
	var is_default := (id==137 and item.target<0) or (id==18 and item.target==0)
	if assigned:
		caption = Msg.dock_default if is_default else (Msg.dock_clear if hot else Msg.strategy_orders_selected)
	elif hot and item.action=="trade":
		caption = Msg.dock_view_options if r.trade_has_preview() else Msg.dock_trade
	elif hot and item.action=="direct": caption = Msg.dock_reroll_now
	var x := p.x+w*.61+18.
	var edge := b.end.x-19.
	if caption:
		var amount := minf(137.,Effects.text_width(L.t(caption),20)+4.)
		write(Vector2(edge-amount,p.y+7.),caption,20,amount,ink,RIGHT)
		edge -= amount+12.
	elif hot:
		seal(Vector2(edge-16.,p.y),"target",ink)
		edge -= 45.
	var pt := 30 if b.size.x>625. else 23
	write(Vector2(x,p.y+pt*.35),item.label,pt,edge-x,WHITE if hot else (GOLD if assigned else PALE))
	return hot

func target_page() -> void:
	var file: Dialog = c.dialog
	var id := file.module_id
	var count := file.options.size()
	var hue := GOLD if r.quality(id)==2 else ICE
	back()
	_specimen(id,hue)
	module_title(Vector2(128.,761.),DATA[id].name,42,644.,GOLD if r.quality(id)==2 else WHITE,MID)
	var effect := L.effect(id,r.quality(id)==2)
	var lines := Effects.effect_lines(effect,608.,24)
	for i in lines.size():
		write(Vector2(146.,823.+i*36.),lines[i],24,608.,PALE,MID)
	var columns := 2 if count>5 else 1
	var rows := ceili(float(count)/columns)
	var pitch := minf(146.,627./maxi(1,rows))
	var top := 510.-pitch*rows*.5
	var x := 802.
	var width := 970.
	var header := top-48.
	var direct := file.kind==Dialog.Kind.DIRECT
	title(Vector2(x,header),file.title(),46,width-(126. if direct else 0.),WHITE)
	if direct:
		var cost := r.price(c.offer)
		var ink := GOLD if r.p.funds>=cost else RED
		coin(Vector2(x+width-89.,header-11.),ink,1.14)
		num(Vector2(x+width-66.,header),str(cost),31,57.,ink)
	var start := Vector2(x,top-6.)
	beam(start,start+X*width,1.68,Color(hue,.77),Color(hue,0.))
	spark(start,hue,.77)
	if not count:
		write(start+Y*96.,Forecast.dispatch_status(r,id),26,width,DIM)
		return
	var chosen := file.assigned_index(r)
	var active := chosen
	for j in count:
		var at := Vector2(x+(j%columns)*width/columns,top+floori(float(j)/columns)*pitch)
		var b := Rect2(at,Vector2(width/columns-19.,pitch-6.))
		if _target_row(id,file.options[j],b,j==chosen): active = j
	if direct or active<0: return
	var entry := file.options[active]
	if entry.preview.is_empty():
		entry.preview = Forecast.option(r,id,entry.action,entry.target,c.selected)
	var at := Vector2(x,top+pitch*rows+56.)
	var preview := entry.preview
	if preview.size()!=3: return
	var first: String = preview[0]
	var span := minf(width*.53,Effects.text_width(first,26)+42.)
	write(at,first,26,span-22.,WHITE)
	var notes := PackedStringArray()
	for part: String in preview.slice(1):
		if part: notes.append(part)
	if notes.is_empty(): return
	var detail := "    ·    ".join(notes)
	var detail_x := span if Effects.text_width(detail,22)<width-span else .0
	if not detail_x: at += Y*38.
	for row in Effects.effect_lines(detail,width-detail_x,22):
		write(at+X*detail_x,row,22,width-detail_x,ICE)
		at += Y*33.

func module_page(current: int,slot: int,elite: bool) -> void:
	var file: Dialog = c.dialog
	var d: Dictionary = DATA[current]
	var shown: Array = file.tags if file.tags.size() else d.tags
	var hue := GOLD if elite else ICE
	back()
	_specimen(current,hue)
	var title_ := L.t(d.name)
	var width := 935.
	var x := 849.
	module_title(Vector2(x,294.),title_,54,width-167.,GOLD if elite else WHITE)
	if elite: write(Vector2(x+width-144.,288.),Msg.build_panel_elite,27,141.,GOLD,RIGHT)
	_affiliation(shown,file.grant,Vector2(x,349.),width,24)
	var end: float = c.effect_text(x,438.,width,current,elite,29)
	var status := _limits(current,slot,elite)
	if slot>=0:
		var state := _status(slot)
		if state: status += ("    ·    " if status else "")+state
	if status: write(Vector2(x,end+13.),status,22,width,DIM)
	var notes_y := maxf(end+87.,616.)
	beam(Vector2(x,notes_y-34.),Vector2(x+width,notes_y-34.),1.6,Color(hue,.72),Color(hue,0.))
	var names := Effects.terms(d)
	var action := Rect2(333.,734.,242.,75.)
	var interactive := slot>=0 and _slot_control(action,slot,27)
	if file.offer>=0 and d.get("instant",false) and not c.read_only:
		interactive = true
		var price := r.price(file.offer)
		var ink := GOLD if r.p.funds>=price else RED
		button(action,"redeem %d"%file.offer,Msg.port_select if current==82 else Msg.dock_buy,"target",ink,25)
		coin(action.position+Vector2(173.,37.),ink,.82)
		num(action.position+Vector2(193.,46.),str(price),27,45.,ink)
	if names.size():
		button(Rect2(300.,813. if interactive else 742.,300.,68.),"terms",Msg.dock_notes if file.show_terms else Msg.dock_glossary,"",ICE,24)
	if file.show_terms:
		for i in names.size():
			write(Vector2(x,notes_y+i*34.),names[i],21,151.,ICE)
			write(Vector2(x+161.,notes_y+i*34.),Effects.TERMS[names[i]],21,width-161.,PALE)
	else:
		var notes := Effects.effect_lines(Effects.rule_text(current),width,22)
		for i in notes.size(): write(Vector2(x,notes_y+i*33.),notes[i],22,width,PALE)
		var context := Forecast.mode(r,current)
		if current==123:
			var row := notes_y+notes.size()*33.
			for line: String in Effects.effect_lines(Forecast.replay_list(r,true),width,21):
				write(Vector2(x,row),line,21,width,ICE)
				row += 29.
			if context: write(Vector2(x,row),context,21,width,DIM)
			context = ""
		if current==72 and not r.has(72): context = Forecast.spark_preview(r,elite)
		if context:
			write(Vector2(x,notes_y+28.+notes.size()*33.),context,21,width,DIM)
	var story := Effects.effect_lines(L.module_text(current,"story"),1470.,23)
	for j in story.size(): write(Vector2(219.,920.+j*33.),story[j],23,1470.,DIM,MID)
