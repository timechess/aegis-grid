extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const Chart := preload("res://src/ui/StarChart.gd")
const Dial := preload("res://src/ui/DefenseDial.gd")
const Table := preload("res://src/ui/StackTable.gd")
const Sortie := preload("res://src/ui/SortieArt.gd")
const Archive := preload("res://src/ui/archive/Bestiary.gd")
const Arrival := preload("res://src/ui/Arrival.gd")
const Module := preload("res://src/ui/ModuleArt.gd")
const Effect := preload("res://src/ui/EffectText.gd")
const Badges := preload("res://src/render/FactionBadges.gd").BADGES
const Files := preload("res://src/enemies/EnemyFiles.gd")
const Fleet := preload("res://src/render/FleetArt.gd")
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
var module := Module.new()
var deck := preload("CrewDeck.gd").new()
var s := {}
var me := 0
var t := 0.0
var sticker_seats: Array[int] = []

func _text(x: float, y: float, message: String, pt := 24, color := WHITE, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := Lettering.display() if pt>=30 else Lettering.body()
	var actual := L.fitted(font,message,width,pt)
	c.draw_string(font,Vector2(x,y),message,align,width,actual,color)

func _mid(y: float, message: String, pt := 24, color := WHITE, w := 1350.0) -> void:
	_text(960-w/2,y,message,pt,color,w,CENTER)

func _button(b: Rect2,caption: String,key: String,primary := false,ink := BLUE) -> void:
	c.zones[key] = b
	deck.command(b,caption,primary,key==c.focus,ink,28 if b.size.y>61 else 22)

func _sky() -> void:
	c.draw_set_transform(Vector2.ZERO)
	Chart.sky(c,c.size)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("03122b4d"))
	c.draw_set_transform(c.offset)

func _veil() -> void:
	c.draw_rect(Rect2(-c.offset,c.size),Color("050d19dc"))

# Each detent represents one segment of the room clock. Rendering never
# advances the deadline, including during reconnects and spectator handoffs.
func _track(at: Vector2,width: float,left: float,ink: Color,marks: int) -> void:
	var end := at+Vector2.RIGHT*width
	var cursor := at.lerp(end,clampf(left,0,1))
	c.draw_line(at,end,LINE,2.0)
	c.draw_line(at,cursor,ink,3.0)
	for i in marks+1:
		var p := at.lerp(end,i/float(marks))
		var d := Vector2.DOWN*(7 if i%5==0 else 4)
		c.draw_line(p-d,p+d,Color(ink,0.89 if p.x<=cursor.x else 0.25),1.8)
	Chart.flare(c,cursor,6,ink)

func _draft_header(title: String,hover: bool) -> void:
	_sky()
	deck.film(Rect2(82,14,1756,124),Color("0d2031"),Color("06111d"),true)
	deck.rail(82,137,1756)
	deck.flush()
	var p := Vector2(141,76)
	var spin := t*0.33
	for k in 4:
		var a := spin+k*PI/2
		c.draw_arc(p,38,a,a+1.26,16,BLUE,2.4,true)
		c.draw_arc(p,32,a-0.35,a+0.51,14,Color(BLUE,0.43),1.5,true)
	_text(112,85,"%02d"%s.wave,25,WHITE,58,CENTER)
	_text(207,93,title,43,WHITE,284)
	if hover:
		_text(1090,85,Lex.line("squad_art_one_pick_each_random_order",Lex.english),23,DIM,484,RIGHT)
		return
	var stages := [Lex.line("squad_art_modules",Lex.english)]
	if s.wave<14: stages.append(Lex.line("squad_art_bounties",Lex.english))
	stages.append(Lex.line("port_view_port",Lex.english))
	var selected := int(s.stage=="bounty")+int(c.party.room.current_pick()==0)
	# The four live comms badges occupy x=481..1056 on this rail.
	for i in stages.size():
		var anchor := Vector2(1084+181*i,77)
		if i<stages.size()-1:
			c.draw_line(anchor+Vector2(140,0),anchor+Vector2(158,0),Color(BLUE,0.75 if i<selected else 0.22),2)
		var tone := BLUE if i<=selected else DIM
		if i==selected:
			c.draw_arc(anchor,14,spin,spin+5.61,27,BLUE,1.8,true)
			Chart.flare(c,anchor,7,BLUE)
		elif i<selected: Chart.check_mark(c,anchor,tone)
		else: c.draw_circle(anchor,6,DIM,false,1.7,true)
		_text(anchor.x+26,85,stages[i],23,tone,107)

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
	mark.paint(canvas,plan,p,radius*2.15,Color(tint,alpha),frame)
	# Keep the seat colour on the pennant rod, even for identical names.
	var top := p-Vector2(0,radius*0.9)
	canvas.draw_line(top-Vector2.RIGHT*radius,top+Vector2.RIGHT*radius,Color(hue,alpha),maxf(2.0,radius*0.13),true)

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

static func _card_origin(i: int) -> Vector2:
	return Vector2(96+i%3*584,325+floori(i/3.0)*257)

# Only a bounty draft needs ship canvases. Cards keep their positions across
# turns, so the live overlay only has to advance their animation clocks.
func prepare_bounty(cards: Array) -> void:
	var layer: Node2D = c.previews
	var used := 0
	for i in cards.size():
		var keys: String = cards[i].ships
		for j in keys.length():
			if used==layer.get_child_count(): layer.add_child(Fleet.new())
			var icon: Fleet = layer.get_child(used)
			used += 1
			var key := keys[j]
			var outline: Rect2 = Archive.FOOTPRINT[key]
			var size := Vector2(75,99) if keys.length()>1 else Vector2(140,118)
			var factor := minf(size.x/outline.size.x,size.y/outline.size.y)
			var at := _card_origin(i)+Vector2(142+(j*84-42 if keys.length()>1 else 0),110)
			icon.position = at-outline.get_center()*factor
			icon.scale = Vector2.ONE*factor
			icon.rotation = Archive.ROTATE.get(key,-0.36)
			icon.set_preview(key,t)
			icon.show()
	for j in range(used,layer.get_child_count()): layer.get_child(j).hide()

func _animate_previews() -> void:
	var layer: Node2D = c.previews
	layer.position = c.offset
	for i in layer.get_child_count():
		var icon: Fleet = layer.get_child(i)
		if icon.visible: icon.set_preview(icon.preview,t)

func _draft() -> void:
	var is_module: bool = s.stage=="module"
	var active: int = c.party.room.current_pick()
	var title := Lex.line("squad_art_module_draft",Lex.english) if is_module else Lex.line("squad_art_bounty_draft",Lex.english)
	var order_hover := Rect2(809,163,1032,93).has_point(c.cursor-c.offset)
	_draft_header(title,order_hover)
	var detail: int = c.preview
	if not c.pick_sent and (c.focus.begins_with("pick ") or c.focus.begins_with("inspect ")):
		detail = c.focus.get_slice(" ",1).to_int()
	if detail<0:
		detail = 0
		for j: int in s.draft.cards.size():
			var taken: int = s.draft.cards[j].taken
			if (active and not taken) or (not active and taken==me):
				detail = j
				break
	var line := Lex.line("squad_art_your_turn",Lex.english) if active==me else Lex.line("squad_art_waiting_for",Lex.english)%_name(active)
	var ms: int = c.party.room.remaining()
	var duration: int = Rules.TURN_MS[s.stage] if active else Room.REVEAL_MS
	var ink := (ROSE if ms<=3000 else GOLD) if active else BLUE
	if not active:
		line = Lex.line("squad_art_picks_locked_bounties_next",Lex.english) if is_module and s.wave<14 else Lex.line("squad_art_picks_locked_returning_to_port",Lex.english)
	if active==me:
		Chart.turn_signal(c,Vector2(95,206),669,c.clock-c.since,c.lab.steady)
	_text(97,219,line,34,MINT if active==me else WHITE,575)
	if active: _text(680,219,"%02d s"%ceili(ms/1000.0),32,ink,87,RIGHT)
	_track(Vector2(98,238),669,float(ms)/duration,ink,20)
	var turns: Array = s.draft.turns
	var w := 1032.0/turns.size()
	for i in turns.size():
		var id: int = turns[i]
		var x := 809+i*w
		var hue: Color = COLORS[id-1]
		if i<s.draft.cursor: Chart.check_mark(c,Vector2(x+20,205),hue)
		else: _text(x+3,213,"%02d"%(i+1),19,hue if active==id else DIM,34,CENTER)
		_text(x+41,214,_name(id),23,hue if active==id else DIM,w-61,CENTER)
		var start := Vector2(x,238)
		c.draw_line(start,start+Vector2(w-20,0),hue if active==id else LINE,3.0,true)
		if active==id:
			var u := 1.0 if c.lab.steady else smoothstep(0.0,0.35,(duration-ms)*0.001)
			Chart.flare(c,start+Vector2.RIGHT*(w-20)*u,5+5*sin(u*PI),hue)
	var subtitle := Lex.line("squad_art_your_module_arrives_at_the_next",Lex.english) if is_module else Lex.line("squad_art_reinforcements_arrive_in_the_second_group",Lex.english)
	_text(99,287,subtitle,23,DIM,1710)
	for row in 2: deck.stations(Rect2(84,325+257*row,1752,234),3)
	for i: int in s.draft.cards.size():
		var card: Dictionary = s.draft.cards[i]
		var origin := _card_origin(i)
		var x := origin.x
		var y := origin.y
		var box := Rect2(x,y,560,234)
		var taken: int = card.taken
		var pick := "pick %d"%i
		var selected: bool = i==c.preview
		var hot := i==detail
		var selectable: bool = not taken and active==me
		var hue: Color = COLORS[taken-1] if taken else (GOLD if selected and selectable else MINT)
		deck.station(box,hue,hot,taken!=0,selected and selectable)
		c.zones[pick if selectable else "inspect %d"%i] = box
		var keycap := Rect2(x+19,y+23,38,34)
		Chart.plate(c,keycap,Chart.INK,hue if hot else LINE,5)
		_text(keycap.position.x,y+48,str(i+1),21,hue if hot else DIM,38,CENTER)
		if is_module:
			var n: int = card.module
			var item: Dictionary = Rules.DATA[n]
			Module.Marks.rank(c,item.tier,Vector2(x+513,y+42),28)
			if item.cargo: Module.cargo_mark(c,Vector2(x+38,y+81))
			var tags: Array = item.tags
			var cy := y+106
			module.paint(c,c.offset,n,Vector2(x+146,cy),128,tags)
			_text(x+252,cy-10,L.t(item.name),32,WHITE,284)
			for j in tags.size():
				var faction: int = tags[j]
				c.draw_texture_rect(Badges[faction],Rect2(x+252+j*56,cy+12,43,43),false,Color(Effect.ACCENT[faction]))
			if tags.is_empty(): _text(x+252,cy+45,Lex.line("squad_art_unaffiliated",Lex.english),21,DIM,280)
		else:
			var keys: String = card.ships
			Chart.coin(c,Vector2(x+251,y+63),GOLD)
			_text(x+278,y+74,"+%d"%card.amount,30,GOLD,244)
			for j in keys.length():
				_text(x+240,y+119+j*36,L.t(Rules.Stats.caption(keys[j])),22,WHITE,301)
		if taken:
			_portrait(taken,Vector2(x+46,y+204),18,hue)
			_text(x+82,y+212,_name(taken),21,hue,296)
			Chart.check_mark(c,Vector2(x+453,y+205),hue)
		elif selected and selectable:
			var hint := Lex.line("squad_art_confirmed",Lex.english) if c.pick_sent else Lex.line("squad_art_select_again_to_confirm",Lex.english)
			_text(x+24,y+212,hint,22,GOLD,497,RIGHT)
	_draft_detail(is_module,detail)
	if active: _text(1320,1031,Lex.line("squad_art_auto_pick_on_timeout",Lex.english),21,DIM,500,RIGHT)

func _draft_detail(is_module: bool,index: int) -> void:
	var panel := Rect2(96,844,1728,146)
	Chart.plate(c,panel,Color("0b1b29"),LINE,13)
	var card: Dictionary = s.draft.cards[index]
	c.draw_line(Vector2(451,869),Vector2(451,965),LINE,2)
	if is_module:
		var data: Dictionary = Rules.DATA[card.module]
		var limit := Effect.limits(data)
		_text(130,925 if limit=="" else 906,L.t(data.name),27,GOLD,289)
		if limit!="": _text(130,947,limit,21,DIM,289)
		var tags := PackedStringArray()
		for tag: int in data.tags: tags.append(L.t(Effect.P.NAMES[tag]))
		_text(100,1031,L.list(tags),21,MINT,1100)
		var lines := Effect.effect_lines(L.effect(card.module),1290,25)
		for i in lines.size():
			_text(487,926+(i-(lines.size()-1)*0.5)*36,lines[i],25,WHITE,1296)
	else:
		_text(130,906,Lex.line("squad_art_bounty",Lex.english)%card.amount,27,GOLD,288)
		_text(130,947,Lex.line("squad_art_paid_at_port",Lex.english)%(s.wave+2),21,DIM,290)
		var ships: String = card.ships
		for j in ships.length():
			var key := ships[j]
			var y := 925+(j-(ships.length()-1)*0.5)*54
			_text(487,y,L.t(Rules.Stats.caption(key)),23,WHITE,278)
			_text(790,y,L.t(Files.SKILLS[key][0][0] if Files.SKILLS.has(key) else Msg.boss),22,MINT,241)
			_text(1050,y,L.t(Files.cue(key)),22,WHITE,733)

# The relay announcement precedes live control. A real settlement instead
# leaves both columns visible, without a second full-screen dial or tabs.
func _relay_intro() -> void:
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("050e1af9"))
	c.draw_set_transform(c.size/2)
	var left: int = c.party.room.remaining()
	var elapsed := maxf(0.0,(Room.INTRO_MS-left)*0.001)
	var reveal := Arrival.dial(c,elapsed,not c.lab.steady,BLUE)
	_text(-220,-97,Lex.line("squad_art_wave",Lex.english)%s.wave,27,BLUE,440,CENTER)
	_text(-231,21+17*(1-reveal),Lex.line("squad_art_joint_defense",Lex.english),72,WHITE,462,CENTER)
	_text(-210,105,Lex.line("squad_art_pilot",Lex.english)%_name(s.pilot),32,BLUE,420,CENTER)
	_text(-208,157,Lex.line("squad_art_no_stacks_during_joint_defense",Lex.english),25,GOLD,416,CENTER)
	var first := mini(Rules.LIMIT,s.field.size())
	for side: int in [-1,1]:
		var x := side*512.0
		var count: int = first if side<0 else s.field.size()-first
		var label := Lex.line("squad_art_first_approach",Lex.english) if side<0 else Lex.line("squad_art_in_reserve",Lex.english)
		_text(x-143,-77,label,24,BLUE,286,CENTER)
		_text(x-143,-25,"%02d"%count,42,WHITE,286,CENTER)
		var gap := minf(26,282.0/maxi(1,count))
		for i in count:
			var p := Vector2(x+(i-(count-1)*0.5)*gap,48)
			var a := 1.0 if c.lab.steady else smoothstep(0.02,0.35,elapsed-0.52*i/count)
			var head := p-Vector2(side*(5.0-27.0*(1-a)),0)
			var tip := Vector2(0,minf(8,gap*0.42))
			c.draw_polyline(PackedVector2Array([p+tip,head,p-tip]),Color(BLUE,0.14+a*0.86),2.3,true)
		if not c.lab.steady:
			var travel := clampf((elapsed-0.35)/1.6,0,1)
			if travel>0.01 and travel<0.99: Chart.flare(c,Vector2(side*lerpf(641,306,travel),0),7.0*sin(travel*PI),BLUE)
	c.draw_set_transform(c.offset)
	var note := Lex.line("squad_art_taking_control",Lex.english) if s.pilot==me else Lex.line("squad_art_switching_to_joint_defense",Lex.english)
	if me in s.queue: note = Lex.line("squad_art_standby_queue",Lex.english)%(s.queue.find(me)+1)
	_mid(906,note,25,WHITE)
	_track(Vector2(737,936),446,left/float(Room.INTRO_MS),BLUE,20)

func _result_header(title: String,subtitle: String,hue: Color,compact := false) -> void:
	_sky()
	var view := Rect2(-c.offset,c.size)
	deck.film(view,Color("03132a59"),Color("02091b8c"))
	deck.side_rails(view)
	var origin := Vector2(362,110 if compact else 154)
	var elapsed: float = c.clock-c.since
	if s.stage in ["report","end"] and s.report.result=="boss_won": elapsed -= Room.BREAK_MS*0.001
	var reveal := 1.0 if c.lab.steady else smoothstep(0.0,0.54,elapsed)
	var scale := 0.90 if compact else 1.02
	var y := origin.y
	deck.rule(96,y*2-4,1728,deck.SCALE,0.22)
	deck.collar(origin,85*scale,hue,(1.0-reveal)*0.22)
	deck.journey(Vector2(1384,y+36),s.wave,reveal,hue)
	c.draw_set_transform(c.offset+origin,0,Vector2.ONE*scale)
	Sortie.insignia(c,Vector2.ZERO,hue,hue==ROSE)
	c.draw_set_transform(c.offset)
	_text(596,y+2,title,56 if compact else 62,deck.FROST,744)
	_text(599,y+56,subtitle,27,hue,748)
	_text(1384,y-6,L.msg("squad_art_wave")%s.wave,32,deck.FROST,351,RIGHT)

func _advance_note(note: String,hue: Color,duration: int) -> void:
	_mid(988,note+"    ·    "+_time(),24,hue)
	var remaining := clampf(c.party.room.remaining()/float(duration),0,1)
	_track(Vector2(737,1016),446,remaining,hue,20)

func _result_body() -> void:
	if c.receipt:
		var h := Table.height_for(c.receipt,373)
		var compact := h>315
		var top := 328+(602-h-40-(190 if compact else 235))*0.5
		Table.paint(c,Rect2(182,top,1556,h),c.receipt)
		_roster(top+h+40,compact)
	else:
		_roster(457)

func _report() -> void:
	var hue := MINT
	var caption := L.msg("pilot_flow_wave_clear")
	var detail := Lex.line("squad_art_all_pilots_safe",Lex.english)
	match s.report.result:
		"perfect":
			caption = Lex.line("squad_art_perfect_defense",Lex.english)
			detail = Lex.line("squad_art_defense_intact",Lex.english)
			hue = GOLD
		"breach":
			hue = ROSE
			caption = Lex.line("squad_art_joint_defense_failed",Lex.english) if s.pilot else Lex.line("squad_art_breach",Lex.english)
			var loss: int = s.report.loss.get(me,0)
			detail = Lex.line("squad_art_defense",Lex.english)%loss if loss else Lex.line("squad_art_defense_intact_2",Lex.english)
	if s.report.earned.get(me,0): detail += Lex.line("squad_art_bounty_2",Lex.english)%s.report.earned[me]
	_result_header(caption,detail,hue)
	_result_body()
	_advance_note(Lex.line("pilot_flow_returning_to_port",Lex.english),MINT,Room.REPORT_MS)

# One quiet chart per encounter. The same chart stays on the voyage result
# for the final boss. A seat stays identifiable after a departure.
func _ranking() -> void:
	var won: bool = s.report.result=="boss_won"
	var terminal: bool = s.stage=="end"
	var hue := GOLD if won else ROSE
	var title := L.msg("pilot_flow_boss_defeated") if won else Lex.line("squad_art_boss_escaped",Lex.english)
	if terminal: title = Lex.line("pilot_flow_voyage_complete",Lex.english) if won else Lex.line("squad_art_voyage_failed",Lex.english)
	var rows: Array = c.party.room.ranking()
	var elapsed: float = c.clock-c.since-(Room.BREAK_MS*0.001 if won else 0.0)
	var subtitle := L.t(Rules.Stats.caption(s.core.key))
	if terminal:
		if won: subtitle += Lex.line("squad_art_defeated",Lex.english)
		elif s.wave<15: subtitle += Lex.line("squad_art_defense_depleted",Lex.english)
		elif s.report.get("strength",0)<=0: subtitle += Lex.line("squad_art_overtime_expired",Lex.english)
		else: subtitle += Lex.line("squad_art_all_ships_lost",Lex.english)
	_result_header(title,subtitle,hue,true)
	var bottom := 922.0
	if c.receipt:
		var h := Table.height_for(c.receipt,346)
		Table.paint(c,Rect2(182,bottom-h,1556,h),c.receipt)
		bottom -= h+22
	_rank_table(rows,elapsed,bottom)
	if terminal:
		_button(Rect2(715,951,490,82),Lex.line("relay_console_leave_room",Lex.english),"exit",true)
	else:
		var note := Lex.line("squad_art_module_draft_next",Lex.english) if won else Lex.line("squad_art_no_boss_reward_this_wave",Lex.english)
		_advance_note(note,hue,Room.RANK_MS)

func _rank_table(rows: Array,elapsed: float,bottom: float) -> void:
	var top := 232.0
	var stride := minf(120,(bottom-top-64)/maxi(1,rows.size()))
	var height := 64+stride*rows.size()
	var y := (top+bottom-height)*0.5
	Chart.glass(c,Rect2(182,y,1556,height))
	deck.frame_light(Vector2(184,y+57),Vector2(1736,y+57),deck.EDGE)
	deck.flush()
	_text(207,y+37,L.msg("squad_art_rank"),22,DIM,108,CENTER)
	_text(454,y+37,L.msg("squad_art_pilot_2"),22,DIM,242)
	_text(837,y+37,L.msg("squad_art_share_of_boss_hp"),22,WHITE,332)
	deck.stamp_id(Vector2(1170,y+37),"%d / %d"%[s.core.cap-s.core.hp,s.core.cap],23,DIM,266,RIGHT)
	_text(1466,y+37,L.msg("squad_art_defense_lost"),22,DIM,222,RIGHT)
	for j in rows.size():
		var progress := 1.0 if c.lab.steady else smoothstep(0,0.40,maxf(0,elapsed-j*0.06))
		_rank_row(rows[j],y+60+(j+0.5)*stride,stride,progress)

func _rank_row(row: Dictionary,y: float,stride: float,progress: float) -> void:
	var id: int = row.seat
	var active: bool = s.pilots.has(id)
	var ink: Color = COLORS[id-1]
	var first: bool = row.rank==1 and row.amount>0
	var box := Rect2(191,y-stride/2+2,1538,stride-4)
	var hue := GOLD if first else ink
	deck.film(box,Color(hue,0.17 if first else 0.08),Color(deck.BLACK,0.55),true)
	deck.lamp(box.position,box.position+Vector2(0,box.size.y),hue if first else deck.EDGE,3)
	if first:
		deck.tick(Vector2(221,y),5,9,GOLD)
		deck.halo(Vector2(255,y),72,Color(GOLD,0.14),1.5)
	var share: float = row.amount/float(s.core.cap)
	deck.share_bar(Vector2(837,y),445,share*progress,ink)
	deck.stamp_id(Vector2(217,y+12),"%02d"%row.rank,36,GOLD if first else DIM,88,CENTER)
	var r := clampf(stride*0.30,20,32)
	if active: _badge(id,Vector2(372,y-6),r)
	else: _portrait(id,Vector2(372,y),r,ink)
	_text(454,y+9,row.name,27,WHITE if active else DIM,272)
	if id==me:
		Chart.plate(c,Rect2(740,y-17,60,34),Color(MINT,0.08),Color(MINT,0.62),7)
		_text(743,y+7,L.msg("squad_art_you"),19,MINT,54,CENTER)
	deck.stamp_id(Vector2(1289,y+12),"%.1f%%"%(row.share/10.0),35,ink,147,RIGHT)
	var lost: int = s.report.loss.get(id,0)
	var cost := L.msg("squad_art_left_2")
	if active: cost = "−%d"%lost if lost else "—"
	_text(1466,y+9,cost,25,ROSE if lost and active else (WHITE if active else DIM),222,RIGHT)

func _briefing() -> void:
	var won: bool = s.win
	var hue := GOLD if won else ROSE
	var result := L.msg("pilot_flow_boss_defeated") if won else L.msg("squad_art_fleet_stopped")
	if s.report.result=="breach" and s.pilot: result = L.msg("squad_art_joint_defense_failed")
	_result_header(Lex.line("pilot_flow_voyage_complete",Lex.english) if won else Lex.line("squad_art_voyage_ended",Lex.english),result,hue)
	_result_body()
	_button(Rect2(715,957,490,82),Lex.line("relay_console_leave_room",Lex.english),"exit",true)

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
	var chip := pos+Vector2(0,radius)
	Chart.plate(c,Rect2(chip-Vector2(21,12),Vector2(42,25)),Color(PANEL,alpha),Color(color,0.65*alpha),7)
	_text(chip.x-20,chip.y+8,str(value),20+roundi(3*pulse),color,40,CENTER)
	if loss and not c.lab.steady and elapsed<1.75 and s.report.result not in ["boss_lost","boss_won"]:
		var fade := 1.0-smoothstep(1.15,1.75,elapsed)
		var lift := 21*smoothstep(0,1.4,elapsed)
		_text(pos.x+radius+3,pos.y+8-lift,"−%d"%loss,21 if radius<30 else 29,Color(ROSE,fade),30 if radius<30 else 65)

func _roster(y: float,compact := false) -> void:
	var counts := _relay_tally(Time.get_ticks_msec())
	var n: int = s.order.size()
	var width := minf(470,1556.0/n)
	deck.stations(Rect2(960-width*n/2,y,width*n,190 if compact else 235),n)
	for i in n:
		var id: int = s.order[i]
		var p: Dictionary = s.pilots[id]
		var h: Color = COLORS[id-1] if p.life>0 else DIM
		var x := 960-width*n/2+width*i
		var badge := Vector2(x+width/2,y+(43 if compact else 52))
		_badge(id,badge,29 if compact else 33)
		_text(x+24,y+(125 if compact else 145),_name(id),25,h,width-48,CENTER)
		var status := _status(id,counts)
		if s.stage in ["report","end"]:
			var loss: int = s.report.loss.get(id,0)
			if loss: status = Lex.line("squad_art_defense",Lex.english)%loss if p.life else Lex.line("squad_art_out",Lex.english)
			elif p.life>0: status = Lex.line("squad_art_defense_intact_2",Lex.english)
		var ready: bool = s.stage=="dock" and p.life>0 and p.ready
		_text(x+24,y+(164 if compact else 193),status,22,MINT if ready else DIM,width-48,CENTER)

func _wait() -> void:
	var out: bool = s.pilots[me].life==0
	var lost: bool = s.pilots[me].status=="down"
	var title := Lex.line("squad_art_lane_breached",Lex.english) if lost else L.msg("coop_session_lane_clear")
	var detail := Lex.line("squad_art_waiting_for_the_crew",Lex.english)
	if lost and s.pilots[me].has("revive_at"): detail = _status(me)
	if out:
		title = Lex.line("squad_art_spectating",Lex.english)
		if s.stage=="dock": detail = Lex.line("squad_art_crew_at_port",Lex.english)
	if s.stage=="battle" and not out:
		var left := 0
		for member: int in s.order:
			if c.party.room.playing(member): left += 1
		if lost: detail = Lex.line("squad_art_my_lane_left_awaiting_defense",Lex.english)%c.party.room.count(me)
		elif me in s.queue: detail = Lex.line("squad_art_still_flying_defense_order",Lex.english)%[left,s.queue.find(me)+1]
	_result_header(title,detail+"    ·    "+_time(),ROSE if lost else MINT)
	_result_body()
	if s.stage=="boss" and s.wave==15:
		Dial.draw(c,Vector2(847,355),c.party.room.remaining(),c.party.room.reserve())
	if out: _button(Rect2(758,903,404,80),Lex.line("relay_console_leave_room",Lex.english),"confirm")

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
		Chart.plate(c,Rect2(34,26,500,85),PANEL,LINE)
		var stalled: bool = c.live.visible and now-c.live.received>STALE_FEED_MS
		var tag := Lex.line("squad_art_restoring_feed",Lex.english) if stalled else Lex.line("squad_art_live",Lex.english)
		_text(57,62,tag%_name(c.party.watching),25,GOLD if stalled else MINT,450)
		var returning: bool = s.pilots[me].has("revive_at")
		_text(57,94,Lex.line("squad_art_hull_shield",Lex.english)%[c.live.armor,c.live.shield],20,WHITE,252 if returning else 450)
		if returning: _text(317,94,_status(me),22,GOLD,191,RIGHT)
	if finished and c.clock-c.since>=1.25: return
	if boss and (finished or watching or not c.lab.sector or not c.lab.sector.boss):
		var fraction: float = c.party.published_hp()/float(s.core.cap)
		var y := 56.0 if watching or finished else 135.0
		var alpha := 1.0-smoothstep(0.81,1.25,c.clock-c.since) if finished else 1.0
		Chart.plate(c,Rect2(668,y-31,584,61),Color(PANEL,0.94*alpha),Color(LINE,alpha))
		_text(694,y+2,Lex.line("squad_art_shared_hp",Lex.english)+"   %d%%"%ceili(fraction*100),21,Color(GOLD,alpha),527,CENTER)
		c.draw_line(Vector2(697,y+15),Vector2(1223,y+15),Color(LINE,alpha),6)
		if fraction>0: c.draw_line(Vector2(697,y+15),Vector2(697+526*fraction,y+15),GOLD,6)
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
		var edge := Color(WHITE,alpha) if focus else Color(hue,0.35*alpha)
		Chart.plate(c,box,Color(PANEL,0.85*alpha),edge,10,2.5 if focus else 1.5)
		if watching and c.party.watching==id:
			c.draw_line(Vector2(41,y+13),Vector2(41,y+51),Color(hue,alpha),4,true)
		if focus: Chart.chevron(c,Vector2(27,y+32),8,WHITE)
		_badge(id,Vector2(73,y+24),22,alpha)
		_text(119,y+28,_name(id),19,Color(hue,alpha),198)
		_text(119,y+53,_status(id,counts),17,Color(DIM,alpha),140)
		if not boss and s.pilots[id].earned:
			_text(224,y+53,"+%d"%s.pilots[id].earned,18,Color(GOLD,alpha),87,RIGHT)
	var box_time := Rect2(1601,82,276,61)
	var fade := _visibility(box_time,watching)
	Chart.plate(c,box_time,Color(PANEL,0.87*fade),Color(LINE,fade))
	if pool:
		Dial.draw(c,Vector2(1626,121),c.party.room.remaining(),pool,fade)
	else:
		_text(1620,122,Lex.line("squad_art_defense_2",Lex.english) if relay else Lex.line("squad_art_time",Lex.english),22,Color(DIM,fade),119)
		_text(1740,124,_time(),30,Color(_timer_ink(),fade),114,RIGHT)
	if relay:
		var total := 0
		var leaks := 0
		for id: int in s.order:
			var count := counts[id-1]
			total += count
			if watching and id==me and me!=s.pilot: leaks = count
		# A cleared pilot needs only the shared formation readout.
		var panel := Rect2(1495,166,382,131 if leaks else 53)
		fade = _visibility(panel,watching)
		Chart.plate(c,panel,Color(PANEL,0.91*fade),Color(LINE,fade))
		var field: Variant = c.live.sector if watching else c.lab.sector
		var engaged := mini(total,field.escorts()) if field else 0
		var inbound := mini(total-engaged,field.relief.flights.size()) if field and field.relief else 0
		var line := Lex.line("squad_art_active_inbound_reserve",Lex.english)
		# A ship clipping the bottom edge should not erase the entire ledger.
		fade = _visibility(Rect2(1516,180,336,29),watching)
		_text(1516,204,line%[engaged,inbound,total-engaged-inbound],21,Color(WHITE,fade),336)
		if leaks:
			fade = _visibility(Rect2(1516,215,336,37),watching)
			_text(1516,246,Lex.line("squad_art_my_lane_left",Lex.english)%leaks,27,Color(GOLD,fade),336)
			fade = _visibility(Rect2(1516,256,336,26),watching)
			_text(1516,278,Lex.line("squad_art_defense_at_risk",Lex.english)%mini(s.pilots[me].life,mini(leaks,Rules.LOSS_CAP)),19,Color(ROSE,fade),336)
		if c.tail_epoch<0 and c.clock-c.since<1.05:
			_mid(179,Lex.line("squad_art_on_defense",Lex.english)%_name(s.pilot),29,GOLD,755)
	if watching:
		var available := 0
		for member: int in s.order:
			if c.party.room.playing(member): available += 1
		var hint := Lex.line("squad_art_joint_defense_live",Lex.english) if relay else Lex.line("squad_art_live_2",Lex.english)
		if available>1: hint = Lex.line("squad_art_live_select_a_pilot_to_switch",Lex.english)
		_mid(1015,hint,22,DIM)
		if c.observer: _button(Rect2(1615,956,254,68),Lex.line("relay_console_leave_room",Lex.english),"confirm",false,DIM)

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
	_text(98,59,Lex.line("squad_art_dock_view_only",Lex.english),26,MINT,300)
	var x := 405
	for id: int in c.party.room.active():
		var key := "switch %d"%id
		var box := Rect2(x,12,326,78)
		var hot: bool = id==c.party.watching
		c.zones[key] = box
		Chart.control(c,box,COLORS[id-1],hot,c.focus==key)
		_badge(id,Vector2(x+42,43),24)
		_text(x+88,46,_name(id),23,WHITE,224)
		_text(x+88,73,_status(id),18,MINT if s.pilots[id].ready else DIM,224)
		x += 342
	_text(1445,62,_time(),32,_timer_ink(),135,CENTER)
	_button(Rect2(1600,22,222,59),Lex.line("relay_console_leave_room",Lex.english),"confirm",false,DIM)
	if not c.port_view or not c.port_view.r: _mid(552,Lex.line("squad_art_syncing_dock",Lex.english),30,DIM)

func _port() -> void:
	if c.port_locked(): return
	var run: Variant = c.lab.campaign
	if s.pilots[me].ready:
		_veil()
		var span := clampf(470*s.order.size(),942,1556)
		var x := 960-span/2
		Chart.console(c,Rect2(x-46,222,span+92,637))
		_text(x+6,323,L.msg("squad_art_waiting_for_launch"),46,deck.FROST,span-255)
		deck.stamp_id(Vector2(x+span-229,325),_time(),57,_timer_ink(),218,RIGHT)
		_track(Vector2(x,363),span,clampf(c.party.room.remaining()/float(Rules.PORT_MS),0,1),_timer_ink(),40)
		_roster(407)
		if not run.waiting.is_empty():
			_mid(704,L.msg("squad_art_launching_forfeits_rewards")%run.waiting.size(),25,ROSE,span)
		_button(Rect2(753,738,414,81),L.msg("relay_console_unready"),"ready")
	elif not run.pending.is_empty():
		_text(1334,66,_time(),32,_timer_ink(),165,CENTER)
	elif c.flow.bans.visible or c.flow.dock.modal_open():
		var x := 1084 if c.flow.bans.visible else 881
		Chart.plate(c,Rect2(x,9,158,46),PANEL,LINE)
		_text(x,42,_time(),26,_timer_ink(),158,CENTER)

func _modal() -> void:
	c.zones.clear()
	var title: String
	var hint: String
	var action := ""
	var hue := GOLD
	match c.prompt:
		"watch":
			title = L.msg("squad_art_defense_breached")
			hint = L.msg("squad_art_your_crew_is_still_flying_you")
			action = L.msg("squad_art_spectate")
			hue = ROSE
		"cancel":
			title = L.msg("squad_art_leave_room")
			hint = L.msg("squad_art_leaving_is_final_the_clock_is")
			action = L.msg("squad_art_continue")
		"reconnect":
			title = L.msg("squad_art_reconnecting")
			hint = L.msg("squad_art_clock_paused_s")%ceili(c.party.rejoin_left/1000.0)
			hue = BLUE
	var panel := Rect2(420,312,1080,456)
	if c.awaiting_watch():
		Chart.glow(c,panel.get_center(),Vector2(1590,820),Color(deck.ACTIVE,0.13))
	else:
		_veil()
	Chart.console(c,panel,0,hue)
	deck.rule(436,586,1048,deck.SCALE)
	deck.prompt_dial(Vector2(588,456),c.prompt,hue)
	_text(748,447,title,50,deck.FROST,706)
	_text(748,512,hint,26,Color("b4ccde"),706)
	var leave := L.msg("relay_console_leave_room")
	if action.is_empty():
		_button(Rect2(741,624,438,86),leave,"exit",false,DIM)
	else:
		_button(Rect2(490,624,444,86),leave,"exit",false,DIM)
		_button(Rect2(956,624,474,86),action,c.prompt,true)

func draw() -> void:
	sticker_seats.clear()
	deck.c = c
	s = c.state
	me = c.me
	t = 0.0 if c.lab.steady else c.clock
	var bounty := false
	c.draw_set_transform(c.offset)
	if c.console.present():
		if s.get("stage","")=="lobby": sticker_seats.assign(s.order)
	elif s.stage=="strategy": pass # BanPanel underneath draws the shared selector.
	elif c.awaiting_watch(): _sky()
	elif s.stage=="share": c.zones.merge(c.sharing.zones)
	elif c.defeating: _bar(true)
	elif c.clearing and s.stage in ["battle","relay","relay_intro","report"]: pass
	elif s.stage in ["report","end"] and s.report.get("result","") in ["boss_won","boss_lost"]: _ranking()
	elif s.stage=="end": _briefing()
	elif c.tail_epoch>=0: _bar()
	elif s.stage=="relay_intro": _relay_intro()
	elif s.stage=="report": _report()
	elif s.stage in ["module","bounty"]:
		_draft()
		bounty = s.stage=="bounty"
	elif s.stage=="dock" and s.pilots[me].life>0: _port()
	elif s.stage=="dock": _watch_port()
	elif (c.party.room.playing(me) and not c.local_done) or c.party.watching>0: _bar()
	else: _wait()
	var modal: bool = c.prompt in ["watch","cancel","reconnect"]
	c.previews.visible = bounty and not modal
	if c.previews.visible: _animate_previews()
	if modal:
		_modal()
	elif c.toast!="" and c.clock<c.toast_until and s.get("stage","") not in ["report","end"]:
		Chart.plate(c,Rect2(565,956,790,70),PANEL,MINT)
		_mid(1001,c.toast,24,MINT,736)
