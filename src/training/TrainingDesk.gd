extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("res://src/ui/FlightText.gd")

const UI := preload("res://src/ui/port/OpticalDesk.gd")
var glass := UI.new()
const EffectText := preload("res://src/ui/EffectText.gd")

const Field := preload("DrillField.gd")
var targets := preload("DrillPanel.gd").new()
const P := preload("res://src/build/Pacts.gd")
const ICE := Color("e7f7ff")
const DIM := Color("96b3cb")
const CYAN := Color("81d4ff")
const READER := Vector2(1461,306)
const VIEW := Vector2(1920,1080)
const TARGET := Rect2(1123,925,340,88)
const TIPS := [
	Msg.training_desk_gun_damage_and_fire_rate_peak,
	Msg.training_desk_shielded_dash_rams_restore_shields_or,
	Msg.training_desk_gun_hits_build_energy_a_full,
	Msg.training_desk_gun_hits_leave_marks_for_s,
	Msg.training_desk_drift_to_restore_fuel_and_release,
	Msg.training_desk_spend_shield_per_shot_for_max,
	Msg.training_desk_raises_gun_damage_upgraded_gun_shots,
	Msg.training_desk_raise_fire_rate_advance_to_add,
	Msg.training_desk_raises_armor_cap_upgrade_adds_continuous,Msg.training_desk_raises_trail_damage_and_durability_upgrade,
	Msg.training_desk_raises_heat_cap_upgrade_gives_a,Msg.training_desk_raises_fuel_cap_upgrade_lowers_dash,
	Msg.training_desk_rerolls_can_grant_a_free_reroll,
	Msg.training_desk_every_stacks_grant_credits_at_stacks,
	Msg.training_desk_raises_shield_capacity_and_regen_upgrade,
	Msg.training_desk_while_fitted_add_to_each_core,
	Msg.training_desk_on_launch_each_active_stackable_faction,
	Msg.training_desk_fit_just_one_solo_model_to
]
var flow: Control
var build: P
var focus := 0
var editing := false
var digits := ""
var original := 0
var last_focus := -1
var settle := 0.
var origin: Vector2:
	get: return (size-VIEW)*.5
var mouse := Vector2.ZERO
var highlights := preload("res://src/ui/HoverRegions.gd").new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	glass.mount(self)
	add_child(targets)
	resized.connect(_align)
	_align()
	hide()

func _align() -> void:
	targets.position = origin

func open(choose := false) -> void:
	targets.steady = flow.lab.steady
	targets.flip(choose)
	build = flow.lab.loadout
	build.compile_stats()
	editing = false
	last_focus = -1
	show()
	flow.bridge.cover()
	glass.begin(flow.bridge,targets.steady,flow.lab.economy)
	flow.lab.set_halt(true)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	glass.advance(delta)
	mouse = get_local_mouse_position()
	if targets.steady and highlights.changed(mouse-origin): queue_redraw()
	if last_focus!=focus:
		last_focus = focus
		settle = 0.
	settle = 1. if targets.steady else minf(1.,settle+delta*4.7)

func tile(i: int) -> Rect2:
	var column := floori(i/6.)
	var row := i%6
	var drift := -sin(row*PI/5.)*33.
	return Rect2(103.+338.*column+drift,239.+106.*row-38.*(column%2),307.,93.)

func layer_field(i: int) -> Rect2:
	var b := tile(i)
	return Rect2(b.end-Vector2(69.,78.),Vector2(67.,63.))

func action(i: int) -> Rect2:
	return Rect2([102.,350.,1485.][i],932.,[206.,254.,339.][i],81.)

func dial(layers: bool) -> Rect2:
	var x := 1461.+(164. if layers else -164.)
	if focus in [P.SEAT,P.SOLO]: x = 1461.
	return Rect2(x-151.,585.,302.,72.)

func change(i: int, step: int) -> void:
	var count := build.pieces[i]
	build.pieces[i] = clampi(count+step,0,1 if i==P.SEAT else 8-int(build.honors(i)))
	if count==build.pieces[i]: return
	build.compile_stats()
	if flow: flow.lab.audio.notify("ui_detent",1.0+0.033*build.pieces[i])

func cycle(i: int) -> void:
	if build.count_for(i)<build.required(i): build.pieces[i] = build.required(i)-int(build.honors(i))
	elif build.active(i) and P.SECOND[i]>0 and not build.advanced(i): build.pieces[i] = build.required(i,true)-int(build.honors(i))
	else: build.pieces[i] = 0
	build.compile_stats()
	if flow: flow.lab.audio.notify("ui_clasp",1.09 if build.pieces[i] else 0.80)

func run(i: int) -> void:
	editing = false
	if i!=2 and flow: flow.lab.audio.notify("ui_page" if i==0 else "ui_clasp")
	match i:
		0:
			hide()
			flow.title()
		1:
			build = P.new()
			build.compile_stats()
			flow.lab.loadout = build
		2:
			hide()
			flow.lab.training = true
			flow.lab.current_plan = Field.plan(targets.choice)
			flow._start(0,false)
			flow.lab.audio.notify("ui_launch",1.10)
			if not flow.lab.steady: flow.gate.release()
	queue_redraw()

func begin_edit() -> void:
	original = build.layers[focus]
	digits = ""
	editing = true

func handle(event: InputEvent) -> void:
	var page := targets.selecting
	var previous := targets.choice
	var paused := targets.paused
	if not page and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and TARGET.has_point(event.position-origin):
		targets.flip(true)
		_page_changed()
		return
	if targets.handle(event,event.position-origin if event is InputEventMouse else Vector2.ZERO):
		if page!=targets.selecting:
			_page_changed()
		elif previous!=targets.choice or paused!=targets.paused:
			if flow: flow.lab.audio.notify("ui_detent")
			queue_redraw()
		return
	if event is InputEventKey and event.pressed:
		var key: int = event.keycode
		if event.echo and key in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: return
		if key==KEY_ESCAPE:
			if editing:
				_set_layers(original)
				editing = false
			else: run(0)
		elif key in [KEY_ENTER,KEY_KP_ENTER]:
			if editing: editing = false
			else: run(2)
		elif key==KEY_SPACE: cycle(focus)
		elif key in [KEY_UP,KEY_DOWN]:
			editing = false
			focus = posmod(focus+(1 if key==KEY_DOWN else -1),18)
		elif key in [KEY_LEFT,KEY_RIGHT]: change(focus,1 if key==KEY_RIGHT else -1)
		elif focus not in [P.SEAT,P.SOLO] and (key==KEY_BACKSPACE or (event.unicode>=48 and event.unicode<=57)):
			if not editing: begin_edit()
			if key==KEY_BACKSPACE:
				digits = (digits if digits!="" else str(build.layers[focus])).left(-1)
			else: digits = (digits+char(event.unicode)).left(3)
			_set_layers(int(digits))
		queue_redraw()
	if not event is InputEventMouseButton or not event.pressed: return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]: return
	var at: Vector2 = event.position-origin
	if not targets.selecting and _tune(event,at): return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	for i in 3:
		if targets.selecting and i==1: continue
		if action(i).has_point(at):
			run(i)
			return

func _page_changed() -> void:
	editing = false
	glass.age = 0.
	last_focus = -1
	flow.lab.audio.notify("ui_page")
	queue_redraw()

func _set_layers(value: int) -> void:
	build.layers[focus] = clampi(value,0,P.LAYER_CAP)
	build.compile_stats()

func _stacks(step: int) -> void:
	if not step:
		begin_edit()
	else:
		editing = false
		_set_layers(build.layers[focus]+step)
	flow.lab.audio.notify("ui_detent",1.16 if step>0 else 1.)

func _tune(event: InputEventMouseButton,at: Vector2) -> bool:
	var wheel := int(event.button_index==MOUSE_BUTTON_WHEEL_UP)-int(event.button_index==MOUSE_BUTTON_WHEEL_DOWN)
	var increment := 1 if event.shift_pressed else 10
	for i in 18:
		if not tile(i).has_point(at): continue
		focus = i
		editing = false
		if layer_field(i).has_point(at):
			if i not in [P.SEAT,P.SOLO]: _stacks(wheel*increment)
		elif wheel: change(i,wheel)
		else: cycle(i)
		queue_redraw()
		return true
	for layers: bool in [false,true]:
		if layers and focus in [P.SEAT,P.SOLO]: continue
		var b := dial(layers)
		if not b.has_point(at): continue
		var dx := at.x-b.position.x
		if dx<89. and not wheel: return true
		var step := wheel if wheel else (-1 if dx<144. else (1 if dx>=236. else 0))
		if layers: _stacks(step*increment)
		else:
			editing = false
			if step: change(focus,step)
			else: cycle(focus)
		queue_redraw()
		return true
	return false

func readout() -> String:
	return summary_for(build,focus)

static func summary_for(p: P, focus: int) -> String:
	if not p.active(focus):
		if focus==P.SOLO: return Msg.training_desk_exactly_required
		return L.msg("training_desk_need_more")%(p.required(focus)-p.count_for(focus))
	match focus:
		P.HEAT: return L.msg("training_desk_overload_shot_shots_s")%[p.shot(false,1.0),6*p.fire_rate(false,1.0)]
		P.RAM: return L.msg("training_desk_full_ram_resist")%[p.ram(p.shield),100*p.ram_resistance()]
		P.TIME: return L.msg("training_desk_full_s_damage_shots_s")%[p.duration/60.0,p.shot(true),P.BASE_HZ*p.fire_rate(true)]
		P.ETCH: return L.msg("training_desk_per_mark_dps_at_cap")%[p.tick_damage(),p.tick_damage()*20]
		P.FLAME,P.ASH: return L.msg("training_desk_hit_durability")%[p.trail,p.durability]+(L.msg("training_desk_until_spent_or_offscreen") if p.active(P.FLAME) else L.msg("training_desk_life_s")%(p.life/60.0))
		P.FOLD: return L.msg("training_desk_damage_per_shot")%p.attached
		P.AIM: return L.msg("training_desk_per_shot")%p.shot(false)+(L.msg("training_desk_crit")%(100*p.crit) if p.advanced(focus) else L.msg("training_desk_upgrade_for_crits"))
		P.VOLLEY: return L.msg("training_desk_shots_s")%(6*p.rate)+(L.msg("training_desk_side_shots")%p.extra if p.advanced(focus) else L.msg("training_desk_upgrade_for_side_shots"))
		P.REPAIR: return L.msg("training_desk_max_armor")%p.armor+(L.msg("training_desk_repair_s")%p.armor_regen if p.advanced(focus) else L.msg("training_desk_upgrade_for_repairs"))
		P.COOL: return L.msg("training_desk_max_heat")%p.heat+(L.msg("training_desk_skip_heat")%(100*p.no_heat) if p.advanced(focus) else L.msg("training_desk_upgrade_to_skip_heat"))
		P.FUEL: return L.msg("training_desk_max_fuel")%p.fuel+(L.msg("training_desk_dash_boost_s")%[18*p.cost,38*p.cost] if p.advanced(focus) else L.msg("training_desk_upgrade_to_save_fuel"))
		P.LUCK: return L.msg("training_desk_free_reroll")%(100*p.refresh_chance())
		P.PAY: return L.msg("training_desk_stacks_this_wave_credits")%[p.pay_this_wave,p.funds]
		P.WAVE: return L.msg("training_desk_shield_regen_s")%p.shield_regen+(L.msg("training_desk_negate_hit")%(p.immune*100) if p.advanced(focus) else L.msg("training_desk_upgrade_to_negate_hits"))
		P.SHARE: return L.msg("training_desk_per_active_faction_on_launch")%p.gift_layers()
		P.SOLO: return Msg.training_desk_base_damage
	return Msg.training_desk_counts_once_per_core_faction

func _draw() -> void:
	if not visible or not build: return
	highlights.begin(mouse-origin)
	glass.screen()
	glass.title(Vector2(102,80),Msg.build_panel_training,50,312.)
	var stats := [build.armor,build.shield,build.heat,build.fuel]
	for j in 4:
		var p := Vector2(1051.+204.*j,68.)
		glass.write(p,[Msg.training_desk_armor,Msg.pilot_flow_shields,Msg.pilot_flow_heat,Msg.pilot_flow_fuel][j],22,94.,DIM)
		glass.num(p+Vector2(86,5),str(int(stats[j])),36,79.,ICE,UI.RIGHT)
	if not targets.selecting:
		for i in 18: _station(i)
		_reader()
	glass.alpha = 1.
	_footer()
	draw_set_transform(Vector2.ZERO)

func _station(i: int) -> void:
	var box := tile(i)
	var selected := focus==i
	var hover := highlights.over(box)
	var active := build.active(i)
	var count := build.count_for(i)
	var on := hover or selected
	var phase := glass.reveal(.013*(i%6)+.021*floorf(i/6.))
	var pivot := box.get_center()-Vector2(110.+(1.-phase)*19.,0)
	var hue := Color(EffectText.ACCENT[i]).lerp(ICE,.32)
	var tone := hue if active or selected else CYAN
	var ink := ICE if on or active else UI.PALE
	glass.alpha = phase
	if i%6==0:
		var header := [Msg.faction_core,Msg.training_desk_allied_combat,Msg.training_desk_allied_support] as Array
		glass.write(pivot-Vector2(26,70),header[floori(i/6.)],22,273.,DIM)
	var radius := 39. if selected else (34. if hover else 31.)
	if selected:
		glass.halo(pivot,112.,112.,Color(hue,.19))
		glass.beam(pivot,pivot+Vector2(248.,0),62.,Color(hue,.10),Color(hue,0.))
		var a := -.65+.23*glass.time-.46*(1.-settle)
		glass.arc(pivot,radius+6.,a,a+1.61,tone,2.2)
		glass.spark(pivot+Vector2.from_angle(a)*(radius+6.),tone,.86)
	glass.arc(pivot,radius,.0,TAU,Color(tone,.79 if on or active else .23),1.55)
	if count and not selected:
		var step := build.required(i,true) if build.advanced(i) else build.required(i)
		glass.arc(pivot,radius+.8,-PI*.5,-PI*.5+TAU*minf(1.,float(count)/maxi(1,step)),tone,2.45)
	glass.badge(i,pivot,radius*1.35,1. if on or active else .76)
	var tag := pivot+Vector2(57.,0.)
	glass.module_title(tag+Vector2(0,1),P.NAMES[i],25,145.,ink)
	for k in (1 if i==P.SEAT else 8):
		var notch := tag+Vector2(2.+k*15.,19.)
		var full := k<count
		var flag: bool = k+1==build.required(i) or (P.SECOND[i]>0 and k+1==build.required(i,true))
		var fill := tone if full else Color(DIM,.62 if flag else .24)
		if flag: glass.dot(notch+Vector2(3,0),3.87,fill)
		else: glass.line(notch-Vector2(1,0),notch+Vector2(8,0),fill,3.4)
	var fixed := i in [P.SEAT,P.SOLO]
	if fixed: return
	var n := build.layers[i]
	var field := layer_field(i)
	var write := highlights.over(field)
	if n==0 and not count and not (selected or write): return
	var end := field.get_center()+Vector2(0.,10.)
	glass.num(end-Vector2(32,0),str(n),30,64.,tone if n or write else UI.SOFT,UI.MID)
	if write or (editing and selected):
		glass.line(end-Vector2(27,-9),end+Vector2(27,9),CYAN,1.8)

func _reader() -> void:
	var tone := Color(EffectText.ACCENT[focus]).lerp(ICE,.3)
	var on := build.active(focus)
	var level := smoothstep(0.,1.,settle)
	var read := READER+glass.sky.gaze*5.
	glass.alpha = glass.reveal(.07)
	glass.sight(read,129.,tone,-.96+.054*glass.time-.47*(1.-level))
	var pieces := build.count_for(focus)
	var total := 1 if focus==P.SEAT else 8
	for j in total:
		var a := 2.41-(j+.05)*(1.66/total)
		var b := 2.41-(j+.92)*(1.66/total)
		glass.arc(read,141.,b,a,tone if j<pieces else Color(tone,.25),4.4)
	glass.badge(focus,read,145.+level*22.)
	glass.title(Vector2(1112.,511.),P.NAMES[focus],51,698.,ICE,UI.MID)
	var limit := L.msg("training_desk_active_at")%build.required(focus)
	if P.SECOND[focus]: limit += L.msg("training_desk_upgrade_at")%build.required(focus,true)
	glass.write(Vector2(1112.,556.),limit,23,698.,tone,UI.MID)
	_dial(false,pieces,tone)
	if focus not in [P.SEAT,P.SOLO]: _dial(true,build.layers[focus],tone)
	if on:
		glass.write(Vector2(1094,705),readout(),25,734.,UI.MINT,UI.MID)
	elif pieces:
		glass.write(Vector2(1094,705),readout(),24,734.,DIM,UI.MID)
	var tip := L.t(TIPS[focus])
	if focus==P.RAM:
		tip = tip.format([roundi(P.RAM_REPAIR*100),int(P.RAM_REPAIR_LIMIT),
			roundi(P.PRECISE_REPAIR*100),int(P.PRECISE_REPAIR_LIMIT)])
	var lines := EffectText.effect_lines(tip,672,23)
	var top := 762. if on or pieces else 719.
	for j in lines.size():
		glass.write(Vector2(1117,top+j*34.),lines[j],23,688.,UI.PALE,UI.MID)

func _dial(layers: bool,value: int,hue: Color) -> void:
	var box := dial(layers)
	var base := box.position+Vector2(0.,36.)
	var entry := editing and layers
	var limit := P.LAYER_CAP if layers else (1 if focus==P.SEAT else 8)
	var center := base+Vector2(190,0)
	var ink := UI.AMBER if entry else hue
	glass.write(base+Vector2(12,8),Msg.training_desk_stacks if layers else Msg.training_desk_count,24,78.,DIM,UI.RIGHT)
	for side: int in [-1,1]:
		var p := center+Vector2(side*72.,0.)
		var hover := highlights.over(Rect2(p-Vector2(27,32),Vector2(54,64)))
		var enabled := value<limit if side>0 else (value>0 if layers else build.pieces[focus]>0)
		var lit := ICE if hover and enabled else (CYAN if enabled else Color(DIM,.45))
		glass.line(p-Vector2(9,0),p+Vector2(9,0),lit,2.8)
		if side>0: glass.line(p-Vector2(0,9),p+Vector2(0,9),lit,2.8)
		if hover and enabled: glass.halo(p,36,36,Color(hue,.41))
	var over := highlights.over(Rect2(center-Vector2(46,32),Vector2(92,64)))
	var v := digits if entry and not digits.is_empty() else str(value)
	glass.num(center+Vector2(-43,13),v,40,86.,ink if entry or over else ICE,UI.MID)
	if entry or over:
		glass.beam(center+Vector2(-36,23),center+Vector2(36,23),1.7,Color(ink,.45),ink)
	if entry and (targets.steady or sin(glass.time*6.)>-.4):
		glass.line(center+Vector2(35,-16),center+Vector2(35,11),UI.AMBER,2.)

func _footer() -> void:
	glass.return_link(action(0),highlights.over(action(0)),Msg.ban_panel_bridge)
	if not targets.selecting:
		var box := action(1)
		var lit := highlights.over(box)
		var point := box.position+Vector2(26.,40.)
		var shade := UI.RED if lit else DIM
		glass.arc(point,13.,-.86,4.36,shade,1.8)
		glass.trace(point,[Vector2(-11,-5),Vector2(-4,-13),Vector2(1,-3)],shade,2.)
		glass.write(point+Vector2(38,9),Msg.training_desk_clear_all,24,184.,shade)
		var count := 0
		var upgrades := 0
		for i in 18:
			count += int(build.active(i))
			upgrades += int(build.advanced(i))
		glass.write(Vector2(645.,979.),Msg.training_desk_active,23,122.,DIM,UI.RIGHT)
		glass.num(Vector2(791.,983.),"%02d"%count,35,69.,CYAN if count else DIM)
		glass.write(Vector2(850.,979.),Msg.training_desk_upgraded,23,139.,DIM,UI.RIGHT)
		glass.num(Vector2(1014.,983.),"%02d"%upgrades,35,69.,UI.GOLD if upgrades else DIM)
		var over := highlights.over(TARGET)
		var label := TARGET.position+Vector2(95,52)
		glass.write(label,targets.Book.NAMES[targets.choice],25,224.,ICE if over else UI.PALE)
		if over: glass.beam(label+Vector2(0,13),label+Vector2(210,13),1.5,CYAN,Color(CYAN,0.))
	glass.launch(action(2),Msg.training_desk_start_practice,highlights.over(action(2)))
