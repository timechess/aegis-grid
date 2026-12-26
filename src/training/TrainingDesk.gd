extends Control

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
	"主炮伤害与射速随热量上升，75% 时封顶。超频锁定热量。进阶后可过热开火，每秒消耗 5 点护盾，盾尽扣甲。松开扳机开始冷却。",
	"带盾冲刺撞击回盾 {0}%，精准冲撞回盾 {1}%。弹开后 0.6 秒内再按 {dash} 定向弹射，连撞每段增伤 20%，最多 5 段。",
	"主炮命中积累 3 点能量，充满后可超频 8 秒。进阶后 25 点即可启动。能量耗尽后每秒花费 10 点护盾续时，最多 3 秒。",
	"主炮命中施加刻痕，每 0.5 秒造成一次持续伤害，持续 10 秒，最多叠加 10 层。进阶后尾迹命中也能施加刻痕，且每层伤害提高 30%。",
	"激活彗尾航社后，漂移回复 5 点燃料并喷出焰流。2 秒内对同一敌舰造成 3 次焰流伤害可触发尾迹聚爆。进阶后点火即可喷焰。",
	"主炮每发消耗 1 点护盾，附伤为护盾上限的 10%，每层再加 0.3 点。进阶后半盾以下免消耗。",
	"提高主炮伤害。进阶后主炮有概率暴击，造成 200% 伤害。",
	"提高射速。进阶后每 30 层多 1 枚副弹，最多 4 枚，每枚造成本次主炮伤害的 40%。",
	"提高护甲上限，进阶后持续修复护甲。","提高尾迹伤害和耐久，进阶后超频时点火不消耗燃料。",
	"提高热量上限，进阶后有概率免除本次积热。","提高燃料上限，进阶降低点火和持续加力消耗。",
	"刷新后有概率获得 1 次免费刷新，上限 75%。达到 100 层后，每次刷新至少出现 1 件与商店同阶的插件。",
	"每满 10 层获得 2 点资金。达到 150 层后，所有插件降价 1 点，最低 1 点。",
	"提升护盾上限和恢复速度，进阶后受击时有盾则可能免伤。",
	"装配后，所有大阵营的组件数各加 1。全舰最多计 1 件。",
	"离港时，所有已激活的可叠层阵营各 +1。共研每满 25 层再多加 1 层。",
	"装配一种独行插件，主炮和尾迹的基础伤害提高 40%。"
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
	elapsed = minf(elapsed+delta,WAKE)
	queue_redraw()

func tile(i: int) -> Rect2:
	return Rect2(Vector2(floori(i/6.0)*583,172+i%6*94),Vector2(562,84))

func action(i: int) -> Rect2:
	return Rect2(Vector2([0,220,1328][i],919),Vector2([200,200,400][i],64))

func tier(i: int) -> String:
	if not build.active(i): return "未装配" if build.count_for(i)==0 else "未激活"
	if build.advanced(i): return "进阶"
	return "激活"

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
		if focus==P.SOLO: return "仅 1 件时生效"
		return L.t("还需 %d 件激活")%(p.required(focus)-p.count_for(focus))
	match focus:
		P.HEAT: return L.t("过载时每发 %.2f    每秒 %.2f 发")%[p.shot(false,1.0),6*p.fire_rate(false,1.0)]
		P.RAM: return L.t("满盾撞击 %.2f    撞击减伤 %.1f%%")%[p.ram(p.shield),100*p.ram_resistance()]
		P.TIME: return L.t("满能量 %.1f 秒    每发 %.2f    每秒 %.2f 发")%[p.duration/60.0,p.shot(true),P.BASE_HZ*p.fire_rate(true)]
		P.ETCH: return L.t("每层每次 %.2f    叠满每秒 %.2f")%[p.tick_damage(),p.tick_damage()*20]
		P.FLAME,P.ASH: return L.t("单次伤害 %.2f    每段耐久 %d    ")%[p.trail,p.durability]+(L.t("持续至出界或耗尽") if p.active(P.FLAME) else L.t("持续 %.2f 秒")%(p.life/60.0))
		P.FOLD: return L.t("每发附加 %.2f 点伤害")%p.attached
		P.AIM: return L.t("每发 %.2f    ")%p.shot(false)+(L.t("暴击率 %.1f%%")%(100*p.crit) if p.advanced(focus) else L.t("进阶解锁暴击"))
		P.VOLLEY: return L.t("每秒 %.2f 发    ")%(6*p.rate)+(L.t("每发附带 %d 枚副弹")%p.extra if p.advanced(focus) else L.t("进阶解锁副弹"))
		P.REPAIR: return L.t("护甲上限 %.1f    ")%p.armor+(L.t("每秒修复 %.2f")%p.armor_regen if p.advanced(focus) else L.t("进阶解锁持续修复"))
		P.COOL: return L.t("热量上限 %.1f    ")%p.heat+(L.t("免积热概率 %.1f%%")%(100*p.no_heat) if p.advanced(focus) else L.t("进阶解锁免积热"))
		P.FUEL: return L.t("燃料上限 %.1f    ")%p.fuel+(L.t("点火 %.2f 点    持续加力每秒 %.2f 点")%[18*p.cost,38*p.cost] if p.advanced(focus) else L.t("进阶降低消耗"))
		P.LUCK: return L.t("免费刷新概率 %.1f%%")%(100*p.refresh_chance())
		P.PAY: return L.t("本波已叠 %d 层    资金 +%d")%[p.pay_this_wave,p.funds]
		P.WAVE: return L.t("每秒回盾 %.2f    ")%p.shield_regen+(L.t("免伤概率 %.1f%%")%(p.immune*100) if p.advanced(focus) else L.t("进阶解锁免伤"))
		P.SHARE: return L.t("离港时已激活的阵营各 +%d 层")%p.gift_layers()
		P.SOLO: return "基础伤害 +40%"
	return "所有大阵营各计 1 件，重复无效"

func adjust(box: Rect2,plus: bool,enabled: bool,tone: Color) -> void:
	var p := box.get_center()
	var lit := enabled and box.has_point(mouse-origin)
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
	var hover := box.has_point(mouse-origin)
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
		label(x+430,y,"不叠层",20,DIM,90,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var layers := build.layers[i]
	var entry := editing and selected
	var field := Rect2(x+430,top+17,90,50)
	var edge := ICE if entry else (CYAN if field.has_point(mouse-origin) else marks.EDGE)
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
	targets.position = origin
	build.compile_stats()
	draw_set_transform(offset)
	var view := Rect2(-offset,size)
	marks.bed(view)
	marks.header(view,-1,1.0)
	label(114,76,"训练场   /   演练目标" if targets.selecting else "训练场   /   羁绊装配",39,ICE,462)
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
		label(x,29,["护甲","护盾","热量","燃料"][j],21,DIM,81)
		marks.stamp_id(Vector2(x+82,31),str(int(stats[j])),30,ICE,70,HORIZONTAL_ALIGNMENT_RIGHT)
	if editing:
		label(0,108,L.t(P.NAMES[focus])+"    /    "+L.t("层数")+"   0 – 999",21,CYAN,496)
	else:
		var channel := "AG   /   SIM   /   TARGET    %02d  OF  %02d"%[targets.choice+1,targets.Book.ROSTER.size()]
		marks.stamp_id(Vector2(0,106),channel,18,DIM)
	label(976,108,"仅用于练习，不计入航程。",21,DIM,752,HORIZONTAL_ALIGNMENT_RIGHT)

func _equipment() -> void:
	for j in 3:
		var x := j*583
		var light := smoothstep(0.,0.38,elapsed-j*0.055)
		marks.rule(x,162,562,Color(CYAN,0.48))
		marks.edge(Vector2(x,162),Vector2(x+226*light,162),CYAN,2.0)
		marks.tick(Vector2(x+4,162),3.8,5.6,ICE)
		marks.flush()
		label(x,151,["大阵营","小阵营   /   作战","小阵营   /   支援"][j],23,ICE,270)
		label(x+300,151,"件数",20,DIM,90,HORIZONTAL_ALIGNMENT_CENTER)
		label(x+424,151,"层数",20,DIM,102,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 18: row(i)
	var limit := L.t("%d 件激活")%build.required(focus)
	if P.SECOND[focus]: limit += L.t("   %d 件进阶")%build.required(focus,true)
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
	if focus==P.RAM: tip = tip.format([roundi(P.RAM_REPAIR*100),roundi(P.PRECISE_REPAIR*100)])
	var lines := EffectText.effect_lines(tip,1550,23)
	for i in lines.size():
		label(159,832+i*ceili(font.get_height(23)),lines[i],23,ICE,1550)

func _footer() -> void:
	marks.rule(0,902,1728,marks.EDGE)
	for i in (1 if targets.selecting else 2):
		var box := action(i)
		var lit := box.has_point(mouse-origin)
		marks.key(box,CYAN,false,lit)
		label(box.position.x+12,959,["返回标题","全部清空"][i],23,CYAN if lit else ICE,176,HORIZONTAL_ALIGNMENT_CENTER)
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
	var link := L.t("激活")+"   %02d     /     "%count+L.t("进阶")+"   %02d"%upgrades
	label(766,959,link,22,DIM,488)
	var begin := action(2)
	marks.release_key(begin,begin.has_point(mouse-origin))
	label(begin.position.x+94,960,"开始训练",26,ICE,212,HORIZONTAL_ALIGNMENT_CENTER)
