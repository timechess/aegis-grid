extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const CHANGE := Rect2(461,900,536,69)
var practice := preload("res://src/training/PracticeReadout.gd").new()
const CampaignText := preload("res://src/ui/CampaignText.gd")

# Shared by combat, port and deep-space supplies. Only a solo flight pauses.
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const Chart := preload("StarChart.gd")
const Dial := preload("DefenseDial.gd")
const L := Chart.L
const Glass := preload("port/OpticalDesk.gd")
var glass := Glass.new()
const Text := preload("EffectText.gd")
const Effects := preload("PactEffects.gd")
const ICONS := preload("res://src/render/FactionBadges.gd").BADGES
const WHITE := Chart.WHITE
const DIM := Chart.DIM
const MINT := Chart.MINT
const GOLD := Chart.GOLD
const LINE := Chart.LINE
const VIEW := Vector2(1920,1080)
const R := Vector2.RIGHT
const D := Vector2.DOWN
const PACT := 18
const SHIP := Vector2(242,417)
const BUTTONS := [Rect2(1079,900,323,69),Rect2(1422,900,334,69),Rect2(164,900,260,69)]
var flow: Control
var confirm_abandon := false
var run: Run
var p: P
var art := preload("ModuleArt.gd").new()
var model := preload("res://src/render/Starfighter.gd").new()
var factions: Array[int] = []
var cargo: Array[int] = []
var entries: Array[int] = []
var focus := -1
var choice := 0
var pointer := Vector2.INF
var offset: Vector2:
	get: return (size-VIEW)*0.5
var refresh := 0.0

func _ready() -> void:
	glass.mount(self)
	mouse_filter = MOUSE_FILTER_IGNORE
	model.showroom = true
	var film := ShaderMaterial.new()
	film.shader = preload("bridge/hull.gdshader")
	film.set_shader_parameter("schematic",.9)
	model.material = film
	add_child(model)
	model.set_process(false)
	model.scale = Vector2.ONE*1.92
	resized.connect(_layout)
	_layout()
	hide()

func _layout() -> void:
	model.position = offset+(Vector2(1410,334) if flow and flow.lab.training else SHIP)
	model.set_preview(0.0,0.0)

func open() -> void:
	if not flow.wave_cue.clearing: flow.wave_cue.finish()
	run = flow.lab.campaign
	confirm_abandon = false
	p = run.p if run else flow.lab.duel.pacts
	factions.clear()
	cargo.clear()
	entries.clear()
	if run:
		for i in PACT:
			if not run.at(i): continue
			if i>=8:
				if not run.owns_slot(i): continue
				cargo.append(i)
			entries.append(i)
	for t in P.NAMES.size():
		if p.effect_active(t):
			factions.append(t)
			entries.append(PACT+t)
	focus = PACT+factions.front() if factions else (-1 if entries.is_empty() else entries.front())
	choice = 0
	pointer = Vector2.INF
	glass.sky.visible = flow.lab.halted
	if glass.sky.visible: glass.begin(flow.bridge,flow.lab.steady,flow.lab.economy)
	else: glass.steady = true
	model.visible = not flow.lab.training or factions.is_empty()
	_layout()
	show()
	if flow.coop.visible: flow.coop.cover_flight(true)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()
	flow.queue_redraw()

func close() -> void:
	if not visible: return
	hide()
	if flow.coop.visible: flow.coop.cover_flight(false)
	run = null
	p = null
	flow.queue_redraw()

func _process(dt: float) -> void:
	if not visible or flow.settings.visible: return
	if glass.sky.visible:
		glass.advance(dt)
		return
	if not flow.coop.visible: return
	# A multiplayer room can still advance counters behind the manifest.
	refresh -= dt
	if refresh<=0:
		refresh = 0.1
		queue_redraw()

func button(i: int) -> Rect2:
	return Rect2(BUTTONS[i].position+offset,BUTTONS[i].size)

func _act(i: int) -> void:
	if run and run.rush and i==1 and not confirm_abandon:
		confirm_abandon = true
		queue_redraw()
		return
	confirm_abandon = false
	if i==2:
		choice = 0
		pointer = Vector2.INF
		flow.settings.open()
		return
	close()
	if flow.coop.visible:
		if i: flow.coop.execute("confirm")
	elif flow.modes.visible:
		if i: flow.modes.back()
	elif flow.dock.visible:
		if i: flow.dock.execute("exit")
	else:
		flow._choose(i)

func _buttons() -> int:
	return 3 if flow.lab.halted else 2

func _entry(i: int) -> Rect2:
	if i<8: return Rect2(435+290*(i%2),225+103*(i/2),277,92)
	if i<PACT: return Rect2(342+cargo.find(i)*66,636,62,80)
	var k := factions.find(i-PACT)
	if factions.size()<=8:
		var step := minf(105.,472./maxi(factions.size(),1))
		var y := 227.+k*step
		var drift := 51.*cos(k*PI/maxi(1,factions.size()-1))
		return Rect2(1116.+drift,y+minf(111.,(464.-factions.size()*step)*.5),634.-drift,step)
	var rows := (factions.size()+1)/2
	return Rect2(1055+368*(k/rows),220+54*(k%rows),343,54)

func handle(event: InputEvent) -> void:
	if run and run.rush and event.is_pressed() and not event.is_echo():
		var inspect: bool = event is InputEventKey and event.keycode in [KEY_C,KEY_SPACE]
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			inspect = CHANGE.has_point(event.position-offset)
		if inspect:
			confirm_abandon = false
			flow.contracts.inspect_run(run.rush.contracts,run.rush.risk)
			return
	if flow.lab.training and event.is_pressed() and not event.is_echo():
		var change: bool = event is InputEventKey and event.keycode==KEY_T
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			change = CHANGE.has_point(event.position-offset)
		if change:
			close()
			flow.desk.open()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		pointer = Vector2.INF
		match event.keycode:
			KEY_ESCAPE,KEY_BACKSPACE: _act(0)
			KEY_LEFT,KEY_RIGHT:
				confirm_abandon = false
				choice = 1 if choice==0 else 0
			KEY_TAB:
				if _buttons()==3: choice = 2 if choice!=2 else 0
			KEY_UP,KEY_DOWN:
				_step(-1 if event.keycode==KEY_UP else 1)
			KEY_ENTER,KEY_KP_ENTER: _act(choice)
			KEY_SPACE:
				if not flow.coop.visible: _act(choice)
	elif event is InputEventMouse:
		# A press in Settings can close that panel before its release reaches us.
		if event is InputEventMouseButton and not event.pressed: return
		pointer = event.position-offset
		var click := event is InputEventMouseButton
		if click and event.button_index==MOUSE_BUTTON_RIGHT:
			_act(0)
			return
		if click and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_step(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		else:
			for i in _buttons():
				if not BUTTONS[i].has_point(pointer): continue
				choice = i
				if i!=1: confirm_abandon = false
				if click and event.button_index==MOUSE_BUTTON_LEFT: _act(i)
				break
			for i in entries:
				if _entry(i).has_point(pointer):
					focus = i
					break
	queue_redraw()

func _step(delta: int) -> void:
	if entries: focus = entries[posmod(entries.find(focus)+delta,entries.size())]

func _label(x: float,y: float,s: String,pt := 24,ink := WHITE,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	L.draw(self,Glass.Face.display() if pt>=27 else Glass.Face.body(),Vector2(x,y),s,align,w,pt,ink)

func _icon(t: int,center: Vector2,side: int,ink: Color) -> void:
	draw_texture_rect(ICONS[t],Rect2(center-Vector2.ONE*side*0.5,Vector2.ONE*side),false,ink)

func _source() -> String:
	if not run:
		return L.t(Msg.build_panel_training if flow.lab.training else Msg.build_panel_flight_school)
	var route: String = Run.Voyage.ROUTES[run.mode]
	if run.cooperative and run.mode==Run.Mode.STANDARD: route = Msg.build_panel_co_op_voyage
	var stage := L.msg("build_panel_wave")%run.wave
	if run.rush: stage = L.msg("mode_panel_streak")%run.rush.cleared
	elif run.survival: stage = L.msg("build_panel_wave")%Run.Survival.wave(run)
	return L.t(route)+"    /    "+stage

func _header() -> void:
	glass.title(Vector2(163,133),Msg.build_panel_ship_loadout,47,282. if L.english else 219.)
	glass.beam(Vector2(165.,162.),Vector2(1770.,162.),1.5,Color(glass.ICE,.46),Color(glass.ICE,.0))
	glass.spark(Vector2(165.,162.),glass.ICE,.81)
	_label(463 if L.english else 393,134,_source(),24,MINT,673)
	if flow.coop.visible:
		var room: Variant = flow.coop.party.room
		var time: int = room.remaining()
		var handle_text: String = room.s.pilots[flow.coop.me].name
		draw_string(Chart.FONT,Vector2(1110,136),handle_text,HORIZONTAL_ALIGNMENT_RIGHT,375,L.fitted(Chart.FONT,handle_text,375,25),DIM)
		if room.s.stage=="boss" and room.reserve():
			Dial.draw(self,Vector2(1529,137),time,room.reserve(),1.,0,true)
		elif time>0:
			var t := ceili(time/1000.0)
			_label(1580,138,"%02d:%02d"%[t/60,t%60],30,GOLD,176,HORIZONTAL_ALIGNMENT_RIGHT)
	elif flow.lab.halted:
		if run and run.uses_defense():
			Dial.draw(self,Vector2(1310,137),run.clock_left(flow.lab.tick),run.final_reserve,1.0,run.defense,true)
		_label(1434,138,Msg.pilot_flow_paused,29,GOLD,321,HORIZONTAL_ALIGNMENT_RIGHT)
	if not flow.lab.training:
		var amount := entries.size()-cargo.size()-factions.size()
		_label(164,209,Msg.build_panel_fitted_modules,26)
		_label(847,209,"%d  /  8"%amount,25,MINT,150,HORIZONTAL_ALIGNMENT_RIGHT)
	_label(1064,209,Msg.build_panel_active_factions,26)
	_label(1576,209,str(factions.size()),25,MINT,180,HORIZONTAL_ALIGNMENT_RIGHT)
	glass.beam(Vector2(1030,185),Vector2(1030,703),1.3,Color(glass.ICE,.22),Color(glass.ICE,0.))

func _rig() -> void:
	if flow.lab.training:
		if flow.lab.sector: practice.paused(self,flow.lab.sector,offset,flow.lab.hits)
		else: practice.meter(self,flow.lab.duel.meter,flow.lab.hits)
		_stats(164,684,837)
		return
	glass.sight(SHIP,91.,glass.ICE,-.73+.12*glass.time)
	for part in 4:
		var y := 271+103*part
		var ink := DIM if not run or (not run.at(2*part) and not run.at(2*part+1)) else MINT
		var d := Vector2(324,y)
		var a := SHIP+SHIP.direction_to(d)*70
		var b := Vector2(d.x-13,a.y)
		draw_polyline(PackedVector2Array([a,b,d-R*13,d]),Color(ink,0.37),1.5,true)
		draw_circle(d,3.3,ink)
		_label(331,y+8,Run.PART[part],23,ink,99,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 8: _module(i)
	if cargo:
		_label(164,682,Msg.build_panel_works_in_cargo,23,DIM,168)
		for i in cargo:
			var box := _entry(i)
			var n := run.at(i)
			var center := box.get_center()
			var counted := run.counts_growth(n)
			var ink := GOLD if _elite(i) else MINT
			if i==focus: Chart.glow(self,center,Vector2(66,48),Color(ink,0.4))
			art.paint(self,offset,n,center-D*13 if counted else center,49 if counted else 58,[])
			if counted:
				_label(box.position.x,box.end.y-5,_ratio(n),19,ink,box.size.x,HORIZONTAL_ALIGNMENT_CENTER)
			if i==focus: draw_line(center+Vector2(-23,40),center+Vector2(23,40),ink,3)
	else:
		_stats(164,684,837)

func _stats(x: float,y: float,w: float) -> void:
	for j in 3:
		var a := x+j*(w+46)/3
		var span := (w+46)/3-46
		_label(a,y,[Msg.build_panel_max_armor,Msg.build_panel_max_shields,Msg.build_panel_max_fuel][j],22,DIM,124)
		_label(a+123,y,Effects.points([p.armor,p.shield,p.fuel][j]),25,[WHITE,MINT,Color("96c5ff")][j],span-123,HORIZONTAL_ALIGNMENT_RIGHT)
		if j<2: draw_line(Vector2(a+span+23,y-24),Vector2(a+span+23,y+6),LINE,1.3,true)

func _elite(slot: int) -> bool:
	return run.slots[slot].elite or (run.rush and slot in run.events.get("temporary",[]))

func _status(slot: int,n: int) -> String:
	if not run.owns_slot(slot): return Msg.build_panel_dupe if run.has(n) else Msg.training_desk_inactive
	if not run.effect_enabled(n): return L.fmt(Msg.build_panel_fit_in_slot,[Run.PART[Run.EFFECT_SLOT[n]]])
	var card: Dictionary = Run.DATA[n]
	if run.rush and card.kind in [Msg.modules_trade,Msg.modules_stacks,Msg.modules_utility]: return Msg.build_panel_faction_bonuses_remain
	var s := L.msg("build_panel_tier")%L.ROMAN[card.tier]
	if _elite(slot): s += "   "+L.msg("build_panel_elite")
	return s

func _ratio(n: int) -> String:
	var used: int = run.uses.get(n,0)
	if run.unlimited(n): return L.msg("build_panel_pattern")%used
	return "%d / %d"%[used,run.trigger_limit(n)]

func _counter(at: Vector2,n: int,ink: Color) -> void:
	var timing: String = Run.DATA[n].get("when","")
	var port := not timing.is_empty()
	_label(at.x+94,at.y+69,Msg.build_panel_this_dock if port else Msg.build_panel_this_wave,19,DIM,98)
	_label(at.x+193,at.y+69,_ratio(n),22,ink,68,HORIZONTAL_ALIGNMENT_RIGHT)
	if run.unlimited(n): return
	var limit := run.trigger_limit(n)
	var used: int = run.uses.get(n,0)
	var step := 170.0/limit
	for j in limit:
		var bar := Rect2(at+Vector2(94+j*step,79),Vector2(step-4,3))
		draw_rect(bar,ink if j<used else Color("48606d"))

func _module(slot: int) -> void:
	var b := _entry(slot)
	var at := b.position
	var n := run.at(slot) if run else 0
	if not n:
		var hub := b.get_center()
		for leg: Vector2 in [D,R]: draw_line(hub-leg*10,hub+leg*10,LINE,2,true)
		return
	var online := run.owns_slot(slot) and run.effect_enabled(n)
	var ink := GOLD if _elite(slot) else MINT
	var hot := slot==focus
	if hot: glass.channel(b,ink,true,false)
	art.paint(self,offset,n,at+Vector2(46,46),76,[])
	_label(at.x+94,at.y+39,Run.DATA[n].name,25,WHITE if online else DIM,176)
	if run.owns_slot(slot) and run.counts_growth(n):
		_counter(at,n,ink)
	else:
		_label(at.x+94,at.y+71,_status(slot,n),19,ink if online else GOLD,174)

func _factions() -> void:
	if not factions:
		var origin := Vector2(1410,440)
		if flow.lab.training:
			Chart.glow(self,Vector2(1410,334),Vector2(155,155),Color(MINT,0.21))
			origin.y += 24
		for i in 6:
			var pt := origin+R*(i-2.5)*86
			_icon(i,pt,65,Color(DIM,0.27))
		_label(1062,529,Msg.build_panel_no_active_factions,25,DIM,697,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var compact := factions.size()>8
	for t in factions:
		var ink := Color(Text.ACCENT[t])
		var box := _entry(PACT+t)
		var a := box.position+D*(box.size.y*0.5)
		var hot := focus==PACT+t
		var radius := 20. if compact else minf(38.,box.size.y*.39)
		var badge := a+R*(28 if compact else 43)
		if hot:
			glass.beam(badge,badge+R*(box.size.x-53.),box.size.y*.77,Color(ink,.145),Color(ink,0.))
			glass.halo(badge,radius*2.61,radius*2.61,Color(ink,.21))
			glass.arc(badge,radius+4.,2.52,4.23,ink,2.4)
			glass.spark(badge+Vector2.from_angle(2.52)*(radius+4.),ink,.75)
		glass.arc(badge,radius,0.,TAU,Color(ink,.87 if hot else .44))
		glass.badge(t,badge,radius*1.41)
		var start := 59 if compact else 106
		_label(a.x+start,a.y+9,P.NAMES[t],23 if compact else 26,WHITE,145 if compact else 180)
		if p.effect_advanced(t):
			var pin := a+R*(216 if compact else 302)
			for shift: int in [-4,4]:
				var peak := pin+D*(shift-3)
				draw_polyline(PackedVector2Array([peak+Vector2(-9,6),peak,peak+Vector2(9,6)]),GOLD,2.8,true)
			if not compact: _label(pin.x+23,a.y+8,Msg.training_desk_upgraded,22,GOLD,118)
		if t not in [P.SEAT,P.SOLO]:
			var w := 98 if compact else 146
			var stacks := p.effect_layers(t)
			var value := str(stacks) if compact and L.english else L.msg("build_panel_stacks")%stacks
			_label(box.end.x-15-w,a.y+9,value,24 if compact else 27,ink,w,HORIZONTAL_ALIGNMENT_RIGHT)

func _details() -> void:
	var b := Rect2(162,725,1594,144)
	if focus<0:
		glass.channel(b,glass.ICE,true,false)
		_label(201,808,Msg.build_panel_stock_ship,30)
		_label(636,805,Msg.build_panel_gun_damage,25,DIM,208)
		_label(877,805,Effects.points(p.base),28,MINT)
		_label(1261,805,Msg.build_panel_max_heat,25,DIM,211)
		_label(1505,805,Effects.points(p.heat),28,GOLD)
		return
	var pact := focus>=PACT
	var t := focus-PACT
	var ink := Color(Text.ACCENT[t]) if pact else (GOLD if _elite(focus) else MINT)
	glass.beam(b.position,b.position+R*b.size.x,1.45,Color(ink,.52),Color(ink,0.))
	var icon := Vector2(245,797)
	Chart.glow(self,icon,Vector2(117,89),Color(ink,0.17))
	var title: String
	var rank: String
	var body: String
	var row := 790
	if pact:
		glass.sight(icon,55.,ink,-.41-.07*glass.time)
		glass.badge(t,icon,79.)
		title = P.NAMES[t]
		rank = L.t(Msg.training_desk_upgraded if p.effect_advanced(t) else Msg.training_desk_active)
		if t not in [P.SEAT,P.SOLO]: rank += "     "+L.msg("build_panel_stacks")%p.effect_layers(t)
		if p.team_support.has(t): rank += "     "+L.msg("build_panel_shared")
		var tiers := Effects.describe(p,t)
		body = tiers[0]
		if p.effect_advanced(t): body += "\n"+tiers[1]
	else:
		var n := run.at(focus)
		var card: Dictionary = Run.DATA[n]
		art.paint(self,offset,n,icon,109,[])
		title = card.name
		rank = _status(focus,n)
		body = L.effect(n,_elite(focus))
		if run.owns_slot(focus) and run.counts_growth(n):
			_label(324,763,rank,20,ink,316)
			rank = CampaignText.trigger_status(run,n)
			row += 15
	_label(324,row,title,30,WHITE,312)
	_label(324,row+39,rank,21,ink,319)
	draw_line(Vector2(656,751),Vector2(656,845),LINE,1.7,true)
	var pt := 24
	var lines := Text.effect_lines(body,1027,pt)
	while lines.size()>3 and pt>16:
		pt -= 1
		lines = Text.effect_lines(body,1027,pt)
	var line := Vector2(686,805-(lines.size()-1)*(pt+10)*0.5)
	for s in lines:
		Text.amounts(self,line,s,pt,WHITE,ink)
		line.y += pt+10

func _command(box: Rect2,label: String,lit: bool,kind: String) -> void:
	var hue := glass.GOLD if kind=="resume" else glass.ICE
	var tone := hue if lit else glass.PALE
	glass.channel(box,hue,lit,box.has_point(pointer))
	var at := box.position+Vector2(45,35)
	if kind=="settings": Chart.sliders(self,at,tone)
	else: glass.nav_mark(at,"launch" if kind=="resume" else kind,tone,40.,lit)
	glass.title(at+Vector2(38.,9.),label,26,box.size.x-89.,WHITE if lit else glass.PALE)

func _footer() -> void:
	if flow.lab.halted and run:
		var warning: String = flow.session.warning()
		if run.rush:
			var label := L.fmt(Msg.ace_risk_line,[run.rush.risk,run.rush.contracts.size()])
			_command(CHANGE,label,CHANGE.has_point(pointer),"index")
			if confirm_abandon: glass.write(Vector2(453.,1016.),Msg.ace_no_return,23,1296.,GOLD,glass.RIGHT)
		elif warning: glass.write(Vector2(453.,943.),warning,21,597.,GOLD)
	if flow.lab.training:
		_command(CHANGE,Msg.build_panel_end_drill_and_change_loadout,CHANGE.has_point(pointer),"loadout")
	var saved := Msg.pilot_flow_save_exit_to_title if run else Msg.ban_panel_bridge
	if run and run.rush: saved = Msg.ace_abandon_confirm if confirm_abandon else Msg.ace_abandon
	elif flow.coop.visible: saved = Msg.relay_console_leave_room
	elif flow.dock.visible: saved = Msg.build_panel_exit_run
	var back := Msg.pilot_flow_resume if flow.lab.halted else Msg.relay_console_back
	if flow.modes.visible: back = Msg.build_panel_back_to_supplies
	var labels := [back,saved,Msg.menu_settings]
	var leave := "save" if saved==Msg.pilot_flow_save_exit_to_title else ("bridge" if saved==Msg.ban_panel_bridge else "close")
	for i in _buttons():
		_command(BUTTONS[i],labels[i],i==choice,["resume" if flow.lab.halted else "back",leave,"settings"][i])

func _draw() -> void:
	if not visible: return
	if glass.sky.visible: glass.screen()
	else:
		draw_rect(Rect2(Vector2.ZERO,size),Color("020a15f0"))
		draw_set_transform(offset)
		glass.halo(Vector2(257.,440.),1260.,1090.,Color("21557854"))
		glass.halo(Vector2(1377.,388.),1662.,951.,Color("17456634"))
	_header()
	_rig()
	_factions()
	_details()
	_footer()
