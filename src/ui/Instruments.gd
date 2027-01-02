extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const Hints := preload("res://src/ui/CombatHints.gd")
const CampaignText := preload("res://src/ui/CampaignText.gd")

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("StarChart.gd")
const Sortie := preload("SortieArt.gd")
const Type := preload("bridge/Type.gd")
const Dial := preload("DefenseDial.gd")
const Model := preload("res://src/flight/FlightModel.gd")
const Duel := preload("res://src/combat/Duel.gd")
const Unit := preload("res://src/enemies/FleetUnit.gd")
const FlightTriggers := preload("res://src/build/FlightTriggers.gd")
const ModuleFX := preload("res://src/build/ModuleFX.gd")
const ClockBoss := preload("res://src/enemies/bosses/LastHour.gd")
const ROSE := Color("ff6884")
const VIOLET := Color("d0b7ff")
const GOLD := Color("ffbc62")
var font := FontVariation.new()
const WHITE := Color("effaff")
const AQUA := Color("60f1d0")
const SOFT := Color("95b5d0")
const INK := Color("0a1526")
var rail := preload("FlightRail.gd").new()
var projection := preload("port/Glass.gd").new()
var practice := preload("res://src/training/PracticeReadout.gd").new()
var lab: Node2D
var cutout := ShaderMaterial.new()
var seal := preload("res://src/render/bosses/Heraldry.gd").new()

func _ready() -> void:
	rail.c = self
	projection.c = self
	font.base_font = preload("res://assets/fonts/Dock.otf")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	cutout.shader = preload("res://assets/shaders/HudClearance.gdshader")

# Follow the single interpolated hull after the camera moves.
# A local opening preserves the other end of the boss bar and the callout.
func _process(_delta: float) -> void:
	if not lab or not lab.duel_mode or lab.menu or lab.halted or lab.duel.finished or not lab.hull.visible:
		if material: material = null
		return
	if material!=cutout: material = cutout
	cutout.set_shader_parameter("pilot",size/2+lab.camera.relative(lab.hull.position))
	cutout.set_shader_parameter("radius",(Duel.HIT_RADIUS+9.0)*lab.camera.zoom.x)

func _text(p: Vector2, caption: String, font_size: int, color: Color, w := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face: Font = font
	if lab and lab.duel and lab.duel.finished:
		face = Type.display() if font_size>=27 else Type.body()
	L.draw(self,face,p,caption,align,w,font_size,color)

# Leave the HUD in place so it never chases the pilot.
static func clearance(center: Vector2, radius: float, band: Rect2) -> float:
	var nearest := center.clamp(band.position,band.end)
	return lerpf(0.21,1.0,smoothstep(radius,radius+72,center.distance_to(nearest)))

func visibility_for(rect: Rect2,include_enemies:=false) -> float:
	var center: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	var radius: float = (Duel.HIT_RADIUS+10)*lab.camera.zoom.x
	var fade := clearance(center,radius,rect)
	if include_enemies and lab.sector:
		for unit: Unit in lab.sector.units:
			if unit.hp<=0: continue
			var at: Vector2 = size/2+lab.camera.relative(unit.at(lab.fraction))
			fade = minf(fade,clearance(at,unit.radius*lab.camera.zoom.x,rect))
		if lab.sector.relief:
			for flight: RefCounted in lab.sector.relief.flights:
				var at: Vector2 = size/2+lab.camera.relative(flight.entering[0].at(lab.fraction))
				fade = minf(fade,clearance(at,100*lab.camera.zoom.x,rect))
	return fade

func _draw() -> void:
	if not lab.is_node_ready(): return
	if lab.threat_clip.clip_contents:
		# Mask the margins outside the fitted arena, below the HUD.
		var margin: Vector2 = (size-lab.duel.arena_size*lab.camera.current_zoom)/2
		if margin.x>0.5:
			for x: float in [0.0,size.x-margin.x]:
				draw_rect(Rect2(x,0,margin.x,size.y),Color("040b16"))
		if margin.y>0.5:
			for y: float in [0.0,size.y-margin.y]:
				draw_rect(Rect2(0,y,size.x,margin.y),Color("040b16"))
	var s: Model = lab.ship
	if lab.menu or lab.demo or lab.lesson>=3 or lab.halted: return
	if lab.duel_mode and lab.duel.finished:
		if lab.campaign and (lab.campaign.cooperative or lab.campaign.survival or lab.campaign.rush): return
		if lab.feedback.finish_delay<=0 and not (lab.flow and (lab.flow.clearance.visible or lab.flow.bound_for_port())): _debrief(lab.duel)
		return
	if lab.sector and lab.sector.boss and lab.sector.boss.transition>0 and lab.sector.boss.phase_field:
		_phase_matte(lab.sector.boss)
	if lab.duel_mode: _duel(lab.duel)
	if lab.fx and not lab.duel.finished: _layer_gains()
	var fade := visibility_for(Rect2(size.x-409,0,409,64),true)
	var digits := visibility_for(Rect2(size.x-337,16,73,37),true)
	var jet := Color(GOLD if s.burst else WHITE,digits)
	var speed := clampf(s.vel.length()/s.tune.boost_speed,0,1)
	rail.drive(size.x,speed,s.tune.speed/s.tune.boost_speed,s.reversing,s.burst>0,fade)
	rail.flush()
	_engraved(Vector2(size.x-337,46),"%d"%roundi(s.vel.length()),30,jet,73,HORIZONTAL_ALIGNMENT_RIGHT)

const BADGES := preload("res://src/render/FactionBadges.gd").BADGES
const COLORS := preload("EffectText.gd").ACCENT

func _layer_gains() -> void:
	var fx: Variant = lab.fx
	if fx.p.lock_layers: return
	var visible_ids: Array[int] = []
	for t: int in fx.gains:
		if lab.tick-fx.gains[t].tick<fx.GAIN_LIFE: visible_ids.append(t)
	if visible_ids.is_empty(): return
	var center: Vector2 = size/2+lab.camera.relative(lab.hull.position)
	var width := 94.0
	var height := 38.0
	var rows := ceili(visible_ids.size()/4.0)
	var top := center.y-82-height*rows
	if top<165: top = center.y+144
	top = minf(top,size.y-120-height*rows)
	for i in visible_ids.size():
		var t := visible_ids[i]
		var entry: Dictionary = fx.gains[t]
		var age: float = (lab.tick-entry.tick)/float(fx.GAIN_LIFE)
		var alpha := 1.0-smoothstep(0.62,1.0,age)
		var count := mini(4,visible_ids.size()-(i>>2)*4)
		var left := clampf(center.x-width*count/2,12,size.x-12-width*count)
		var rise := 0.0 if lab.steady else (1-pow(1.0-age,2))*47
		var pos := Vector2(left+width*(i%4),top+height*(i>>2)-rise)
		var tint := Color(COLORS[t]).lerp(WHITE,0.18)
		var text := "+%d"%entry.amount
		Chart.glow(self,pos+Vector2(32,16),Vector2(64,33),Color(INK,0.72*alpha))
		draw_texture_rect(BADGES[t],Rect2(pos+Vector2(2,3),Vector2(27,27)),false,Color(tint,alpha))
		var at := pos+Vector2(32,25)
		draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,23,5,Color(INK,alpha*0.97))
		_text(at,text,23,Color(tint,alpha))

func _meter(p: Vector2, w: float, ratio: float, color: Color, count: int) -> void:
	for i in count:
		var x := p+Vector2(w*i/count,0)
		var span := w/count-3
		draw_rect(Rect2(x,Vector2(span,6)),Color(color,0.17*color.a))
		var f := clampf(ratio*count-i,0,1)
		if f>0: draw_rect(Rect2(x,Vector2(span*f,6)),color)

func _center(y: float, msg: String, point_size: int, color: Color) -> void:
	_text(Vector2(0,y),msg,point_size,color,size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _engraved(p: Vector2,caption: String,points: int,tone: Color,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	caption = L.t(caption)
	points = L.fitted(font,caption,w,points)
	draw_string_outline(font,p,caption,align,w,points,5,Color(INK,0.95*tone.a))
	draw_string(font,p,caption,align,w,points,tone)

func _boss(d: Duel) -> void:
	var boss: DuelSector.Boss = lab.sector.boss
	if boss.transition>0 and boss.phase_field:
		_phase_passage(boss)
		return
	var body := boss.core
	var x := size.x*0.5
	var hue := boss.color
	var name_: String = DuelSector.Stats.caption(body.k)
	var intro: int = lab.sector.intro
	var ratio := clampf(body.hp/float(body.cap),0,1)
	var w := clampf(size.x-2*(584+52),648,768)
	var left := x-w*0.5
	var y := 52.0
	var ink := Color("050d1e")
	var phase := ["Ⅰ","Ⅱ","Ⅲ"][boss.phase-1] as String
	var mode := L.msg("port_view_wave")%lab.stage_id
	var plan: DuelSector.Voyage = lab.sector.voyage
	if lab.campaign and lab.campaign.rush:
		var rush: Variant = lab.campaign.rush
		mode = L.msg("instruments_round")%rush.circuit()+"  %d/7"%(rush.position()+1)
	elif lab.campaign and lab.campaign.survival: mode = L.msg("instruments_expedition")%(plan.id+plan.expedition_offset)
	elif plan.enhanced: mode = Msg.instruments_finale
	# Keep labels at one fixed baseline. Only dim the hardware when the
	# boss flies behind it, without moving the playfield or the reticle.
	var at: Vector2 = size/2+lab.camera.relative(body.at(lab.fraction))
	var clear := clearance(at,body.radius*lab.camera.zoom.x*1.20,Rect2(left,8,w,92))
	var density := lerpf(0.39,1.0,clear)
	rail.flagship(x,w,density,hue)
	rail.flush()
	Chart.glow(self,Vector2(x,35),Vector2(w*0.89,72),Color(ink,0.66*density))
	var name_width := w*(0.46 if L.english else 0.34)
	_engraved(Vector2(left,39),L.t(mode)+"   "+L.t(name_),25,GOLD if plan.enhanced else WHITE,name_width)
	var inset := name_width+12
	_engraved(Vector2(left+inset,39),phase+"    "+L.t(boss.title()),22,Color(hue,density),w-inset-(96 if L.english else inset),HORIZONTAL_ALIGNMENT_CENTER)
	_engraved(Vector2(left,39),"%d%%"%ceili(ratio*100),23,Color(AQUA if boss.stun else WHITE,density),w,HORIZONTAL_ALIGNMENT_RIGHT)
	var bar := Rect2(left,y,w,8)
	draw_rect(bar.grow(2),Color(ink,0.83*density))
	draw_rect(bar,Color(hue,0.23*density))
	draw_rect(Rect2(left,y,w*body.seen_hp/body.cap,8),Color(WHITE,0.74*density))
	draw_rect(Rect2(left,y,w*ratio,8),Color(hue,density))
	if boss is ClockBoss and boss.pending>0:
		var due := w*(boss as ClockBoss).pending/body.cap
		var start := left+w*ratio-due
		draw_rect(Rect2(start,y,due,8),Color("905bd2",density))
		for j in floori(due/12):
			var p := Vector2(start+5+j*12,y)
			draw_line(p,p+Vector2(-4,8),Color(VIOLET,density),2,true)
	draw_rect(Rect2(left,y,w*ratio,2),Color(WHITE,0.48*density))
	if ratio>0 and ratio<1:
		var front := Vector2(left+w*ratio,y+4)
		Chart.glow(self,front,Vector2(21,16),Color(hue,density*0.65))
		draw_line(front-Vector2.DOWN*4,front+Vector2.DOWN*4,Color(WHITE,density),2,true)
	for q in boss.thresholds:
		var p := Vector2(left+w*q,y+4)
		draw_line(p-Vector2.DOWN*6,p+Vector2.DOWN*6,INK,6,true)
		var mark := Color(WHITE if ratio>=q else hue.darkened(0.4),density)
		draw_colored_polygon(PackedVector2Array([p+Vector2(-4,0),p+Vector2(0,-7),p+Vector2(4,0),p+Vector2(0,7)]),mark)
	for side: int in [-1,1]:
		var p := Vector2(x+side*(w*0.5+15),y+4)
		var v := Vector2.RIGHT*side
		draw_polyline(PackedVector2Array([p-v*8-Vector2.DOWN*7,p+v*3,p-v*8+Vector2.DOWN*7]),Color(hue,density),2.6,true)
		draw_line(p+v*7,p+v*23,Color(hue,0.5*density),1.6,true)
	if d.finished: return
	if intro>0:
		# WaveCue names a boss in the opening formation. Keep the later
		# reveal only when the crew has first cleared a guard formation.
		if lab.sector.wave>0: _arrival(body.k,name_,hue,1.0-intro/72.0,plan.enhanced)
		return
	if d.trial: _trial_shield(body,left,w,density)
	var span := w*0.30
	if boss.field_live() or (boss.transition==0 and boss.stun==0 and boss.windup>0 and boss.skill_tick<boss.windup):
		var fraction := boss.phase_field.ramp() if boss.field_live() else boss.skill_tick/float(boss.windup)
		var accent := GOLD.lerp(ROSE,smoothstep(0.40,1.0,fraction))
		var edge := Vector2(x-span,74)
		var tip := edge+Vector2(2*span*fraction,0)
		draw_line(edge,edge+Vector2(2*span,0),Color(ink,0.62),4,true)
		draw_line(edge,tip,accent,3,true)
		Chart.flare(self,tip,6,WHITE)

func _trial_shield(body: Unit,left: float,w: float,density: float) -> void:
	var state := body.trial
	var total := state.limit+state.reserve_cap
	if total:
		var bar := Vector2(left,65.)
		var base := w*state.shield/total
		var extra := w*state.reserve/total
		draw_rect(Rect2(bar,Vector2(w,3)),Color(SOFT,.22*density))
		draw_rect(Rect2(bar,Vector2(base,3)),Color(AQUA,density))
		if extra>0: draw_rect(Rect2(bar+Vector2(base,0),Vector2(extra,3)),Color(VIOLET,density))

func _phase_matte(boss: DuelSector.Boss) -> void:
	var age := boss.transition_ticks()-boss.transition
	var open := smoothstep(0,17,age)*smoothstep(0,22,boss.transition)
	var height := 94.0 if lab.steady else lerpf(12.0,94.0,open)
	for y: float in [0.0,size.y-height]:
		draw_rect(Rect2(0,y,size.x,height),Color(Color("030719"),0.68*open))
		var inner := height if y==0 else y
		draw_line(Vector2(0,inner),Vector2(size.x,inner),Color(boss.color,0.26*open),1.5)

func _phase_passage(boss: DuelSector.Boss) -> void:
	var z := boss.phase_field
	var x := size.x*0.5
	var a := smoothstep(0,11,z.age)*smoothstep(0,21,boss.transition)
	var last := boss.phase==3
	var midnight := boss is ClockBoss and last
	var tint := VIOLET if midnight else boss.color
	var arc_count := 12 if midnight else (6 if last else 4)
	var title := ("Ⅲ    " if last else "Ⅱ    ")+L.t(boss.title())
	var mark := Color(tint,a)
	var rise := 0.0 if lab.steady else 16.0*(1-smoothstep(0,24,z.age))
	_engraved(Vector2(x-188,46-rise),title,39,Color(WHITE,a),376,HORIZONTAL_ALIGNMENT_CENTER)
	# Tick from right to left when the clock reverses.
	var step := 120.0/arc_count
	for sign_: int in [-1,1]:
		var side := Vector2.RIGHT*sign_
		var anchor := Vector2(x,33)+side*(183 if L.english else 149)
		var end := anchor+side*167
		draw_line(anchor,end,Color(tint,0.34*a),2,true)
		for i in arc_count:
			var u := arc_count-1-i if boss is ClockBoss and not last else i
			var lit := clampf(z.age*float(arc_count)/z.windup-u,0,1)
			var q := anchor+side*(20+(i+0.5)*step)
			var h := Vector2.DOWN*(4+7*lit)
			draw_line(q-h,q+h,Color(tint,a*(0.23+0.77*lit)),2.7,true)
		Chart.flare(self,end,8,mark)

func _arrival(key: String,title: String,hue: Color,f: float,enhanced: bool) -> void:
	var a := smoothstep(0.0,0.13,f)*(1-smoothstep(0.75,1.0,f))
	if a<0.01: return
	var q := smoothstep(0.0,0.50,f) if not lab.steady else 1.0
	var p := Vector2(size.x*0.5,size.y*0.721)
	Chart.glow(self,p,Vector2(630,148),Color(INK,0.96*a))
	Chart.glow(self,p,Vector2(478,100),Color(INK,0.88*a))
	var mark := Color(GOLD if enhanced else hue,a)
	var medal := p-Vector2(197,0)
	seal.c = self
	seal.cartouche(key,medal,59,mark,q*0.79)
	seal.flush()
	for side: int in [-1,1]:
		var v := Vector2(side,0)
		var inner := p+v*282-Vector2.DOWN*6
		var reach := 19+q*237
		draw_line(inner,inner+v*reach,Color(mark,0.74*a),2.0,true)
		draw_line(inner+Vector2.DOWN*6,inner+Vector2.DOWN*6+v*reach*0.61,Color(mark,0.29*a),1.5,true)
		Chart.flare(self,inner,8,Color(WHITE,a))
		for j in 5:
			var point := inner+v*(reach-j*9)
			draw_line(point-Vector2(3*side,5),point+Vector2(3*side,5),Color(mark,a*(0.89-j*0.15)),2.1,true)
	var base := p-Vector2(143,-18)
	_engraved(base,title,54,Color(WHITE,a),398,HORIZONTAL_ALIGNMENT_CENTER)

const DuelSector := preload("res://src/combat/Sector.gd")

# The report stays on the static HUD layer. Only focus and prompts on the
# input layer need to be redrawn as the pointer moves.
func _drill_label() -> String:
	var i: int = Hints.Drills.ROSTER.find("".join(lab.sector.waves))
	return L.fmt(Msg.instruments_drill,[Hints.Drills.NAMES[i]])

# Only the last stand or the end of the voyage reaches this display.
# The small nodes and four annuli follow the actual campaign itinerary.
func _terminus(won: bool) -> void:
	var p := size*.5
	var tone := projection.GOLD if won else projection.RED
	var caption := Msg.pilot_flow_voyage_complete if won else Msg.instruments_defense_breached
	var notice := ""
	if won:
		notice = lab.flow.session.warning()
		if lab.campaign.difficulty!=CampaignText.Voyage.HARD: notice = Msg.trial_hard_only
	elif not lab.campaign.uses_defense():
		caption = Msg.instruments_no_rescues_left
	# Keep the arena at the horizon, outside the route's reading plane.
	draw_rect(Rect2(Vector2.ZERO,size),Color("020a14",.54))
	var shade := Color("030f1c",.94)
	var clear := Color(shade,0.)
	projection.beam(p-Vector2(0,421),p-Vector2(0,102),size.x,clear,shade)
	projection.beam(p-Vector2(0,102),p+Vector2(0,101),size.x,shade,shade)
	projection.beam(p+Vector2(0,101),p+Vector2(0,388),size.x,shade,clear)
	projection.halo(p-Vector2(0,135),1117,574,Color("14436b",.44))
	var crest := p-Vector2(0,267)
	projection.halo(crest,835.,289.,Color(tone,.105))
	Sortie.insignia(self,crest,tone,not won)
	projection.title(p+Vector2(-650,-102),caption,78,1300.,WHITE,projection.MID)
	var mission := L.fmt(Msg.instruments_wave,[lab.stage_id,CampaignText.title(lab.sector.voyage)])
	projection.write(p+Vector2(-550,-43),mission,27,1100.,projection.PALE,projection.MID)
	var last: int = CampaignText.Voyage.BOSS[-1]
	var prev := Vector2.ZERO
	for wave in range(1,last+1):
		var x := 2.*(wave-1)/(last-1)-1.
		var at := p+Vector2(418.*x,21.-23.*x*x)
		var current: bool = wave==lab.stage_id
		var reached: bool = wave<=lab.stage_id
		var boss := wave in CampaignText.Voyage.BOSS
		var ink := tone if won or current else projection.ICE
		if not reached: ink = Color(SOFT,.32)
		if wave>1:
			var u := prev.direction_to(at)*13.
			projection.line(prev+u,at-u,Color(ink,.57 if reached else .19),1.55)
		if boss or current: projection.arc(at,10.,0.,TAU,ink,1.8)
		if current:
			projection.arc(at,15.,0.,TAU,Color(ink,.38),1.55)
			projection.spark(at,ink,1.95)
		else: projection.dot(at,4.2 if reached else 3.,ink)
		prev = at
	if notice: projection.write(p+Vector2(-560,76),notice,23,1120.,tone,projection.MID)

func _drill_result(d: Duel) -> void:
	var p := size*.5
	var won := d.armor>0
	var tone := projection.ICE if won else projection.RED
	var caption := Msg.instruments_drill_complete if won else Msg.instruments_ship_lost
	var exercise := _drill_label() if lab.sector else Msg.drill_book_pulse_target
	draw_rect(Rect2(Vector2.ZERO,size),Color("020713b8"))
	projection.halo(p,1032.,591.,Color("051428f4"))
	projection.write(p-Vector2(331,209),exercise,27,662.,tone,projection.MID)
	projection.title(p-Vector2(478,98),caption,72,956.,WHITE,projection.MID)
	var line := p-Vector2(0,54)
	for side: int in [-1,1]:
		projection.beam(line,line+Vector2(side*503.,0),1.7,tone,Color(tone,0.))
	projection.spark(line,tone,1.15)
	projection.num(p+Vector2(-117,32),"%.1f s"%(lab.tick/60.),42,234.,WHITE,projection.MID)
	var hits := L.msg("practice_readout_hits_hits_taken")%[lab.hits,d.taken]
	var turns := L.msg("instruments_grazes_drifts")%[d.style.grazes,lab.ship.drift_count]
	projection.write(p+Vector2(-541,27),hits,23,404.,projection.PALE,projection.RIGHT)
	projection.write(p+Vector2(137,27),turns,23,404.,projection.PALE)

func _debrief(d: Duel) -> void:
	if lab.training:
		_drill_result(d)
		return
	if lab.campaign:
		_terminus(d.armor>0)
		return
	var status := L.msg("practice_readout_hits_hits_taken")%[lab.hits,d.taken]
	var b: DuelSector.Boss = lab.sector.boss if lab.sector else null
	var won := d.armor>0
	var cx := size.x/2
	var cy := size.y/2
	var x := cx-487
	var tint := Sortie.TEAL if won else Sortie.RED
	var title := Msg.instruments_target_down
	if lab.sector: title = Msg.pilot_flow_boss_defeated if b else Msg.pilot_flow_wave_clear
	if not won: title = Msg.instruments_ship_lost
	var mission := Msg.instruments_duel
	if lab.sector: mission = L.fmt(Msg.instruments_wave,[lab.stage_id,CampaignText.title(lab.sector.voyage)])
	if b: mission += L.fmt(Msg.instruments_phase,[b.phase,b.title()])
	var summary := L.msg("instruments_wave_s")%(lab.tick/60.0)
	if b: summary = L.msg("instruments_boss_s")%(b.time/60.0)
	Sortie.report(self,tint,-268,not won,258)
	_text(Vector2(x,cy-153),mission,24,b.color.lerp(WHITE,0.28) if b else SOFT,655)
	_text(Vector2(x,cy-72),title,54,tint,422)
	_text(Vector2(x+431,cy-72),summary,31,WHITE,543,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(x,cy-47),Vector2(x+974,cy-47),Color(SOFT,0.28),1.5)
	draw_line(Vector2(x,cy-47),Vector2(x+128,cy-47),tint,2.5,true)
	_text(Vector2(x,cy+1),status,22,WHITE)
	var detail := L.msg("instruments_grazes_drifts")%[d.style.grazes,lab.ship.drift_count]
	if b: detail = L.msg("instruments_interrupts")%b.breaks+detail
	_text(Vector2(x+360,cy+1),detail,22,SOFT,614,HORIZONTAL_ALIGNMENT_RIGHT)
	var message := ""
	if not won:
		if b and not b.call.is_empty(): message = L.t(b.call)+"    /    "+Hints.boss_hint(b)
		elif lab.sector: message = Hints.describe(lab.sector)
		else: message = Msg.instruments_dash_through_a_sharp_turn_to
	else: message = L.msg("instruments_armor_shields")%[ceilf(d.armor),ceilf(d.shield)]
	if message.is_empty(): return
	var pt := 23
	message = L.t(message)
	while pt>18 and font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>940: pt -= 1
	Chart.chevron(self,Vector2(x+8,cy+47),7,tint,2)
	_text(Vector2(x+24,cy+55),message,pt,Chart.GOLD if not won else Sortie.TEAL,946)

# Timers stay near their resources. Tactical advice is available on pause.
func _status(d: Duel,x: float) -> void:
	var wait := 0.0
	var label := ""
	var tint := AQUA
	var receipts := -1
	if lab.fx:
		var skill: FlightTriggers = lab.fx.flight
		if skill.owed>0:
			wait = maxf(0,(skill.due-lab.tick)/60.0)
			label = L.msg("instruments_debt")%L.compact(skill.owed)
			receipts = skill.receipts
			tint = VIOLET if wait>0.8 else ROSE
		elif lab.fx.heat.anneal_end>lab.tick:
			wait = (lab.fx.heat.anneal_end-lab.tick)/60.0
			label = Msg.instruments_vent
		elif lab.fx.heat.beam_end>lab.tick:
			wait = (lab.fx.heat.beam_end-lab.tick)/60.0
			label = Msg.instruments_pierce
	if lab.training and not label and lab.ship.full_heat():
		tint = ROSE
		label = L.fmt(Msg.instruments_s,[Msg.pilot_flow_shields if d.shield>0 else Msg.training_desk_armor,Duel.Pacts.HEAT_DRAIN])
	if label.is_empty(): return
	var fade := visibility_for(Rect2(x-6,64,244,37),true)
	if wait>0: label = L.t(label)+"   %.1f s"%(ceilf(wait*10)/10.0)
	_engraved(Vector2(x,93),label,19,Color(tint,fade),162 if receipts>=0 else 233)
	if receipts>=0:
		for j in 3:
			var p := Vector2(x+174+18*j,86)
			draw_line(p-Vector2(2,-5),p+Vector2(2,-5),Color(tint,fade if j<receipts else 0.35*fade),6,true)

# Read the same counters as the grants. Other shield spending, shots while
# the valve cools, and free shots never advance a second display-only meter.
static func fold_feedback(d: Duel,fx: ModuleFX) -> PackedStringArray:
	var lines := PackedStringArray()
	if not d.pacts.active(Duel.Pacts.FOLD): return lines
	if d.pulse<=0:
		if d.free_fold_round(): lines.append(L.msg("fold_free"))
		elif d.shield<=0 and d.first_empty_round>=0 and d.style.now-d.first_empty_round<240:
			lines.append(L.msg("fold_empty"))
	if not fx: return lines
	var r := fx.r
	if r.effect_enabled(67) and not r.p.lock_layers:
		var step: int = r.DATA[67].every
		var used := int(r.uses.get(67,0))
		var paid := step*used+float(r.progress.get("67:",0.0))
		var hint := L.msg("fold_limit")
		if r.triggers_left(67)>0 and r.p.layers[Duel.Pacts.FOLD]<Duel.Pacts.LAYER_CAP:
			hint = L.msg("fold_paid")%[L.compact(paid),step*(used+1)]
			if d.pulse<=0 and (d.free_fold_round() or d.shield<=0): hint += L.msg("fold_refill")
		lines.append(L.module_text(67,"name")+"    "+hint)
	if r.effect_enabled(169):
		var wait := int(fx.cooldown.get(169,0))-fx.now
		var hint := L.msg("valve_cooling")%(ceilf(wait/6.0)/10.0) if wait>0 else (
			L.msg("fold_paid")%[L.compact(maxf(0.,fx.terminal.shield_cash)),int(ModuleFX.Terminals.VALVE_COST)])
		lines.append(L.module_text(169,"name")+"    "+hint)
	return lines

func _fold(d: Duel) -> void:
	if not d.pacts.active(Duel.Pacts.FOLD): return
	var rows := fold_feedback(d,lab.fx)
	if rows.is_empty(): return
	var alpha := visibility_for(Rect2(24,108,554,rows.size()*25.),true)
	for i in rows.size():
		_engraved(Vector2(30.,127.+25.*i),rows[i],19,Color(AQUA if i==0 else SOFT,alpha),539.)

# Both meters stay put when a hit changes the number of digits.
func _gauge(x: float,shield: bool,value: float,capacity: float,tint: Color) -> void:
	var ink := Color(tint,visibility_for(Rect2(x-5,11,255,52),true))
	rail.reserve(x,shield,value/maxf(1.0,capacity),ink)
	rail.flush()
	_engraved(Vector2(x+32,44),Msg.pilot_flow_shields if shield else Msg.training_desk_armor,21,Color(tint,ink.a*0.87),54)
	_engraved(Vector2(x+93,46),str(ceili(value)),28,ink,46,HORIZONTAL_ALIGNMENT_RIGHT)

func _duel(d: Duel) -> void:
	var cx := size.x*0.5
	rail.hull_plate(visibility_for(Rect2(0,0,584,64),true))
	_gauge(26,false,d.armor,d.pacts.armor,ROSE if d.armor<35 else WHITE)
	var shield_x := 296.0
	_gauge(shield_x,true,d.shield,d.pacts.shield,ROSE if d.shield<=0 else AQUA)
	var status_x := 30.0
	if lab.campaign and lab.campaign.uses_defense() and not lab.campaign.cooperative:
		var alpha := visibility_for(Rect2(24,64,235,40),true)
		Dial.draw(self,Vector2(30,93),lab.campaign.clock_left(lab.tick),lab.campaign.final_reserve,alpha,lab.campaign.defense,true)
		status_x = shield_x
	if not d.finished:
		_status(d,status_x)
		if not lab.training or lab.sector: _fold(d)
	if lab.training and not lab.sector:
		var upper := visibility_for(Rect2(cx-334,0,668,110))
		var side := visibility_for(Rect2(28,126,333,337))
		practice.live(self,d.meter,lab.hits,cx,upper,side)
	elif lab.sector and lab.sector.boss:
		_boss(d)
	elif lab.sector:
		var title := _drill_label() if lab.training else L.fmt("%02d    %s",[lab.stage_id,CampaignText.title(lab.sector.voyage)])
		var n: int = lab.sector.voyage.expedition_offset
		if lab.campaign and lab.campaign.survival: title = L.msg("instruments_expedition")%(lab.stage_id+n)
		var batches: int = lab.sector.waves.size()
		var alpha := visibility_for(Rect2(cx-253,0,506,74),true)
		rail.wave(cx,lab.sector.objective_ratio(),batches,lab.sector.wave,alpha)
		rail.flush()
		var seat := 81.0 if lab.pilot else 0.0
		var col := cx-209
		if lab.pilot:
			_engraved(Vector2(col,40),Msg.instruments_auto,21,Color(AQUA,alpha),60)
			draw_line(Vector2(col+67,19),Vector2(col+60,43),Color(SOFT,0.65*alpha),2,true)
		_engraved(Vector2(col+seat,41),title,25,Color(WHITE,alpha),411-batches*26-seat)
	else:
		_center(57,L.msg("instruments_duel_pulse_ship")%d.health,24,WHITE)
		_meter(Vector2(cx-204,78),408,d.health/float(Duel.HEALTH),ROSE,20)
	var target: Vector2 = lab.camera.relative(d.old_sentry.lerp(d.sentry,lab.fraction))
	var edge := size/2-Vector2(85,175)
	var factor := maxf(absf(target.x)/edge.x,absf(target.y)/edge.y)
	# The arrival arrows already show the real lanes. The last combat
	# target may be gone while its replacement is still inbound.
	if factor>1 and not (lab.sector and (lab.sector.relay or lab.sector.relief)):
		var pos := size/2+target/factor
		var v := target.normalized()*15
		draw_polyline(PackedVector2Array([pos-v+v.orthogonal()*0.6,pos,pos-v-v.orthogonal()*0.6]),ROSE,3,true)
	var clock_y := size.y-44.0
	var power_alpha := visibility_for(Rect2(cx-252,clock_y-53,504,97),true)
	if d.enabled:
		var active := d.pulse>0
		var label := L.msg("pilot_flow_energy")%d.charge
		var available: bool = lab.ship.can_overdrive()
		if d.charge==100:
			if available: label = Msg.pilot_flow_overdrive_ready if lab.pilot else Msg.instruments_overdrive_overdrive
			elif lab.ship.locked: label = Msg.effect_text_cool
		if active: label = L.msg("pilot_flow_overdrive_s")%(d.pulse/60.0)
		if d.pacts.advanced(Duel.Pacts.TIME):
			if active:
				if d.sustaining_time: label = L.msg("instruments_extended_s")%((Duel.Pacts.TIME_LIMIT-d.borrowed_ticks)/60.0)
				if not lab.pilot: label += L.t("    {overdrive}")
			elif not lab.pilot and d.charge>=Duel.Pacts.TIME_MIN and available: label = L.msg("instruments_overdrive")%d.charge
		if active and lab.fx and lab.fx.flight.deferred>0:
			var debt := L.msg("instruments_damage_due")%L.compact(lab.fx.flight.balance_due())
			var zone := Rect2(cx-232,clock_y-82,464,34)
			_engraved(Vector2(zone.position.x,clock_y-54),debt,21,Color(ROSE,visibility_for(zone,true)),zone.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		var remaining := d.pulse/float(d.pulse_duration) if active else d.charge/100.0
		if d.sustaining_time: remaining = 1.0-d.borrowed_ticks/float(Duel.Pacts.TIME_LIMIT)
		var ready: bool = available and d.charge==100 and not active
		rail.capacitor(Vector2(cx,clock_y),remaining,active,ready,d.sustaining_time,power_alpha)
		rail.flush()
		var span := 330.0
		var tone := ROSE if d.sustaining_time else (VIOLET if active or ready else WHITE)
		_engraved(Vector2(cx-span/2,clock_y-13),label,25,Color(tone,power_alpha),span,HORIZONTAL_ALIGNMENT_CENTER)
		if lab.fx: preload("res://src/render/PulseArt.gd").meter(self,lab.fx,Vector2(cx-156,clock_y),power_alpha)
		if lab.fx and lab.fx.r.has(103) and (lab.sector.battle<=300 or lab.fx.flight.unsettled>0):
			var origin := Vector2(cx-155,clock_y+14)
			var unit: float = lab.fx.flight.level(103,7,10)
			for i in 4:
				var to := origin+Vector2(13*i,0)
				var ink := Color(SOFT if i>=lab.fx.flight.opening_hits else VIOLET,power_alpha)
				var fill := clampf(lab.fx.flight.credited/unit-i,0,1)
				draw_rect(Rect2(to,Vector2(9,8)),ink,false,1.5)
				if fill>0: draw_rect(Rect2(to,Vector2(9,fill*8)),Color(WHITE,power_alpha))
			if lab.sector.battle<300:
				draw_line(origin+Vector2(0,13),origin+Vector2(48*(1.0-lab.sector.battle/300.0),13),Color(VIOLET,power_alpha),1.6,true)
	else: _center(clock_y-9,Msg.instruments_overdrive_off,22,Color(SOFT,power_alpha))
