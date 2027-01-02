extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# The port guide renders the real dock on a separate, read-only inventory.
# The bridge owns the faction, module and glossary indexes.
const L := preload("res://src/ui/FlightText.gd")
const EffectText := preload("EffectText.gd")
const Glass := preload("port/Glass.gd")
const Layout := Glass.Layout
const COLORS := [Glass.ICE,Glass.AMBER,Glass.MINT]
const Run := preload("res://src/campaign/DockRun.gd")
const Dock := preload("Dock.gd")
enum { OPEN, BUY, FIT, FULL, FROZEN, ORDERS }
var preview: SubViewport
var sample: Dock
var last_view := -1
const LEFT := Vector2.LEFT
const RIGHT := Vector2.RIGHT
const UP := Vector2.UP
const DOWN := Vector2.DOWN
const LESSONS := [
	[Msg.handbook_briefing,OPEN,[
		[Layout.STRATEGY,DOWN,Msg.handbook_waves_and_strategy,Msg.handbook_strategy],
		[Layout.LEDGER,UP,Msg.arrival_credits,Msg.handbook_buy_modules_reroll_or_upgrade_some],
		[Layout.INTEL,DOWN,Msg.handbook_incoming,Msg.handbook_fleet]]],
	[Msg.handbook_buying,BUY,[
		["offer",UP,Msg.handbook_pick_an_offer,Msg.handbook_hover_for_effects_click_to_select],
		["effect",LEFT,Msg.handbook_read_the_rules,Msg.handbook_effect],
		[Layout.STORE,LEFT,Msg.port_shop,Msg.handbook_minimize]]],
	[Msg.handbook_market,FROZEN,[
		[Layout.LEVEL,LEFT,Msg.handbook_shop_tier,Msg.handbook_upgrade_once_per_dock_to_unlock],
		[Layout.ICE,LEFT,Msg.handbook_freeze,Msg.handbook_freeze_the_shelf_for_the_next],
		[Layout.ROLL,UP,Msg.handbook_reroll,Msg.handbook_costs_credit_free_rerolls_are_used]]],
	[Msg.dock_loadout,FIT,[
		["cargo",UP,Msg.dock_run_cargo,Msg.handbook_drag_onto_the_ship_to_fit],
		["pair",LEFT,Msg.handbook_partners,Msg.handbook_fit_any_module_in_any_of],
		["sell",UP,Msg.handbook_sell_or_store,Msg.handbook_select_a_module_to_see_its]]],
	[Msg.dock_factions,FULL,[
		["active",RIGHT,Msg.handbook_thresholds,Msg.handbook_collect_distinct_models_to_activate_a],
		["inactive",RIGHT,Msg.handbook_inactive_factions,Msg.handbook_bank_stacks_early_they_take_effect],
		[Layout.STATS,DOWN,Msg.handbook_growth,Msg.handbook_growth_report]]],
	[Msg.handbook_orders_launch,ORDERS,[
		["cargo",UP,Msg.handbook_orders,Msg.handbook_transfer_certificates_and_recast_orders_stay],
		["use",LEFT,Msg.dock_pick_target,Msg.handbook_select_a_token_in_cargo_press],
		[Layout.LAUNCH,LEFT,Msg.handbook_launch,Msg.handbook_defend_for_up_to_minutes_per]]]
]

var flow: Control
var page := 0
var zones: Array[Array] = []
var pointer := Vector2.ZERO
var offset := Vector2.ZERO
var surface := Glass.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	surface.c = self
	hide()

func open() -> void:
	flow._start(-1,false)
	page = 0
	show_example(OPEN)
	pointer = Vector2.ZERO
	zones.clear()
	show()
	queue_redraw()

func flip(step: int) -> void:
	if page+step>=LESSONS.size():
		flow.title()
		return
	page = maxi(0,page+step)
	show_example(LESSONS[page][1])
	flow.lab.audio.notify("ui_page",1.04 if step>0 else 0.92)
	queue_redraw()

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: flow.title()
			KEY_LEFT,KEY_PAGEUP: flip(-1)
			KEY_RIGHT,KEY_PAGEDOWN,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: flip(1)
		return
	if not event is InputEventMouse: return
	pointer = event.position-offset
	queue_redraw()
	if not event is InputEventMouseButton or not event.pressed: return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: flip(-1)
		MOUSE_BUTTON_WHEEL_DOWN: flip(1)
		MOUSE_BUTTON_LEFT:
			for zone: Array in zones:
				if not zone[0].has_point(pointer): continue
				var key: String = zone[1]
				match key:
					"exit":
						flow.lab.audio.notify("ui_page",0.9)
						flow.title()
					"prev": flip(-1)
					"next": flip(1)
					_: flip(int(key.get_slice(" ",1))-page)
				return

func zone(rect: Rect2,key: String) -> bool:
	zones.append([rect,key])
	return rect.has_point(pointer)

func number(at: Vector2,n: int,ink: Color) -> void:
	surface.dot(at,22,Glass.DEEP)
	surface.arc(at,20.,-.23,TAU-.46,ink,1.9)
	surface.num(at+Vector2(-18,8),str(n+1),26,36.,ink,Glass.MID)

# Project the same optical coordinates as the live page. Text wrapping,
# offer count, protocol thresholds and lens position change the outlines.
func _subject(target: Variant) -> Rect2:
	if target is Rect2: return target
	match target:
		"offer": return sample.market_rect(0)
		"effect": return sample.readout.offer_box(0).grow(5.)
		"cargo": return sample.slot_rect(8)
		"use": return sample.readout.action_rect(sample.readout.cargo_box(8))
		"pair": return sample.slot_rect(2).merge(sample.slot_rect(3)).grow(8.)
		"sell": return sample.lens.sale()
		"active","inactive":
			var tags := sample.faction_order()
			var rect := Rect2()
			for k in tags.size():
				if sample.r.p.active(tags[k])!=(target=="active"): continue
				var item := Layout.protocol(k,tags.size())
				rect = rect.merge(item) if rect.has_area() else item
			return rect
	return Rect2()

func show_example(state: int) -> void:
	if state==last_view: return
	last_view = state
	if not preview:
		preview = SubViewport.new()
		preview.size = Vector2i(1920,1080)
		preview.disable_3d = true
		preview.gui_disable_input = true
		add_child(preview)
		sample = Dock.new()
		preview.add_child(sample)
		sample.size = Vector2(1920,1080)
		sample.flow = flow
	var r := Run.new()
	r.fleet_rng.seed = 118
	r.set_bans([2,3,5,9,10,12,14] if state in [FULL,ORDERS] else [1,2,5,9,10,12,14])
	r.choose_strategy(Run.Strategy.TRAIN)
	r.wave = [1,3,3,9,1,12][state]
	r.tier = [1,1,2,4,1,6][state]
	r.cost = maxi(0,Run.COST[r.tier]-(r.wave-1 if state==BUY else 0))
	r.voyage = Run.Voyage.new(r.wave,r.fleet_rng)
	r.p.funds = [4,4,2,7,4,8][state]
	r.income[Msg.dock_run_grant] = r.base_pay()
	r.spent = r.base_pay()-r.p.funds
	r.frozen = state==FROZEN
	if state==FIT: r.offers.assign([0,0,104,122])
	elif state==FULL: r.offers.assign([46,40,37,50,44])
	elif state==ORDERS: r.offers.assign([11,40,37,50,44,114])
	else: r.offers.assign([5,1,8,105])
	if state==BUY:
		r.slots[2] = r.card(5)
		r.slots[8] = r.card(5)
	elif state==FIT:
		r.slots[2] = r.card(5,true)
		r.slots[3] = r.card(105)
		r.slots[8] = r.card(1)
	elif state in [FULL,ORDERS]:
		var ids := [1,85,5,105,32,86,19,92,28 if state==ORDERS else 26,22]
		for j in ids.size(): r.slots[j] = r.card(ids[j],j==0)
		r.p.layers[0] = 68
		r.p.layers[10] = 31
	sample.open(r,true)
	if state==BUY:
		sample.offer = 0
		sample.armed_id = r.offers[0]
		sample.pointer = sample.market_rect(0).get_center()
	if state==FIT:
		sample.lens.focus(1)
		sample.selected = 2
		sample.drag_from = 8
		sample.pointer = Vector2(1069.,786.)
	if state==ORDERS: sample.selected = 8
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not RenderingServer.frame_post_draw.is_connected(park_example):
		RenderingServer.frame_post_draw.connect(park_example,CONNECT_ONE_SHOT)

func park_example() -> void:
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _draw() -> void:
	if not visible: return
	offset = ((size-Layout.FRAME)*.5).round()
	draw_set_transform(offset)
	zones.clear()
	var data: Array = LESSONS[page]
	draw_rect(Rect2(-offset,size),Color("020b15"))
	surface.halo(Vector2(1625.,476.),1380.,1850.,Color(Glass.BLUE,.11))
	surface.title(Vector2(64.,104.),Msg.handbook_dock_tutorial,40,340.)
	surface.num(Vector2(466.,102.),"%02d"%(page+1),36,53.,Glass.AMBER)
	surface.line(Vector2(531.,110.),Vector2(547.,69.),Glass.SOFT)
	surface.title(Vector2(576.,105.),data[0],38,746.)
	surface.button(Layout.BACK,"exit",Msg.ban_panel_bridge,"bridge",Glass.PALE,23)
	_guide(data[2])
	_controls()

func _guide(notes: Array) -> void:
	var base := Vector2(63,169)
	var ratio := .676
	var image := Rect2(base,Layout.FRAME*ratio)
	if preview: draw_texture_rect(preview.get_texture(),image,false)
	for y: float in [image.position.y,image.end.y]:
		surface.beam(Vector2(62.,y),Vector2(1362.,y),1.7,Color(Glass.ICE,.65),Color(Glass.ICE,.05))
	for i in notes.size():
		var note: Array = notes[i]
		var rect := _subject(note[0])
		var ink: Color = COLORS[i]
		_callout(Rect2(base+rect.position*ratio,rect.size*ratio),note[1],i,ink)
		var y := 213.+i*248.
		number(Vector2(1427.,y-9.),i,ink)
		surface.title(Vector2(1474.,y),note[2],31,383.,ink)
		surface.beam(Vector2(1408.,y+26.),Vector2(1861.,y+26.),1.5,Color(ink,.4),Color(ink,0.))
		var lines := EffectText.effect_lines(note[3],440,23)
		var pitch := minf(36.,137./maxi(1,lines.size()-1))
		for j in lines.size():
			surface.write(Vector2(1410.,y+68.+pitch*j),lines[j],23,440.,Glass.PALE)

func _callout(rect: Rect2,direction: Vector2,i: int,ink: Color) -> void:
	draw_rect(rect,Color(ink,.059))
	draw_rect(rect,Color(ink,.55),false,1.4)
	for x: float in [-1.,1.]:
		for y: float in [-1.,1.]:
			var at := rect.get_center()+rect.size*Vector2(x,y)*.5
			surface.line(at,at-Vector2(14.*x,0),ink,2.6)
			surface.line(at,at-Vector2(0,10.*y),ink,2.6)
	var tip := rect.get_center()+direction*rect.size*.5
	var dot := tip+direction*64.
	if page==2 and i==1: dot.x -= 83.
	if page==0 and i==1: dot.x -= 56.
	if page==0 and i==2: dot.x -= 43.
	if page==1 and i==0: dot.x -= 86.
	surface.line(dot,tip,Glass.DEEP,4.)
	surface.line(dot,tip,ink,1.7)
	surface.dot(tip,3.4,ink)
	number(dot,i,ink)

func _controls() -> void:
	for i in LESSONS.size():
		var box := Rect2(57.+76.*i,944.,69.,69.)
		var over := zone(box,"slide "+str(i))
		var ink := Glass.AMBER if page==i else (Glass.WHITE if over else Glass.DIM)
		var p := box.get_center()
		surface.num(p+Vector2(-26.,9.),"%02d"%(i+1),27,52.,ink,Glass.MID)
		if page==i: surface.line(p+Vector2(-19,21),p+Vector2(19,21),ink,2.2)
	if page>0: surface.button(Rect2(1350,935,186,80),"prev",Msg.dock_strategy_previous,"page",Glass.PALE,24)
	var hot := zone(Rect2(1562.,934.,291.,86.),"next")
	var hue := Glass.AMBER if hot else Glass.WHITE
	surface.title(Vector2(1559.,987.),Msg.handbook_finish if page==LESSONS.size()-1 else Msg.dock_strategy_next,34,199.,hue,Glass.RIGHT)
	surface.nav_mark(Vector2(1810.,973.),"apply" if page==LESSONS.size()-1 else "page",hue,42.,hot)
	surface.arc(Vector2(1810.,973.),35.,.37,TAU-.63,Glass.AMBER,2. if hot else 1.35)
