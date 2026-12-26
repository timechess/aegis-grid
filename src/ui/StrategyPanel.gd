extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# Painted inside BanPanel so the roster, restriction sheet and selection
# share a single coordinate space in solo, autovoyage and the team lobby.
const L := preload("FlightText.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const S := Run.Strategy
const Console := preload("PortConsole.gd")
const Crest := preload("StrategyMarks.gd")
const Chart := preload("StarChart.gd")
const E := preload("EffectText.gd")
const Room := preload("res://src/coop/Room.gd")
const WHITE := Color("e7f7ff")
const DIM := Color("94b2ca")
const MINT := Color("81d4ff")
const GOLD := Chart.GOLD
const RED := Color("ff9383")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const POOL := Rect2(1266,34,351,58)
const BACK := Rect2(1640,34,214,58)
const OK := Rect2(1292,944,562,82)
const PASS := Rect2(932,955,310,64)
const GRID_COLS := 3
static var ids := S.candidates([])
var focus := 1
var hovered := 0
var wins := PackedInt32Array()

func reset(counts := PackedInt32Array()) -> void:
	wins = counts.duplicate()
	wins.resize(S.CARDS.size())
	focus = 1
	hovered = 0

# These are physical selector positions. Retired strategy IDs are kept in
# saves, never exposed as missing keys on the panel.
static func serial(id: int) -> String:
	return "%02d"%(ids.find(id)+1)

static func cell(id: int) -> Rect2:
	var index := ids.find(id)
	return Rect2(66+397*(index%GRID_COLS),240+98*(index/GRID_COLS),381,91)

static func note(id: int) -> String:
	return S.CARDS[id].note

static func paragraph(c: Control,pos: Vector2,w: float,body: String,pt: int,ink: Color,accent: Color,rows: int) -> void:
	var lines := E.effect_lines(body,w,pt)
	while lines.size()>rows and pt>16:
		pt -= 1
		lines = E.effect_lines(body,w,pt)
	for j in lines.size():
		E.amounts(c,pos+Vector2(0,j*(pt+10)),lines[j],pt,ink,accent)

func _point(point: Vector2) -> int:
	for id: int in ids:
		if cell(id).has_point(point): return id
	return 0

func _commit(c: Variant) -> void:
	if c.team:
		var coop: Variant = c.flow.coop
		var room: Room = coop.party.room
		if room.strategy_turn()!=coop.me or room.strategy_owner(focus): return
		coop.party.action("strategy",[focus])
	elif c.run.choose_strategy(focus):
		c.run.tactics.frame = S.frame(wins[focus])
		c.close(true)

func _pass(c: Variant) -> void:
	if c.team and c.flow.coop.party.room.can_pass(c.flow.coop.me):
		c.flow.coop.party.action("pass")

func handle(c: Variant,event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var index := ids.find(focus)
		var pick := hovered
		hovered = 0
		match event.keycode:
			KEY_LEFT: focus = ids[posmod(index-1,ids.size())]
			KEY_RIGHT: focus = ids[posmod(index+1,ids.size())]
			KEY_UP: focus = ids[posmod(index-GRID_COLS,ids.size())]
			KEY_DOWN: focus = ids[posmod(index+GRID_COLS,ids.size())]
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if pick and pick!=focus: focus = pick
				else: _commit(c)
			KEY_P: _pass(c)
			KEY_TAB: c.view_pool()
			KEY_ESCAPE:
				if c.team: c.flow.coop.execute("confirm")
				else: c.view_pool()
		if ids[index]!=focus: c.flow.lab.audio.notify("ui_detent")
	elif event is InputEventMouse:
		c.pointer = event.position-c.offset
		hovered = _point(c.pointer)
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if hovered:
				focus = hovered
				c.flow.lab.audio.notify("ui_detent")
			elif POOL.has_point(c.pointer): c.view_pool()
			elif BACK.has_point(c.pointer):
				if c.team: c.flow.coop.execute("confirm")
				else: c.close(false)
			elif PASS.has_point(c.pointer): _pass(c)
			elif OK.has_point(c.pointer): _commit(c)
	c.queue_redraw()

func _strip(c: Variant,room: Room,me: int) -> void:
	if room:
		var seats: Array = room.s.draft.turns.duplicate()
		for id: int in room.s.order:
			if id not in seats: seats.append(id)
		var dx := 1798.0/seats.size()
		for k in seats.size():
			var id: int = seats[k]
			var p: Dictionary = room.s.pilots[id]
			var turn := id==room.strategy_turn()
			var tone := MINT if turn else (Crest.color(p.strategy) if p.strategy else DIM)
			var x := 66+dx*k
			c.draw_rect(Rect2(x,142,dx-10,74),Color(tone,0.13 if turn else 0.055))
			c.draw_rect(Rect2(x,142,4,74),tone)
			if p.strategy: Crest.paint(c,p.strategy,Vector2(x+44,179),53,Color.WHITE,p.frame)
			else: c.label(x+7,191,"%02d"%(k+1),30,tone,70,CENTER)
			c.label(x+88,173,p.name+(L.msg("strategy_panel_me") if id==me else ""),22,WHITE,dx-119)
			var status := Msg.strategy_panel_picking if turn else (Msg.strategy_panel_passed if id in room.s.draft.passed else Msg.strategy_panel_waiting)
			c.label(x+88,202,S.CARDS[p.strategy].name if p.strategy else status,18,tone,dx-119)
		return
	c.label(66,189,Msg.strategy_panel_available_core_factions,25,WHITE,179)
	var x := 265
	for t in 6:
		if t in c.run.bans: continue
		c.badge(t,x,151,53,Color(E.ACCENT[t]))
		c.label(x+65,188,Run.P.NAMES[t],23,WHITE,167)
		x += 249
	c.label(1035,188,Msg.strategy_panel_restricted_allied_factions,23,DIM,185)
	x = 1222
	for t: int in c.run.bans:
		if t<6: continue
		c.badge(t,x,157,43,Color(E.ACCENT[t]))
		c.label(x+49,186,Run.P.NAMES[t],19,DIM,104)
		x += 160
	c.draw_line(Vector2(66,216),Vector2(1854,216),Chart.LINE)

func _tile(c: Variant,id: int,room: Room) -> void:
	var selected := id==focus
	var over := id==hovered
	var owned := room.strategy_owner(id) if room else 0
	var card: Dictionary = c.run.actions.preview(id)
	var blocked: bool = c.run.actions.blocked(id)
	var hue := Crest.color(id)
	var b := cell(id)
	var x := b.position.x
	var y := b.position.y
	var faded := owned or blocked
	var arm := b.position+Vector2(2,45)
	var line := MINT if selected or over else Color("365573")
	var port: Console = c.marks
	# A continuous bank of levers. The fixed luminous stop remains on the
	# chosen lever while the moving reticle on the right previews a neighbour.
	port.film(b,Color("182938"),Color("07101b"))
	port.film(b.grow(-2),Color("0d1b2b"),Color("060e19"))
	var amount := 0.40 if selected else (0.22 if over else 0.075)
	port.film(b.grow(-3),Color(MINT,amount),Color(MINT,amount*0.1),true)
	port.edge(b.position,Vector2(b.end.x-9,y),Color(line,0.85 if selected else 0.43),1.5)
	port.edge(arm-Vector2(0,29),arm+Vector2(0,29),line,3 if selected else 1.6)
	port.edge(b.end-Vector2(0,71),b.end-Vector2(0,22),line,1.8)
	if selected:
		port.pointer(arm+Vector2(12,0),9,MINT)
		port.frame_light(Vector2(x+9,y+90),b.end-Vector2(13,1),MINT)
		port.halo(arm,54,Color(MINT,0.57))
		port.halo(b.end-Vector2(10,1),58,Color(MINT,0.31),1.8)
	if over:
		port.tick(b.end-Vector2(0,45),5.5,8,port.FROST)
		port.halo(b.end-Vector2(0,45),38,Color(MINT,0.62))
	port.flush()
	var grade := S.frame(wins[id])
	var shown: int = room.s.pilots[owned].frame if owned else grade
	Crest.paint(c,id,b.position+Vector2(56,45),67,Color(1,1,1,0.67 if faded else 1.0),shown)
	var defense: bool = c.run.uses_defense()
	var specialized: bool = c.run.actions.faction(id)>=0
	var metadata := defense or specialized or owned
	c.label(x+111,y+(39 if metadata else 54),card.name,25,DIM if owned else WHITE,239)
	if owned:
		Chart.check_mark(c,Vector2(x+122,y+64),DIM)
		c.label(x+147,y+71,room.s.pilots[owned].name,19,DIM,207)
		return
	if defense:
		var p := Vector2(x+122,y+64)
		c.draw_polyline(PackedVector2Array([p+Vector2(-10,9),p+Vector2(-10,-9),p+Vector2(-5,-9),p+Vector2(-5,-3),p+Vector2(4,-3),p+Vector2(4,-9),p+Vector2(10,-9),p+Vector2(10,9),p+Vector2(-10,9)]),hue,2)
		c.label(x+145,y+71,str(card.defense),20,hue,57)
	if specialized:
		var left := x+(214 if defense else 111)
		c.badge(c.run.actions.faction(id),left,y+50,28,RED if blocked else hue)
		c.label(left+34,y+71,"!" if blocked else "×6",21,RED if blocked else hue,42)
	port.stamp_id(Vector2(x+330,y+71),serial(id),17,MINT if selected else DIM)

func _defense(c: Variant,points: int,hue: Color,compact: bool) -> void:
	# The same 32 physical divisions appear on all readings. Faction orders
	# reserve a second description block, so their scale fits under the name.
	var port: Console = c.marks
	var gap := 8.4 if compact else 15.2
	var base := Vector2(1542,373) if compact else Vector2(1336,701)
	if not compact:
		c.label(1328,676,L.msg("strategy_panel_max_defense")%points,22,hue,350)
		port.stamp_id(Vector2(1670,675),Lex.legend("def_cap"),17,DIM,147,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in S.MAX_DEFENSE:
		var p := base+Vector2(gap*i,0)
		var height := (12 if i%4==0 else 9) if compact else 25
		port.edge(p,p+Vector2(0,height),hue if i<points else port.EDGE,gap*0.56)
		if not compact:
			var mark := p+Vector2(gap*0.5,34)
			port.edge(mark,mark+Vector2(0,9 if i%4==3 else 4),port.SCALE,1.1)
			if i%4==3: port.stamp_id(mark+Vector2(-21,34),"%02d"%(i+1),16,DIM,42,CENTER)
	port.flush()

func _detail(c: Variant,id: int,room: Room) -> void:
	var card: Dictionary = c.run.actions.preview(id)
	var hue := Crest.color(id)
	var tag: int = c.run.actions.faction(id)
	var blocked: bool = c.run.actions.blocked(id)
	var rect := Rect2(1292,240,562,679)
	var port: Console = c.marks
	var scan := smoothstep(0.04,0.56,c.elapsed)
	port.film(rect,Color("132a40"),Color("060d16"))
	port.edge(rect.position,rect.position+Vector2(562,0),port.EDGE,2)
	port.rule(1292,240,562,hue,0.21)
	port.rule(1292,919,562,port.EDGE)
	port.edge(Vector2(1292,253),Vector2(1292,906),port.EDGE,1.4)
	var center := Vector2(1418,352)
	port.collar(center,94,hue,-0.53*(1-scan))
	port.flush()
	var owner := room.strategy_owner(id) if room else 0
	var grade: int = room.s.pilots[owner].frame if owner else S.frame(wins[id])
	Crest.paint(c,id,center,109,Color.WHITE,grade)
	port.stamp_id(Vector2(1541,274),Lex.legend("cmd")+serial(id),18,MINT)
	c.label(1540,322,card.name,34,WHITE,293)
	var mode := L.t(Msg.dock_strategy_active if card.active else Msg.strategy_orders_passive)
	if c.run.uses_defense():
		if tag>=0: mode += "    ·    "+L.msg("strategy_panel_max_defense")%card.defense
		_defense(c,card.defense,hue,tag>=0)
	c.label(1541,356,mode,19,hue,295)
	if owner and owner!=c.flow.coop.me:
		c.label(1541,419,L.msg("strategy_panel_taken")+"    "+room.s.pilots[owner].name,20,DIM,287)
	elif wins[id]>0:
		Chart.trophy(c,Vector2(1555,412),GOLD)
		c.label(1583,419,str(wins[id]),22,GOLD,240)
	c.draw_line(Vector2(1324,460),Vector2(1822,460),Color(hue,0.33))
	c.label(1328,502,Msg.dock_strategy_initial_effect if tag>=0 else (Msg.strategy_panel_activate_at_the_dock if card.active else Msg.strategy_panel_automatic),21,hue)
	paragraph(c,Vector2(1328,548),490,card.effect,26,WHITE,hue,3)
	if tag>=0:
		c.badge(tag,1326,630,37,Color(E.ACCENT[tag]))
		c.label(1375,657,L.fmt(Msg.dock_strategy_after_launching_with,[Run.P.NAMES[tag]]),21,hue,444)
		paragraph(c,Vector2(1328,704),490,card.upgrade,24,WHITE,hue,3)
	c.draw_line(Vector2(1324,803),Vector2(1822,803),Chart.LINE)
	var hint := Msg.strategy_panel_this_core_faction_is_restricted_you if blocked else note(id)
	paragraph(c,Vector2(1328,847),490,hint,20,RED if blocked else DIM,RED if blocked else hue,2)

func draw(c: Variant) -> void:
	var room: Room = c.flow.coop.party.room if c.team else null
	var me: int = c.flow.coop.me if room else 0
	if room and room.s.stage!="strategy": return
	var my_turn := not room or room.strategy_turn()==me
	var shown := hovered if hovered else focus
	var taken := room and room.strategy_owner(shown)>0
	c.label(114,76,Msg.dock_strategy,39,WHITE,270)
	if room:
		var left := ceili(room.remaining()/1000.0)
		c.label(402,78,"%02d s"%left,29,RED if left<=5 else GOLD,118)
		if my_turn:
			Chart.turn_signal(c,Vector2(549,68),216,c.flow.coop.clock-c.flow.coop.since,c.flow.lab.steady)
		c.label(553,77,Msg.bounty_cue_your_turn if my_turn else L.fmt(Msg.strategy_panel_is_picking,[room.s.pilots[room.strategy_turn()].name]),23,MINT if my_turn else DIM,441)
	c.marks.key(BACK,DIM,false,BACK.has_point(c.pointer))
	c.label(BACK.position.x,72,Msg.relay_console_leave_room if room else Msg.pilot_flow_return,22,WHITE,BACK.size.x,CENTER)
	c.marks.key(POOL,MINT,false,POOL.has_point(c.pointer))
	c.label(1266,72,Msg.factions_this_run,22,MINT,351,CENTER)
	_strip(c,room,me)
	for id: int in ids: _tile(c,id,room)
	_detail(c,shown,room)
	if room:
		c.label(66,997,Msg.strategy_panel_unique_picks_pass_once_to_go,21,DIM,839)
	else:
		for j in 2:
			var p := Vector2(78+j*180,967)
			var ink := Color(Crest.INK[j])
			c.draw_colored_polygon(PackedVector2Array([p,p+Vector2(24,0),p+Vector2(24,28-9*j),p+Vector2(12,19+10*j),p+Vector2(0,28-9*j)]),ink)
			c.label(p.x+39,989,Msg.strategy_panel_active if j==0 else Msg.strategy_panel_passive,21,ink,120)
		c.label(475,991,Msg.strategy_panel_pick_one_for_the_run_use,21,DIM,766)
	if room and room.can_pass(me):
		c.marks.key(PASS,MINT,false,PASS.has_point(c.pointer))
		c.label(PASS.position.x,996,Msg.strategy_panel_pass,22,MINT,PASS.size.x,CENTER)
	var available := my_turn and not taken and shown==focus
	c.marks.release_key(OK,OK.has_point(c.pointer),false,available)
	if available:
		c.label(1384,984,L.fmt(Msg.strategy_panel_select,[S.CARDS[focus].name]),26,WHITE,378,CENTER)
		c.marks.stamp_id(Vector2(1384,1008),Lex.legend("commit")+serial(focus),16,MINT,378,CENTER)
	else:
		var hint := Msg.strategy_panel_already_taken if taken else Msg.strategy_panel_click_a_card_to_select_it
		c.label(1384,996,hint if my_turn else Msg.strategy_panel_waiting_for_crew,24,DIM,378,CENTER)
