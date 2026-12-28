extends "res://tests/fixtures/TestSuite.gd"
const Fixture := preload("res://tests/fixtures/BuildFixture.gd")
const Console := preload("res://tests/presentation/BridgeDriver.gd")
const CampaignText := preload("res://src/ui/CampaignText.gd")

const EffectText := preload("res://src/ui/EffectText.gd")
# Exercise the real canvas and hit targets at design resolution. By default
# no screenshots are written. An explicit scratch directory enables previews.
const Lab := preload("res://src/app/Game.gd")
const Run := Lab.Run
const S := Lab.Sector
const V := Run.Voyage
const Z := Vector2.ZERO
var lab := Lab.new()

func paint(label: String) -> void:
	lab.flow.queue_redraw()
	lab.instruments.queue_redraw()
	lab.flow.dock.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)>0,"canvas "+label)
	save_frame(label,Vector2i(672,378))

func mouse_button(at: Vector2,down: bool,button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.pressed = down
	e.button_index = button
	lab.flow.handle(e)

func click(at: Vector2,button := MOUSE_BUTTON_LEFT) -> void:
	mouse_button(at,true,button)
	mouse_button(at,false,button)

func tap(target: String) -> void:
	var dock := lab.flow.dock
	for zone: Array in dock.zones:
		if zone[1]!=target: continue
		var pt: Vector2 = zone[0].get_center()
		if dock.key_at(pt)!=target: continue
		click(pt+dock.offset)
		return
	check(false,"missing interactive target "+target)

func toggle_terms() -> void:
	var dock := lab.flow.dock
	var current := dock.dialog.module_id
	for visible_: bool in [true,false]:
		tap("terms")
		await paint("")
		check(dock.dialog.module_id==current and dock.dialog.show_terms==visible_,
			"the glossary toggles in place while purchases are disabled")

func offer_widths() -> void:
	var dock := lab.flow.dock
	var records := lab.flow.records
	var tags := PackedStringArray()
	for title: String in Run.P.NAMES: tags.append("+"+title)
	var dense := records.tag_layout(tags)
	for i in tags.size():
		var pos: Vector2 = dense.points[i]
		check(pos.y<=21 and pos.x+EffectText.text_width(tags[i],dense.size)<=489,"record emblem %d stays whole"%i)
	for t in 6:
		check(EffectText.text_width(Run.P.NAMES[t]+"  999 层",20)<=154,"maximum archived layers %d"%t)
	for i: int in Run.DATA:
		var data: Dictionary = Run.DATA[i]
		check(EffectText.text_width(data.name,20)<=161,"%d: cargo name"%i)
		check(EffectText.text_width(data.name+" + "+Run.P.NAMES[0],20)<=313,"%d: badge recipient"%i)
		if data.tier not in [3,5,6]: continue
		var limit := dock.effect_text(0,543,422,i,false,20,true)
		check(limit<=664,"%d: reward text %.1f"%[i,limit])
		check(EffectText.text_width(EffectText.limits(data),18)<=422,"%d: reward limits"%i)
		check(EffectText.text_width(data.name,33)<=455,"%d: reward title"%i)
		for mask: int in (1<<data.tags.size()):
			var list := []
			for j: int in data.tags.size():
				if mask & (1<<j): list.append(data.tags[j])
			var line := dock.reward_affiliations(data.tags,list)
			check(EffectText.text_width(line,20)<=464,"%d: long affiliations (%d)"%[i,EffectText.text_width(line,20)])

	for kind in 3:
		var contract := V.Ordeals.new()
		for grade in 3:
			var choice := {"kind":kind,"percent":V.Ordeals.SIZE[kind][grade]}
			check(EffectText.text_width(CampaignText.ordeal(choice),25)<=470,"ordeal card copy fits")
		contract.history = [{"kind":kind}]
		contract.hull = 1.14
		contract.received = 0.86
		contract.power = 1.13
		check(EffectText.text_width(CampaignText.summary(contract),17)<=354,"ordeal inspector fits, width %d"%EffectText.text_width(CampaignText.summary(contract),17))

func prepare() -> Run:
	var r := Run.new()
	r.fleet_rng.seed = 610135
	r.stock_rng.seed = 700502
	r.tier = 6
	r.set_bans([1,2,3,8,13,16,14])
	return r

func play_through() -> void:
	var f := lab.flow
	var dock := f.dock
	f.title()
	await paint("title")
	lab.manual = true
	check(Console.path(lab,["log"]),"log route")
	await paint("notes")
	const Notes := preload("res://src/ui/ReleaseNotes.gd")
	check(f.bridge.panel.page=="log" and Notes.VERSION==ProjectSettings.get_setting("application/config/version"),"current release")
	var bilingual := true
	for item: Array in Notes.RELEASES:
		bilingual = bilingual and Lab.L.EN.has(item[1]) and Lab.L.EN.has(item[2])
	check(bilingual,"all archived gameplay changes have English copy")
	Console.key(lab,KEY_ESCAPE)
	Console.settle(lab)
	check(f.bridge.visible and f.bridge.panel.page=="home","dismiss log")
	check(Console.path(lab,["db","enemies"]),"open cockpit database")
	var files := f.bridge.panel
	await paint("locked")
	check(not files.identified(files.files.targets[files.item]) and files.fleet.material==files.contact_mask,"unknown ships use the optical mask")
	Console.key(lab,KEY_3)
	await paint("")
	check(files.files.targets[files.item]=="K" and files.fleet.material==files.contact_mask,"unseen boss does not expose its portrait")
	for key: String in V.Stats.ROWS: f.session.archive.discover(key)
	for chapter in 3:
		for key: String in files.Best.SECTIONS[chapter]:
			files._entry(files.files.targets.find(key))
			await paint("archive"+key if key in ["B","p","D","Y"] else "")
			var bounds: Rect2 = files.Best.FOOTPRINT[key]
			var extent: Vector2 = bounds.size*files.Best.view_scale(key)
			check(extent.x<=502.1 and extent.y<=502.1 and files.fleet.material==files.contact_light,"identified portrait fits the optic "+key)
			check(files.identified(key),"recognized contact "+key)
			check(not files.Best.Files.cue(key).is_empty(),"missing dock cue "+key)
			if chapter<2:
				check(not files.sheets.is_empty(),"entry text "+key)
			else:
				check(files.sheets.is_empty() and files.sector==1,"boss has a single stats readout "+key)
			check(not files.archive_act("tactics") and not files.archive_act("inspect"),"retired controls "+key)
			check(files.file_view==files.FileView.DATA and f.bridge.visible,"stay on contact "+key)
	f.title()
	lab.manual = false
	var book := f.book
	book.open()
	await paint("guide")
	for command: String in ["next","slide 4","prev","exit"]:
		var hit := false
		for zone: Array in book.zones:
			if zone[1]!=command: continue
			click(book.offset+zone[0].get_center())
			hit = true
			break
		check(hit,"guide button "+command)
		if command=="exit":
			check(not book.visible and f.bridge.visible,"return to console from guide")
		else:
			await paint("")
			check(book.page=={"next":1,"slide 4":4,"prev":3}[command],"guide navigation "+command)
			check(book.last_view==book.LESSONS[book.page][1],"live guide slide "+command)
	f.title()
	f.records.open()
	await paint("empty_records")
	f.records.close()
	f.title()
	var r := prepare()
	lab.campaign = r
	for i in 13:
		var n: int = [1,85,19,46,68,72,86,96,35,98,89,30,60][i]
		r.slots[i] = r.card(n)
		r.pool[n] -= 1
	r.rebuild()
	r.p.layers[0] = 260
	for w: int in [4,8]:
		r.wave = w
		check(r.burden.offer(r) and r.burden.accept(r,0),"early rewards")
		while r.pending.size(): r.choose(0)
	r.wave = 13
	r.defense = r.defense_limit()
	f.rest()
	dock.arrival.finish()
	await paint("port")
	var contacts := 0
	for group: String in r.voyage.groups: contacts += group.length()
	check(dock.radar.visible and dock.radar.used==contacts,"one preview per scheduled ship")
	dock.pointer = Vector2(dock.radar.LEFT+65,540)
	await paint("intel")
	check(dock.radar.used==contacts+1 and dock.radar.contacts[contacts].preview==r.voyage.groups[0][0],"hover exposes only the selected target")
	dock.pointer = Vector2.ZERO
	dock.selected = 3
	await paint("receivers")
	check(not dock.radar.visible,"hide enemy art while inspecting gear")
	check(dock.receivers(46)==Lab.L.t(Run.P.NAMES[Run.P.HEAT]),"live beneficiaries don't name inactive Volley")
	dock.selected = -1
	tap("launch")
	check(r.wave==14 and not dock.visible,"wave 14 launch")
	lab.waiting = false
	lab.duel.finished = true
	f._choose(0)
	for i in 80:
		if r.burden.choices.any(func(c: Dictionary) -> bool: return c.id==Run.TRANSFER): break
		r.burden.choices.clear()
		r.burden.offer(r)
	await paint("draft")
	check(dock.drafting and r.burden.choices.size()==3,"third draft")
	var index := -1
	for j in 3:
		if r.burden.choices[j].id==Run.TRANSFER: index = j
	check(index!=-1,"found credential fixture")
	if index<0: return
	tap("reward %d"%index)
	await paint("archive")
	check(dock.dialog.kind==dock.Kind.MODULE,"inspect credential")
	await toggle_terms()
	dock.execute("close")
	await paint("")
	var badge: int = r.burden.choices[index].tag
	var claim := Vector2(dock.choice_hit(index,3).get_center().x,865)+dock.offset
	mouse_button(claim,true)
	check(dock.pressed=="claim %d"%index,"hold a real reward button")
	strategy_key(KEY_ESCAPE)
	mouse_button(claim,false)
	check(r.wave==14 and dock.drafting and r.burden.history.size()==2,"escape cancels the pending reward click")
	if not dock.drafting: return
	tap("claim %d"%index)
	check(not dock.modal_open() and r.slots.slice(8).any(func(item: Dictionary) -> bool: return item.get("badge")==badge),"credential stored without a target prompt")
	dock.arrival.finish()
	check(f.approach.visible,"manual final approach shows reserve")
	f.approach.finish()
	await paint("lastport")
	check(r.burden.history.size()==3 and not dock.drafting and r.wave==15,"start last port")
	tap("launch")
	lab.waiting = false
	lab.duel.finished = true
	lab.duel.armor = 58.7
	lab.duel.shield = 19.6
	lab.ship.fuel = 34.7
	r.ledger.bosses = 4
	r.run_id = "test-e2e"
	for wave in range(1,16):
		var plan := V.new(wave,r.fleet_rng)
		plan.score_rate = (1.0 if wave<5 else (1.05 if wave<9 else (1.155 if wave<15 else r.burden.score_rate)))
		r.ledger.award(plan)
	f.session.finish(r,lab.duel,lab.ship)
	lab.feedback.finish_delay = 0
	await paint("victory")
	f._choose(0)
	await paint("fit")
	check(r.fitting and dock.visible and dock.ship.visible,"last fit")
	for zone: Array in dock.zones:
		var key: String = zone[1].get_slice(" ",0)
		check(key not in ["offer","up","lock","roll","sell","dispatch","ledger"],"market action in fit "+zone[1])
	click(dock.slot_rect(0).get_center()+dock.offset,MOUSE_BUTTON_RIGHT)
	await paint("")
	check(dock.dialog.kind==dock.Kind.MODULE,"inspect installed gear during final fitting")
	await toggle_terms()
	dock.execute("close")
	await paint("")
	tap("slot 0")
	await paint("fitpreview")
	tap("launch")
	check(r.endless and not dock.visible and r.rescues==0,"seal")
	lab.waiting = false
	lab.sector.intro = 0
	for i in 38: lab.advance(Z,Vector2.RIGHT,false,Z)
	await paint("onslaught")
	var d := lab.sector
	for i in 3:
		Fixture.land_batch(d,lab.ship)
		for u: S.Unit in d.units.duplicate(): d.kill(u)
		d.intro = 0
		lab.advance(Z,Vector2.RIGHT,false,Z)
	check(d.boss!=null and r.voyage.endless==4,"fourth wave boss")
	for tick in 292:
		d.protected_ticks = 83
		lab.advance(Z,Vector2.RIGHT,false,Z)
		if tick==156: await paint("reinforcement")
	check(d.units.size()>2,"adds on screen")
	await paint("mixed")
	d.ledger.damage(9876543,true)
	d.kill(d.boss.core)
	lab.advance(Z,Vector2.RIGHT,false,Z)
	check(d.finished and d.escorts()==0 and d.voyage.endless==4,"all escorts depart with the boss")
	await paint("overtime-finale")
	check(not dock.visible and lab.feedback.finish_delay>0,"endless finale renders without the picker")
	lab._process(lab.feedback.finish_delay)
	await paint("overtime")
	check(dock.visible and dock.drafting and r.burden.choices.size()==3,"three score, damage and stack options")
	tap("claim 2")
	d = lab.sector
	lab.waiting = false
	d.intro = 0
	check(d.voyage.endless==5 and r.burden.history.size()==4,"choice enters endless wave five")
	r.defense = 1
	d.ledger.loss(2322.28,true)
	d.armor = 0.0
	lab.advance(Z,Vector2.RIGHT,false,Z)
	check(d.finished and lab.threat_layer.layer==0,"final damage lowers the enemy projectile layer")
	lab.feedback.finish_delay = 0
	await paint("result")
	check(f.exhausted() and f._right_action()==1,"end instead of rescue")
	f.title()
	f.records.open()
	var records := f.records
	await paint("clears")
	check(records.list().size()==1 and records.current().score==r.ledger.campaign_score,"clear archived before refit")
	var shown_bosses := []
	for portrait in records.route:
		if portrait.visible: shown_bosses.append(portrait.preview)
	check(shown_bosses==r.schedule,"visible boss portraits match the saved schedule in order")
	await record_portraits()
	check(not records.hits.has("select 0") and not records.hits.has("page 1"),"single clear has no false navigation")
	for j in range(1,4):
		click(records.offset+records.hits["panel %d"%j].get_center())
		await paint("review"+str(j))
		check(records.section==j,"read record panel %d"%j)
	click(records.offset+records.hits["page 1"].get_center())
	await paint("review15")
	check(records.page==1 and not records.hits.has("page 1") and records.hits.has("page -1"),"last seven waves")
	records.key_pressed(KEY_DOWN)
	records.key_pressed(KEY_PAGEDOWN)
	records.choose("panel 3")
	records.choose("mode 0")
	check(records.section==3 and records.page==1,"same record and repeated actions retain the last page")
	click(records.offset+records.hits["mode 1"].get_center())
	await paint("review_endless")
	check(records.extra and records.current().score==r.ledger.score and records.current().ended,"separate final endless record")
	records.close()
	for i in 7:
		var snapshot: Dictionary = f.session.archive.records[0].duplicate(true)
		snapshot.run_id = "independent-%d"%i
		snapshot.endless = {}
		snapshot.bosses = ["K","A","R","Y"]
		f.session.archive.records.append(snapshot)
	f.records.open()
	await paint("")
	click(records.offset+records.hits["select 6"].get_center())
	await paint("")
	check(records.selected==6 and records.hits.has("select 7"),"multiple pages of completed voyages")
	check(records.hits.has("select 0") and not records.hits.has("mode 1"),"last group links to previous clears only")
	check(records.route[3].preview=="Y","moving groups updates the selected finale")
	records.choose("panel 3")
	records.key_pressed(KEY_PAGEDOWN)
	records.key_pressed(KEY_TAB)
	check(records.page==1 and not records.extra,"no endless record cannot reset the current page")
	records.close()
	f.begin_voyage()
	f.bans.close(true)
	f.dock.arrival.finish()
	f.title()
	lab.manual = true
	check(Console.solo(lab) and f.bridge.panel.page=="profile","existing voyage visible")
	await paint("resume")
	Console.choose(lab,"new")
	lab.manual = false
	await paint("overwrite")
	check(f.session.prompt=="new","do not overwrite progress silently")
	f.session.decide(0)
	f.title()

func new_shapes() -> void:
	var f := lab.flow
	for key: String in ["A","R","Y"]:
		f.title()
		Fixture.launch(lab,V.Stats.BOSSES.find(key),0)
		lab.waiting = false
		var d := lab.sector
		d.intro = 0
		for i in 199:
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
			if i==57: await paint("portrait"+key)
		await paint("crown"+key)
		check(d.boss.regalia.casts==1,"visible signature "+key)
		d.kill(d.boss.core)
		lab.advance(Z,Vector2.RIGHT,false,Z)
		for j in 6:
			lab.feedback.advance_fx(0.08,lab.ship.pos)
			await RenderingServer.frame_post_draw
		check(d.finished,"finish "+key)
	for group: String in ["pcv","srS"]:
		f.title()
		f.launch(Fixture.plan(13))
		lab.waiting = false
		var d := lab.sector
		var plan := V.new(13,d.fleet_rng)
		plan.groups = PackedStringArray([group])
		plan.total = plan.strength(group)
		d.setup(plan)
		d.intro = 0
		for u in d.units: u.cd = 75
		for i in 141:
			d.protected_ticks = 100
			lab.advance(Z,Vector2.RIGHT,false,Z)
			if i==43 or i==80: await paint("elite"+group+str(i))
		check(d.units.size()>=3,"elite formation "+group)

func record_portraits() -> void:
	var records := lab.flow.records
	var portrait := records.route[0]
	var redraws := [0]
	var count := func() -> void: redraws[0] += 1
	portrait.draw.connect(count)
	records.queue_redraw()
	await RenderingServer.frame_post_draw
	check(redraws[0]==0,"unchanged record portraits survive a page repaint")
	var scale_before := records.scale
	records.scale *= 0.8
	records.queue_redraw()
	await RenderingServer.frame_post_draw
	check(redraws[0]==1,"a changed screen scale refreshes portrait line widths")
	portrait.draw.disconnect(count)
	records.scale = scale_before
	records.queue_redraw()
	await RenderingServer.frame_post_draw

func range_display() -> void:
	lab.flow.title()
	var r := Run.new()
	r.wave = 5
	r.voyage = V.new(5,r.fleet_rng)
	r.voyage.groups = PackedStringArray(["SS"])
	r.voyage.total = r.voyage.strength("SS")
	for i in 3:
		var n: int = [24,106,81][i]
		r.slots[i] = r.card(n)
		r.pool[n] -= 1
	r.rebuild()
	r.leave()
	lab.campaign = r
	lab.flow.launch(lab.campaign.voyage)
	lab.waiting = false
	lab.manual = true
	lab.sector.setup(r.voyage) # Fixed target for the distance indicator.
	lab.sector.intro = 0
	lab.ship.pos = Vector2(-450,0)
	lab.ship.vel = Vector2(340,0)
	lab.ship.gun = Vector2.RIGHT
	lab.ship.heading = Vector2.RIGHT
	lab.duel.shield = 0
	for tick in S.Light.FLIGHT:
		if not lab.sector.stream or not lab.sector.units.is_empty(): break
		lab.sector.stream.step(lab.sector)
	var u := lab.sector.units[0]
	u.p = Vector2(375,0)
	u.prev = u.p
	var round_info := {"start":lab.ship.pos,"dir":Vector2.RIGHT}
	lab.fx.guns.stamp(round_info)
	lab._sync(true)
	lab.ordnance.queue_redraw()
	await paint("range_bonus")
	check(not round_info.has("guide") and lab.fx.guns.distance_bonus(u.p)==1.5,"long range bonus without steering")
	lab.manual = false
	await fixed_dust()
	lab.flow.title()

func fixed_dust() -> void:
	lab.set_process(false)
	var draws := [0,0]
	var stars := func() -> void: draws[0] += 1
	var shots := func() -> void: draws[1] += 1
	lab.draw.connect(stars)
	lab.ordnance.draw.connect(shots)
	for i in 3:
		lab._sync(false)
		await RenderingServer.frame_post_draw
	check(draws==[0,3],"a fixed view retains its star field while projectiles keep updating")
	lab.camera.motion(Z,0,0.08)
	lab._sky()
	await RenderingServer.frame_post_draw
	check(draws[0]==1,"zoom refreshes visible stars even between physics ticks")
	lab.draw.disconnect(stars)
	lab.ordnance.draw.disconnect(shots)
	lab.camera.motion(Z,0,0)
	lab.set_process(true)

func strategy_key(key: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = key
	e.pressed = true
	lab.flow.handle(e)

func strategy_controls() -> void:
	const Sg := Run.Strategy
	var flow := lab.flow
	var b := flow.bans
	var dock := flow.dock
	var samples := {
		Sg.TRAIN:[2,[24,51,30]],Sg.RELAUNCH:[3,[3,33]],Sg.RETEST:[2,[16]],
		Sg.VETERANS:[2,[24,51]],Sg.TRADE:[2,[3,103]],Sg.FOCUS:[2,[24,51,30]],
		Sg.REQUISITION:[12,[24,51,30]],
		Sg.REMOTE:[2,[37,3,90,149,15]],Sg.GRADUATE:[3,[90,149]],
		Sg.PRISM:[4,[0,0,0,0,3]]}
	var original := Lab.L.english
	for lang: bool in [false,true]:
		Lab.L.english = lang
		for id in range(1,Sg.CARDS.size()):
			if not Sg.valid(id): continue
			var card: Dictionary = Sg.CARDS[id]
			check(samples.has(id)==card.active,"all active strategies have input coverage")
			if lang:
				for source: String in [card.name,card.effect,card.upgrade,b.plans.note(id)]:
					check(source.is_empty() or Lab.L.t(source)!=source,"localized strategy %d"%id)
			flow.title()
			var r := Run.new()
			r.set_bans([0,1,4,6,10,12,13])
			r.mode = Run.Mode.AUTO
			r.stock_rng.seed = 580+id
			r.fleet_rng.seed = 35
			lab.campaign = r
			flow.session.start(r)
			flow.bridge.cover()
			b.open(r)
			strategy_key(KEY_ENTER)
			check(b.visible and b.selecting and not r.defense,"strategy before defense")
			if id==13:
				var move := InputEventMouseMotion.new()
				move.position = b.plans.cell(id).get_center()+b.offset
				flow.handle(move)
				check(b.plans.hovered==id and b.plans.focus!=id,"hover previews without changing the selection")
				strategy_key(KEY_ENTER)
				check(b.plans.focus==id and b.selecting and not r.strategy and not r.defense,"Enter on another preview cannot commit the previous choice")
			click(b.plans.cell(id).get_center()+b.offset)
			check(b.plans.focus==id and not r.strategy and not r.defense,"highlight is not commitment")
			if id==Sg.TRAIN:
				strategy_key(KEY_TAB)
				check(not b.selecting,"view pool mid-pick")
				strategy_key(KEY_ENTER)
				check(b.selecting and b.plans.focus==id,"return to the same strategy")
			await paint("strategy_%d_%d"%[id,int(lang)] if id in [1,24] else "")
			click(b.plans.OK.get_center()+b.offset)
			dock.arrival.finish()
			check(not b.visible and dock.visible and r.strategy==id and r.defense==card.defense and r.wave==1,"first dock and selected defense %d"%id)
			if not card.active and id not in [2,19,21]: continue
			if card.active:
				r.tier = 6
				r.wave = samples[id][0]
				r.p.funds = 12
				var ids: Array = samples[id][1]
				for i in ids.size():
					if not ids[i]: continue
					r.slots[i] = r.card(ids[i])
					r.slots[i].sortie = r.wave-1
					r.slots[i].position = i
					r.pool[ids[i]] -= 1
				r.rebuild()
				if id==Sg.TRADE: r.replace_offer(0,16)
			await paint("")
			var rng := r.stock_rng.state
			var balance := r.p.funds
			var stock := r.pool.duplicate()
			tap("strategy")
			await paint("")
			check(dock.dialog.kind==dock.Kind.STRATEGY,"flag opens dock strategy")
			if not card.active:
				strategy_key(KEY_ESCAPE)
				check(dock.dialog.kind==dock.Kind.NONE,"close passive strategy")
				continue
			var options := r.actions.options()
			check(options.size()>0,"legal order %d"%id)
			if options.is_empty(): continue
			if id==Sg.TRAIN: strategy_key(KEY_RIGHT)
			else: tap("order_pick 0")
			await paint("")
			if id in dock.orders.DOUBLE:
				check(dock.orders.pick.is_empty() and dock.orders.first>=0,"second choice required")
				tap("order_pick 0")
				await paint("order_%d_%d"%[id,int(lang)])
			check(r.stock_rng.state==rng and stock==r.pool and balance==r.p.funds and dock.orders.pick==options[0],"preview preserves stock, credits and selection %d"%id)
			if id==Sg.REMOTE:
				check(Lab.L.t("余烬") in dock.orders.preview and Lab.L.t("连珠") in dock.orders.preview,"new partner preview names both active factions")
			if id==Sg.TRAIN: strategy_key(KEY_ENTER)
			else: tap("order_apply")
			await paint("")
			check(dock.dialog.kind==dock.Kind.NONE and r.note.contains(Lab.L.t(card.name)),"apply on the real canvas %d"%id)
			check(r.p.funds==balance-card.cost,"only instant paid orders cost a credit")
			if id in Run.Orders.INSTANT or id==Sg.GRADUATE:
				check(not r.actions.available() and not r.use_strategy(options[0]),"no repeat after confirmation")
			else:
				check(r.actions.eligible()==options[0],"legal assignment retained")
				tap("strategy")
				await paint("")
				tap("order_clear")
				check(r.actions.assignment().is_empty() and dock.dialog.kind==dock.Kind.NONE,"clear target")
	flow.title()
	Lab.L.english = original

func passage() -> void:
	var f := lab.flow
	var dock := f.dock
	var gate := f.gate
	var cue := f.wave_cue
	var was_steady := lab.steady
	var original := Lab.L.english
	Lab.L.english = false
	lab.manual = true
	lab.steady = false
	lab.set_process(false)
	Fixture.first_port(lab)
	dock.arrival.finish()
	var r := lab.campaign
	r.slots[0] = r.card(1)
	r.rebuild()
	await paint("departure")
	dock.execute("launch")
	gate.set_process(false)
	cue.set_process(false)
	var bridge := f.bridge
	check(bridge.departing and gate.mode==gate.RELEASE and gate.previous,"leave the first port through the real bridge")
	Console.settle(lab,15)
	gate._process(1.13)
	check(not gate.previous and not cue.visible and lab.tick==0,"window clears before the crest or control")
	await paint("orbital-window")
	Console.settle(lab,38)
	cue.set_process(false)
	check(not bridge.visible and cue.visible and cue.age<0 and not cue.clearing,"handover to the combat crest")
	cue._process(0.38)
	check(cue.modulate.a>0.9,"crest is legible after handover")
	await paint("opening-crest")
	cue._process(0.38)
	check(not gate.visible and lab.hull.modulate.a==1 and cue.visible,"restore combat hull independently")
	var remaining := cue.duration-cue.age
	cue._process(remaining+0.001)
	check(not cue.visible and cue.duration+0.21<lab.sector.intro/60.0,"crest clears before first action")
	r.apply_layers(1,{0:3})
	r.uses[1] = 2
	lab.duel.finished = true
	lab._finish_combat()
	cue.set_process(false)
	check(cue.clearing and cue.visible and lab.feedback.finish_delay>0 and f.last_report.combat==3,"victory captures a local receipt")
	strategy_key(KEY_ESCAPE)
	check(not dock.visible and lab.duel.finished,"Escape cannot skip the unseen receipt")
	cue._process(0.5)
	await paint("victory-crest")
	cue._process(0.63)
	lab._process(lab.feedback.finish_delay+0.01)
	check(not cue.visible and gate.mode==gate.BLEND and lab.instruments.report.data==f.last_report,"crossfade into original solo receipt")
	gate.finish()
	await paint("solo-receipt")
	strategy_key(KEY_TAB)
	await paint("solo-sources")
	strategy_key(KEY_ENTER)
	dock.arrival.finish()
	gate.finish()
	await paint("dock-review")
	tap("receipt")
	await paint("previous-sources")
	check(dock.dialog.kind==dock.Kind.REPORT and f.last_report.wave==1 and f.last_report.modules[0].total==2,"review survives next port, with trigger count")
	strategy_key(KEY_ESCAPE)
	check(dock.visible and not dock.modal_open(),"review closes without leaving port")
	await paint("")
	dock.execute("launch")
	gate.set_process(false)
	cue.set_process(false)
	check(not bridge.departing and gate.mode==gate.LAUNCH and gate.previous and gate.hull==lab.hull,"later launches follow the live hull without another flyby")
	await RenderingServer.frame_post_draw
	gate._process(0.38)
	await paint("mid-flight")
	check(not gate.previous and gate.vessel.visible,"short departure drops the captured berth once")
	var screen_size := gate.vessel.get_screen_transform().x.length()
	check(is_equal_approx(gate.vessel.ink.pixel,1.0/maxf(1.0,screen_size)),"launch seams follow the shrinking model")
	gate._process(0.45)
	check(not gate.visible and lab.hull.modulate.a==1,"short departure returns control")
	f.title()
	check(not f.last_report and not cue.visible,"no previous-run receipt or crest")
	for mode: int in [Run.Mode.STANDARD,Run.Mode.AUTO]:
		r.mode = mode
		r.wave = 14
		check(f.Report.shown(r,false),"earlier boss defeat still reports combat stacks")
		r.wave = 15
		check(f.Report.shown(r,true) and not f.Report.shown(r,false),"only the final defeat omits the stack breakdown")
	var extra := V.new(15,r.fleet_rng,"",null,2)
	cue.enter(extra,false,true)
	check(cue.compact and cue.label=="本波肃清" and cue.duration<52.0/60 and cue.detail.contains("02"),"continuous endless combines the clear and the next wave")
	cue.enter(extra,true)
	check(cue.steady and cue.duration-cue.age<52.0/60,"resumed endless reveal fits a short formation")
	cue.enter(V.new(15,r.fleet_rng,"",null,4,0,{},V.NORMAL,V.Mode.SURVIVAL),false)
	check(cue.detail.begins_with("第 19 波") and cue.tint==cue.Chart.GOLD,"expedition continues numbering through endless bosses")
	cue.enter(V.new(4,r.fleet_rng,"D",null,0,0,{},V.NORMAL,V.Mode.RUSH),false)
	check(cue.label=="首领战" and cue.detail=="衔尾天龙","practice names the target instead of the campaign wave")
	Lab.L.english = true
	var finale := cue.clear_field("首领击破",true,false)
	check(cue.label=="Boss defeated" and roundi(finale*1000)==f.coop.Room.BREAK_MS,"boss crest and standings agree on timing in both modes")
	var lane := cue.clear_field("防区肃清",false,false)
	check(cue.label=="Lane clear" and roundi(lane*1000)<f.coop.Room.INTRO_MS,"show the last lane clear before control transfers")
	cue.finish()
	lab.steady = was_steady
	Lab.L.english = original
	lab.manual = false
	lab.set_process(true)

func crew_pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	for down: bool in [true,false]:
		event.pressed = down
		lab.flow.handle(event)

func crew_prompts() -> void:
	var ui := lab.flow.coop
	var pilot: Dictionary = ui.state.pilots[ui.me]
	var life: int = pilot.life
	pilot.life = 0
	ui._transition()
	ui.queue_redraw()
	await paint("crew-out")
	check(ui.art.sticker_seats.is_empty(),"a spectator prompt leaves messages in the inbox")
	check(ui.focus=="watch" and ui.zones.has("watch"),"spectating is the safe default after elimination")
	var comms := lab.flow.comms
	comms._process(0.0)
	var atlas := comms.atlas
	check(comms.visible and atlas!=null,"a fallen pilot can still signal the crew")
	var hover := InputEventMouseMotion.new()
	hover.position = ui.offset+ui.zones.exit.get_center()
	lab.flow.handle(hover)
	check(ui.focus=="exit","the pointer can explicitly choose leave")
	strategy_key(KEY_ESCAPE)
	check(ui.confirm_leave and ui.zones.is_empty(),"opening a prompt invalidates the previous click targets immediately")
	hover.position = Vector2.ZERO
	lab.flow.handle(hover)
	ui.queue_redraw()
	await paint("crew-leave")
	check(ui.focus=="cancel" and ui.zones.has("cancel") and not ui.zones.has("watch"),"the leave prompt cannot inherit exit focus")
	comms._process(0.0)
	check(not comms.visible and not comms.available(),"a modal cannot be covered by crew comms")
	crew_pad(JOY_BUTTON_DPAD_LEFT)
	ui.queue_redraw()
	await paint("")
	check(ui.focus=="exit","redrawing preserves an explicit selection")
	crew_pad(JOY_BUTTON_DPAD_RIGHT)
	crew_pad(JOY_BUTTON_A)
	check(not ui.confirm_leave and not ui.observer and ui.zones.is_empty(),"a controller can cancel without activating spectate on release")
	ui.execute("confirm")
	ui.party.paused = 1
	ui.party.rejoin_left = 16000
	await paint("crew-reconnect")
	check(not ui.confirm_leave and ui.focus=="" and ui.zones.keys()==["exit"],"reconnecting supersedes leave without arming exit")
	check(not comms.available(),"do not offer transmissions over a broken link")
	strategy_key(KEY_ESCAPE)
	strategy_key(KEY_ENTER)
	check(not ui.confirm_leave and not ui.party.closing,"Escape and Enter cannot stack a prompt or exit during reconnect")
	strategy_key(KEY_TAB)
	check(ui.focus=="exit","reconnect permits deliberate keyboard exit")
	ui.party._clear_pause()
	ui.queue_redraw()
	await paint("")
	check(ui.focus=="watch","reconnection drops the temporary exit selection")
	comms._process(0.0)
	check(comms.visible and comms.atlas==atlas,"resume the same crew palette after reconnecting")
	click(ui.offset+ui.zones.watch.get_center())
	check(ui.observer and ui.zones.is_empty(),"spectating immediately retires both old targets")
	await paint("crew-watch")
	check(ui.art.sticker_seats==[2],"only the watched crew's active portrait can replace its inbox message")
	click(ui.offset+ui.zones["switch 2"].get_center())
	check(ui.chosen_camera==2 and ui.focus=="switch 2","clicks update keyboard focus even without prior mouse motion")
	strategy_key(KEY_ESCAPE)
	ui.queue_redraw()
	await paint("")
	strategy_key(KEY_ENTER)
	check(not ui.confirm_leave and ui.observer,"Enter safely resumes spectating")
	await watch_controls()
	ui.observer = false
	ui.chosen_camera = 0
	pilot.life = life

func watch_controls() -> void:
	var ui := lab.flow.coop
	var peer: Dictionary = ui.state.pilots[2]
	var previous: String = peer.status
	ui.state.stage = "battle"
	peer.status = "fly"
	ui.party.watching = 2
	ui.queue_redraw()
	await paint("")
	crew_pad(JOY_BUTTON_DPAD_DOWN)
	check(ui.focus=="switch 2","focus starts on a pilot in the live feed")
	ui.queue_redraw()
	await paint("crew-switch")
	crew_pad(JOY_BUTTON_DPAD_DOWN)
	check(ui.focus=="confirm" and not ui.zones.has("exit"),"the live feed must ask before leaving")
	if ui.focus=="confirm":
		crew_pad(JOY_BUTTON_A)
		await paint("")
		check(ui.confirm_leave and ui.focus=="cancel","leaving the feed defaults to keep watching")
		crew_pad(JOY_BUTTON_A)
	ui.party.watching = 0
	ui.queue_redraw()
	await paint("")
	check(ui.zones.has("confirm") and not ui.zones.has("exit"),"waiting between feeds also protects the spectator")
	ui.state.stage = "dock"
	peer.status = previous

func crew_panel_updates() -> void:
	var ui := lab.flow.coop
	var room := ui.party.room
	var dock := lab.flow.dock
	room.now = room.due-15500
	ui._refresh_panel()
	await RenderingServer.frame_post_draw
	var draws := [0]
	var count := func() -> void: draws[0] += 1
	dock.draw.connect(count)
	room.now += 20
	ui._refresh_panel()
	await RenderingServer.frame_post_draw
	check(draws[0]==0,"an idle room within the same second keeps the shop layout")
	room.apply(2,room.s.seq,room.s.pilots[2].ack+1,"ready",[true])
	ui._refresh_panel()
	await RenderingServer.frame_post_draw
	check(draws[0]==1,"a peer's ready flag repaints the shop without waiting a second")
	room.now += 1000
	ui._refresh_panel()
	await RenderingServer.frame_post_draw
	check(draws[0]==2,"a clock update alone repaints the countdown")
	room.apply(2,room.s.seq,room.s.pilots[2].ack+1,"ready",[false])
	dock.draw.disconnect(count)
	var comms := lab.flow.comms
	comms._process(0.0)
	await RenderingServer.frame_post_draw
	draws[0] = 0
	comms.draw.connect(count)
	for i in 2: await RenderingServer.frame_post_draw
	check(draws[0]==0,"the radio button stays painted while the port is idle")
	ui.party.emotes[2] = {"at":ui.party.now,"frame":1}
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(draws[0]==2,"incoming messages animate on each frame")
	ui.party.emotes.clear()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(draws[0]==3,"clear the last message before the radio rests")
	comms.draw.disconnect(count)
	dock.show_all = true
	dock.queue_redraw()
	await RenderingServer.frame_post_draw
	var chat := comms.button()
	var hint := dock.hangar.CREW_HINT
	check(chat==dock.hangar.CREW_CHAT and not chat.intersects(hint),"port instructions have their own row above the crew")
	check(dock.zones.all(func(zone: Array) -> bool: return not chat.intersects(zone[0])),
			"the expanded faction list and market controls stay clear of chat")
	var previous := Rect2()
	for i in comms.Routes.CAPACITY:
		var b := comms.market_cell(i)
		check(not b.intersects(previous) and not b.intersects(hint) and dock.hangar.CREW_SIGNALS.encloses(b),
				"each transmission clears the instructions and adjacent call signs")
		previous = b
	dock.show_all = false
	dock.queue_redraw()

func crew_controls() -> void:
	var f := lab.flow
	var ui := f.coop
	var dock := f.dock
	f.title()
	f.bridge.cover()
	ui.lab = lab
	ui._fields(false)
	ui.party = ui.Party.new()
	var room := ui.party.room
	room.create("test",1,"North",546)
	room.add(2,"South")
	for id: int in room.s.order: room.apply(id,room.s.seq,1,"ready",[true])
	room.apply(1,room.s.seq,2,"start",[])
	ui.party.self_id = 1
	ui.party.serial = room.s.pilots[ui.me].ack
	ui.show()
	ui.set_process(false)
	ui._transition()
	var english := Lab.L.english
	var b := f.bans
	for lang: bool in [false,true]:
		Lab.L.english = lang
		click(b.offset+b.plans.POOL.get_center())
		click(b.offset+b.TOGGLE.get_center())
		await paint("crew-protocols-"+str(int(lang)))
		check(b.details and not b.selecting and not ui.confirm_leave,"protocol details stay distinct from the team exit")
		var caption := Lab.L.msg("ban_panel_back_to_strategies")
		var width := b.marks.caption_width(b.BACK.size.x,false)
		check(Lab.L.fitted(b.Type.body(),caption,width,22)==22,"the full return label clears the lamp at normal size")
		click(b.offset+b.BACK.get_center())
		check(b.selecting and not ui.confirm_leave,"back returns to strategies in both languages")
	Lab.L.english = english
	if room.strategy_turn()!=ui.me:
		var other := room.strategy_turn()
		room.apply(other,room.s.seq,room.s.pilots[other].ack+1,"pass",[])
		ui._transition()
	var music := lab.audio.music_enabled
	crew_pad(JOY_BUTTON_X)
	check(ui.me in room.s.draft.passed,"the controller can pass the current strategy turn")
	ui._transition()
	crew_pad(JOY_BUTTON_X)
	check(lab.audio.music_enabled==music,"the strategy button cannot toggle music after a pass")
	while room.strategy_turn():
		var id := room.strategy_turn()
		if id==ui.me:
			if not ui.party.action("strategy",[id]):
				check(false,"the local captain can submit after passing")
				return
		else: room.apply(id,room.s.seq,room.s.pilots[id].ack+1,"strategy",[id])
	ui._transition()
	dock.arrival.finish()
	var r := lab.campaign
	r.slots[0] = r.card(1)
	r.rebuild()
	await crew_panel_updates()
	room.now = room.due-10001
	ui._port_clock()
	check(not f.gate.visible,"no port warning before ten seconds")
	room.now += 1
	ui._port_clock()
	check(f.gate.mode==f.gate.PORT and not ui.port_locked(),"warning still permits shopping")
	ui.queue_redraw()
	await paint("warning")
	var press := InputEventMouseButton.new()
	press.position = dock.offset+dock.slot_rect(0).get_center()
	press.pressed = true
	press.button_index = MOUSE_BUTTON_LEFT
	f.handle(press)
	var drag := InputEventMouseMotion.new()
	drag.position = dock.offset+dock.slot_rect(8).get_center()
	f.handle(drag)
	check(dock.drag_from==0,"begin fitting before seal")
	crew_pad(JOY_BUTTON_A)
	check(not room.s.pilots[1].ready and dock.drag_from==0,"accept cannot confirm during a drag")
	ui.party.paused = 1
	ui.party.rejoin_left = 15000
	ui._port_clock()
	ui.queue_redraw()
	await paint("dock-reconnect")
	mouse_button(drag.position,false)
	check(dock.pressed.is_empty() and dock.drag_from==-1,"a reconnect consumes the interrupted port gesture")
	ui.party._clear_pause()
	ui._port_clock()
	ui.queue_redraw()
	await paint("")
	click(drag.position)
	check(r.at(0)==1 and not r.at(8),"a click after rejoining cannot drop an old drag")
	f.handle(press)
	f.handle(drag)
	check(dock.drag_from==0,"the pilot can start a new drag after rejoining")
	room.now = room.due-1000
	press.pressed = false
	press.position = drag.position
	f.handle(press)
	ui._port_clock()
	check(ui.port_locked() and not dock.pressed and dock.drag_from==-1 and r.at(0)==1,"a release at exactly one second cannot move a module")
	var funds := r.p.funds
	var frozen := r.frozen
	strategy_key(KEY_ESCAPE)
	crew_pad(JOY_BUTTON_A)
	strategy_key(KEY_R)
	dock.execute("lock")
	dock.execute("strategy")
	ui.toggle_ready()
	check(r.p.funds==funds and r.frozen==frozen and not room.s.pilots[1].ready and not dock.modal_open() and not f.builds.visible,"seal applies to keys, strategy, shop and ready")
	room.now = room.due-235
	ui._port_clock()
	ui.queue_redraw()
	await paint("shop-closed")
	room.step(room.due)
	ui._transition()
	ui._port_clock()
	check(not f.gate.visible and not ui.port_locked() and not dock.visible,"release the seal on launch")
	r.apply_layers(1,{0:3})
	r.uses[1] = 2
	room._resolve("clear")
	ui._transition()
	ui.queue_redraw()
	await paint("crew-results")
	check(ui.receipt and ui.receipt.combat==3 and ui.receipt.modules[0].total==2,"timed out lane still gets a receipt")
	room._port()
	ui._transition()
	dock.arrival.finish()
	ui.queue_redraw()
	await paint("crew-dock")
	crew_pad(JOY_BUTTON_A)
	check(room.s.pilots[1].ready,"a controller can ready up in the open market")
	ui.queue_redraw()
	await paint("crew-ready")
	check(ui.art.sticker_seats==[1,2],"ready portraits embed each pilot's sticker once")
	room.s.pilots[2].fallen = true
	ui.queue_redraw()
	await paint("")
	check(ui.art.sticker_seats==[1],"a fallen pilot keeps their crossed portrait and uses the inbox")
	room.s.pilots[2].fallen = false
	var over := InputEventMouseMotion.new()
	over.position = ui.offset+ui.zones.ready.get_center()
	f.handle(over)
	check(ui.focus=="ready","the unready switch tracks the cursor while the crew assembles")
	strategy_key(KEY_ENTER)
	check(not room.s.pilots[1].ready,"Enter can still cancel readiness")
	ui.queue_redraw()
	await paint("")
	tap("receipt")
	check(dock.dialog.kind==dock.Kind.REPORT,"time-limited team result can be reopened at port")
	crew_pad(JOY_BUTTON_A)
	check(not room.s.pilots[1].ready and dock.modal_open(),"a receipt cannot ready the pilot behind it")
	strategy_key(KEY_ESCAPE)
	dock.hide()
	await crew_prompts()
	check(ui.previews.get_child_count()==0,"the crew menu defers ship canvases until a bounty draft")
	room.s.wave = 4
	for kind: String in ["module","bounty"]:
		room._draft(kind)
		room.s.draft.turns.assign([1,2])
		ui._transition()
		ui.queue_redraw()
		await paint("choose-"+kind)
		if kind=="bounty":
			var needed := 0
			for card: Dictionary in room.s.draft.cards: needed += card.ships.length()
			check(ui.previews.visible and ui.previews.get_child_count()==needed,"one preview per bounty ship")
			var changes := [0]
			var first_ship := ui.previews.get_child(0)
			first_ship.visibility_changed.connect(func() -> void: changes[0] += 1)
			ui.queue_redraw()
			await paint("")
			check(changes[0]==0,"redrawing the draft keeps its ship canvases mounted")
			ui.execute("confirm")
			await paint("")
			check(not first_ship.is_visible_in_tree(),"the leave prompt covers bounty ships")
			ui.execute("cancel")
			await paint("")
			check(first_ship.is_visible_in_tree() and changes[0]==2,"cancel restores bounty ships once")
		var first: Rect2 = ui.zones["pick 0"]
		click(first.get_center()+ui.offset)
		check(ui.preview==0 and not ui.pick_sent and room.s.draft.cursor==0,"initial click only inspects "+kind)
		var hover := InputEventMouseMotion.new()
		hover.position = ui.offset+ui.zones["pick 1"].get_center()
		f.handle(hover)
		check(ui.preview==0,"hover does not replace detail")
		strategy_key(KEY_2)
		check(ui.preview==1 and not ui.pick_sent and room.s.draft.cursor==0,"change the preview without committing "+kind)
		await paint("inspect-"+kind)
		if kind=="module": click(hover.position)
		else: strategy_key(KEY_ENTER)
		check(ui.pick_sent and room.s.draft.cursor==1 and room.s.draft.cards[1].taken==1,"second action confirms "+kind)
		ui._transition()
		ui.queue_redraw()
		await paint("claimed-"+kind)
		check(ui.preview==-1 and not ui.pick_sent,"reset the preview on turn change")
		ui.execute("inspect 1")
		ui.execute("inspect 1")
		check(ui.preview==1 and not ui.pick_sent and room.current_pick()==2,"taken cards remain readable outside your turn")
		room.step(room.due)
		ui._transition()
		check(room.s.draft.cursor==2 and not ui.pick_sent and ui.preview==-1,"expiry discards local preview")
	# A personal result may already be visible before the last ship falls.
	check(ui.receipt!=null and f.last_report!=null,"a prior receipt survives into port")
	room.s.wave = 14
	room._port()
	room._launch()
	r.wave = 15
	room._resolve("boss_lost")
	ui._transition()
	ui.queue_redraw()
	await paint("final-loss")
	check(not ui.previews.visible,"bounty ships cannot overlap the final standings")
	check(not ui.receipt and not f.last_report and not ui.defeating and ui.zones.has("exit"),"final defeat shows standings without stacks or a clear animation")
	check(ui.focus=="exit","the finished voyage has a keyboard return action")
	ui.defeating = true
	strategy_key(KEY_ESCAPE)
	strategy_key(KEY_ENTER)
	check(ui.visible and ui.party and not ui.party.closing and ui.zones.is_empty(),"Escape and Enter cannot dismiss unread standings during the final collapse")
	ui.defeating = false
	ui.party = null
	ui.hide()
	ui.receipt = null
	f.title()

func _ready() -> void:
	if capture_dir.is_empty(): capture_dir = OS.get_environment("AGEIS_UI_QA")
	add_child(lab)
	lab.set_physics_process(false)
	lab.manual = false
	lab.preferences.muted = true
	lab.audio.muted = true
	offer_widths()
	await play_through()
	await new_shapes()
	await range_display()
	await strategy_controls()
	await passage()
	await crew_controls()
	lab.queue_free()
	await get_tree().process_frame
	finish_suite()
