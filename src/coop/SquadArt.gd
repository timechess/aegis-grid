extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const Chart := preload("res://src/ui/StarChart.gd")
const Dial := preload("res://src/ui/DefenseDial.gd")
const L := preload("res://src/ui/FlightText.gd")
const Room := preload("Room.gd")
const Rules := Room.Rules
const Lettering := preload("res://src/ui/bridge/Type.gd")
const MINT := Chart.MINT
const WHITE := Chart.WHITE
const GOLD := Chart.GOLD
const DIM := Chart.DIM
const LINE := Chart.LINE
const ROSE := Color("ff968a")
const BLUE := Color("76d5fc")
const PANEL := Color("101b22")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const COLORS := [MINT,Color("88baff"),GOLD,Color("ff9c77")]
const STALE_FEED_MS := 850
var c: Variant
var draft := preload("FormationDraft.gd").new()
var deck := preload("CrewDeck.gd").new()
var s := {}
var me := 0
var t := 0.0
var sticker_seats: Array[int] = []
var uses_sky := false
var rail := preload("../ui/FlightRail.gd").new()

func _text(x: float, y: float, message: String, pt := 24, color := WHITE, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := Lettering.display() if pt>=30 else Lettering.body()
	var actual := L.fitted(font,message,width,pt)
	c.draw_string(font,Vector2(x,y),message,align,width,actual,color)

func _mid(y: float, message: String, pt := 24, color := WHITE, w := 1350.0) -> void:
	_text(960-w/2,y,message,pt,color,w,CENTER)

func _button(b: Rect2,caption: String,key: String,primary := false,ink := BLUE) -> void:
	c.zones[key] = b
	deck.action(b,caption,key==c.focus,primary,ink)

func _sky() -> void:
	uses_sky = true
	c.project_sky()

func _name(id: int) -> String:
	if s.pilots.has(id): return s.pilots[id].name
	return Lex.line("squad_art_left",Lex.english)

func _time() -> String:
	var sec := ceili((c.relay_left if c.tail_epoch>=0 else c.party.room.remaining())/1000.0)
	if s.stage in ["battle","boss"]:
		sec = mini(sec,(Rules.BOSS_MS if s.stage=="boss" else Rules.BATTLE_MS)/1000)
	return "%02d:%02d"%[sec/60,sec%60]

func _timer_ink() -> Color:
	var ms: int = c.relay_left if c.tail_epoch>=0 else c.party.room.remaining()
	return Dial.timer_ink(ms)

static func portrait(canvas: Control, p: Vector2, id: int, plan: int, radius: float, hue: Color, alpha := 1.0,frame := 0) -> void:
	if not Room.Plans.valid(plan):
		crest(canvas,p,id,radius,hue,alpha)
		return
	var mark := preload("res://src/ui/StrategyMarks.gd")
	var tint := Color.WHITE if hue!=DIM else Color("88939e")
	var grade := clampi(frame,0,mark.EDGES.size()-1)
	var rim := Color(mark.EDGES[grade]) if grade and hue!=DIM else hue
	canvas.draw_circle(p,radius,Color(Color("041224"),alpha*.93),true,-1,true)
	canvas.draw_arc(p,radius,-1.34,4.48,52,Color(hue,.68*alpha),1.85,true)
	canvas.draw_arc(p,radius+1.8,.53,2.60,28,Color(rim,alpha),2.55,true)
	if grade:
		canvas.draw_arc(p,radius+4.,-2.49,-.66,29,Color(rim,.66*alpha),1.48,true)
		for i in grade:
			var pivot := p+Vector2.UP.rotated((i-(grade-1)*.5)*.29)*(radius+4.)
			canvas.draw_circle(pivot,2.56,Color(rim,alpha),true,-1,true)
	var side := Vector2.ONE*radius*1.42
	canvas.draw_texture_rect(mark.seal(plan),Rect2(p-side*.5,side),false,Color(tint,alpha))

func _portrait(id: int,p: Vector2,radius: float,hue: Color,alpha := 1.0) -> void:
	var plan: int = s.pilots.get(id,{}).get("strategy",s.core.get("plans",{}).get(id,0))
	var frame: int = s.pilots.get(id,{}).get("frame",s.core.get("frames",{}).get(id,0))
	portrait(c,p,id,plan,radius,hue,alpha,frame)

static func crest(canvas: CanvasItem, p: Vector2, index: int, radius: float, hue: Color, alpha := 1.0) -> void:
	# Seat-specific flight badges, with the same cut metal and glass as the dock.
	var a := p+Vector2.UP*radius*0.63
	var b := p+Vector2(-0.54,0.40)*radius
	var d := p+Vector2(0.54,0.40)*radius
	var mid := p+Vector2.DOWN*radius*0.165
	canvas.draw_circle(p,radius,Color(Color("091219"),alpha))
	canvas.draw_arc(p,radius-1,-1.32,4.45,54,Color(hue,0.88*alpha),2.1,true)
	canvas.draw_arc(p,radius-6,0.24,2.90,40,Color(hue,0.41*alpha),1.3,true)
	canvas.draw_colored_polygon(PackedVector2Array([a,b,mid]),Color(hue,alpha))
	canvas.draw_colored_polygon(PackedVector2Array([a,mid,d]),Color(hue.darkened(0.48),alpha))
	for j in index:
		Chart.flare(canvas,p+Vector2((j-(index-1)*0.5)*radius*0.29,-radius*0.95),radius*0.13,Color(WHITE,alpha))

func prepare_bounty(cards: Array) -> void:
	draft.prepare(c,cards)

func _draft() -> void:
	_sky()
	draft.draw(c)

# During the handoff each marker represents an actual incoming ship.
func _relay_intro() -> void:
	_sky()
	var left: int = c.party.room.remaining()
	var u := clampf(1.-left/float(Room.INTRO_MS),0.,1.)
	var k := 1. if c.lab.steady else smoothstep(.0,.26,u)
	var ink: Color = COLORS[s.pilot-1]
	var center := Vector2(960.,518.)
	deck.heading(s.wave,Msg.squad_art_joint_defense,ink,890.)
	deck.sweep(center,205.+(1.-k)*19.,ink,1.-u)
	deck.halo(center,1000.,1060.,Color(BLUE,.11))
	var p := center-Vector2(0.,47.)
	_portrait(s.pilot,p,87.,ink,.31+.69*k)
	_mid(center.y+111.,_name(s.pilot),44,WHITE,347.)
	if s.pilot==me: deck.title(Vector2(694.,851.),Msg.squad_art_taking_control,32,532.,ink,CENTER)
	elif me in s.queue: _mid(854.,L.msg("squad_art_standby_queue")%(s.queue.find(me)+1),26,ink,578.)
	var first := mini(Rules.LIMIT,s.field.size())
	for side: int in [-1,1]:
		var x := center.x+side*546.
		var count: int = first if side<0 else s.field.size()-first
		var label := Msg.squad_art_first_approach if side<0 else Msg.squad_art_in_reserve
		deck.write(Vector2(x-189.,454.),label,26,378.,deck.DIM,CENTER)
		deck.num(Vector2(x-146.,551.),"%02d"%count,82,292.,WHITE if count else DIM,CENTER)
		var near := center+Vector2(219.*side,0.)
		var far := near+Vector2(208.*side,0.)
		deck.beam(near,far,1.65,ink,Color(ink,.0))
		if not c.lab.steady and count:
			deck.spark(far.lerp(near,fposmod(2.*u,1.)),ink,1.25)
		var gap := minf(30.,310./maxi(count,1))
		for i in count:
			var j := float(i)/count
			var expose := 1. if c.lab.steady else smoothstep(.0,.27,u-.23*j)
			var at := Vector2(x+(i-(count-1)*.5)*gap+side*24.*(1.-expose),616.)
			var radius := minf(9.,gap*.36)
			deck.trace(at,[Vector2(0,-radius),Vector2(-side*radius,0),Vector2(0,radius)],Color(ink,expose),2.6)

# A room deadline advances this passage. No settlement or receipt is
# placed in front of the pilot, including during a boss return.
func _passage() -> void:
	if c.flow.dock.approaching_room and c.flow.dock.arrival.visible: return
	if not c.flow.dock.approaching_room:
		_sky()
	var result: String = s.report.result
	var hue := ROSE if result in ["breach","boss_lost"] else MINT
	var loss: int = s.report.loss.get(me,0)
	var note := Lex.line("squad_art_module_draft_next" if result=="boss_won" else "pilot_flow_returning_to_port",Lex.english)
	if loss: _text(103,955,Lex.line("squad_art_defense",Lex.english)%loss,26,hue,692)
	_text(103,1009,note,27,WHITE,813)
	deck.num(Vector2(1560.,1009.),_time(),39,245.,hue,RIGHT)

func _ranking() -> void:
	_sky()
	var won: bool = s.report.result=="boss_won"
	var hue := GOLD if won else ROSE
	var title_ := Msg.pilot_flow_voyage_complete if won else Msg.squad_art_voyage_failed
	deck.heading(s.wave,title_,hue,1160.)
	var elapsed: float = c.clock-c.since-(Room.BREAK_MS*.001 if won else 0.)
	var reveal := 1. if c.lab.steady else smoothstep(.0,.6,elapsed)
	var rows: Array = c.party.room.ranking()
	var p := Vector2(499.,488.)
	var r := 268.+(1.-reveal)*27.
	deck.halo(p,1035.,995.,Color(BLUE,.16))
	deck.arc(p,r,.0,TAU,Color(DIM,.21),4.)
	for i in 2:
		var angle := PI*i+t*.051
		deck.arc(p,r+12.,angle+.08,angle+2.93,Color(BLUE,.27))
		deck.arc(p,r-13.,angle+1.45,angle+1.86,Color(BLUE,.42),2.12)
	var cursor := -PI*.5
	var stride := minf(161.,544./maxi(1,rows.size()))
	var top := 531.-rows.size()*.5*stride
	deck.write(Vector2(914.,top-34.),Msg.squad_art_share_of_boss_hp,26,479.,deck.PALE)
	deck.num(Vector2(1386.,top-32.),"%d / %d"%[s.core.cap-s.core.hp,s.core.cap],27,371.,deck.DIM,RIGHT)
	for j in rows.size():
		var row: Dictionary = rows[j]
		var ink: Color = COLORS[row.seat-1]
		var share: float = row.amount/float(s.core.cap)
		var portion := TAU*share
		var next := cursor+portion*reveal
		if portion>.002:
			deck.arc(p,r,cursor+.005,next-.005,ink,6.)
			if next>cursor+.035: deck.spark(p+Vector2.from_angle(next)*r,ink,1.16)
		cursor += portion
		_rank_row(row,top+(j+.5)*stride,stride,1. if c.lab.steady else smoothstep(.05,.52,elapsed-j*.048))
	var boss: String = s.core.key
	c.boss_contact.project(boss,c.offset+p,292.+43.*reveal,t,.15+reveal*.85)
	deck.module_title(Vector2(135.,843.),Rules.Stats.caption(boss),42,728.,WHITE,CENTER)
	if not won:
		var reason := Msg.squad_art_defense_depleted if s.wave<15 else (Msg.squad_art_overtime_expired if s.report.get("strength",0)<=0 else Msg.squad_art_all_ships_lost)
		_text(150.,896.,L.t(reason).strip_edges().trim_prefix("·").strip_edges(),24,ROSE,698.,CENTER)
	_button(Rect2(1166.,893.,398.,87.),L.msg("relay_console_leave_room"),"exit",true,BLUE)

func _rank_row(row: Dictionary,y: float,stride: float,progress: float) -> void:
	var id: int = row.seat
	var active: bool = s.pilots.has(id)
	var ink: Color = COLORS[id-1]
	var first: bool = row.rank==1 and row.amount>0
	var share: float = row.amount/float(s.core.cap)
	var x := 918.
	var a := Vector2(x+211.,y+31.)
	var z := a+Vector2(627.,.0)
	deck.beam(a,z,2.4,Color(ink,.29),Color(ink,.13))
	if share>0.:
		var end := a.lerp(z,share*progress)
		deck.beam(a,end,3.2,Color(ink,.46),ink)
		deck.spark(end,ink)
	if id==me:
		deck.beam(Vector2(x-17.,y),Vector2(x+676.,y),stride*.8,Color(ink,.112),Color(ink,.0))
	deck.num(Vector2(x,y+13.),"%02d"%row.rank,38,64.,GOLD if first else deck.DIM,CENTER)
	var pos := Vector2(x+131.,y-6.)
	if active: _badge(id,pos,38.)
	else: _portrait(id,pos,38.,ink,.65)
	_text(a.x,y+0.,row.name,31,WHITE if active else DIM,327.)
	var loss: int = s.report.loss.get(id,0)
	if not active: _text(a.x+338.,y,L.msg("squad_art_left_2"),21,DIM,102.,CENTER)
	elif loss:
		Dial.beacon(c,Vector2(a.x+357.,y-7.),ROSE)
		deck.num(Vector2(a.x+377.,y),"-"+str(loss),24,76.,ROSE)
	deck.num(Vector2(z.x-186.,y+3.),"%.1f%%"%(row.share/10.),42,186.,ink,RIGHT)

func _briefing() -> void:
	_sky()
	var hue := GOLD if s.win else ROSE
	var result := Msg.pilot_flow_boss_defeated if s.win else Msg.squad_art_fleet_stopped
	if s.report.result=="breach" and s.pilot: result = Msg.squad_art_joint_defense_failed
	deck.heading(s.wave,Msg.pilot_flow_voyage_complete if s.win else Msg.squad_art_voyage_ended,hue,1100.)
	deck.title(Vector2(341.,321.),result,56,1238.,hue,CENTER)
	_roster(519.)
	_button(Rect2(715.,914.,490.,84.),L.msg("relay_console_leave_room"),"exit",true)

# Pick one source for the whole HUD. Sampling per pilot can mix a live
# frame with the room snapshot when the feed expires mid-draw.
func _relay_tally(now: int) -> PackedByteArray:
	if s.stage!="relay" and c.tail_epoch<0: return PackedByteArray()
	if c.party.watching>0 and c.live.span and c.live.span.a.tally.size()==Rules.CAPACITY and now-c.live.received<=STALE_FEED_MS:
		return c.live.span.a.tally
	if s.stage=="relay" and s.pilot==me and c.lab.sector and c.lab.sector.relay:
		return c.front.tally(c.lab.sector,s)
	var counts := PackedByteArray()
	counts.resize(Rules.CAPACITY)
	for ship: Dictionary in s.ships.values(): counts[ship.owner-1] += 1
	return counts

func _status(id: int,counts := PackedByteArray()) -> String:
	var p: Dictionary = s.pilots[id]
	if p.life==0: return Lex.line("squad_art_out",Lex.english)
	if p.has("revive_at"): return L.msg("squad_art_revive_in")%ceili(c.party.room.revive_left(id)/1000.0)
	if s.stage=="dock": return Lex.line("relay_console_ready",Lex.english) if p.ready else Lex.line("squad_art_at_port",Lex.english)
	if not counts.is_empty():
		if id==s.pilot: return Lex.line("squad_art_defending",Lex.english)
		if p.status=="down": return Lex.line("squad_art_left_3",Lex.english)%counts[id-1]
	match p.status:
		"fly": return Lex.line("squad_art_in_battle",Lex.english)
		"core": return Lex.line("squad_art_boss",Lex.english)
		"down","spent": return Lex.line("squad_art_down",Lex.english)
		"clear": return Lex.line("squad_art_clear",Lex.english)
	return Lex.line("squad_art_waiting",Lex.english)

func _badge(id: int, pos: Vector2, radius: float, alpha := 1.0) -> void:
	var pilot: Dictionary = s.pilots[id]
	var report: bool = s.stage in ["report","end"] and s.report.get("loss",{}).has(id) and not c.defeating
	var age: float = c.clock-c.since if report else c.clock-c.fallen_at.get(id,-100.0)
	if report and s.report.result=="boss_won": age -= Room.BREAK_MS*0.001
	var loss: int = s.report.loss[id] if report else 0
	var elapsed := 2.0 if c.lab.steady else maxf(0,age)
	var out: bool = pilot.life==0
	var fallen: bool = pilot.get("fallen",false)
	var burst := (loss>0 if out else fallen) and elapsed<0.8
	var hue: Color = DIM if out or fallen else COLORS[id-1]
	var can_embed := not out and not fallen
	if can_embed: sticker_seats.append(id)
	if not can_embed or not c.flow.comms.sticker(c,id,pos,radius*2.55,alpha):
		_portrait(id,pos,radius,hue,alpha)
	if burst:
		var u := elapsed/0.8
		var fade := (1-u)*alpha
		c.draw_circle(pos,radius,Color(ROSE,fade*0.65))
		c.draw_arc(pos,radius*(1+u*(1.2 if out else 0.65)),0,TAU,36,Color(ROSE,fade),3,true)
		for j in (14 if out else 8):
			var ray := Vector2.from_angle(j*2.4)
			var tip := pos+ray*radius*(0.5+sqrt(u)*(1.9 if out else 1.15)*(1+0.15*(j%3)))
			var base := tip-ray*radius*0.45
			c.draw_colored_polygon(PackedVector2Array([tip,base,base+ray.orthogonal()*radius*0.2]),Color(ROSE,fade))
	if fallen or out:
		for sign_: int in ([-1,1] if out else [-1]):
			var v := Vector2(0.6,sign_*0.6)*radius
			c.draw_line(pos-v,pos+v,Color(ROSE,alpha),4,true)
	var pulse := 1.0-smoothstep(0.55,1.3,elapsed) if loss and not c.lab.steady else 0.0
	var value := int(pilot.life)+roundi(loss*(1.0-smoothstep(0.12,0.68,elapsed)))
	var color := Color(WHITE.lerp(Color("ff5357"),1.0 if out or (loss and c.lab.steady) else pulse),alpha)
	var chip := pos+Vector2(0.,radius+3.)
	var size_ := 21 if radius<30. else (24 if radius<50. else 32)
	deck.halo(chip,89.,54.,Color(deck.DEEP,.98*alpha))
	deck.num(chip+Vector2(-37.,size_*.37),str(value),size_+roundi(3.*pulse),74.,color,CENTER)
	if loss and not c.lab.steady and elapsed<1.75 and s.report.result not in ["boss_lost","boss_won"]:
		var fade := 1.0-smoothstep(1.15,1.75,elapsed)
		var lift := 21*smoothstep(0,1.4,elapsed)
		_text(pos.x+radius+3,pos.y+8-lift,"−%d"%loss,21 if radius<30 else 29,Color(ROSE,fade),30 if radius<30 else 65)

func _roster(y: float) -> void:
	var counts := _relay_tally(Time.get_ticks_msec())
	var n: int = s.order.size()
	var pitch := minf(420.,1457./maxi(n,1))
	var prev := Vector2.ZERO
	for i in n:
		var id: int = s.order[i]
		var p: Dictionary = s.pilots[id]
		var hue: Color = COLORS[id-1] if p.life>0 else DIM
		var offset := i-(n-1)*.5
		var at := Vector2(960.+offset*pitch,y+34.*offset*offset)
		if i:
			var dir := prev.direction_to(at)
			deck.beam(prev+dir*96.,at-dir*96.,1.82,Color(COLORS[s.order[i-1]-1],.32),Color(hue,.39))
			if not c.lab.steady: deck.spark(prev.lerp(at,.29+.42*fposmod(t*.5,1.)),hue,.75)
		prev = at
		var r := 74. if me==id else 61.
		if me==id: deck.focus_mark(at,91.,hue)
		deck.halo(at,411.,415.,Color(hue,.12))
		_badge(id,at,r)
		_text(at.x-157.,at.y+151.,_name(id),32,WHITE,314.,CENTER)
		var status := _status(id,counts)
		if s.stage=="end" and p.life>0:
			var loss: int = s.report.loss.get(id,0)
			status = L.msg("squad_art_defense")%loss if loss else L.msg("squad_art_defense_intact_2")
		_text(at.x-150.,at.y+199.,status,24,hue,300.,CENTER)

func _wait() -> void:
	_sky()
	var out: bool = s.pilots[me].life==0
	var lost: bool = s.pilots[me].status=="down"
	var title_ := Msg.squad_art_lane_breached if lost else Msg.coop_session_lane_clear
	if out: title_ = Msg.squad_art_spectating
	deck.heading(s.wave,title_,ROSE if lost else MINT,1024.)
	var detail := L.msg("squad_art_waiting_for_the_crew")
	if out and s.stage=="dock": detail = L.msg("squad_art_crew_at_port")
	elif lost and s.pilots[me].has("revive_at"): detail = _status(me)
	elif not out and s.stage=="battle":
		if lost: detail = L.msg("squad_art_my_lane_left")%c.party.room.count(me)
		elif me in s.queue: detail = L.msg("squad_art_standby_queue")%(s.queue.find(me)+1)
	if s.stage=="boss" and s.wave==15:
		Dial.draw(c,Vector2(1607.,84.),c.party.room.remaining(),c.party.room.reserve())
	else: deck.num(Vector2(1534.,95.),_time(),47,274.,_timer_ink(),RIGHT)
	deck.title(Vector2(321.,296.),detail,47,1278.,WHITE,CENTER)
	_roster(489.)
	if out: _button(Rect2(758.,903.,404.,80.),L.msg("relay_console_leave_room"),"confirm")

func _bar(finished := false) -> void:
	var now := Time.get_ticks_msec()
	var boss: bool = s.stage=="boss" or finished
	var watching: bool = c.party.watching>0
	if finished and c.distant.visible:
		_sky()
		Chart.glow(c,Vector2(960,540),Vector2(718,504),Color(GOLD,0.15))
		_mid(969,L.t(Rules.Stats.caption(s.core.key)),32,GOLD)
	if watching and not c.live.visible:
		_sky()
		_mid(513,Lex.line("squad_art_connecting_to_live_view",Lex.english),38,DIM)
	if watching:
		var stalled: bool = c.live.visible and now-c.live.received>STALE_FEED_MS
		var tag := L.msg("squad_art_restoring_feed" if stalled else "squad_art_live")
		var tint := GOLD if stalled else MINT
		deck.beam(Vector2(0.,64.),Vector2(571.,64.),117.,Color(deck.DEEP,.89),Color(deck.DEEP,0.))
		_text(53.,55.,tag%_name(c.party.watching),26,tint,474.)
		if c.live.visible:
			rail.c = c
			rail.insignia(Vector2(66.,93.),false,WHITE)
			rail.insignia(Vector2(191.,93.),true,MINT)
			rail.flush()
			deck.num(Vector2(91.,102.),str(c.live.armor),26,91.,WHITE)
			deck.num(Vector2(215.,102.),str(c.live.shield),26,91.,MINT)
		if s.pilots[me].has("revive_at"): _text(317.,101.,_status(me),22,GOLD,214.,RIGHT)
	if finished and c.clock-c.since>=1.25: return
	if boss and (finished or watching or not c.lab.sector or not c.lab.sector.boss):
		var fraction: float = c.party.published_hp()/float(s.core.cap)
		var y := 56.0 if watching or finished else 135.0
		var alpha := 1.0-smoothstep(0.81,1.25,c.clock-c.since) if finished else 1.0
		deck.halo(Vector2(960.,y),991.,135.,Color(deck.DEEP,.9*alpha))
		_text(687.,y+2.,L.t(Rules.Stats.caption(s.core.key)),24,Color(WHITE,alpha),412.)
		deck.num(Vector2(1094.,y+3.),"%d%%"%ceili(fraction*100),26,134.,Color(BLUE,alpha),RIGHT)
		var a := Vector2(689.,y+17.)
		deck.line(a,a+Vector2(540.,0.),Color(LINE,alpha),4.4)
		if fraction>0: deck.line(a,a+Vector2(540.*fraction,0.),Color(BLUE,alpha),4.4)
	if finished: return
	var counts := _relay_tally(now)
	var relay := not counts.is_empty()
	var pool: int = c.party.room.reserve() if boss else 0
	var top := 105 if not watching else 148
	for i: int in s.order.size():
		var id: int = s.order[i]
		var y: int = top+i*73
		var hue: Color = COLORS[id-1] if s.pilots[id].life>0 else DIM
		var box := Rect2(37,y,298,64)
		var alpha := _visibility(box,watching)
		var focus := false
		if watching and c.party.room.playing(id):
			var key := "switch %d"%id
			c.zones[key] = box
			focus = c.focus==key
		var locked: bool = watching and c.party.watching==id
		var at := Vector2(box.position.x,y+32.)
		deck.beam(at,at+Vector2(316.,.0),65.,Color(deck.DEEP,.89*alpha),Color(deck.DEEP,0.))
		if focus or locked:
			deck.channel(box,Color(hue,alpha),locked,focus)
			deck.nav_mark(at-Vector2(10.,.0),"step",Color(WHITE,alpha),19.,focus)
		_badge(id,Vector2(73.,y+23.),22.,alpha)
		_text(119.,y+27.,_name(id),22,Color(hue,alpha),216.)
		_text(119.,y+52.,_status(id,counts),18,Color(deck.PALE,alpha*.86),153.)
		if not boss and s.pilots[id].earned:
			deck.num(Vector2(270.,y+53.),"+%d"%s.pilots[id].earned,22,46.,Color(GOLD,alpha),RIGHT)
	var box_time := Rect2(1601,82,276,61)
	var fade := _visibility(box_time,watching)
	deck.beam(Vector2(1920.,112.),Vector2(1568.,112.),64.,Color(deck.DEEP,.87*fade),Color(deck.DEEP,0.))
	if pool:
		Dial.draw(c,Vector2(1626,121),c.party.room.remaining(),pool,fade)
	else:
		if relay:
			_text(1600.,123.,L.msg("squad_art_defense_2"),22,Color(deck.PALE,fade),126.,RIGHT)
		deck.num(Vector2(1741.,126.),_time(),36,117.,Color(_timer_ink(),fade),RIGHT)
	if relay:
		var total := 0
		var leaks := 0
		for id: int in s.order:
			var count := counts[id-1]
			total += count
			if watching and id==me and me!=s.pilot: leaks = count
		# A cleared pilot needs only the shared formation readout.
		var panel := Rect2(1495.,150.,382.,95. if leaks else 53.)
		fade = _visibility(panel,watching)
		deck.beam(Vector2(1920.,panel.get_center().y),Vector2(1442.,panel.get_center().y),panel.size.y,Color(deck.DEEP,.93*fade),Color(deck.DEEP,0.))
		var field: Variant = c.live.sector if watching else c.lab.sector
		var engaged := mini(total,field.escorts()) if field else 0
		var inbound := mini(total-engaged,field.relief.flights.size()) if field and field.relief else 0
		var line := Lex.line("squad_art_active_inbound_reserve",Lex.english)
		# A ship clipping the bottom edge should not erase the entire ledger.
		fade = _visibility(Rect2(1516.,162.,336.,29.),watching)
		_text(1516.,186.,line%[engaged,inbound,total-engaged-inbound],22,Color(WHITE,fade),340.,RIGHT)
		if leaks:
			fade = _visibility(Rect2(1516.,204.,340.,37.),watching)
			var risk := mini(s.pilots[me].life,mini(leaks,Rules.LOSS_CAP))
			_text(1516.,229.,L.msg("squad_art_my_lane_left")%leaks,22,Color(GOLD,fade),221.,RIGHT)
			Dial.beacon(c,Vector2(1774.,220.),Color(ROSE,fade))
			deck.num(Vector2(1798.,230.),"-"+str(risk),27,61.,Color(ROSE,fade))
	if watching and c.observer:
		_button(Rect2(1615.,956.,254.,68.),L.msg("relay_console_leave_room"),"confirm",false,DIM)

func _visibility(rect: Rect2, watching: bool) -> float:
	rect.position += c.offset
	if not watching: return c.lab.instruments.visibility_for(rect,true)
	var view: Node2D = c.live
	var fade: float = c.lab.instruments.clearance(view.position+view.hull.position*view.scale,50*view.scale.x,rect)
	for unit: RefCounted in view.sector.units:
		var p: Vector2 = view.position+unit.p*view.scale
		var radius: float = unit.radius*view.scale.x
		fade = minf(fade,c.lab.instruments.clearance(p,radius,rect))
	if view.sector.relief:
		for flight: Rules.Relay.Arrival in view.sector.relief.flights:
			var p: Vector2 = view.position+flight.entering[0].p*view.scale
			fade = minf(fade,c.lab.instruments.clearance(p,100*view.scale.x,rect))
	return fade

func _watch_port() -> void:
	_sky()
	deck.heading(s.wave,Msg.squad_art_spectating,BLUE,222.)
	var x := 405
	for id: int in c.party.room.active():
		var key := "switch %d"%id
		var box := Rect2(x,12,326,78)
		var hot: bool = id==c.party.watching
		c.zones[key] = box
		var ink: Color = COLORS[id-1]
		deck.channel(box,ink,hot,c.focus==key)
		_badge(id,Vector2(x+42.,44.),25.)
		_text(x+88.,54.,_name(id),26,WHITE if hot else deck.PALE,197.)
		if s.pilots[id].ready: Chart.check_mark(c,Vector2(x+305.,48.),MINT)
		x += 342
	deck.num(Vector2(1445.,65.),_time(),35,132.,_timer_ink(),CENTER)
	_button(Rect2(1600,22,222,59),Lex.line("relay_console_leave_room",Lex.english),"confirm",false,DIM)
	if not c.port_view or not c.port_view.r: _mid(552,Lex.line("squad_art_syncing_dock",Lex.english),30,DIM)

func _wing_portraits() -> void:
	var wing: int = c.flow.dock.wing.seat
	var others: Array = s.order.duplicate()
	others.erase(me)
	for i in others.size():
		var id: int = others[i]
		var pilot: Dictionary = s.pilots[id]
		var key := "wing %d"%id
		var at := Vector2(1659.-(others.size()-i-1)*84.,849.)
		var box := Rect2(at-Vector2(40.,40.),Vector2(80.,80.))
		c.zones[key] = box
		var over: bool = c.focus==key
		var selected := wing==id
		var hue: Color = COLORS[id-1] if pilot.life else DIM
		var mark := WHITE if over else hue
		var r := 34. if over or selected else 31.
		if over or selected: Chart.glow(c,at,Vector2(130.,119.),Color(hue,.21))
		_portrait(id,at,r,hue,1. if over or selected else .9)
		if over or selected: c.draw_arc(at,r+4.,1.02,2.17,15,mark,2.2,true)
		var ready: bool = pilot.ready and pilot.life>0
		var dot := at+Vector2(.82,-.57)*r
		c.draw_circle(dot,5.,MINT if ready else (DIM if pilot.life else ROSE),ready,-1. if ready else 1.8,true)
		if over:
			_text(1436.,799.,_name(id),22,mark,282.,CENTER)

func _port() -> void:
	if c.port_locked() or c.party.paused: return
	var gate: Control = c.flow.gate
	if c.flow.dock.wing.seat:
		_wing_portraits()
	elif s.pilots[me].ready:
		var x := 1116.
		var w := 681.
		var start: float = 506.-s.order.size()*49.
		Chart.glow(c,Vector2(1480,521),Vector2(1226,942),Color("061220",.87))
		_text(x,278,L.msg("squad_art_waiting_for_launch"),39,WHITE,423)
		c.draw_line(Vector2(x,308),Vector2(x+w,308),Color(BLUE,.56),1.5,true)
		for i: int in s.order.size():
			var id: int = s.order[i]
			var pilot: Dictionary = s.pilots[id]
			var y := start+i*98.+50.
			var ink := MINT if pilot.ready and pilot.life>0 else DIM
			if id!=me:
				var prompt := "wing %d"%id
				c.zones[prompt] = Rect2(x,y-46.,w,92.)
				if c.focus==prompt:
					Chart.glow(c,Vector2(x+159.,y),Vector2(500.,114.),Color(COLORS[id-1],.19))
					ink = WHITE
			_badge(id,Vector2(x+50.,y),29.)
			_text(x+114.,y+10.,_name(id),28,WHITE if pilot.life>0 else DIM,324.)
			_text(x+459.,y+10.,_status(id),24,ink,164.,RIGHT)
			c.draw_circle(Vector2(x+655.,y),5.,ink,pilot.ready,-1. if pilot.ready else 2.,true)
		var lost: int = c.lab.campaign.expiring_rewards()
		if lost: _text(x,747,L.msg("squad_art_launching_forfeits_rewards")%lost,22,ROSE,w,CENTER)
		var key := Rect2(x+180.,779.,321.,76.)
		c.zones.ready = key
		var color := WHITE if c.focus=="ready" else BLUE
		var p := key.get_center()
		_text(key.position.x,p.y+11.,L.msg("relay_console_unready"),29,color,key.size.x,CENTER)
		c.draw_line(p+Vector2(-120.,31.),p+Vector2(120.,31.),color,1.8,true)
	elif c.can_inspect_wing(): _wing_portraits()
	if gate.mode!=gate.PORT:
		gate.port_clock.display(c,c,c.party.room.remaining())

func _modal() -> void:
	c.zones.clear()
	var title_: String
	var action := ""
	var tone := GOLD
	var progress := 1.
	var reconnect: bool = c.prompt=="reconnect"
	match c.prompt:
		"watch":
			title_ = Msg.squad_art_defense_breached
			action = L.msg("squad_art_spectate")
			tone = ROSE
		"cancel":
			title_ = Msg.squad_art_leave_room
			action = L.msg("squad_art_continue")
		"reconnect":
			title_ = Msg.squad_art_reconnecting
			progress = c.party.rejoin_left/float(c.party.GRACE)
			tone = BLUE
	if not c.awaiting_watch(): c.draw_rect(Rect2(-c.offset,c.size),Color("020b17e6"))
	var p := Vector2(960.,303.)
	deck.halo(Vector2(960.,510.),1917.,1143.,Color(deck.DEEP,.84))
	deck.sweep(p,93.,tone,progress)
	deck.prompt_dial(p,c.prompt,tone,t)
	deck.title(Vector2(329.,512. if c.prompt=="watch" else 492.),title_,57,1262.,WHITE,CENTER)
	if reconnect:
		var seconds := ceili(c.party.rejoin_left*.001)
		deck.num(Vector2(804.,558.),"%02d:%02d"%[seconds/60,seconds%60],38,312.,tone,CENTER)
	elif c.prompt=="cancel":
		_mid(553.,L.msg("squad_art_leaving_is_final_the_clock_is"),24,deck.DIM,832.)
	var leave := L.msg("relay_console_leave_room")
	if action.is_empty():
		_button(Rect2(741.,624.,438.,86.),leave,"exit",false,DIM)
	else:
		_button(Rect2(490.,624.,444.,86.),leave,"exit",false,DIM)
		_button(Rect2(956.,624.,474.,86.),action,c.prompt,true)

func draw() -> void:
	sticker_seats.clear()
	deck.c = c
	uses_sky = false
	draft.c = c
	s = c.state
	me = c.me
	t = 0.0 if c.lab.steady else c.clock
	var bounty := false
	var standings := false
	c.draw_set_transform(c.offset)
	if c.console.present():
		uses_sky = true
		if s.get("stage","")=="lobby": sticker_seats.assign(s.order)
	elif s.stage=="strategy": pass # BanPanel underneath draws the shared selector.
	elif c.awaiting_watch(): _sky()
	elif s.stage=="share":
		_sky()
		c.zones.merge(c.sharing.zones)
	elif c.defeating: _bar(true)
	elif c.clearing and s.stage in ["battle","relay","relay_intro","report"]: pass
	elif s.stage=="end" and s.report.get("result","") in ["boss_won","boss_lost"]:
		standings = true
		_ranking()
	elif s.stage=="end": _briefing()
	elif c.tail_epoch>=0: _bar()
	elif s.stage=="relay_intro": _relay_intro()
	elif s.stage=="report": _passage()
	elif s.stage in ["module","bounty"]:
		_draft()
		bounty = s.stage=="bounty"
	elif s.stage=="dock" and s.pilots[me].life>0: _port()
	elif s.stage=="dock": _watch_port()
	elif (c.party.room.playing(me) and not c.local_done) or c.party.watching>0: _bar()
	else: _wait()
	var modal: bool = c.prompt in ["watch","cancel","reconnect"]
	c.previews.visible = bounty and not modal
	c.boss_contact.visible = standings and not modal
	if modal:
		_modal()
	elif c.toast!="" and c.clock<c.toast_until and s.get("stage","") not in ["report","end"]:
		deck.halo(Vector2(960.,992.),1300.,123.,Color(deck.DEEP,.96))
		_mid(1001,c.toast,24,MINT,736)
