extends "res://tests/fixtures/TestTree.gd"

# Exercise the actual release targets after Godot has laid out each view.
# The test drives the optical clock, never the campaign timer or disk profile.
const Game := preload("res://src/app/Game.gd")
const Run := Game.Run
const Dock := preload("res://src/ui/Dock.gd")
const Layout := Dock.Layout
const Save := preload("res://src/persistence/Checkpoint.gd")
const Driver := preload("BridgeDriver.gd")
const Stacks := preload("res://src/campaign/StackReport.gd")
var lab := Game.new()
var port: Dock

func _initialize() -> void:
	run.call_deferred()

func paint(seconds := .0) -> void:
	if seconds>0.:
		var count := ceili(seconds*60.)
		for i in count: port._process(seconds/count)
	port.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw

func box(key: String) -> Rect2:
	for zone: Array in port.zones:
		if zone[1]==key: return zone[0]
	return Rect2()

func button(at: Vector2,down: bool,which := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = at+port.offset
	event.button_index = which
	event.pressed = down
	lab._input(event)

func motion(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at+port.offset
	lab._input(event)

func press(at: Vector2,which := MOUSE_BUTTON_LEFT) -> void:
	motion(at)
	button(at,true,which)
	button(at,false,which)

func tap(key: String,which := MOUSE_BUTTON_LEFT) -> void:
	var rect := box(key)
	check(rect.has_area() and port.key_at(rect.get_center())==key,"live port target "+key)
	if rect.has_area(): press(rect.get_center(),which)

func visible_targets(keys: Array,hidden: Array) -> void:
	for item: String in keys: check(box(item).has_area(),"expected "+item)
	for item: String in hidden: check(not box(item).has_area(),"covered "+item)
	for i in port.zones.size():
		var zone: Array = port.zones[i]
		if not zone[1]: continue
		var area: Rect2 = zone[0]
		check(Rect2(Vector2.ZERO,Layout.FRAME).encloses(area),"safe area "+zone[1])
		for j in i:
			var b: Array = port.zones[j]
			if not b[1] or zone[1]==b[1]: continue
			if area.intersects(b[0]): check(false,"overlap %s and %s"%[zone[1],b[1]])

func seed_port(steady: bool) -> Run:
	var r := Run.new()
	r.fleet_rng.seed = 611
	r.stock_rng.seed = 825
	r.set_bans([0,3,5,9,10,12,14])
	r.choose_strategy(Run.Strategy.TRAIN)
	r.enter()
	r.p.funds = 12
	r.offers.assign([5,145,106,4])
	var ids := [15,52,44,35,93,0,33,48,39,40,14,22,140,5,38,8,57,28]
	for i in ids.size():
		if ids[i]: r.slots[i] = r.card(ids[i],i==2)
	lab.steady = steady
	lab.campaign = r
	lab.flow.last_report = null
	port.open(r,true)
	port.set_process(false)
	return r

func disperse_panel() -> void:
	var gate := lab.flow.gate
	gate.undock()
	gate.set_process(false)
	var pane := gate.dispersion
	check(gate.mode==gate.RELEASE and pane.visible and gate.previous==pane.texture,"the glass owns the last frame for the particle release")
	if not gate.previous: return
	check(pane.scatter.get_shader_parameter("panel")==pane.texture and pane.fragments.multimesh.instance_count>0,"fragments sample the outgoing controls")
	var pose := pane.get_global_rect()
	for dt: float in [.12,.23,.38,.24]:
		gate._process(dt)
		await paint()
		var t := gate.time/gate.blend_time
		check(pane.get_global_rect()==pose and pose.size==gate.size,"no lift, scale or shutter on the retiring panel")
		check(is_equal_approx(pane.sheet.get_shader_parameter("progress"),t) and is_equal_approx(pane.scatter.get_shader_parameter("progress"),t),"the panel and its motes share one wavefront")
	gate._process(.3)
	check(not gate.visible and not pane.visible and not pane.texture and not pane.scatter.get_shader_parameter("panel"),"retiring the glass releases both references to the exposure")
	gate.undock()
	gate._process(.24)
	gate.finish()
	check(not gate.previous and not pane.visible and not pane.texture,"interrupted dispersal never survives a skip")

func exchange_cargo(steady: bool) -> void:
	var r := seed_port(steady)
	r.slots[8] = r.card(2)
	r.slots[10] = r.card(14,true)
	r.slots[17] = r.card(26)
	r.rebuild()
	await paint(.61)
	for mode in 3:
		if mode==1: tap("shop")
		if mode==2: tap("part 1")
		await paint(.62)
		var slot := mode+8
		var cash := r.p.funds
		var value := r.sell_value(slot)
		check(value==[4,1,3][mode],"two sale bonuses, exhausted bonuses and an elite quote")
		var id := r.at(slot)
		var source := port.slot_rect(slot).get_center()
		var target := Layout.TRADE if mode==0 else Layout.TRADE_TAB
		tap("slot %d"%slot)
		await paint()
		check(not port.lens.sale().has_area() and not box("sell").has_area() and not box("sell_drop").has_area(),"no permanent sale control, even for a selection")
		button(source,true)
		motion(target.get_center())
		await paint(.18)
		check(port.lens.sale()==target and box("sell_drop")==target and r.p.funds==cash,"only borrow the displayed market during a cargo drag")
		visible_targets(["sell_drop"],["offer 0","ledger","shop","lock","roll","up"])
		if mode==0:
			press(target.get_center(),MOUSE_BUTTON_RIGHT)
			button(target.get_center(),false)
			check(port.shop_open and port.drag_from<0,"right click cancels a sale drag before folding the shop")
		elif mode==1:
			Driver.key(lab,KEY_ESCAPE)
			button(target.get_center(),false)
		else:
			motion(Vector2(882.,129.))
			button(Vector2(882.,129.),false)
		await paint()
		check(not port.lens.sale().has_area() and r.at(slot)==id and r.p.funds==cash,"leaving the trade area cancels without selling")
		button(source,true)
		motion(target.get_center())
		await paint(.12)
		lab._lost_focus()
		button(target.get_center(),false)
		await paint()
		check(port.drag_from<0 and not box("sell_drop").has_area() and r.at(slot)==id and r.p.funds==cash,"losing focus over an active quote cancels the drop")
		button(source,true)
		var point := Layout.TRADE.get_center() if mode==0 else Layout.STORE.get_center()
		motion(point)
		if mode!=1: await paint(.17)
		button(point,false)
		button(point,false)
		await paint(.26)
		check(not r.at(slot) and r.p.funds==cash+value and port.shop_open==(mode==0),"sell at the live quote exactly once, including before redraw")
		check(port.part==(1 if mode==2 else -1) and not port.lens.sale().has_area(),"the sale leaves the same workstation visible")
	var equipped := port.slot_rect(2).get_center()
	var armor := r.at(2)
	button(equipped,true)
	motion(Layout.STORE.get_center())
	await paint()
	check(not port.lens.sale().has_area(),"a mounted module cannot be sold by accident")
	button(Layout.STORE.get_center(),false)
	check(armor!=0 and r.at(2)==armor,"the installed module is unchanged")
	await paint()

func module_actions(steady: bool) -> void:
	var r := seed_port(steady)
	r.tier = 6
	var ids := [137,5,35,33,42,52,48,15,28,121,18,73,59,39,140,28,18,121]
	for i in ids.size(): r.slots[i] = r.card(ids[i],i==12)
	r.slots[9].badge = Run.P.RAM
	r.slots[17].badge = Run.P.AIM
	r.offers.assign([4,82,28,42,59,121])
	r.badges[5] = Run.P.AIM
	r.rebuild()
	await paint(.61)
	visible_targets(["slot 8","slot 15","stats","strategy"],["dispatch","configure 10","use_token"])
	var before := Save.capture(r,"dock")
	tap("slot 8")
	await paint(.3)
	var summary := port.readout.cargo_box(8)
	check(summary.encloses(box("use_token")),"use control belongs to the selected module")
	tap("use_token")
	await paint(.28)
	visible_targets(["recast 1","close"],["recast 8","recast 12","recast 17","shop","dispatch"])
	tap("close")
	await paint(.3)
	check(before==Save.capture(r,"dock"),"cancel a copy without paying or changing the draw")
	# Inspect another copy without first changing the cargo selection.
	tap("slot 15",MOUSE_BUTTON_RIGHT)
	await paint(.3)
	tap("use_token")
	await paint(.3)
	tap("recast 1")
	await paint(.3)
	check(r.at(15)==5 and r.at(8)==28,"right-click spends exactly the copy under inspection")
	tap("slot 17",MOUSE_BUTTON_RIGHT)
	await paint(.3)
	check(port.dialog.tags.is_empty() and port.dialog.grant==Run.P.AIM,"issued badge is a grant, not a printed affiliation")
	tap("use_token")
	await paint(.3)
	visible_targets(["transfer 0","close"],["transfer 4","configure 0","dispatch"])
	tap("transfer 0")
	await paint(.3)
	check(r.belongs(0,Run.P.AIM) and not r.at(17) and r.at(9)==121,"grant only from the chosen certificate")
	tap("slot 16",MOUSE_BUTTON_RIGHT)
	await paint(.3)
	visible_targets(["close"],["configure 10","configure 16","use_token"])
	tap("close")
	await paint(.3)
	tap("slot 10",MOUSE_BUTTON_RIGHT)
	await paint(.3)
	tap("configure 10")
	await paint(.3)
	visible_targets(["set 0","set 1"],["dispatch","shop"])
	tap("set 1")
	await paint(.3)
	check(r.config.get(18)==1 and not port.modal_open(),"swap the reward from the module file")
	tap("slot 11")
	await paint(.3)
	tap("configure 11")
	await paint(.3)
	tap("set 7")
	await paint(.3)
	check(r.config.get(73)==Run.P.VOLLEY,"choose an active protocol from the cargo panel")
	tap("slot 12")
	await paint(.3)
	tap("configure 12")
	await paint(.3)
	visible_targets(["trade 13","close"],["trade 8","trade 9","trade 12","dispatch"])
	tap("trade 13")
	await paint(.3)
	check(r.at(12)==59 and r.at(13)==39 and r.pending.front().type==59,"elite trade waits for a choice")
	tap("reselect")
	await paint(.3)
	check(r.at(12)==59 and r.at(13)==39 and r.pending.is_empty(),"return to the original without spending")
	tap("trade 13")
	await paint(.3)
	tap("choice 0")
	await paint(.3)
	check(not r.at(12) and r.at(13)!=39 and Run.P.FLAME in r.printed(13),"use the cradle once from its own panel")
	tap("shop")
	await paint(.52)
	tap("part 0")
	await paint(.64)
	tap("configure 0")
	await paint(.28)
	visible_targets(["set -1","set 2"],["set 4","dispatch"])
	tap("set 2")
	await paint(.28)
	check(r.config.get(137)==2 and port.part==0,"assign the paired socket without leaving the section")
	tap("overview")
	await paint(.64)
	tap("shop")
	await paint(.52)
	before = Save.capture(r,"dock")
	tap("offer 1",MOUSE_BUTTON_RIGHT)
	await paint(.28)
	tap("redeem 1")
	await paint(.28)
	visible_targets(["direct 7","close"],["dispatch","offer 1","use_token"])
	tap("close")
	await paint(.3)
	check(before==Save.capture(r,"dock"),"cancel a directed purchase without rerolling or paying")
	var price := r.price(0)
	var funds := r.p.funds
	tap("offer 0",MOUSE_BUTTON_RIGHT)
	await paint(.3)
	tap("redeem 0")
	await paint(.28)
	port.execute("redeem 0")
	check(r.pending.size()==1 and r.pending[0].type==4 and r.p.funds==funds-price,"invalid repeat cannot redeem a purchase twice")
	press(Layout.CENTRE,MOUSE_BUTTON_RIGHT)
	check(r.pending.size()==1 and port.shop_open,"right click cannot dismiss a paid choice")
	tap("choice 0")
	await paint(.28)
	check(r.pending.is_empty() and r.offers[0] and r.receipts.get(0)==4,"the selected item returns to the original shop position")

func survey(steady: bool) -> void:
	var r := seed_port(steady)
	await paint(.62)
	var first := Save.capture(r,"dock")
	visible_targets(["stats","launch","shop","intel","offer 3","slot 17","bans"],["close","receipt","overview","all","slot 0","part 0"])
	check(not port.ship.visible,"the market owns the central projection, without an obscured hull")
	tap("bans")
	await paint(.3)
	check(lab.flow.bans.visible and lab.flow.bans.run==r and not lab.flow.bans.selecting,"review the active restrictions without restarting the draft")
	Driver.key(lab,KEY_ESCAPE)
	await paint(.31)
	check(not lab.flow.bans.visible and port.shop_open,"return from the current protocols to the same shelf")
	tap("stats")
	await paint(.56)
	check(port.dialog.kind==Dock.Kind.STATS and port.ship.visible,"stats is opt-in")
	visible_targets(["close"],["launch","shop","slot 8","part 0","offer 0"])
	press(Layout.CENTRE,MOUSE_BUTTON_RIGHT)
	await paint(.54)
	check(not port.modal_open() and port.shop_open,"right click only closes stats above the shop")
	if not steady: await disperse_panel()
	press(Vector2(12,12),MOUSE_BUTTON_RIGHT)
	await paint(.08)
	visible_targets(["shop"],["up","offer 0","roll","lock"])
	await paint(.52)
	check(not port.shop_open and port.lens.spread==1.,"folded market gives the projection more space")
	visible_targets(["stats","launch","shop","slot 0","slot 17"],["offer 0","up","lock","roll","receipt"])
	tap("stats")
	await paint(.54)
	Driver.key(lab,KEY_ESCAPE)
	await paint(.51)
	check(not port.shop_open and not port.modal_open(),"leaving stats restores a folded shop")
	check(first==Save.capture(r,"dock"),"inspection never spends money, consumes random numbers or publishes orders")
	for part in 4:
		var pos := port.ship.anchor(part)-port.offset
		if part==0: press(pos)
		else: tap("part %d"%part)
		await paint(.6)
		check(port.part==part and port.lens.zoom==1.,"the corresponding hull part fills the optical surface")
		check((port.ship.anchor(part)-port.offset).distance_to(Layout.CENTRE)<27.,"selected mount stays under the close-up reticle")
		var selected := part*2
		visible_targets(["part 0","part 3","overview","slot %d"%selected,"slot %d"%(selected+1),"slot 8","slot 17"],
			["slot %d"%((selected+2)%8),"stats","receipt","launch","shop","tag 0","unfit %d"%selected])
		tap("slot %d"%selected,MOUSE_BUTTON_RIGHT)
		await paint(.42)
		check(port.inspected_slot==selected and port.inspected_elite==(selected==2),"show only the current grade")
		check(port.dialog.kind==Dock.Kind.MODULE and port.dialog.module_id==r.at(selected),"inspect actual installed module")
		press(Layout.CENTRE,MOUSE_BUTTON_RIGHT)
		await paint(.5)
		check(port.part==part and not port.modal_open(),"return from the module file to the same part")
		if part==0:
			press(Vector2(12,12),MOUSE_BUTTON_RIGHT)
			await paint(.6)
			check(port.part<0 and not port.shop_open,"right click backs out to fitting")
			press(Vector2(12,12),MOUSE_BUTTON_RIGHT)
			check(not lab.flow.builds.visible and port.visible,"right click stays in port at the root")
	check(first==Save.capture(r,"dock"),"close-up and archive are read-only")
	tap("slot 17")
	await paint()
	check(box("use_token").has_area() and not box("fit 6").has_area(),"recast token is never fitted to a socket")
	tap("slot 8")
	await paint()
	visible_targets(["fit 6","fit 7"],["unfit 6","use_token","stats","sell","sell_drop"])
	tap("fit 6")
	await paint()
	check(r.at(8)==33 and r.at(6)==39 and port.part==3 and r.p.funds==12,"swap with a full hold stays in the lens")
	tap("part 2")
	await paint(.63)
	tap("slot 9")
	await paint()
	tap("slot 5")
	await paint()
	check(r.at(5)==40 and not r.at(9),"selected cargo is fitted by clicking the empty mount")
	visible_targets(["slot 5","slot 9"],["unfit 4","unfit 5"])
	drag_begin(5,9)
	await paint()
	check(port.projection and port.projection.at(9)==40 and r.at(5)==40,"dragging off a mount previews the destination without committing")
	button(port.slot_rect(9).get_center(),false)
	await paint()
	check(r.at(9)==40 and not r.at(5) and port.part==2,"dragging an installed module back into cargo stays on the same part")
	tap("slot 10")
	await paint()
	tap("overview")
	await paint(.65)
	check(port.part<0 and not port.shop_open and port.selected==-1,"return without a sticky detail or forced shopping")
	drag_begin(10,5)
	await paint()
	check(port.drag_from==10 and port.projection and port.projection.at(5)==14 and not r.at(5),"drag forecasts an isolated fit")
	Driver.key(lab,KEY_ESCAPE)
	button(port.slot_rect(5).get_center(),false)
	await paint()
	check(port.drag_from<0 and r.at(10)==14 and not r.at(5),"cancel a drag without editing the hold")
	drag_begin(10,5)
	await paint()
	button(port.slot_rect(5).get_center(),false)
	await paint()
	check(r.at(5)==14 and not r.at(10),"drag release commits once")
	tap("shop")
	await paint(.53)
	tap("offer 0")
	await paint(.27)
	check(port.lens.reading_offer()==0 and r.p.funds==12 and port.armed_id==5,"the first selection previews only")
	tap("shop")
	await paint(.56)
	check(not port.armed_id and not port.shop_open and port.offer<0,"hiding the store cancels its armed quote")
	var before := r.p.funds
	port.open(r,true)
	port.set_process(false)
	await paint(.63)
	check(port.shop_open and port.part<0 and not port.modal_open() and r.p.funds==before,"return always opens the store, without paying twice")
	visible_targets(["offer 0","slot 17","shop"],["receipt","close"])
	var data := {"wave":1,"launch":2,"discarded":false,"equipped":true,"factions":[[4,3,3]],"modules":[[5,3,1]]}
	var report := Stacks.new(null)
	check(report.load_record(data,2),"last flight receipt")
	lab.flow.last_report = report
	await paint()
	tap("receipt")
	await paint(.57)
	check(port.dialog.kind==Dock.Kind.REPORT and not port.ship.visible,"the report opens on demand")
	visible_targets(["close"],["launch","stats","receipt","slot 17","shop"])
	tap("close")
	await paint(.6)
	check(port.shop_open and not port.modal_open() and report.record()==data,"receipt is immutable")
	tap("shop")
	await paint(.6)
	var berth := port.ship.transform
	var texture := port.ship.plane.texture
	tap("launch")
	var gate := lab.flow.gate
	gate.set_process(false)
	check(lab.sector and not port.visible and lab.flow.last_report==null,"leaving port clears the previous receipt")
	if steady:
		check(not gate.surface.visible and lab.hull.modulate.a==1.,"no synthetic takeoff or hidden live hull in steady mode")
	else:
		check(gate.start.is_equal_approx(berth.origin) and gate.surface.texture==texture,"release starts at the displayed folded-shop pose")
		check(gate.vessel.transform.is_equal_approx(berth) and not lab.instruments.modulate.a,"only one ship and one HUD on screen")
		gate._process(1.32)
		check(gate.surface.visible and gate.surface.modulate.a>0. and gate.coating.get_shader_parameter("coating")<1.,"physical surface replaces projection")
		check(gate.flight.RETURN>=3. and gate.flight.RETURN<=4. and gate.flight.RETURN==port.arrival.RETURN,"inbound and outbound share the flight interval")
		gate._process(gate.flight.RETURN-1.31)
		check(not gate.visible and lab.instruments.modulate.a==1. and lab.hull.modulate.a==1.,"handover releases all flight layers")
	lab.flow.title()
	lab.flow._start(-1,false)

func drag_begin(src: int,dest: int) -> void:
	button(port.slot_rect(src).get_center(),true)
	motion(port.slot_rect(dest).get_center())

func record_panel(name_: String) -> void:
	var folder := OS.get_environment("AEGIS_TEST_CAPTURE_DIR")
	if folder.is_empty(): return
	var file := folder.path_join(name_+("-en.png" if Game.L.english else "-zh.png"))
	check(root.get_texture().get_image().save_png(file)==OK,"capture "+name_)

func open_build(ids: Array,plan: int,steady: bool) -> Run:
	var r := Run.new()
	r.set_bans([0,1 if plan==Run.Strategy.VETERANS else 3,4,6,7,10,11])
	r.stock_rng.seed = 135
	r.fleet_rng.seed = 119
	check(r.choose_strategy(plan),"test strategy available")
	r.enter()
	r.p.funds = 5
	for i in ids.size():
		if ids[i]:
			r.slots[i] = r.card(ids[i])
			r.pool[ids[i]] -= 1
	lab.steady = steady
	lab.campaign = r
	port.open(r,true)
	port.set_process(false)
	return r

func preview_commands(steady: bool) -> void:
	const S := Run.Strategy
	var r := open_build([79,135,20,32,2,0,0,0,118],S.TRAIN,steady)
	await paint(.56)
	tap("shop")
	await paint(.59)
	tap("slot 0",MOUSE_BUTTON_RIGHT)
	await paint(.61)
	visible_targets(["close","tide 0"],["launch","shop","tide 8"])
	tap("tide 0")
	await paint(.31)
	check(r.reserving_tide() and port.dialog.kind==Dock.Kind.MODULE and r.p.funds==5,"reserve from file without closing or spending")
	record_panel("Tide")
	var restored := Save.restore(Save.capture(r,"dock"))
	check(restored and restored.reserving_tide() and Dock.Forecast.departure(restored).events.payments=={135:1,118:2},
			"resume the chosen plan, not its projected charges")
	tap("close")
	await paint(.51)
	motion(box("launch").get_center())
	await paint(.15)
	check(port.key_at(port.pointer)=="launch" and r.p.funds==5 and r.gains.is_empty(),"launch hover never spends or settles")
	record_panel("Departure")
	tap("part 0")
	await paint(.61)
	tap("tide 0")
	check(not r.reserving_tide() and port.part==0,"cancel from the fitted socket")
	check(r.pay(4),"spend the unreserved funds")
	port.checkpoint()
	await paint(.16)
	visible_targets(["slot 0"],["tide 0"])
	port.execute("tide 0")
	check(not r.reserving_tide() and r.p.funds==1,"a stale command cannot enable an unfunded hold")
	r = open_build([20,32,47,91,2,131,81,115,127],S.SALVAGE,steady)
	r.tactics.flipped = true
	await paint(.61)
	tap("shop")
	await paint(.61)
	var before := Save.capture(r,"dock")
	drag_begin(8,5)
	await paint(.19)
	check(port.projection and port.projection.p.shield==54 and not port.projection.actions.battle(S.SALVAGE),"drag has a private preview")
	record_panel("Refit")
	motion(port.slot_rect(6).get_center())
	await paint(.16)
	check(port.projection and port.projection.actions.battle(S.SALVAGE),"another socket keeps the sixth piece")
	Driver.key(lab,KEY_ESCAPE)
	button(port.slot_rect(6).get_center(),false)
	await paint(.37)
	tap("part 2")
	await paint(.63)
	tap("slot 8")
	await paint()
	motion(box("fit 5").get_center())
	await paint(.2)
	check(port.key_at(port.pointer)=="fit 5" and Save.capture(r,"dock")==before,"click path waits for confirmation")
	record_panel("Fit")
	tap("fit 5")
	check(r.p.shield==54 and not r.actions.battle(S.SALVAGE),"downgrade still permitted")
	r = open_build([16,124,86,81,127,95],S.VETERANS,steady)
	await paint(.61)
	tap("strategy")
	await paint(.55)
	var invalid := port.orders.rows.find([1])
	tap("order_pick %d"%invalid)
	await paint()
	visible_targets(["close","order_pick 0"],["order_apply"])
	Driver.key(lab,KEY_ENTER)
	await paint()
	check(r.p.funds==5 and port.dialog.kind==Dock.Kind.STRATEGY and not r.events.has("done"),"Enter cannot spend on a grayed launch-only row")
	tap("order_pick %d"%port.orders.rows.find([2]))
	await paint(.24)
	check("1.2" in port.orders.preview and "2.4" in port.orders.preview,"inspect a possible break guard")
	record_panel("Medal")
	tap("order_apply")
	await paint()
	check(r.p.funds==4 and r.slots[2].get("medal",false),"field promotion commits once")

func check_hit_targets() -> void:
	var frame := Rect2(Vector2.ZERO,Layout.FRAME)
	for count: int in [4,5,6]:
		var last := Rect2()
		for i in count:
			var price := Layout.offer(i,count)
			check(frame.encloses(price) and not price.intersects(last),"independent market row")
			check(price.has_point(Layout.emblem(i,count)) and not price.intersects(Layout.STORE),"merchandise inside its row")
			last = price
	for count in range(1,19):
		for i in count:
			var row := Layout.protocol(i,count)
			check(not row.intersects(Layout.HOLD) and row.end.x<Layout.slot(2).position.x,"factions clear of cargo and engine")
			if i: check(not row.intersects(Layout.protocol(i-1,count)),"independent faction hit targets")

func check_readability() -> void:
	const Optical := preload("res://src/ui/port/Glass.gd")
	for tint: Color in [Optical.DEEP,Color("0f2133"),Color("11263b")]:
		for ink: Color in [Optical.WHITE,Optical.PALE,Optical.DIM,Optical.AMBER,Optical.ICE,Optical.MINT]:
			var ratio := (ink.srgb_to_linear().get_luminance()+0.05)/(tint.srgb_to_linear().get_luminance()+0.05)
			check(ratio>=(4.5 if ink==Optical.DIM else 7.0),"readout contrast %s %.2f"%[ink,ratio])

func check_labels(english: bool) -> void:
	var names := PackedStringArray(["Chrono-Phase Calibrator" if english else "深空导航校准装置"])
	for n: int in Run.DATA: names.append(Game.L.module_text(n,"name"))
	for text in names:
		var lines := Dock.cargo_lines(text)
		for line in lines:
			var w := Dock.T.compact().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
			check(w<=90,"cargo label %s %.1f"%[line,w])

func run() -> void:
	seed(20270101)
	lab.audio.muted = true
	lab.preferences.tutorial_seen = true
	root.add_child(lab)
	lab.set_process(false)
	lab.set_physics_process(false)
	lab.flow.set_process(false)
	lab.flow._start(-1,false)
	port = lab.flow.dock
	check_hit_targets()
	check_readability()
	for reduced: bool in [false,true]:
		Game.L.english = reduced
		check_labels(reduced)
		await preview_commands(reduced)
		await module_actions(reduced)
		await exchange_cargo(reduced)
		await survey(reduced)
		if _report.failures: break
	await lab.audio.shutdown()
	lab.queue_free()
	await process_frame
	await process_frame
	finish_suite()
