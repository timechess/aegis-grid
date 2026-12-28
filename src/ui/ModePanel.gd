extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# Expedition supply, trial intermissions and their debriefs. Mode selection
# itself belongs to the console and never creates a combat run here.
const Run := preload("res://src/campaign/DockRun.gd")
const Mode := Run.Mode
const S := Run.Survival
const P := Run.P
const L := preload("FlightText.gd")
const Chart := preload("StarChart.gd")
const Text := preload("EffectText.gd")
const Effects := preload("PactEffects.gd")
const Icons := preload("res://src/render/FactionBadges.gd").BADGES
const Stats := Run.Voyage.Stats
const Supply := preload("SupplyArt.gd")
const Art := preload("RouteArt.gd")
const VIEW := Vector2(1920,1080)
const SETTLE_SECONDS := 0.65
const WHITE := Chart.WHITE
const MINT := Chart.MINT
const GOLD := Chart.GOLD
const DIM := Chart.DIM
const ACCENTS := [MINT,Color("75eed5"),Color("94caff"),GOLD]
const HEADINGS := Run.Voyage.ROUTES
const COPY := ["",Msg.mode_panel_pick_one_of_three_drops_after,Msg.mode_panel_outfit_your_ship_in_port_it,Msg.mode_panel_stock_ship_seven_bosses_no_armor]
const COMMANDS := {
	&"new":Msg.mode_panel_start_expedition,
	&"skip":Msg.mode_panel_skip, &"retire":Msg.mode_panel_end_expedition, &"retry":Msg.pilot_flow_retry_3, &"again":Msg.mode_panel_practice_again,
	&"next":Msg.mode_panel_next_boss, &"rush":Msg.mode_panel_new_rush, &"practice":Msg.mode_panel_practice_this_boss, &"title":Msg.pilot_flow_return, &"save":Msg.pilot_flow_save_exit_to_title
}
const Port := preload("PortConsole.gd")
var panel := Port.new()
const RETURN := Rect2(1475,74,301,62)
const FACTIONS := Rect2(1191,74,262,62)
enum { REWARD, SWAP, RESULT, INTERVAL }
var flow: Control
var page := REWARD
var kind: int = Mode.STANDARD
var selected := 0
var pending := -1
var actions: Array[StringName] = []
var pointer := Vector2.INF
var highlights := preload("HoverRegions.gd").new()
var art := preload("ModuleArt.gd").new()
var scene := Art.new()
var run: Run
var victory := false
var defeated := ""
var last_paint := -1.0
var focused_at := 0.0
var descriptions := PackedStringArray()
var english := false
var steady := false
var warning := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.show_behind_parent = true
	add_child(scene)
	resized.connect(_layout)
	_layout()
	hide()

func _layout() -> void:
	scene.position = (size-VIEW)*0.5
	queue_redraw()

func backdrop() -> int:
	if page in [REWARD,SWAP]: return Mode.STANDARD
	return kind

func advance(clock: float,opening := false) -> void:
	if not visible: return
	var notice: String = flow.session.warning()
	var refresh := opening or english!=L.english
	if refresh:
		english = L.english
		# A pick ends this deal. Hover and the read head never change its stats.
		descriptions.clear()
		if page==REWARD:
			for card in run.survival.choices: descriptions.append(description(run,card))
	if refresh or steady!=flow.lab.steady or warning!=notice:
		steady = flow.lab.steady
		warning = notice
		queue_redraw()
	else:
		if steady or clock-last_paint<1.0/30.0: return
		if not scene.visible:
			if page!=REWARD or selected>=3 or last_paint>=focused_at+SETTLE_SECONDS: return
			queue_redraw()
	last_paint = clock
	if scene.visible: scene.present(kind,run.voyage.boss_key if run.rush else "O",clock)

func _screen(next: int,items: Array,focus := 0) -> void:
	page = next
	scene.visible = page in [RESULT,INTERVAL]
	actions.assign(items)
	selected = maxi(0,focus)
	focused_at = flow.clock
	pointer = Vector2.INF
	flow.bridge.cover()
	show()
	advance(flow.clock,true)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	flow.queue_redraw()

func _rest(r: Run) -> void:
	run = r
	kind = r.mode
	flow._start(-1,false)

func reward(r: Run) -> void:
	_rest(r)
	_offers(0)

func _offers(focus: int) -> void:
	pending = -1
	var r := run
	var items := [&"pick",&"pick",&"pick"]
	if S.empty_slot(r)<0: items.append(&"skip")
	if S.wave(r)>=15: items.append(&"retire")
	_screen(REWARD,items,focus)

func interval(r: Run) -> void:
	defeated = r.voyage.boss_key
	r.rush.next_fight(r)
	_rest(r)
	_screen(INTERVAL,[&"next",&"save"])

func result(r: Run,won: bool) -> void:
	_rest(r)
	victory = won
	if r.rush:
		_screen(RESULT,[&"again",&"rush",&"title"] if r.rush.practice else [&"rush",&"practice",&"title"])
	elif r.rescues:
		_screen(RESULT,[&"retry",&"save"])
	else:
		_screen(RESULT,[&"new",&"title"])

func _roster() -> void:
	flow.builds.open()
	flow.lab.audio.notify("ui_page")

func _title() -> void:
	hide()
	run = null
	flow.title()
	flow.last_mouse = flow.get_local_mouse_position()

func back() -> void:
	match page:
		SWAP:
			_offers(pending)
		_: _title()
	flow.lab.audio.notify("ui_page")

func _claim(index: int,slot := -1) -> void:
	if not run.survival.choose(run,index,slot): return
	var plan := run.voyage
	run = null
	hide()
	flow.launch(plan)

func choose(i: int) -> void:
	if i<0 or i>=actions.size() or not visible: return
	var action := actions[i]
	flow.lab.audio.notify("ui_page")
	match page:
		REWARD:
			if action==&"skip": _claim(-1)
			elif action==&"retire":
				flow.session.profile(kind).retire(run)
				_title()
			elif run.survival.choices[i].kind==S.FIT and S.empty_slot(run)<0:
				pending = i
				_screen(SWAP,[&"fit",&"fit",&"fit",&"fit",&"fit",&"fit",&"fit",&"fit"])
			else: _claim(i)
		SWAP: _claim(pending,i)
		INTERVAL:
			if action==&"save": _title()
			else:
				var plan := run.voyage
				run = null
				hide()
				flow.launch(plan)
		RESULT:
			var r := run
			run = null
			hide()
			match action:
				&"retry":
					if r.redeem(): flow.launch(r.voyage)
				&"new": flow.begin_survival(r.difficulty)
				&"rush": flow.begin_rush()
				&"practice",&"again": flow.begin_rush(r.voyage.boss_key,r.rush.cleared)
				_: flow.title()

func box(i: int) -> Rect2:
	match page:
		REWARD:
			if i<3: return Rect2(139+i*560,216,522,556)
			return Rect2(1801-(actions.size()-i)*292,900,272,68)
		SWAP: return Rect2(137+(i%4)*418,523+(i/4)*222,389,188)
		INTERVAL: return Rect2(137,554+i*110,704,88)
		_: return Rect2(137,427+i*108,694,86)

func _focus(i: int) -> void:
	if selected==i: return
	selected = i
	focused_at = flow.clock
	flow.lab.audio.notify("ui_detent")
	queue_redraw()

func handle(event: InputEvent) -> void:
	if event is InputEventMouse:
		# A click can open another page before its release reaches us.
		if event is InputEventMouseButton and not event.pressed: return
		pointer = event.position-(size-VIEW)*0.5
		if highlights.changed(pointer): queue_redraw()
		var pressed: bool = event is InputEventMouseButton
		if pressed and event.button_index==MOUSE_BUTTON_LEFT and page==REWARD and FACTIONS.has_point(pointer):
			_roster()
			return
		var return_pressed: bool = pressed and page in [REWARD,SWAP] and event.button_index==MOUSE_BUTTON_LEFT and RETURN.has_point(pointer)
		if pressed and (event.button_index==MOUSE_BUTTON_RIGHT or return_pressed):
			back()
			return
		for i in actions.size():
			if not box(i).has_point(pointer): continue
			_focus(i)
			if pressed and event.button_index==MOUSE_BUTTON_LEFT: choose(i)
			break
	elif event is InputEventKey and event.pressed and not event.echo:
		pointer = Vector2.INF
		if highlights.changed(pointer): queue_redraw()
		var key: Key = event.keycode
		if key==KEY_ESCAPE and page==REWARD: _roster()
		elif key in [KEY_ESCAPE,KEY_BACKSPACE]: back()
		elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: choose(selected)
		elif key>=KEY_1 and key<=KEY_8 and (key<KEY_4 or page==SWAP): choose(key-KEY_1)
		elif key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB]:
			var step := -1 if key in [KEY_UP,KEY_LEFT] else 1
			if page==SWAP and key in [KEY_DOWN,KEY_UP]: step *= 4
			_focus(posmod(selected+step,actions.size()))

func _text(x: float,y: float,s: String,pt := 24,ink := WHITE,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face := Port.Type.display() if pt>=27 else Port.Type.body()
	L.draw(self,face,Vector2(x,y),s,align,w,pt,ink)

func _body(p: Vector2,width: int,body: String,ink: Color,max_lines := 6,pt := 24) -> void:
	var lines := Text.effect_lines(body,width,pt)
	while lines.size()>max_lines and pt>16:
		pt -= 1
		lines = Text.effect_lines(body,width,pt)
	for line in lines:
		_text(p.x,p.y,line,pt,ink,width)
		p.y += pt+9

func _bar(rect: Rect2,caption: String,lit: bool,ink := MINT) -> void:
	panel.key(rect,ink,lit,highlights.over(rect))
	var width := Port.caption_width(rect.size.x,false)
	_text(rect.get_center().x-width*0.5,rect.get_center().y+8,caption,25,ink if lit else WHITE,width,HORIZONTAL_ALIGNMENT_CENTER)

func _masthead(title: String,section: String,ink: Color) -> void:
	var origin := Vector2(158,129)
	draw_arc(origin,17,-1.06,4.10,36,ink,2.0,true)
	draw_line(origin+Vector2(-24,12),origin+Vector2(23,-12),ink,2.0,true)
	Chart.flare(self,origin,11,ink)
	_text(201,138,section,24,Color("baced8"),405)
	_text(137,252,title,73,WHITE,731)

# Lit markers and total stops on the bridge's saved-route dial. A trial
# checkpoint retains the just-finished circuit until the next shuffle.
static func progress_marks(saved: Dictionary) -> Vector2i:
	if saved.get("mode")==Mode.RUSH:
		return Vector2i(saved.losses.size(),saved.order.size())
	return Vector2i(saved.wave,15)

static func progress(saved: Dictionary) -> String:
	if saved.get("mode")==Mode.RUSH:
		return L.msg("mode_panel_streak")%saved.cleared if saved.cleared else L.msg("instruments_round")%1
	if saved.wave==0: return L.msg("mode_panel_review_pool")
	var n: int = saved.wave+saved.plan.get("endless",0)
	if saved.endless: return L.msg("build_panel_endless")%(saved.plan.endless+int(saved.stop=="breach"))
	if saved.stop=="breach": n = mini(15,n+1)
	return L.msg("port_view_wave")%n

func _buttons() -> void:
	for i in actions.size():
		var command := actions[i]
		var b := box(i)
		var p := b.position
		var lit := selected==i
		panel.key(b,Port.ACTIVE,lit,highlights.over(b))
		var tint := Port.FROST if lit else Port.SCALE
		var caption: String = COMMANDS[command]
		_text(p.x+38,p.y+54,caption,31,tint,230 if command==&"next" else b.size.x-141)
		if command==&"next":
			_text(p.x+283,p.y+55,Stats.caption(run.voyage.boss_key),27,tint if lit else GOLD,318,HORIZONTAL_ALIGNMENT_RIGHT)
		if lit: Chart.chevron(self,b.end-Vector2(63,43),11,tint,3.8)

func _interval() -> void:
	var wins := run.rush.cleared
	var index := (wins-1)%7
	var section := L.t(HEADINGS[kind])+"    /    "+L.msg("instruments_round")%((wins-1)/7+1)
	_masthead(L.msg("mode_panel_defeated")%L.t(Stats.caption(defeated)),section,GOLD)
	var row := Vector2(161,332)
	draw_line(row,row+Vector2(450,0),Chart.LINE,2,true)
	draw_line(row,row+Vector2(index*75,0),Color(GOLD,0.7),2,true)
	for i in 7:
		var at := row+Vector2(i*75,0)
		if i<=index:
			if i==index:
				Chart.glow(self,at,Vector2.ONE*88,Color(GOLD,0.3))
				draw_circle(at,24,Color(GOLD,0.9),false,1.5,true)
			Chart.flare(self,at,17 if i==index else 13,GOLD)
		else: Chart.flare(self,at,9,Chart.LINE)
	_text(655,342,L.msg("mode_panel_streak")%wins,30,GOLD,176,HORIZONTAL_ALIGNMENT_RIGHT)
	var state := run.transition
	for i in 3:
		var x := 143.0+241.0*i
		var amount: float = [state.armor,state.shield,maxf(0,state.fuel)][i]
		var cap := 50.0 if i==1 else 100.0
		var tint: Color = [Color("ff9d71") if amount<30 else WHITE,MINT,Color("98caff")][i]
		_text(x,435,[Msg.training_desk_armor,Msg.pilot_flow_shields,Msg.pilot_flow_fuel][i],24,DIM,98)
		_text(x+100,436,"%.1f"%amount,31,tint,106,HORIZONTAL_ALIGNMENT_RIGHT)
		var bar := Rect2(x,458,206,6)
		draw_rect(bar,Chart.LINE)
		bar.size.x *= clampf(amount/cap,0.0,1.0)
		draw_rect(bar,tint)
	_buttons()

func _result() -> void:
	var title: String
	var detail: String
	var ink: Color = ACCENTS[kind]
	if run.rush:
		var boss := L.t(Stats.caption(run.voyage.boss_key))
		if run.rush.practice:
			title = Msg.mode_panel_practice_clear if victory else Msg.mode_panel_practice_over
			detail = boss
		else:
			title = L.msg("mode_panel_bosses_defeated")%run.rush.cleared if run.rush.cleared else Msg.mode_panel_first_battle_lost
			detail = L.msg("mode_panel_round")%[run.rush.circuit(),boss]
			for i in 7:
				var center := Vector2(161+i*54,365)
				if i<run.rush.position(): Chart.flare(self,center,14,ink)
				elif i==run.rush.position():
					Chart.flare(self,center,15,Color("fc8768"))
					draw_circle(center,22,Color("fc8768"),false,1.7,true)
				else: Chart.flare(self,center,10,Chart.LINE)
	else:
		title = L.msg("mode_panel_lost_on_wave")%S.wave(run)
		detail = L.msg("mode_panel_rescues_left")%run.rescues if run.rescues else L.msg("instruments_no_rescues_left")
		var cleared := run.survival.cleared(run)
		var bosses := run.survival.bosses(run)
		if bosses>0: _text(141,371,L.msg("mode_panel_waves_bosses")%[cleared,bosses],25,DIM,687)
	_masthead(title,HEADINGS[kind],ink)
	_text(141,313,detail,29,ink,701)
	_buttons()

# A reward names the immediate change. No shopping, badge count or draft
# instructions are needed here. The fitted modules still use their own text.
const OPENING := [
	Msg.mode_panel_gun_damage_and_fire_rate_rise,
	Msg.mode_panel_ram_with_shields_to_deal_damage,
	Msg.mode_panel_gun_hits_give_charge_full_charge,
	Msg.mode_panel_gun_hits_add_a_mark_that,
	Msg.mode_panel_drifts_restore_fuel_and_release_flames,
	Msg.mode_panel_max_shield_shots_spend_shield_for
]

const UPGRADE := [
	Msg.mode_panel_spend_shield_then_armor_to_fire,
	Msg.mode_panel_gain_max_shield_equal_to_of,
	Msg.mode_panel_start_overdrive_at_charge_spend_shields,
	Msg.mode_panel_trails_apply_marks_mark_damage,
	Msg.mode_panel_dashes_release_flames_flame_damage,
	Msg.mode_panel_shots_are_free_below_half_shield
]

# Show the actual before/after values. An inactive promotion or a capped
# secondary stat contributes no change and therefore gets no line.
static func _pct(value: float) -> String:
	return Effects.pct(value)+"%"

static func _stats(p: P,id: int) -> Dictionary:
	match id:
		P.HEAT: return {Msg.mode_panel_overload_shot:Effects.points(p.shot(false,1.0)),Msg.mode_panel_overload_shots_s:Effects.points(P.BASE_HZ*p.fire_rate(false,1.0))}
		P.RAM: return {Msg.mode_panel_full_shield_ram:Effects.points(p.ram(p.shield)),Msg.mode_panel_ram_resist:_pct(p.ram_resistance())}
		P.TIME: return {Msg.mode_panel_overdrive_shot:Effects.points(p.shot(true)),Msg.mode_panel_overdrive_shots_s:Effects.points(P.BASE_HZ*p.fire_rate(true))}
		P.ETCH: return {Msg.mode_panel_dps_per_mark:Effects.points(2*p.tick_damage())}
		P.FLAME: return {Msg.mode_panel_flame_damage:Effects.points(p.trail)}
		P.FOLD: return {Msg.build_panel_max_shields:Effects.points(p.shield),Msg.mode_panel_bonus_damage:Effects.points(p.attached)}
		P.AIM: return {Msg.build_panel_gun_damage:Effects.points(p.shot(false)),Msg.dock_crit_chance:_pct(p.crit)}
		P.VOLLEY: return {Msg.dock_fire_rate:Effects.points(P.BASE_HZ*p.rate),Msg.mode_panel_side_shots:str(p.extra)}
		P.REPAIR: return {Msg.build_panel_max_armor:Effects.points(p.armor),Msg.mode_panel_armor_s:Effects.points(p.armor_regen)}
		P.ASH: return {Msg.dock_trail_damage:Effects.points(p.trail),Msg.effect_text_durability:str(p.durability),Msg.mode_panel_overdrive_ignition_cost:_pct(0.0 if p.free_ignition(true) else p.cost)}
		P.COOL: return {Msg.build_panel_max_heat:Effects.points(p.heat),Msg.natural_cooling:_pct(p.cooling_bonus()),Msg.mode_panel_heat_bypass:_pct(p.no_heat)}
		P.FUEL: return {Msg.build_panel_max_fuel:Effects.points(p.fuel),Msg.mode_panel_dash_cost:_pct(p.cost)}
		P.WAVE: return {Msg.build_panel_max_shields:Effects.points(p.shield),Msg.mode_panel_shield_s:Effects.points(p.shield_regen),Msg.mode_panel_block_chance:_pct(p.immune)}
	return {}

static func description(r: Run,choice: Dictionary) -> String:
	var id: int = choice.id
	if choice.kind==S.FIT: return L.effect(id)
	if choice.kind==S.OPEN: return L.t(OPENING[id]) if id<6 else Effects.describe(r.p,id)[0]
	if choice.kind==S.PROMOTE:
		if id==P.RAM: return L.t(UPGRADE[id]).format([Effects.pct(P.RAM_SHIELD),int(P.RAM_SHIELD_LIMIT)])
		return L.t(UPGRADE[id]) if id<6 else Effects.describe(r.p,id)[1]
	var p := r.p.snapshot()
	var before := _stats(p,id)
	p.layers[id] += S.amount(choice)
	p.compile_stats()
	var after := _stats(p,id)
	var lines := PackedStringArray()
	for stat: String in before:
		if before[stat]!=after[stat]:
			lines.append(L.t(stat)+"    "+before[stat]+" → "+after[stat])
	return "\n".join(lines)

func _supply_heading() -> void:
	Supply.deck(self,(size-VIEW)*0.5)
	var swapping := page==SWAP
	var ink: Color = ACCENTS[kind]
	_text(138,134,Msg.mode_panel_replace_module if swapping else Msg.mode_panel_supply_drop,54,WHITE,417)
	if not swapping:
		var number := S.wave(run)+1
		var next := L.msg("mode_panel_next_wave")%number
		if number in Run.Voyage.BOSS:
			next += "     /     "+L.t(Stats.caption(run.schedule[Run.Voyage.BOSS.find(number)]))
			ink = GOLD
		var at := 563 if L.english else 399
		Chart.chevron(self,Vector2(at,117),12,ink,3.3)
		Chart.chevron(self,Vector2(at+15,117),12,ink,3.3)
		_text(at+44,128,next,30,ink,1122-at)
		_bar(FACTIONS,Msg.build_panel_ship_loadout,false)
	_bar(RETURN,Msg.relay_console_back if swapping else Msg.pilot_flow_save_exit_to_title,false)
	draw_line(Vector2(139,171),Vector2(1781,171),Chart.LINE,1.8,true)
	draw_line(Vector2(139,171),Vector2(235,171),MINT,3.0,true)

func _reward() -> void:
	_supply_heading()
	for i in 3:
		var option := run.survival.choices[i]
		var id: int = option.id
		var module: bool = option.kind==S.FIT
		var ink := Color(art.Marks.TRIM[Run.DATA[id].tier]) if module else Color(Text.ACCENT[id])
		var rect := box(i)
		var pos := rect.position
		var center := pos+Vector2(rect.size.x*0.5,Supply.DIAL_Y)
		var category := Msg.mode_panel_combat_module if module else Msg.mode_panel_activate_faction
		var title: String = Run.DATA[id].name if module else P.NAMES[id]
		var settle := 1.0 if steady or selected!=i else smoothstep(0.0,SETTLE_SECONDS,flow.clock-focused_at)
		Supply.offer(self,rect,ink,selected==i,module,settle)
		if option.kind==S.PROMOTE: category = Msg.mode_panel_promote_faction
		var grow: bool = option.kind==S.GROW
		if grow:
			category = Msg.modules_strengthen_faction
			_text(pos.x+334,pos.y+351,L.msg("dock_stacks")%S.amount(option),30,ink,150,HORIZONTAL_ALIGNMENT_RIGHT)
		_text(pos.x+36,pos.y+42,"0%d"%(i+1),24,ink,47)
		_text(pos.x+93,pos.y+42,category,23,ink,288)
		if module:
			art.Marks.rank(self,Run.DATA[id].tier,pos+Vector2(459,34),28)
			art.paint(self,(size-VIEW)*0.5,id,center,189,[])
		else:
			draw_texture_rect(Icons[id],Rect2(center-Vector2.ONE*88,Vector2.ONE*176),false,ink)
		_text(pos.x+36,pos.y+351,title,39,WHITE,298 if grow else 447)
		_body(pos+Vector2(37,399),449,descriptions[i],Color("cee0e9"),5,25)
	_loadout()
	for i in range(3,actions.size()): _bar(box(i),COMMANDS[actions[i]],selected==i,GOLD)

func _loadout() -> void:
	var x := 139.0
	var hover := 0
	for i in 8:
		var n := run.at(i)
		var rect := Rect2(139+98*i+21*(i/2),905,83,83)
		var over := n>0 and highlights.over(rect)
		if over: hover = n
		Supply.mount(self,rect,n>0,over)
		if n>0: art.paint(self,(size-VIEW)*0.5,n,rect.get_center(),73,[])
	if hover:
		_text(x,863,Run.DATA[hover].name,26,GOLD,259)
		_body(Vector2(x+283,860),1328,L.effect(hover),WHITE,2,23)
		return
	for t: int in S.FACTIONS:
		if not run.p.active(t): continue
		var color := Color(Text.ACCENT[t])
		draw_texture_rect(Icons[t],Rect2(x,829,51,51),false,color)
		if run.p.layers[t]>0: _text(x+59,864,"%d"%run.p.layers[t],24,color)
		x += 124 if run.p.layers[t]>0 else 75

func _swap() -> void:
	_supply_heading()
	var incoming: int = run.survival.choices[pending].id
	var outgoing := run.at(selected)
	for i in 2:
		var n := outgoing if i==0 else incoming
		var color := GOLD if i==0 else MINT
		var rect := Rect2(139+i*875,221,767,244)
		var p := rect.position
		Chart.plate(self,rect,Color("101e2a"),Color(color,0.62),19)
		draw_line(p+Vector2(20,0),p+Vector2(137,0),color,4.5,true)
		Chart.glow(self,p+Vector2(109,122),Vector2(124,129),Color(color,0.22))
		art.paint(self,(size-VIEW)*0.5,n,p+Vector2(109,122),151,[])
		_text(p.x+215,p.y+67,L.t(Msg.mode_panel_replace if i==0 else Msg.mode_panel_install)%L.t(Run.DATA[n].name),32,color,516)
		_body(p+Vector2(215,115),511,L.effect(n),WHITE,4,23)
	Chart.chevron(self,Vector2(953,342),22,Chart.LINE,6)
	Chart.chevron(self,Vector2(976,342),22,MINT,6)
	for i in 8:
		var b := box(i)
		var p := b.position
		var n := run.at(i)
		var ink := Port.ACTIVE if selected==i else DIM
		panel.key(b,Port.ACTIVE,selected==i,highlights.over(b))
		_text(p.x+39,p.y+43,"%02d   /   "%(i+1)+L.t(Run.PART[i/2]),22,ink,314)
		art.paint(self,(size-VIEW)*0.5,n,p+Vector2(81,112),87,[])
		_text(p.x+140,p.y+121,Run.DATA[n].name,29,WHITE,217)

func _draw() -> void:
	if not visible: return
	highlights.begin(pointer)
	panel.c = self
	draw_set_transform((size-VIEW)*0.5)
	match page:
		INTERVAL: _interval()
		RESULT: _result()
		REWARD: _reward()
		SWAP: _swap()
	if not warning.is_empty(): _text(139,1032,warning,21,GOLD,1576)
	draw_set_transform(Vector2.ZERO)
