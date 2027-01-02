extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("FlightText.gd")
const Dialog := preload("DockDialog.gd")
const Kind := Dialog.Kind
const Chart := preload("StarChart.gd")
const Type := preload("bridge/Type.gd")
const Crest := preload("StrategyMarks.gd")
const Forecast := preload("DockForecast.gd")
const Sheet := preload("StrategyPanel.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const D := Run.DATA
const WHITE := Chart.WHITE
const MINT := Chart.MINT
const DIM := Chart.DIM
const GOLD := Chart.GOLD
const T := preload("AegisTokens.gd")
const BAR := preload("port/Layout.gd").STRATEGY
const BADGE := BAR.position+Vector2(30,36)
const APPLY := Rect2(1226,854,361,72)
const PAGE := 10
const DOUBLE := Run.Orders.DOUBLE
var preview := ""
var rows := []
var pick := []
var first := -1
var page := 0
var cursor := -1

static func active(r: Run) -> bool:
	return r.actions.preview().active and not r.tactics.get("flipped",false)

func open(r: Run) -> void:
	first = -1
	page = 0
	cursor = -1
	pick = r.actions.eligible()
	if pick.size()==2 and r.strategy in DOUBLE: first = pick[0]
	_update(r)

func _update(r: Run) -> void:
	rows.clear()
	for a: Array in r.actions.options():
		if r.strategy not in DOUBLE:
			rows.append(a)
		elif first>=0:
			if a[0]==first: rows.append(a)
		elif [a[0]] not in rows: rows.append([a[0]])
	# The disabled rows can be inspected with the pointer or keyboard,
	# but are never returned by the simulation's payable options.
	if r.strategy==Run.Strategy.VETERANS and r.actions.available():
		for i in 8:
			if r.at(i) and not r.slots[i].elite and r.actions.promotion_block(i): rows.append([i])
	cursor = rows.find(pick)
	page = maxi(0,cursor/PAGE)
	preview = _forecast(r)

func _step(r: Run,index: int) -> void:
	if index<0 or index>=rows.size(): return
	cursor = index
	page = index/PAGE
	if r.strategy in DOUBLE and first<0:
		first = rows[cursor][0]
		pick = []
		_update(r)
	else:
		pick = rows[cursor].duplicate()
		preview = _forecast(r)

func _back(r: Run) -> void:
	pick = []
	first = -1
	_update(r)

func key(c: Variant,code: Key) -> bool:
	if code==KEY_ESCAPE:
		c.execute("order_back" if first>=0 else "close")
	elif code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN] and rows.size():
		var stride := 1 if code in [KEY_LEFT,KEY_RIGHT] else 2
		var index := cursor+(-stride if code in [KEY_LEFT,KEY_UP] else stride)
		cursor = posmod(index,rows.size()) if cursor>=0 else page*PAGE
		page = cursor/PAGE
		if first>=0 or c.r.strategy not in DOUBLE: pick = rows[cursor].duplicate()
		preview = _forecast(c.r)
		c.flow.lab.audio.notify("ui_detent")
		c.queue_redraw()
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		if cursor>=0 and pick.is_empty(): c.execute("order_pick %d"%cursor)
		elif not pick.is_empty(): c.execute("order_apply")
	return true

func _fire(c: Variant) -> bool:
	var r: Run = c.r
	if pick.is_empty() or pick==r.actions.eligible(): return false
	if r.strategy==Run.Strategy.VETERANS and r.actions.promotion_block(pick[0]): return false
	var prior := r.p.layers.duplicate()
	var original := r.at(pick[0])
	var empty := r.space()
	if not r.use_strategy(pick): return false
	var hue := Crest.color(r.strategy)
	var notes := PackedStringArray([L.t(r.actions.preview().name)])
	var layer_gains := PackedStringArray()
	for t in P.NAMES.size():
		var delta := r.p.layers[t]-prior[t]
		if delta>0: layer_gains.append(L.t(P.NAMES[t])+" +%d"%delta)
	if r.actions.preview().targets==&"shelf":
		var j: int = pick[1]
		c.offer = j
		c.selected = -1
		c.lights.send(BADGE,c.offer_center(j,r.offers.size()),hue)
		c.lights.stock(c.market_rect(j))
		notes.append(L.fmt(Msg.dock_strategy_stocked,[D[r.offers[j]].name]))
	else:
		for slot: int in pick:
			c.lights.send(BADGE,c.slot_rect(slot).get_center(),hue)
		if r.actions.preview().hook==&"copy" and empty>=8 and r.at(empty)==original:
			c.lights.deliver(c.slot_rect(empty))
		if r.actions.preview().targets==&"shield":
			c.lights.deliver(c.slot_rect(pick[0]))
			c.selected = pick[0] if r.at(pick[0]) else -1
			c.offer = -1
		if r.strategy in Run.Orders.INSTANT:
			notes.append(L.t(r.note))
		else:
			var names := PackedStringArray()
			for slot: int in pick: names.append(L.t(D[r.at(slot)].name))
			notes.append(L.msg("strategy_orders_selected")+"  "+L.list(names))
	if layer_gains.size(): notes.append(L.list(layer_gains))
	r.note = "    ·    ".join(notes)
	c.flow.lab.audio.notify("ui_clasp",1.19)
	return true

func action(c: Variant,op: String,j: int) -> bool:
	var r: Run = c.r
	if r.actions.preview().is_empty() or c.read_only or not r.pending.is_empty(): return false
	if op=="strategy":
		open(r)
		c.dialog.open(Kind.STRATEGY)
		c.flow.lab.audio.notify("ui_page")
	elif c.dialog.kind!=Kind.STRATEGY: return false
	else:
		match op:
			"order_pick":
				_step(r,j)
				c.flow.lab.audio.notify("ui_detent")
			"order_page":
				var next := clampi(page+j,0,maxi(0,(rows.size()-1)/PAGE))
				if next==page: return false
				page = next
				pick = []
				cursor = -1
				preview = ""
				c.flow.lab.audio.notify("ui_page")
			"order_back": _back(r)
			"order_clear":
				if not r.events.has("choice"): return false
				r.actions.reset_assignment()
				r.note = L.msg("dock_strategy_target_cleared")
				c.dialog.close()
				return true
			"order_apply":
				if _fire(c):
					c.dialog.close()
					return true
				open(r)
				return false
	return false

func _status(r: Run) -> String:
	if r.actions.blocked(r.strategy): return L.msg("dock_strategy_this_core_faction_is_restricted_six")
	var a := r.actions.assignment()
	var target: int = r.actions.faction(r.strategy)
	if target>=0:
		var text := L.fmt(Msg.dock_strategy_pieces,[P.NAMES[target],r.p.count_for(target)])
		if r.tactics.get("flipped",false): text += "    ·    "+L.t(r.actions.status(rows))
		return text
	match r.actions.preview().hook:
		&"veterans": return L.msg("strategy_orders_used_here") if r.events.get("done",false) else ""
		&"graduate":
			if r.tactics.get("graduate",false): return L.msg("strategy_orders_graduated")
			for item: Dictionary in r.slots:
				if item.get("pupil",false): return L.t(D[item.id].name)+"    "+graduation(r.actions.graduation())
		&"cross",&"firepower",&"barrier": return L.msg("dock_strategy_base_gun_damage")%roundi(100*r.p.cannon_bonus)
	if not a.is_empty() and a not in r.actions.options(): return L.msg("dock_strategy_loadout_changed_choose_again")
	var status := r.actions.status(rows)
	return "" if status in [Msg.strategy_orders_activate,Msg.strategy_orders_set_target_2] else L.t(status)

func _summary(c: Variant,r: Run) -> void:
	var id := r.strategy
	var card: Dictionary = r.actions.preview()
	var hue := Crest.color(id)
	var tag: int = r.actions.faction(r.strategy)
	var switched: bool = r.tactics.get("flipped",false)
	c.draw_line(Vector2(735,232),Vector2(735,932),Chart.LINE,1.5)
	Chart.glow(c,Vector2(497,323),Vector2(202,164),Color(hue,0.12))
	c.lens.orbit(Vector2(497.,315.),88.,hue,true)
	c.draw_texture_rect(Crest.seal(id),Rect2(432.,250.,130.,130.),false,hue.lerp(Color.WHITE,.48))
	c.mid(268,449,458,card.name,36,WHITE)
	var status := _status(r)
	if status: c.mid(268,493,458,status,21,hue)
	if tag>=0:
		c.label(297,552,Msg.dock_strategy_initial_effect,19,DIM if switched else hue)
		Sheet.paragraph(c,Vector2(297,591),397,card.effect,22,DIM if switched else WHITE,hue,3)
		c.label(297,706,L.fmt(Msg.dock_strategy_after_launching_with,[P.NAMES[tag]]),19,hue)
		Sheet.paragraph(c,Vector2(297,745),397,card.upgrade,22,WHITE if switched else DIM,hue,3)
	else:
		var linked: bool = card.targets in [&"partner",&"reserve"] and not rows.is_empty()
		Sheet.paragraph(c,Vector2(297,551 if linked else 582),397,card.effect,24,WHITE,hue,5)
		if linked:
			_pair(c,r,Vector2(389,747),hue)
			if card.targets==&"reserve":
				Sheet.paragraph(c,Vector2(297,867),397,Msg.dock_strategy_keep_combat_faction_tiers_swap_back,19,DIM,hue,2)
		else:
			var note := Sheet.note(id)
			if id==Run.Strategy.RETEST: note = Forecast.replay_list(r)
			Sheet.paragraph(c,Vector2(297,768),397,note,20,DIM,hue,4)
	if r.uses_defense(): c.lens.defense(Vector2(472.,904.),r.defense)

func _pair(c: Variant,r: Run,p: Vector2,hue: Color) -> void:
	var end := p+Vector2(213,0)
	c.draw_dashed_line(p+Vector2(60,0),end-Vector2(60,0),hue,2.5,8)
	Chart.chevron(c,end-Vector2(64,0),9,hue)
	for j in 2:
		var slot: int = first if j==0 else (-1 if pick.is_empty() else pick.back())
		var center := p if j==0 else end
		Chart.plate(c,Rect2(center-Vector2(53,53),Vector2(106,106)),Chart.INK,hue if slot>=0 else Chart.LINE,10)
		if slot<0:
			c.draw_line(center-Vector2(14,0),center+Vector2(14,0),DIM,2)
			c.draw_line(center-Vector2(0,14),center+Vector2(0,14),DIM,2)
		else:
			c.art.paint(c,c.offset,r.at(slot),center,83,r.tags(slot))
			c.mid(center.x-98,center.y+85,196,D[r.at(slot)].name,19,WHITE)

func _headline(r: Run) -> String:
	match r.actions.preview().targets:
		&"shelf": return Msg.dock_strategy_choose_a_shop_module if first>=0 else Msg.dock_strategy_choose_a_module_to_trade
		&"procure": return Msg.strategies_requisition
		&"reserve",&"partner":
			if first>=0:
				if r.actions.preview().targets==&"partner": return Msg.dock_strategy_select_a_new_partner
				return Msg.dock_strategy_select_a_relief_module_in_cargo
			return Msg.dock_strategy_choose_a_fitted_module
		&"pair": return Msg.dock_strategy_select_a_pair
		&"owned": return Msg.dock_strategy_select_a_standard_module if r.actions.preview().hook==&"prism" else Msg.dock_strategy_select_a_pickup_stacker
		&"slot":
			if r.actions.preview().hook==&"graduate": return Msg.dock_strategy_select_a_standard_module
		&"shield": return Msg.dock_strategy_select_a_standard_module_in_a
	return Msg.dock_strategy_target

static func graduation(info: Dictionary) -> String:
	if info.wave>15: return L.msg("lessons_late")%info.remaining
	return L.msg("lessons_ready")%[info.remaining,info.wave]

static func medal_effect(r: Run,info: Dictionary) -> String:
	if info.blocked: return L.t(info.blocked)
	var n: int = info.model
	var d: Dictionary = D[n]
	if n==79: return L.msg("medal_tide")%[d.amount,d.elite_amount]
	if n==39: return L.msg("medal_intercept")%[d.amount,d.elite_amount,d.also_amount,d.also_amount*2]
	if d.has("elite_cd"): return L.msg("medal_cooldown")%[d.cd/60.,d.elite_cd/60.]
	var lines := PackedStringArray([L.msg("standard")+"    "+L.effect(n),L.msg("build_panel_elite")+"    "+L.effect(n,true)])
	if n==115: lines.append(L.module_text(n,"note"))
	if d.has("requires") and not r.p.active(d.requires):
		lines.append(L.fmt(Msg.medal_needs,[P.NAMES[d.requires]]))
	elif d.has("target") and r.stack_targets(n).is_empty():
		lines.append(L.msg("medal_no_target"))
	elif n==125 and not r.partners(n).any(func(i: int) -> bool:
			var partner: Dictionary = D[r.at(i)]
			return partner.has("target") and not partner.has("when") and not partner.get("hybrid",false)):
		lines.append(L.msg("medal_needs_partner"))
	return "\n".join(lines)

# The confirmation line is calculated only when the target changes. Never
# resolve a random roll or inspect the next random draw in the player's run.
func _forecast(r: Run) -> String:
	if pick.is_empty(): return ""
	var info := r.actions.forecast(pick)
	if r.strategy==Run.Strategy.VETERANS: return medal_effect(r,info)
	if r.strategy==Run.Strategy.GRADUATE: return graduation(info)
	if info.has("line"): return L.t(info.line)
	if info.has("stock"): return L.fmt(Msg.dock_strategy_stock_of_random_combat_modules,[info.stock,P.NAMES[pick[0]]])
	if info.has("models"):
		var lost := Forecast.lost_badges(r,pick[0])
		if lost: return lost
		var names := PackedStringArray()
		for m: int in info.models: names.append(L.t(D[m].name))
		return L.msg("dock_strategy_possible_replacements")+"    "+L.list(names)
	if info.has("limit"): return L.msg("dock_strategy_up_to_triggers_this_wave")%info.limit
	if info.has("time_layers"): return L.msg("dock_strategy_chronos_stacks")%info.time_layers
	if info.has("tags"):
		var targets := PackedStringArray()
		for t: int in info.tags: targets.append(L.t(P.NAMES[t]))
		return L.msg("dock_strategy_stacks_for")+"    "+L.list(targets) if targets.size() else L.msg("dock_strategy_no_trigger_with_this_pairing")
	if info.has("relief"): return L.fmt(Msg.dock_strategy_launch_stacks_takes_over,[info.relief,D[r.at(pick[1])].name])
	if info.has("extra"): return L.msg("dock_strategy_extra_launch_stacks")%info.extra if info.extra else L.msg("dock_strategy_no_extra_stacks_with_this_loadout")
	var labels := PackedStringArray()
	for tag: int in info.gains: labels.append(L.t(P.NAMES[tag])+" +%d"%info.gains[tag])
	return L.list(labels) if labels.size() else L.msg("dock_strategy_no_extra_stacks_with_this_loadout")

func _row(c: Variant,r: Run,j: int) -> void:
	var a: Array = rows[j]
	var k := j%PAGE
	var box := Rect2(771+426*(k%2),310+99*(k/2),406,84)
	var center := box.position+Vector2(47,42)
	var selected := a==pick
	var hovered: bool = c.zone(box,"order_pick %d"%j)
	var reason := r.actions.promotion_block(a[0]) if r.strategy==Run.Strategy.VETERANS else ""
	var hue := DIM if reason else Crest.color(r.strategy)
	Chart.row(c,box,hue,selected,hovered or cursor==j)
	var slot: int = a.back()
	var title := ""
	var desc := ""
	if r.actions.preview().targets==&"procure":
		title = L.msg("dock_strategy_random_combat_module")
		desc = L.msg("dock_strategy_cost_credit")
	elif r.actions.preview().targets==&"shelf" and first>=0:
		var n := r.offers[slot]
		if n: c.art.paint(c,c.offset,n,center,59,r.offer_tags(slot))
		c.label(center.x+47,center.y+8,D[n].name if n else Msg.dock_strategy_empty_slot,23,WHITE,205)
		c.mid(box.end.x-84,center.y+8,49,"%02d"%(slot+1),19,hue if selected else DIM)
		if selected: c.lens.nav_mark(box.end-Vector2(26,42),"apply",hue,30.,true)
		return
	elif r.actions.preview().targets==&"pair":
		for i in 2:
			var pos := center+Vector2(i*56-10,0)
			c.art.paint(c,c.offset,r.at(a[i]),pos,56,r.tags(a[i]))
		center.x += 44
		title = L.t(Run.PART[slot/2])
		desc = L.t(D[r.at(a[0])].name)+" + "+L.t(D[r.at(slot)].name)
	else:
		var n := r.at(slot)
		c.art.paint(c,c.offset,n,center,64,r.tags(slot))
		title = L.t(D[n].name)
		desc = Dialog.berth(slot)+"    ·    "+(L.msg("build_panel_elite") if r.slots[slot].elite else L.msg("build_panel_tier")%L.ROMAN[D[n].tier])
	var w := box.end.x-center.x-68
	if reason: desc = L.t(reason)
	c.label(center.x+47,center.y-5,title,22,DIM if reason else WHITE,w)
	c.label(center.x+47,center.y+26,desc,18,hue if selected else DIM,w)
	if selected: c.lens.nav_mark(box.end-Vector2(26,42),"apply",hue,30.,true)

func _apply_key(c: Variant,r: Run) -> void:
	var over: bool = c.zone(APPLY,"order_apply")
	var held: bool = over and c.pressed=="order_apply"
	c.lens.channel(APPLY,c.lens.AMBER,over,held)
	c.lens.nav_mark(APPLY.end-Vector2(43.,APPLY.size.y*.5),"apply",c.lens.AMBER,41.,over)
	var center := APPLY.get_center()+Vector2(0,4 if held else 0)
	var width := APPLY.size.x-178
	var cost: int = r.actions.preview().cost
	if not cost:
		c.mid(center.x-width/2,center.y+8,width,r.actions.verb(),24,WHITE)
		return
	# Center the caption and price as one unit between the release jaws.
	var title := L.msg("dock_strategy_activate")
	var price := 44+Type.body().get_string_size(str(cost),HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
	var span := minf(width-price,Type.body().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x)
	var x := center.x-(span+price)/2
	c.label(x,center.y+8,title,24,WHITE,span)
	Chart.coin(c,Vector2(x+span+25,center.y),GOLD)
	c.label(x+span+44,center.y+8,str(cost),24,GOLD)

# With no target list, give the strategy itself the full projection.
func _overview(c: Variant,r: Run) -> void:
	var card := r.actions.preview()
	var tag := r.actions.faction(r.strategy)
	var hue := Crest.color(r.strategy)
	var at := Vector2(551.,555.)
	c.lens.orbit(at,184.,hue,true)
	c.draw_texture_rect(Crest.seal(r.strategy),Rect2(at-Vector2.ONE*128.,Vector2.ONE*256.),false,hue.lerp(WHITE,.51))
	if tag>=0:
		var pin := at+Vector2(134.,126.)
		c.draw_circle(pin,51.,c.lens.DEEP)
		c.lens.badge(tag,pin,91.)
	var y := 396. if tag>=0 else 459.
	c.lens.title(Vector2(866.,y),card.name,59,765.)
	var status := _status(r)
	if status: c.lens.write(Vector2(869.,y+58.),status,24,792.,hue)
	c.lens.beam(Vector2(870.,y+92.),Vector2(1684.,y+92.),1.6,Color(hue,.68),Color(hue,.0))
	var switched: bool = r.tactics.get("flipped",false)
	var at_text := Vector2(869.,y+165.)
	Sheet.paragraph(c,at_text,769.,card.effect,30,DIM if switched else WHITE,hue,3)
	if tag>=0:
		var next := L.fmt(Msg.dock_strategy_after_launching_with,[P.NAMES[tag]])
		c.lens.write(at_text+Vector2(0.,120.),next,22,762.,hue)
		Sheet.paragraph(c,at_text+Vector2(0.,171.),769.,card.upgrade,27,WHITE if switched else DIM,hue,3)
	if active(r) and not r.actions.blocked(r.strategy):
		var reason := r.actions.idle(rows)
		if L.t(reason)!=status:
			Sheet.paragraph(c,at_text+Vector2(0.,320. if tag>=0 else 136.),769.,reason,22,DIM,hue,2)
	if r.uses_defense(): c.lens.defense(at+Vector2(-24.,286.),r.defense)

func draw(c: Variant) -> void:
	var r: Run = c.r
	if rows.is_empty():
		_overview(c,r)
	else:
		_summary(c,r)
		c.label(778,268,_headline(r),26,WHITE,557)
		if first>=0: c.btn(1386,231,192,52,Msg.dock_strategy_choose_again,"order_back",MINT)
		for j in range(page*PAGE,mini(rows.size(),(page+1)*PAGE)): _row(c,r,j)
		var disabled := not pick.is_empty() and r.strategy==Run.Strategy.VETERANS and not r.actions.promotion_block(pick[0]).is_empty()
		if preview and r.strategy==Run.Strategy.VETERANS:
			Sheet.paragraph(c,Vector2(778,718),807,preview,21,DIM if disabled else WHITE,GOLD if disabled else MINT,5)
		elif preview: c.label(778,832,preview,21,MINT,807)
		if rows.size()>PAGE:
			c.btn(772,860,113,54,Msg.dock_strategy_previous,"order_page -1",MINT,false,page>0)
			c.mid(887,896,103,"%d / %d"%[page+1,ceili(float(rows.size())/PAGE)],20,DIM)
			c.btn(992,860,113,54,Msg.dock_strategy_next,"order_page 1",MINT,false,(page+1)*PAGE<rows.size())
		if not pick.is_empty() and disabled: c.mid(1226,903,361,Msg.medal_unavailable,24,DIM)
		elif not pick.is_empty() and pick!=r.actions.eligible():
			_apply_key(c,r)
		elif not pick.is_empty(): c.mid(1226,903,361,Msg.strategy_orders_selected,24,GOLD)
	if r.actions.can_clear():
		c.btn(1055,130,218,54,Msg.dock_clear,"order_clear",DIM)
