extends "res://tests/fixtures/TestSuite.gd"
const Fixture := preload("res://tests/fixtures/BuildFixture.gd")

const EffectText := preload("res://src/ui/EffectText.gd")
const Marks := preload("res://src/ui/ModuleMarks.gd")
const Bans := preload("res://src/ui/BanPanel.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const Dock := preload("res://src/ui/Dock.gd")
const Lab := preload("res://src/app/Game.gd")
const Z := Vector2.ZERO
const R := Vector2.RIGHT
var lab := Lab.new()

func paint() -> void:
	if DisplayServer.get_name()=="headless": return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

func mouse(ui: Dock, pos: Vector2, down: bool,canceled := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.canceled = canceled
	event.position = pos+ui.offset
	ui.handle(event)

func drag(ui: Dock, a: Vector2,b: Vector2) -> void:
	mouse(ui,a,true)
	var motion := InputEventMouseMotion.new()
	motion.position = b+ui.offset
	ui.handle(motion)
	check(ui.drag_from>=0 and ui.inspect_slot()==ui.drag_from,"drag keeps inspector on the carried card")
	mouse(ui,b,false)
	check(ui.drag_from<0 and ui.inspect_slot()==ui.selected,"drop restores inspection")

func check_advice() -> void:
	for n: int in Run.DATA:
		check(Bans.FONT.get_string_size(Run.DATA[n].name,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x<=110,"banned item label %d"%n)

func check_bans() -> void:
	for roll in 128:
		var sample := Run.new()
		sample.roll_bans()
		check(Run.Stock.valid_bans(sample.bans) and Run.P.SEAT not in sample.bans and Run.P.SOLO not in sample.bans,"solo draw exempts Honor and Solo")
	var example := Run.new()
	example.set_bans([1,4,5,6,7,8,16])
	check(2 in example.blocked and 2 in example.excluded[1],"major ban overrides an open minor")
	check(103 not in example.blocked and example.available_tags(103)==[2,16],"all remaining tags survive")
	check(157 in example.blocked and 157 in example.excluded[7] and 157 in example.excluded[8],"all-minor card with no open tags")
	check(example.available_tags(113)==[8,10],"pure minor keeps restricted tag when another remains open")
	check(4 not in example.blocked and example.available_tags(4).is_empty() and example.available_tags(10)==[3,9],"Star Chart is independent of its former minor")
	check(11 in example.excluded[4],"major alone blocked")
	check(example.available_tags(85)==[0,6] and 13 not in example.blocked,"major permits its only minor")
	var stock := example.faction_stock(8)
	check(113 in stock[Run.DATA[113].tier-1] and 121 not in stock[5],"restricted secondary keeps dual-tag stock but not transfers")
	example.pool[85] = 0
	check(85 not in example.faction_stock(0)[Run.DATA[85].tier-1] and 121 not in example.faction_stock(0)[5],"exhausted models and unassigned certificates stay off protocol charts")
	example.offers.append(85)
	check(85 in example.faction_stock(0)[Run.DATA[85].tier-1],"the shelf can return its last copy")
	for i in 4: example.slots[i] = example.card([65,85,1,2][i])
	example.rebuild()
	example.award(65)
	check(example.p.pieces[1]==0 and example.p.advanced(6) and example.p.layers[6]==5,"restricted minor counts, promotes, gains its printed layers")
	# MarketChecks covers all 4,200 ban sets. Exercise one live roll and
	# representative thin, broad and mixed shelves across the six ranks.
	for bans: Array in [[],[2,4,5,7,8,10,11],[0,1,2,6,8,13,16],[3,4,5,7,11,12,14],[2,3,4,8,9,10,16]]:
		var run := Run.new()
		run.stock_rng.seed = 739
		if bans.is_empty(): run.roll_bans()
		else: run.set_bans(bans)
		var initial := run.bans.duplicate()
		check(initial.size()==7 and initial[2]<6 and initial[3]>=6 and run.excluded.size()==7,"ban counts")
		var invalid := 0
		for n: int in Run.DATA:
			var tags: Array = Run.DATA[n].tags
			var allowed: bool = tags.is_empty() or (tags[0] not in initial if tags[0]<6 else tags.any(func(t: int) -> bool: return t not in initial))
			if (n not in run.blocked)!=allowed: invalid += 1
		check(invalid==0,"eligibility")
		for tier in range(1,7):
			run.tier = tier
			run.enter()
			check(run.bans==initial and run.offers.size()>=4 and 0 not in run.offers,"same bans and full shop")
			run.refill(true)
			check(run.common(run.offers,run.blocked.keys()).is_empty(),"restocked goods respect bans")
			run.discover()
			check(run.pending.size()==1 and run.pending[0].choices.size()==3 and run.common(run.pending[0].choices,run.blocked.keys()).is_empty(),"discovery exclusions")
			while run.pending.size(): run.choose(0)

func check_pact_lines(ui: Dock) -> void:
	var units := RegEx.create_from_string(r"[+×]? *[0-9]+(?:\.[0-9]+)?(?:%| *(?:点/秒|[秒层点发段次枚件种倍]))?|Shift")
	for level: int in [0,25,250,999]:
		for t in 18:
			var p := Run.P.new()
			p.layers[t] = level
			p.pieces[t] = Run.P.FIRST[t]
			p.compile_stats()
			for body: String in ui.Effects.describe(p,t):
				if body.is_empty(): continue
				var lines := EffectText.effect_lines(body,710,24)
				var valid := "".join(lines).replace(" ","")==body.replace(" ","")
				var cursor := 0
				var matches := units.search_all(body)
				for line in lines:
					if EffectText.text_width(line,24)>710 or line[0] in "，。；：）%": valid = false
					cursor = body.find(line,cursor)+line.length()
					for token in matches:
						if token.get_start()<cursor and cursor<token.get_end(): valid = false
				check(valid,"dock pact %d at %d layers: %s"%[t,level,lines])

func check_etch_preview(ui: Dock) -> void:
	var p := Run.P.new()
	check(ui.Effects.etch_readout(p).is_empty(),"no preview until etching activates")
	p.pieces[p.ETCH] = 6
	p.layers[p.ETCH] = 350
	p.compile_stats()
	check(ui.Effects.etch_readout(p)=="10 层刻痕    每次 237    每秒 474","unmodified ten stacks")
	p.lens_rank = 1
	p.compile_stats()
	check(ui.Effects.etch_readout(p)=="14 层刻痕    每次 378    每秒 756","lens extends the cap and increases damage")
	p.lens_rank = 2
	p.pieces[p.AIM] = 2
	p.layers[p.AIM] = 60
	p.pieces[p.SOLO] = 1
	p.layers[p.ETCH] = 999
	p.compile_stats()
	var text: String = ui.Effects.etch_readout(p)
	check(text.begins_with("16 层刻痕") and EffectText.text_width(text,22)<870,"max lens cap and width")

func check_ranks() -> void:
	check(Marks.ROMAN==["","I","II","III","IV","V","VI"],"six Roman tiers")
	var faces: Array[PackedByteArray] = []
	for tier in range(1,7):
		var face := Image.new()
		var err := face.load_svg_from_string(Marks.rank_svg(tier),2.0/3)
		check(err==OK and face.get_used_rect().has_area(),"rank renders at 720p")
		var bounds := face.get_used_rect()
		check(bounds.position.x>0 and bounds.end.x<face.get_width(),"rank has horizontal clearance")
		check(face.get_data() not in faces,"distinct rank glyph")
		faces.append(face.get_data())

func check_thaw_hint() -> void:
	var light := Dock.PortFX.new()
	add_child(light)
	var shown := [0]
	light.thawed.connect(func() -> void: shown[0] += 1)
	light.begin(true,true)
	light.market.reset(false)
	light._process(0.50)
	check(light.thawing() and shown[0]==0,"do not cover the thaw animation with the freeze hint")
	light._process(0.06)
	light._process(1.0)
	check(not light.thawing() and shown[0]==1,"a stationary pointer receives the freeze hint once")
	light.market.reset(true)
	light._process(.23)
	var frost := light.market.frost(5,6)
	check(frost>light.market.frost(0,6) and frost<1.,"a quiet shelf freezes from the command side")
	light.market.reset(false)
	check(is_equal_approx(light.market.frost(5,6),frost),"reversing a partial freeze keeps the glass continuous")
	light._process(.65)
	check(is_zero_approx(light.market.frost(5,6)),"the last sheet clears")
	light.market.reset(true)
	light._process(.61)
	check(is_equal_approx(light.market.frost(0,6),1.),"the whole row locks even with no purchases in flight")
	light.begin(false,true)
	light.market.reset(false)
	check(not light.thawing(),"reduced motion does not wait for a disabled animation")
	light.free()

func _ready() -> void:
	check_ranks()
	check_bans()
	check_advice()
	check_thaw_hint()
	seed(45)
	add_child(lab)
	lab.audio.muted = true
	lab.set_physics_process(false)
	Fixture.first_port(lab)
	var ui := lab.flow.dock
	var r := lab.campaign
	check_pact_lines(ui)
	check_etch_preview(ui)
	check_card_copy(ui)
	await check_hangar(ui,r)
	await check_strategy_keys(ui,r)
	check_module_actions(ui,r)
	await check_choices(ui,r)
	await check_purchase(ui,r)
	check_drag_drop(ui,r)
	check_return(ui,r)
	check_promotion(ui,r)
	await check_full_loadout(ui,r)
	await check_restart(ui,r)
	check_drift_awards(ui)
	check_stored_layers()
	check_departures()
	check_combat_loadouts(ui)
	check_stack_values()
	check_packed_cargo()
	await check_port_actions(ui)
	await lab.audio.shutdown()
	lab.queue_free()
	await get_tree().process_frame
	finish_suite()

func check_card_copy(ui: Dock) -> void:
	# A player comparing ranks should be able to read either effect on its own.
	var digits := RegEx.create_from_string("[0-9]+(?:\\.[0-9]+)?")
	var missing := ""
	var chs := "全部收起未激活当前效果再次点击购买拖动货舱插件装入舰体首档效果"
	for count in range(1,6):
		var previous := Rect2()
		for i in count:
			var box := ui.choice_hit(i,count)
			check(not box.intersects(previous) and box.end.y<ui.award.STRIP and box.end.x<1920 and box.position.x>0,"choice clears the effect strip and adjacent modules")
			previous = box
	check(ui.choice_hit(0,1).size==ui.choice_hit(0,2).size,"single and paired choices share a width")
	for id: int in Run.DATA:
		var d: Dictionary = Run.DATA[id]
		chs += d.name+d.story+d.normal+d.elite+EffectText.rule_text(id)+EffectText.limits(d)
		var glossary := EffectText.terms(d)
		check(glossary.size()<=4,"module glossary rows %d"%id)
		if id==28:
			check(d.tier==4 and d.stored and "普通插件" in d.normal and "持有" in d.normal,"Recast is a stored token for ordinary models")
		elif id==42:
			check("两件" in d.normal and "全部" in d.elite,"Second Look grants multiple claims")
		elif id==59:
			check("直接随机" in d.normal and "两件" in d.elite,"Cradle explicitly distinguishes random and choice")
		else:
			check(digits.sub(d.normal,"#",true)==digits.sub(d.elite,"#",true),"both ranks use the complete effect %d"%id)
		check(EffectText.effect_lines(EffectText.rule_text(id),970,21).size()<=3,"dock restrictions fit %d"%id)
		check(EffectText.effect_lines(d.story,1270,23).size()<=2,"dock logbook text fits %d"%id)
		check(not d.normal.is_empty() and not d.elite.is_empty(),"effect and upgrade %d"%id)
		check(EffectText.effect_lines(d.note,352,17).size()<=4,"shop note %d"%id)
		check(EffectText.text_width(ui.shelf_label(id,d.tags),18)<=156,"shelf label %d"%id)
		for elite: bool in [false,true]:
			check(ui.effect_text(0,383,354,id,elite,19,true)-36+ui.FONT.get_descent(19)<493-ui.FONT.get_ascent(18),"inspector %d"%id)
			check(ui.effect_text(0,579,354,id,elite,19,true)-36+ui.FONT.get_descent(19)<682-ui.FONT.get_ascent(17),"compare %d"%id)
			var body: String = d.elite if elite else d.normal
			check(EffectText.effect_lines(body,815,22).size()<=3,"inventory %d"%id)
			check(ui.effect_text(0,0,970,id,elite,23,true)<=200,"archive %d"%id)
		for english: bool in [false,true]:
			Lab.L.english = english
			var limits := EffectText.limits(d)
			var usage := EffectText.usage(d)
			check(EffectText.text_width(limits,21)<=289,"relay reward limit %d EN %s"%[id,english])
			for elite: bool in [false,true]:
				check(EffectText.text_width(EffectText.limits(d,-1,elite),18)<=277,"compare limit %d elite %s EN %s"%[id,elite,english])
			var sz := ui.award.brief_size(id)
			var width := ui.award.BRIEF_WIDTH
			var rows := EffectText.effect_lines(Lab.L.effect(id),width,sz)
			check(rows.size()<=3,"focused effect fits %d EN %s"%[id,english])
			for line in rows: check(EffectText.text_width(line,sz)<=width+2,"focused effect width %d EN %s"%[id,english])
			check(EffectText.text_width(limits,22)<=1000 and EffectText.text_width(usage,22)<=1000,"focused footer fits %d EN %s"%[id,english])
		Lab.L.english = false
	for term: String in EffectText.TERMS:
		chs += term+EffectText.TERMS[term]
		check(EffectText.text_width(term,21)<=129 and EffectText.text_width(EffectText.TERMS[term],21)<=830,"dock glossary fits "+term)
	for t in 18:
		var demo := Run.P.new()
		demo.pieces[t] = Run.P.FIRST[t]
		demo.layers[t] = 250
		demo.compile_stats()
		var text := ui.Effects.describe(demo,t)
		chs += text[0]+text[1]
		check("{" not in text[0]+text[1] and not text[0].is_empty() and bool(Run.P.SECOND[t])==(not text[1].is_empty()),"effect tiers %d"%t)
		if t==0: check("111.2%" in text[0] and "323.9%" in text[0] and "75%" in text[0] and "4 点" in text[1] and "冷却" in text[1],"heat tiers")
		if t==3: check("13.2" in text[0] and "17.16" in text[1],"etch tiers")
		if t==16: check("+11" in text[0],"share gift")
	for ch in chs:
		if ch.strip_edges()!="" and not ui.FONT.has_char(ch.unicode_at(0)) and ch not in missing: missing += ch
	check(missing=="","missing glyphs: "+missing)

func check_hangar(ui: Dock,r: Run) -> void:
	check(ui.arrival.visible and ui.arrival.funds==r.p.funds,"initial arrival")
	check(ui.ship.model.get_script()==preload("res://src/render/Starfighter.gd") and ui.ship.model.showroom,"project the same detailed menu starfighter")
	var mooring := ui.arrival.BERTH
	check(ui.arrival.PARKED.x*82.>660. and mooring.x>ui.size.x*.35,"the ship is the primary subject")
	ui.arrival._process(ui.arrival.duration*.736)
	check(ui.arrival.coat>0. and ui.arrival.coat<1. and not ui.arrival.seat,"physical hull becomes a projection before input appears")
	ui.arrival.finish()
	for part in 4:
		var at := ui.ship.anchor(part)-ui.offset
		check(at.y>95. and at.y<ui.Layout.HOLD.position.y and at.x>349. and at.x<1450.,"actual hull attachment inside the projection field")
		for slot in 18:
			check(not ui.slot_rect(slot).has_point(at),"hull anchor clear of item buttons")
	for i in 18:
		var socket := ui.slot_rect(i)
		for j in i: check(not socket.intersects(ui.slot_rect(j)),"mounts have independent hit targets")
		if i<8: continue # Mounts are only interactive with the shop folded or during a drag.
		for count_: int in [4,5,6]:
			for col in count_:
				check(not socket.intersects(ui.offer_rect(col,count_)),"working across the supply rail must not trigger refits")
	ui.arrival.finish()
	await paint()

func check_strategy_keys(ui: Dock,r: Run) -> void:
	if DisplayServer.get_name()=="headless": return
	var english := Lab.L.english
	for id: int in [Run.Strategy.TRAIN,Run.Strategy.VETERANS]:
		var sample := Run.new()
		sample.set_bans([0,1,4,6,10,12,13])
		sample.choose_strategy(id)
		sample.fleet_rng.seed = 35
		sample.stock_rng.seed = 580+id
		sample.enter()
		sample.slots[0] = sample.card(24)
		sample.slots[8] = sample.card(18)
		sample.rebuild()
		ui.r = sample
		var balance := sample.p.funds
		var paid := id==Run.Strategy.VETERANS
		var slot := "slot 0" if paid else "slot 8"
		for lang: bool in [false,true]:
			Lab.L.english = lang
			var name_ := "Dock-%s-%s"%["paid" if paid else "free","en" if lang else "zh"]
			ui.execute(slot)
			await paint()
			check(ui.key_at(ui.orders.BAR.get_center())=="strategy","strategy badge opens the order sheet")
			save_frame(name_+"-port")
			check(ui.key_at(ui.Layout.PROTOCOLS.get_center())=="bans","the header control only opens this run’s restrictions")
			if not paid:
				ui.selected = 8
				ui.queue_redraw()
				await paint()
				var command := ui.readout.action_rect(ui.readout.cargo_box(8))
				check(ui.key_at(command.get_center())=="configure 8","cargo panel targets the selected copy")
			ui.execute("exit" if paid else "configure 8")
			await paint()
			if paid:
				check(ui.key_at(Vector2(790,657))=="title" and ui.key_at(Vector2(1113,657))=="close","leave and stay are distinct exit choices")
				save_frame(name_+"-exit")
			else:
				check(ui.dialog.module_id==18 and ui.dialog.options.size()==2,"the plugin goes straight to its two options")
				check(ui.key_at(Vector2(1120,495))=="set 0" and ui.key_at(Vector2(1120,645))=="set 1","each reward has its own target")
				save_frame(name_+"-reward")
			ui.execute("close")
			ui.execute("strategy")
			ui.execute("order_pick 0")
			await paint()
			var center := ui.orders.APPLY.get_center()
			check(ui.key_at(center)=="order_apply","the order key is available after selecting a target")
			save_frame(name_+"-apply")
			mouse(ui,center,true)
			await paint()
			check(ui.pressed=="order_apply" and ui.modal_open(),"the order remains pending while held")
			save_frame(name_+"-held")
			mouse(ui,center,false,true)
			check(ui.modal_open() and ui.pressed=="" and sample.p.funds==balance and sample.actions.eligible().is_empty(),"canceling a press neither assigns nor pays for an order")
			ui.execute("close")
			ui.execute(slot)
	var trade := Run.new()
	trade.choose_strategy(Run.Strategy.TRADE)
	trade.enter()
	for i in 12: trade.slots[i] = trade.card(18)
	trade.offers[0] = 24
	trade.rebuild()
	ui.r = trade
	ui.execute("strategy")
	await paint()
	var prev := Vector2(830,885)
	var next := Vector2(1040,885)
	check(ui.key_at(prev).is_empty() and ui.key_at(next)=="order_page 1","the first page has no previous action")
	mouse(ui,next,true)
	mouse(ui,next,false)
	await paint()
	check(ui.key_at(next).is_empty() and ui.key_at(prev)=="order_page -1","the final page has no next action")
	var arrow := InputEventKey.new()
	arrow.pressed = true
	arrow.keycode = KEY_RIGHT
	ui.handle(arrow)
	check(ui.orders.page==1 and ui.orders.cursor==ui.orders.PAGE,"keyboard focus starts on the page opened by mouse")
	arrow.keycode = KEY_ENTER
	ui.handle(arrow)
	check(ui.orders.first==10,"confirm the first visible trade target on the second page")
	ui.execute("close")
	ui.r = r
	Lab.L.english = english
	ui.queue_redraw()

func check_module_actions(ui: Dock,r: Run) -> void:
	var statement := Run.new()
	ui.r = statement
	for name_: String in ["拨款","出售","分红","苦难奖励"]: statement.credit(name_,2)
	for n: int in [8,14,26,40]: statement.cash(n,2)
	statement.p.funds += 3
	statement.pay(7)
	var sources := ui.income_sources()
	check(sources.size()==9 and sources["本轮分红"]==3 and sources["分红"]==2,"separate carried and current dividends")
	check(statement.income.size()==8 and statement.p.funds==12,"reading a receipt must not change the budget")
	for t in Run.P.NAMES.size():
		check(EffectText.text_width(Run.P.NAMES[t]+" +999",20)<=175,"layer receipt width %d"%t)
	for n: int in ui.DIRECTED:
		var protocol: Dictionary = Run.DATA[n]
		check(not statement.can_assign(n),"absent module %d"%n)
		for body: String in [protocol.normal,protocol.elite]:
			check(EffectText.effect_lines(body,704,21).size()<=3,"dispatch effect height %d"%n)
		var pos := 10 if protocol.cargo else 0
		statement.rolls = 1
		statement.slots[pos] = statement.card(n)
		statement.rebuild()
		check(ui.Dialog.slot_action(statement,pos)=="configure %d"%pos,"active copy controls its target %d"%n)
		if n==18:
			ui.execute("configure 10")
			var panel := ui.dialog
			check(panel.kind==ui.Kind.CONFIGURE and panel.module_id==18 and panel.options.size()==2,"dispatch panel retains its source and both targets")
			check(panel.assigned_index(statement)==0 and panel.options[1].key=="set 1","default order and alternate target")
			ui.execute(panel.options[1].key)
			check(statement.config.get(18)==1 and not ui.modal_open() and panel.options.is_empty(),"commit the selected order before discarding dialog state")
			ui.execute("configure 10")
			check(panel.assigned_index(statement)==1,"reopen on the assigned target")
			ui.execute("set 0")
			check(not statement.config.has(18),"default order resets the assignment")
		statement.uses[n] = protocol.cap
		if n==73:
			check(statement.can_assign(n) and not statement.eligible_economy(n),"can edit the next order without refreshing this dock's allowance")
			check("下港" in ui.Forecast.dispatch_status(statement,n),"the assignment is marked for the next visit")
			statement.wave = 15
			check(not statement.can_assign(n),"no future orders at the final dock")
			statement.wave = 0
		else: check(not statement.can_assign(n),"spent protocol %d"%n)
		statement.rolls = 0
		statement.uses.clear()
		statement.slots[pos] = {}
		statement.rebuild()
	ui.r = r

func check_choices(ui: Dock,r: Run) -> void:
	if DisplayServer.get_name()=="headless": return
	for ids: Array in [[38,36,29],[85,86]]:
		r.pending.append({"type":0 if ids.size()==3 else 4,"choices":ids,"left":1})
		ui.queue_redraw()
		await paint()
		for j in ids.size():
			var center := ui.choice_hit(j,ids.size()).get_center()
			check(ui.key_at(center)=="choice %d"%j,"each of %d rewards accepts its own click"%ids.size())
		r.pending.clear()
	ui.queue_redraw()

func check_purchase(ui: Dock,r: Run) -> void:
	check(ui.faction_order(true).size()==18 and ui.faction_order().is_empty(),"an unrestricted catalogue never expands the empty active list")
	await paint()
	check(not ui.zones.any(func(z: Array) -> bool: return z[1]=="all"),"no duplicate catalogue toggle above the protocol rail")
	check(r.wave==1 and r.p.funds==4 and r.offers.size()==4,"initial")
	# This interaction specifically exercises a draggable module.
	r.replace_offer(0,1)
	if DisplayServer.get_name()=="headless":
		ui.zones = [[ui.offer_rect(0,4),"offer 0"],[ui.offer_rect(1,4),"offer 1"]]
	ui.pointer = ui.offer_center(1,4)
	check(ui.preview_offer()==1 and ui.offer==-1 and ui.armed_id==0,"hover previews without buying")
	ui.pointer = Vector2.ZERO
	check(ui.preview_offer()==-1,"leaving shelf ends preview")
	for pt: Vector2 in [ui.offer_rect(1,4).get_center(),ui.offer_rect(0,4).get_center()]:
		mouse(ui,pt,true)
		mouse(ui,pt,false)
	check(r.p.funds==4 and r.at(8)==0 and ui.armed_id==r.offers[0],"preview only")
	mouse(ui,ui.offer_center(0,4),true)
	lab._lost_focus()
	mouse(ui,ui.offer_center(0,4),false)
	check(ui.pressed=="" and not ui.armed_id and not r.at(8) and r.p.funds==4,"an interrupted press cannot confirm a purchase")
	ui.execute("offer 0")
	mouse(ui,ui.offer_center(0,4),true)
	mouse(ui,ui.offer_center(0,4),false,true)
	mouse(ui,ui.offer_center(0,4),false)
	check(ui.pressed.is_empty() and not ui.armed_id and not r.at(8) and r.p.funds==4,"system cancellation never buys the armed offer")
	ui.execute("offer 0")
	await paint()
	mouse(ui,ui.offer_center(0,4),true)
	mouse(ui,ui.offer_center(0,4),false)
	if r.pending.size(): ui.execute("choice 0")
	check(r.at(8)>0 and r.offers[0]==0,"second click buys")
	ui.execute("slot 8")
	ui.execute("slot 0")
	check(r.at(8)>0 and not r.at(0),"slot clicks never move items")

func check_drag_drop(ui: Dock,r: Run) -> void:
	var dest := 0
	if DisplayServer.get_name()=="headless":
		ui.zones = [[ui.slot_rect(8),"slot 8"],[ui.slot_rect(dest),"slot %d"%dest]]
	var target := ui.slot_rect(dest).get_center()
	check(not r.exchange(-1,8) and not r.exchange(8,r.slots.size()) and not r.exchange(8,8),"reject out-of-range and unchanged drops")
	var voucher := Run.new()
	voucher.slots[8] = voucher.card(28)
	check(not voucher.exchange(8,0) and voucher.at(8)==28 and voucher.at(0)==0,"an invalid drop never reports a successful fit")
	check(voucher.exchange(8,9) and voucher.at(9)==28,"a voucher can move within cargo")
	mouse(ui,ui.slot_rect(8).get_center(),true)
	var movement := InputEventMouseMotion.new()
	movement.position = target+ui.offset
	ui.handle(movement)
	check(ui.drag_from==8,"begin dragging a real cargo card")
	lab._lost_focus()
	mouse(ui,target,false)
	check(ui.drag_from<0 and r.at(8)>0 and r.at(dest)==0,"a stale release after focus loss cannot move cargo")
	mouse(ui,ui.slot_rect(8).get_center(),true)
	ui.handle(movement)
	mouse(ui,target,false,true)
	check(ui.drag_from<0 and r.at(8)>0 and not r.at(dest),"a canceled release over a valid target does not equip cargo")
	drag(ui,ui.slot_rect(8).get_center(),Vector2(10,10))
	check(r.at(8)>0,"cancel drag")
	drag(ui,ui.slot_rect(8).get_center(),target)
	check(r.space()==8 and r.at(dest)>0,"drag equip")

func check_return(ui: Dock,r: Run) -> void:
	ui.execute("offer 1")
	ui.execute("roll")
	check(ui.armed_id==0 and ui.offer==-1,"refresh cancels purchase")
	ui.execute("offer 1")
	check(ui.armed_id>0 and r.at(8)==0,"refreshed stock needs confirmation")
	ui.execute("launch")
	check(lab.fx!=null and lab.stage_id==1 and not lab.flow.bridge.departing,"first launch uses the dock camera")
	preload("res://tests/presentation/BridgeDriver.gd").passage(lab)
	for i in 240: lab.advance(Z,R,true,Z)
	for batch in lab.sector.waves.size():
		if lab.duel.finished: break
		Fixture.clear_stream(lab.sector)
		lab.sector.intro = 0
		lab.advance(Z,R,false,Z)
	check(lab.duel.finished,"clear")
	lab._process(lab.feedback.finish_delay+.02)
	check(ui.arrival.visible and ui.arrival.funds==r.p.funds,"next arrival")
	ui.arrival._process(2.0)
	check(ui.arrival.visible and ui.arrival.speed>.8 and ui.arrival.coat==0. and ui.arrival.distance>2200.,"the hull is still physical after two seconds of travel")
	ui.arrival._process(ui.arrival.duration-2.+.01)
	check(not ui.arrival.visible,"automatic transition")
	check(ui.visible and r.wave==2,"return")

func check_promotion(ui: Dock,r: Run) -> void:
	ui.r = Run.new()
	ui.drag_from = 17
	for n: int in Run.DATA:
		ui.r.slots[17] = ui.r.card(n)
		if n in Run.EFFECT_SLOT:
			check(ui.placement()==Run.EFFECT_SLOT[n] and Run.DATA[n].normal.begins_with("装在"+Run.PART[ui.placement()]+"位"),"placement advice for "+Run.DATA[n].name)
		else:
			check(ui.placement()==-1 and not Run.DATA[n].normal.begins_with("装在"),"no implied fitting restriction for "+Run.DATA[n].name)
	ui.drag_from = -1
	ui.r = r
	# A merge can finish in a fitted slot even if the other card is in cargo.
	r.replace_offer(0,1)
	r.slots[0] = r.card(1)
	r.slots[8] = r.card(1)
	r.rebuild()
	ui.execute("offer 0")
	check(ui.delivery_slot()==0 and ui.placement()==-1,"unrestricted triple shows merge destination only")
	ui.execute("offer 0")
	check(r.triples==1 and ui.promotion_slot==0 and ui.lights.promoted==ui.slot_rect(0) and ui.lights.reveal==0,"mark the precise merged slot")
	check(not r.pending.is_empty() and r.slots[0].elite,"show discovery before the new elite")
	ui.lights.hide()
	ui.lights._process(1.5)
	check(ui.lights.reveal==0,"do not play the reveal behind discovery")
	if r.pending.size():
		var chosen: int = r.pending.front().choices[0]
		var key := InputEventKey.new()
		key.pressed = true
		ui.pointer = Vector2.ZERO
		key.keycode = KEY_ENTER
		ui.handle(key)
		check(ui.keyboard_choice==-1 and r.pending.size()==1,"an unprimed Enter never claims a reward")
		key.keycode = KEY_LEFT
		ui.handle(key)
		check(ui.keyboard_choice==2 and r.pending.size()==1,"left previews the last item without submitting")
		key.keycode = KEY_RIGHT
		ui.handle(key)
		check(ui.keyboard_choice==0 and r.pending.size()==1,"right wraps across the recovery bay")
		key.keycode = KEY_ENTER
		ui.handle(key)
		check(ui.keyboard_choice==-1 and not r.pending.size(),"confirm once and release the keyboard selector")
		check(r.at(8)==chosen and ui.lights.delivered==ui.slot_rect(8) and ui.lights.delivery_time==0,"trace the claimed item separately from the merged slot")
		check(r.note.is_empty(),"merge and claim use slot glints, no persistent banner")
		check(ui.Dialog.berth(7)=="核心 2" and ui.Dialog.berth(17)=="货舱 10","end positions use their physical labels")
		ui.lights.pulse(ui.slot_rect(2),Color.WHITE)
		check(ui.lights.delivery_time>1.4,"cancel the claim glint on equipment change")

func check_full_loadout(ui: Dock,r: Run) -> void:
	r.slots[8] = {}
	r.tier = 6
	r.wave = 11
	r.enter()
	for i in 8: r.slots[i] = r.card([46,85,1,52,68,19,96,62][i],i%3==0)
	for i in 5: r.slots[i+8] = r.card([10,75,91,84,42][i])
	r.rebuild()
	r.p.layers[0] = 275
	r.p.layers[10] = 144
	ui.execute("slot 1")
	await paint()
	ui.execute("exit")
	await paint()
	var cancel := InputEventKey.new()
	cancel.pressed = true
	cancel.keycode = KEY_ENTER
	ui.handle(cancel)
	check(ui.visible and not ui.modal_open() and lab.campaign==r,"cancel exit")
	check(ui.faction_order().slice(0,2)==[0,10],"active layers descending")
	ui.execute("tag 0")
	await paint()
	ui.execute("model 1")
	ui.execute("close")
	check(ui.focus==0 and ui.dialog.kind==ui.Kind.FACTIONS,"model archive returns to the same pact")
	ui.execute("close")
	ui.execute("tag 2")
	var old := r.p.layers[2]
	r.p.layers[2] = 123
	var summary := ui.faction_summary(2)
	check(r.p.layers[2]==123 and not r.p.active(2),"preview preserves inactive state")
	r.p.layers[2] = 0
	check(summary!=ui.faction_summary(2) and "121.5%" in summary[0],"inactive preview uses actual layers")
	r.p.layers[2] = 123
	await paint()
	r.p.layers[2] = old
	ui.execute("close")
	ui.execute("tag 10")
	await paint()
	var pieces := r.p.pieces[10]
	r.p.pieces[10] = 2
	ui.queue_redraw()
	await paint()
	r.p.pieces[10] = pieces
	ui.execute("close")
	ui.execute("info")
	await paint()
	ui.execute("close")

func check_restart(ui: Dock,r: Run) -> void:
	ui.execute("launch")
	var snapshot := r.p.layers[0]
	for i in 900:
		lab.duel.protected_ticks = 120
		advance_target()
		if r.p.layers[0]>snapshot:
			check(lab.fx.gains.has(0) and lab.fx.gains[0].tick==lab.tick,"combat gain on trigger tick")
			await paint()
			break
	check(r.p.layers[0]>snapshot,"growth")
	lab.restart()
	check(r.p.layers[0]==snapshot,"restart restores snapshot")
	lab.flow.title()

func check_drift_awards(ui: Dock) -> void:
	Fixture.first_port(lab)
	var r := lab.campaign
	r.slots[2] = r.card(5)
	r.rebuild()
	ui.arrival.finish()
	ui.execute("launch")
	for i in 2: lab.fx.drift(false)
	check(r.p.layers[4]==6,"ordinary drifts each grant three stacks")
	lab.ship.perfect_turn = true
	lab.fx.drift(false)
	check(r.p.layers[4]==6 and r.p.layers[9]==0 and r.p.layers[11]==0,"perfect drift shares the two-drift cap and only Comet gains stacks")
	check(not r.p.active(4) and r.p.trail==10 and lab.fx.gains.size()==1,"stored layers do not activate stats")
	for i in 3: lab.fx.drift(false)
	check(lab.fx.gains[4].amount==6,"same tick gains merge at the cap")
	lab.restart()
	check(r.p.layers[4]==0 and lab.fx.gains.is_empty(),"no stale gain after restart")
	r.p.layers[4] = 998
	r.award(5,2)
	check(r.p.layers[4]==999 and lab.fx.gains[4].amount==1,"feedback uses actual gain")
	r.award(5)
	check(lab.fx.gains[4].amount==1,"cap gives no feedback")
	lab.flow.title()

func check_stored_layers() -> void:
	var gate := Run.new()
	gate.enter()
	gate.slots[0] = gate.card(65)
	gate.rebuild()
	gate.award(65,6)
	check(gate.p.layers[3]==10 and gate.p.layers[9]==0,"capped to two stack awards")
	gate.p.pieces[3] = 3
	gate.p.compile_stats()
	check(gate.p.active(3) and gate.p.layers[3]==10,"stored layers activate")
	var funds := gate.p.funds
	gate.p.grant(13,10,true)
	check(gate.p.layers[13]==10 and gate.p.funds==funds,"inactive dividend stores without payout")
	gate.enter()
	gate.slots[1] = gate.card(43)
	gate.slots[2] = gate.card(16)
	gate.rebuild()
	gate.p.pieces[Run.P.SHARE] = 2
	gate.award(43,2)
	check(gate.gains[43]==8 and not gate.p.layers[Run.P.SHARE],"share waits until launch")
	gate.award(43)
	check(gate.gains[43]==12,"no mid-port share bonus")

func check_departures() -> void:
	for n: int in Run.DATA:
		if Run.DATA[n].get("instant",false) or Run.DATA[n].get("stored",false): continue
		for elite: bool in [false,true]:
			var run := Run.new()
			run.enter()
			var slot := 8 if Run.DATA[n].cargo else 2*int(Run.EFFECT_SLOT.get(n,n%4))
			run.slots[slot] = run.card(n,elite)
			run.rebuild()
			check(run.has(n),"owner %d"%n)
			run.leave()
			check(run.before.size()>0,"depart %d"%n)

func advance_target() -> void:
	var aim := R if lab.sector.units.is_empty() else lab.ship.pos.direction_to(lab.sector.units[0].p)
	lab.ship.heading = aim
	lab.advance(Z,aim,true,Z)

func check_combat_loadouts(ui: Dock) -> void:
	# Module numbers are stable but sparse. Test two complete loadouts.
	for batch: Array in [[85,86,87,88,89,90,91,92],[93,95,96,97,98,99,100,101]]:
		Fixture.first_port(lab)
		var r := lab.campaign
		for i in 8:
			check(Run.DATA.has(batch[i]),"live module in combat fixture")
			r.slots[i] = r.card(batch[i],true)
		r.rebuild()
		ui.arrival.finish()
		ui.execute("launch")
		for i in 900:
			if lab.duel.finished: break
			lab.duel.protected_ticks = 50
			lab.duel.charge = 100
			lab.activate = i==89
			advance_target()
			if i==89: check(lab.duel.pulse>0,"the equipped ship activates overdrive")
		check(lab.tick==900 or lab.duel.finished,"the loadout advances through empty spawn intervals")
		lab.flow.title()

func check_stack_values() -> void:
	for wave in range(1,16):
		for elite: bool in [false,true]:
			var run := Run.new()
			run.wave = wave
			run.slots[0] = run.card(1,elite)
			run.rebuild()
			run.p.pieces[0] = 3
			run.award(1)
			check(run.p.layers[0]==(2 if elite else 1),"fixed stacks wave %d elite %s"%[wave,elite])

func check_packed_cargo() -> void:
	var packed := Run.new()
	packed.enter()
	for i in range(8,18):
		packed.slots[i] = packed.card(100+i-8 if i!=10 else 110)
		packed.pool[packed.at(i)] -= 1
	packed.rebuild()
	packed.replace_offer(0,1)
	check(not packed.buy(0),"reject a physical purchase with no free berth")
	check(packed.p.funds==4 and packed.offers[0]==1 and not packed.at(0),"full cargo cannot auto-equip")
	packed.replace_offer(0,4)
	var cash := packed.p.funds
	check(packed.buy(0),"buy an instant order with full cargo")
	check(packed.p.funds==cash-1 and not packed.at(0) and packed.pending.size()==1,"instant item needs no cargo slot")
	check(packed.choose(0),"claim the instant order")
	check(not packed.has(4) and packed.pending.is_empty() and packed.at(8)==100,"instant order does not displace a physical card")
	var market := Run.new()
	market.enter()
	market.acquire(1,2,0,true)
	market.acquire(1,2,8,true)
	market.acquire(1,2,9,true)
	check(market.slots[0].elite and market.pending[0].choices.size()==3,"triple")
	check(market.choose(0),"claim a discovery after merging")
	check(market.pending.is_empty() and market.at(8)>0,"discover")

func check_port_actions(ui: Dock) -> void:
	var r := Run.new()
	r.fleet_rng.seed = 159
	r.stock_rng.seed = 256
	r.enter()
	r.p.funds = 10
	r.offers.assign([146,19,81,121,57,82])
	for i in 10: r.slots[i+8] = r.card(39)
	r.slots[0] = r.card(35)
	r.slots[1] = r.card(44)
	r.slots[2] = r.card(93)
	r.rebuild()
	ui.open(r,true)
	await paint()
	ui.execute("offer 0")
	ui.execute("offer 0")
	check(ui.armed_id==0 and r.offers[0]==146 and r.p.funds==10,"full hold allows inspection without arming purchase")
	ui.execute("offer 5")
	ui.execute("offer 5")
	check(ui.dialog.kind==ui.Kind.DIRECT and not ui.dialog.options.is_empty(),"instant protocol choice is available at capacity")
	if ui.dialog.kind==ui.Kind.DIRECT:
		var cost := r.price(5)
		ui.execute(ui.dialog.options[0].key)
		check(r.p.funds==10-cost and r.space()<8,"instant reroll pays once and keeps cargo intact")
	await paint()
	if DisplayServer.get_name()=="headless":
		ui.zones = [[ui.slot_rect(8),"slot 8"],[ui.slot_rect(5),"slot 5"]]
	else:
		ui.execute("shop")
		await paint()
	for i in 10:
		drag(ui,ui.slot_rect(8).get_center(),ui.slot_rect(5).get_center())
		drag(ui,ui.slot_rect(5).get_center(),ui.slot_rect(8).get_center())
	check(r.at(8)==39 and r.at(5)==0,"consecutive refits keep their hit targets")
	var proceeds := r.sell_value(8)
	var cash := r.p.funds
	drag(ui,ui.slot_rect(8).get_center(),ui.Layout.STORE.get_center())
	check(r.at(8)==0 and r.p.funds==cash+proceeds,"sell drop credits the exact quote once")
