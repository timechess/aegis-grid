extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("res://src/ui/FlightText.gd")

const Type := preload("res://src/ui/bridge/Type.gd")
var marks := preload("res://src/ui/PortConsole.gd").new()
const EffectText := preload("res://src/ui/EffectText.gd")

const Field := preload("DrillField.gd")
var targets := preload("DrillPanel.gd").new()
const P := preload("res://src/build/Pacts.gd")
const BADGES := preload("res://src/render/FactionBadges.gd").BADGES
const ICE := Color("e7f7ff")
const DIM := Color("96b3cb")
const CYAN := Color("81d4ff")
const INK := Color("060e19")
const VIEW := Vector2(1920,1080)
const WAKE := 0.54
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
var font := Type.body()
var elapsed := WAKE
var origin := Vector2.ZERO
var mouse := Vector2.ZERO
var highlights := preload("res://src/ui/HoverRegions.gd").new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(targets)
	marks.c = self
	hide()

func open(choose := false) -> void:
	targets.steady = flow.lab.steady
	targets.flip(choose)
	elapsed = WAKE if targets.steady else 0.0
	build = flow.lab.loadout
	editing = false
	show()
	flow.bridge.cover()
	flow.lab.set_halt(true)
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	var at := get_local_mouse_position()
	if at==mouse and elapsed>=WAKE: return
	mouse = at
	if elapsed>=WAKE and not highlights.changed(at-origin): return
	elapsed = minf(elapsed+delta,WAKE)
	queue_redraw()

func tile(i: int) -> Rect2:
	return Rect2(Vector2(floori(i/6.0)*583,172+i%6*94),Vector2(562,84))

func action(i: int) -> Rect2:
	return Rect2(Vector2([0,220,1328][i],919),Vector2([200,200,400][i],64))

func tier(i: int) -> String:
	if not build.active(i): return Msg.training_desk_empty if build.count_for(i)==0 else Msg.training_desk_inactive
	if build.advanced(i): return Msg.training_desk_upgraded
	return Msg.training_desk_active

func change(i: int, step: int) -> void:
	var count := build.pieces[i]
	build.pieces[i] = clampi(count+step,0,1 if i==P.SEAT else 8-int(build.honors(i)))
	if flow and count!=build.pieces[i]: flow.lab.audio.notify("ui_detent",1.0+0.033*build.pieces[i])

func cycle(i: int) -> void:
	if build.count_for(i)<build.required(i): build.pieces[i] = build.required(i)-int(build.honors(i))
	elif build.active(i) and P.SECOND[i]>0 and not build.advanced(i): build.pieces[i] = build.required(i,true)-int(build.honors(i))
	else: build.pieces[i] = 0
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
	if targets.handle(event,event.position-origin if event is InputEventMouse else Vector2.ZERO):
		if page!=targets.selecting:
			editing = false
			elapsed = WAKE if targets.steady else 0.0
			if flow: flow.lab.audio.notify("ui_page")
			queue_redraw()
		elif previous!=targets.choice or paused!=targets.paused:
			if flow: flow.lab.audio.notify("ui_detent")
			queue_redraw()
		return
	if event is InputEventKey and event.pressed:
		var key: int = event.keycode
		if event.echo and key in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: return
		if key==KEY_ESCAPE:
			if editing:
				build.layers[focus] = original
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
			build.layers[focus] = int(digits)
		queue_redraw()
	if not event is InputEventMouseButton or not event.pressed: return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]: return
	var at: Vector2 = event.position-origin
	for i in 18:
		var box := tile(i)
		if not box.has_point(at): continue
		focus = i
		editing = false
		var x := at.x-box.position.x
		var wheel := int(event.button_index==MOUSE_BUTTON_WHEEL_UP)-int(event.button_index==MOUSE_BUTTON_WHEEL_DOWN)
		if x>=390:
			if i in [P.SEAT,P.SOLO]:
				queue_redraw()
				return
			if wheel:
				build.layers[i] = clampi(build.layers[i]+wheel*(1 if event.shift_pressed else 10),0,999)
			elif x<430 or x>520:
				build.layers[i] = clampi(build.layers[i]+(-10 if x<430 else 10),0,999)
			else: begin_edit()
			if flow: flow.lab.audio.notify("ui_detent",1.16 if wheel>0 else 1.0)
		elif wheel: change(i,wheel)
		elif x>=300: change(i,-1 if x<345 else 1)
		else: cycle(i)
		queue_redraw()
		return
	if event.button_index!=MOUSE_BUTTON_LEFT: return
	for i in 3:
		if targets.selecting and i==1: continue
		if action(i).has_point(at):
			run(i)
			return

func label(x: float,y: float,msg: String,pt: int,color: Color,width := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face := Type.display() if pt>=28 else font
	L.draw(self,face,Vector2(x,y),msg,align,width,pt,color)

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

func adjust(box: Rect2,plus: bool,enabled: bool,tone: Color) -> void:
	var p := box.get_center()
	var lit := enabled and highlights.over(box)
	var ink := tone if lit else (ICE if enabled else Color(DIM,0.37))
	if lit:
		marks.film(Rect2(p-Vector2(16,21),Vector2(32,42)),Color(tone,0.22),Color(tone,0.08))
		marks.rule(p.x-16,p.y+21,32,tone)
	marks.edge(p-Vector2(6,0),p+Vector2(6,0),ink,2.3)
	if plus: marks.edge(p-Vector2(0,6),p+Vector2(0,6),ink,2.3)

func _sockets(i: int,p: Vector2,count: int,tone: Color) -> void:
	var first := build.required(i)
	var second := build.required(i,true) if P.SECOND[i] else 0
	for n in (1 if i==P.SEAT else 8):
		var at := p+Vector2(n*15,0)
		var ink := tone if n<count else marks.EDGE
		if n+1 in [first,second]:
			marks.tick(at,4.6,5.3,ICE if n<count else DIM)
		else:
			marks.edge(at-Vector2(5,0),at+Vector2(5,0),ink,3.7 if n<count else 2.2)

func row(i: int) -> void:
	var box := tile(i)
	var x := box.position.x
	var top := box.position.y
	var y := top+50
	var on := build.active(i)
	var hover := highlights.over(box)
	var selected := i==focus
	var lit := selected or hover
	var tone := Color(EffectText.ACCENT[i]).lerp(CYAN,0.51) if on else CYAN
	var count := build.count_for(i)
	var light := smoothstep(0.,0.27,elapsed-0.034*(i%6)-0.04*(i/6))
	var strength := 0.22 if selected else (0.12 if hover else (0.075 if on else 0.02))
	marks.film(box,Color(tone,strength*light),Color(tone,0.0),true)
	marks.rule(x,top+84,562,Color(CYAN,0.35 if lit else 0.14))
	var center := Vector2(x+40,top+42)
	if lit or on:
		marks.halo(center,58,Color(tone,0.24))
		marks.lamp(Vector2(x+1,top+7),Vector2(x+1,top+77),tone,2.5)
	if selected:
		marks.tick(Vector2(x+1,top+42),5,9,ICE)
		marks.frame_light(Vector2(x+1,top+1),Vector2(x+25+128*light,top+1),tone)
		marks.halo(Vector2(x+5,top+4),31,Color(tone,0.6))
	_sockets(i,Vector2(x+86,top+65),count,tone)
	for divider: int in [292,390]:
		marks.edge(Vector2(x+divider,top+17),Vector2(x+divider,top+67),marks.EDGE,1.3)
	adjust(Rect2(x+300,top,45,84),false,build.pieces[i]>0,CYAN)
	adjust(Rect2(x+345,top,45,84),true,count<(1 if i==P.SEAT else 8),CYAN)
	marks.flush()
	var badge := tone if lit or on else Color("7e9eba")
	draw_texture_rect(BADGES[i],Rect2(center-Vector2.ONE*26,Vector2.ONE*52),false,Color(badge,0.54+0.46*light))
	label(x+81,y-3,P.NAMES[i],24,ICE if on or lit else DIM,120)
	if count or lit:
		label(x+204,y,tier(i),20,tone if on else DIM,82,HORIZONTAL_ALIGNMENT_CENTER)
	marks.stamp_id(Vector2(x+326,y+1),str(count),28,ICE if count else DIM,38,HORIZONTAL_ALIGNMENT_CENTER)
	if i in [P.SEAT,P.SOLO]:
		label(x+430,y,Msg.training_desk_fixed,20,DIM,90,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var layers := build.layers[i]
	var entry := editing and selected
	var field := Rect2(x+430,top+17,90,50)
	var edge := ICE if entry else (CYAN if highlights.over(field) else marks.EDGE)
	marks.film(field,marks.BLACK,marks.FACE if entry else INK)
	marks.rule(field.position.x,field.end.y,field.size.x,edge,0.5)
	if entry: marks.rule(field.position.x,field.position.y,field.size.x,CYAN)
	adjust(Rect2(x+390,top,40,84),false,layers>0,CYAN)
	adjust(Rect2(x+520,top,42,84),true,layers<P.LAYER_CAP,CYAN)
	marks.flush()
	var value := (digits if digits!="" else str(layers))+"|" if entry else str(layers)
	var ink := (DIM if digits=="" else ICE) if entry else (tone if on else (ICE if layers else DIM))
	marks.stamp_id(Vector2(x+430,y+1),value,27,ink,90,HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	if not visible or not build: return
	var offset := (size-VIEW)*0.5
	origin = offset+Vector2(96,40)
	highlights.begin(mouse-origin)
	targets.position = origin
	build.compile_stats()
	draw_set_transform(offset)
	var view := Rect2(-offset,size)
	marks.bed(view)
	marks.header(view,-1,1.0)
	label(114,76,Msg.training_desk_practice_targets if targets.selecting else Msg.training_desk_practice_factions,39,ICE,462)
	draw_set_transform(origin)
	_instruments()
	if not targets.selecting: _equipment()
	_footer()

func _instruments() -> void:
	var stats := [build.armor,build.shield,build.heat,build.fuel]
	for j in 4:
		var x := 976+j*190
		var level := smoothstep(0.,0.25,elapsed-j*0.055)
		marks.lamp(Vector2(x-18,4),Vector2(x-18,39),marks.EDGE.lerp(CYAN,level),2.0)
		marks.flush()
		label(x,29,[Msg.training_desk_armor,Msg.pilot_flow_shields,Msg.pilot_flow_heat,Msg.pilot_flow_fuel][j],21,DIM,81)
		marks.stamp_id(Vector2(x+82,31),str(int(stats[j])),30,ICE,70,HORIZONTAL_ALIGNMENT_RIGHT)
	if editing:
		label(0,108,L.t(P.NAMES[focus])+"    /    "+L.msg("training_desk_stacks")+"   0 – 999",21,CYAN,496)
	else:
		var channel := Lex.legend("ag_sim_target_02d_of_02d")%[targets.choice+1,targets.Book.ROSTER.size()]
		marks.stamp_id(Vector2(0,106),channel,18,DIM)
	label(976,108,Msg.training_desk_practice_runs_do_not_affect_your,21,DIM,752,HORIZONTAL_ALIGNMENT_RIGHT)

func _equipment() -> void:
	for j in 3:
		var x := j*583
		var light := smoothstep(0.,0.38,elapsed-j*0.055)
		marks.rule(x,162,562,Color(CYAN,0.48))
		marks.edge(Vector2(x,162),Vector2(x+226*light,162),CYAN,2.0)
		marks.tick(Vector2(x+4,162),3.8,5.6,ICE)
		marks.flush()
		label(x,151,[Msg.faction_core,Msg.training_desk_allied_combat,Msg.training_desk_allied_support][j],23,ICE,270)
		label(x+300,151,Msg.training_desk_count,20,DIM,90,HORIZONTAL_ALIGNMENT_CENTER)
		label(x+424,151,Msg.training_desk_stacks,20,DIM,102,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 18: row(i)
	var limit := L.msg("training_desk_active_at")%build.required(focus)
	if P.SECOND[focus]: limit += L.msg("training_desk_upgrade_at")%build.required(focus,true)
	var tone := Color(EffectText.ACCENT[focus]).lerp(CYAN,0.57)
	marks.film(Rect2(0,745,1728,143),Color(tone,0.088),Color(tone,0))
	marks.rule(0,745,1728,marks.EDGE)
	marks.frame_light(Vector2(0,745),Vector2(296,745),tone)
	marks.collar(Vector2(73,819),57,tone,-0.64*(1.0-smoothstep(0.,WAKE,elapsed)),40)
	marks.flush()
	draw_texture_rect(BADGES[focus],Rect2(40,786,66,66),false,tone)
	label(159,790,L.t(P.NAMES[focus])+"    /    "+limit,24,tone,566)
	label(753,790,readout(),23,ICE,952,HORIZONTAL_ALIGNMENT_RIGHT)
	var tip := L.t(TIPS[focus])
	if focus==P.RAM:
		tip = tip.format([roundi(P.RAM_REPAIR*100),int(P.RAM_REPAIR_LIMIT),
			roundi(P.PRECISE_REPAIR*100),int(P.PRECISE_REPAIR_LIMIT)])
	var lines := EffectText.effect_lines(tip,1550,23)
	for i in lines.size():
		label(159,832+i*ceili(font.get_height(23)),lines[i],23,ICE,1550)

func _footer() -> void:
	marks.rule(0,902,1728,marks.EDGE)
	for i in (1 if targets.selecting else 2):
		var box := action(i)
		var lit := highlights.over(box)
		marks.key(box,CYAN,false,lit)
		label(box.position.x+12,959,[Msg.pilot_flow_return,Msg.training_desk_clear_all][i],23,CYAN if lit else ICE,176,HORIZONTAL_ALIGNMENT_CENTER)
	var count := 0
	var upgrades := 0
	for i in P.NAMES.size():
		var p := Vector2(496+i*13,951)
		var active := build.active(i)
		var better := build.advanced(i)
		count += int(active)
		upgrades += int(better)
		var stroke := Vector2(2,14 if better else 9)
		marks.edge(p-stroke,p+stroke,ICE if better else (CYAN if active else marks.EDGE),5)
	marks.flush()
	var link := L.msg("training_desk_active")+"   %02d     /     "%count+L.msg("training_desk_upgraded")+"   %02d"%upgrades
	label(766,959,link,22,DIM,488)
	var begin := action(2)
	marks.release_key(begin,highlights.over(begin))
	label(begin.position.x+94,960,Msg.training_desk_start_practice,26,ICE,212,HORIZONTAL_ALIGNMENT_CENTER)
