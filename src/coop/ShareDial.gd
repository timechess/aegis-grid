extends Control

# The turn order, offers and picks always come from the room. This node
# draws the instrument and exposes its hit zones to the existing input layer.
const Chart := preload("res://src/ui/StarChart.gd")
const Type := preload("res://src/ui/bridge/Type.gd")
const L := preload("res://src/ui/FlightText.gd")
const Effects := preload("res://src/ui/PactEffects.gd")
const P := Effects.P
const Colors := preload("res://src/ui/EffectText.gd").ACCENT
const Icons := preload("res://src/render/FactionBadges.gd").BADGES
const Room := preload("Room.gd")
const Share := Room.Share
const Fighter := preload("res://src/render/Starfighter.gd")
const Crew := preload("SquadArt.gd")
const WHITE := Color("f1f8ff")
const FAINT := Color("a6c3d4")
const LINE := Color("628798")
const GOLD := Color("ffc16b")
const COLD := Color("7ee6f1")
const RED := Color("ff9a7e")
const CYAN := Color("83fadb")
const BASE := Color("051321")
const ORIGIN := Vector2(605,542)
const R := 312.0
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const CONFIRM := Rect2(1160,856,580,90)

var deck := preload("CrewDeck.gd").new()
var hull: Fighter
var t := 0.0
var turn := 0
var mine := 0
var seconds := 0.0
var tags: Array[int] = []
var levels := {}
var turns := []
var pilots := {}
var choices := {}
var winners := {}
var selected := Share.PASS
var synced := false
var can_share := false
var locked := false
var hover := ""
var zones := {}
var serial := -1
var revision := -1
var preview_key := Vector2i(-1,-1)
var preview_lines: Array[String] = []
var inset: Vector2:
	get: return (size-Vector2(1920,1080))*0.5

func close() -> void:
	hide()
	zones.clear()
	serial = -1
	revision = -1
	preview_key = Vector2i(-1,-1)

func present(room: Room,seat: int,clock: float,focus: String,blocked: bool) -> void:
	var s := room.s
	var draft: Dictionary = s.draft
	t = clock
	hover = focus
	seconds = room.remaining()/1000.0 if room.current_pick() else 0.0
	var was_locked := locked
	locked = blocked or seconds<=0
	if s.seq!=serial or s.rev!=revision:
		var changed: bool = s.seq!=serial
		serial = s.seq
		revision = s.rev
		mine = seat
		turn = room.current_pick()
		turns = draft.turns
		pilots = s.pilots
		winners = Share.combined(draft)
		synced = turn==0 or draft.offers.has(turn)
		levels = draft.offers.get(turn,{}) if turn else winners
		choices.clear()
		for id: int in draft.picks:
			var tag: int = draft.picks[id]
			choices[id] = [tag]+draft.offers[id][tag] if tag!=Share.PASS else [tag]
		tags.clear()
		for tag: int in P.MINORS:
			if levels.has(tag): tags.append(tag)
		var preferred := Share.automatic(levels,winners)
		can_share = preferred!=Share.PASS
		if changed or selected not in tags:
			selected = preferred if can_share or tags.is_empty() else tags.front()
		_layout()
	elif was_locked!=locked: _layout()
	show()
	queue_redraw()

func choose(tag: int) -> void:
	if tag not in tags or not turn: return
	selected = tag
	_layout()
	queue_redraw()

func cycle(step: int) -> void:
	var i := tags.find(selected)
	for _j in tags.size():
		i = posmod(i+step,tags.size())
		if not can_share or _available(tags[i]):
			choose(tags[i])
			break

func _available(tag: int) -> bool:
	return turn==0 or Share.available(levels,winners,tag)

func can_confirm() -> bool:
	return synced and turn==mine and not locked and (not can_share or _available(selected))

static func _advanced(tag: int,pieces: int) -> bool:
	return P.SECOND[tag]>0 and pieces>=P.SECOND[tag]

func _radius(tag: int) -> float:
	return 60.0 if tag==selected and turn else 48.0

func _layout() -> void:
	zones.clear()
	if not turn: return
	for i in tags.size():
		var p := ORIGIN+Vector2.from_angle(_angle(i))*R
		var r := _radius(tags[i])
		zones["share %d"%tags[i]] = Rect2(p-Vector2.ONE*(r+6),Vector2(2*r+12,2*r+40))
	if can_confirm(): zones["send_share"] = CONFIRM

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	deck.c = self
	hull = Fighter.new()
	add_child(hull)
	hull.showroom = true
	hull.set_process(false)
	hull.material = ShaderMaterial.new()
	hull.material.shader = preload("../ui/bridge/hull.gdshader")
	hull.material.set_shader_parameter("scanner",true)
	hull.scale = Vector2.ONE*3.46

func _label(x: float,y: float,word: String,pt: int,tone: Color,w: float,alignment := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := Type.display() if pt>=30 else Type.body()
	var px := L.fitted(font,word,w,pt)
	var pos := Vector2(x,y)
	draw_string(font,pos+Vector2(0,2),word,alignment,w,px,Color("020b16e6"))
	draw_string(font,pos,word,alignment,w,px,tone)

func _line(a: Vector2,b: Vector2,tone: Color,width := 1.0) -> void:
	draw_line(a,b,tone,width,true)

func _arc(p: Vector2,r: float,a: float,b: float,tone: Color,width := 1.0) -> void:
	draw_arc(p,r,a,b,ceili(absf(b-a)*sqrt(r))+3,tone,width,true)

func _star(p: Vector2,r: float,tone: Color) -> void:
	Chart.glow(self,p,Vector2(r*5,r*3),Color(tone,0.4))
	Chart.flare(self,p,r,tone)

func _metal(p: Vector2,angle: float,r: float,w: float,ink: Color) -> void:
	var ray := Vector2.from_angle(angle)
	var side := ray.orthogonal()*w
	draw_colored_polygon(PackedVector2Array([p+ray*r,p+side,p-ray*r,p-side]),ink)
	draw_colored_polygon(PackedVector2Array([p+ray*r,p+side,p-ray*r,p]),ink.darkened(0.49))

func _instrument(tint: Color) -> void:
	var p := ORIGIN
	Chart.glow(self,p,Vector2(1190,1120),Color(BASE,.8))
	Chart.glow(self,p,Vector2(659,644),Color(tint,.114))
	_arc(p,R,0,TAU,Color(COLD,.3),1.64)
	for j in 3:
		var a := j*TAU/3+t*.071
		_arc(p,358.,a,a+1.87,Color(COLD,.2),1.43)
		_arc(p,364.,a+.077,a+.37,Color(tint,.64),2.27)
		_arc(p,194.,-a,-a+1.16,Color(WHITE,.37),1.41)
		deck.spark(p+Vector2.from_angle(a)*358.,tint,.92)
	hull.material.set_shader_parameter("line_phase",t)
	hull.material.set_shader_parameter("scan_center",inset+p)
	# A single segmented arc shows the actual 15 s budget.
	var timer := GOLD if not turn or seconds>3.0 else RED
	var frac := clampf(seconds*1000.0/Share.TURN_MS,0.0,1.0) if turn else 1.0
	for k in 15:
		var a := PI*.19+(14-k)*PI*.62/15
		var len := PI*.62/15-0.018
		_arc(p,212,a,a+len,Color("284957"),5.5)
		var light := clampf(frac*15-k,0.0,1.0)
		if light>0: _arc(p,212,a+len*(1.0-light),a+len,timer,5.5)
	if turn:
		deck.num(p+Vector2(-96.,169.),"00:%02d"%ceili(seconds),42,192.,timer,CENTER)
	hull.position = p+inset+Vector2(0,-12+sin(t*1.7)*3)
	hull.set_preview(t,0.12+sin(t*1.7)*0.08)

func _angle(i: int) -> float:
	var n := tags.size()
	if n==1: return -PI/2
	if n==2: return -PI*(0.25 if i==0 else 0.75)
	return i*TAU/n-PI/2

func _name(tag: int) -> String:
	return L.t(P.NAMES[tag])

func _value(entry: Array) -> String:
	return L.msg("share_dial_value")%entry

func _socket(i: int) -> void:
	var tag := tags[i]
	var dir := Vector2.from_angle(_angle(i))
	var p := ORIGIN+dir*R
	var r := _radius(tag)
	var possible := _available(tag)
	var hue := Color(Colors[tag]) if possible else LINE
	if tag==selected and turn:
		Chart.glow(self,p,Vector2(178,161),Color(hue,0.34))
		_line(ORIGIN+dir*176,p-dir*(r+8),Color(hue,0.5),2.0)
		for h in 3:
			var at := fposmod(t*0.44+h/3.0,1.0)
			_star(ORIGIN+dir*lerpf(179,R-r-8,at),4.4,hue)
		for side: int in [-1,1]:
			var at := p+Vector2(side*(r+18+2*sin(t*3)),0)
			_metal(at,0,11,5,WHITE)
			var a := PI if side<0 else 0.0
			_arc(p,r+12,a-.46,a+.46,WHITE,2.3)
	elif hover=="share %d"%tag:
		_arc(p,r+10,-PI*1.19,PI*.19,WHITE,1.6)
	_badge(p,r,tag,levels[tag],possible)

# The rim describes the pilot's own tier. The readout previews the result
# of merging with the squad, which can be a different tier and stack count.
func _badge(p: Vector2,r: float,tag: int,item: Array,possible := true) -> void:
	var gilded := _advanced(tag,item[0])
	var small := r<40
	var hue := Color(Colors[tag]) if possible else LINE
	var gold := Color("ffce66") if possible else Color("9e855d")
	var edge := gold if gilded else Color("72aaba") if possible else LINE
	draw_circle(p,r+6,BASE,true,-1,true)
	Chart.glow(self,p,Vector2.ONE*r*1.3,Color(hue,0.17))
	_arc(p,r,0,TAU,Color(edge,.63),1.8)
	for side in 2:
		var a := PI*side+.72
		_arc(p,r+3.,a,a+1.68,edge,2.6)
		if gilded: _arc(p,r+7.,a+.36,a+1.39,edge,2.1)
	var z := r*1.46
	draw_texture_rect(Icons[tag],Rect2(p-Vector2.ONE*z*0.5,Vector2.ONE*z),false,hue)
	if not possible: _line(p+Vector2(-r*.6,r*.69),p+Vector2(r*.6,-r*.69),FAINT,2.7)
	var pos := p+Vector2(.0,r+(10. if small else 16.))
	Chart.glow(self,pos,Vector2(145.,70.),BASE)
	deck.num(pos+Vector2(-63.,8.),str(item[1]),25 if small else 32,126.,WHITE if possible else FAINT,CENTER)

func _roster() -> void:
	var x := 1160.0
	var span := 614.0
	var step := span/maxi(1,turns.size()-1)
	for j in turns.size():
		var id: int = turns[j]
		var mark: Dictionary = pilots[id]
		var p := Vector2(x+j*step,709)
		var set_: Array = choices.get(id,[])
		var active := turn==id
		var ink := CYAN if active else (COLD if set_.size()>0 else LINE)
		if j:
			_line(p-Vector2(step-42,0),p-Vector2(42,0),Color(ink,0.67),1.6)
			Chart.chevron(self,p-Vector2(step*0.5,0),6,ink,1.5)
		if active:
			Chart.glow(self,p,Vector2(103,87),Color(ink,0.25))
			_arc(p,44,t*0.2,TAU-0.60+t*0.2,ink,2.6)
			_metal(p-Vector2(0,53),PI/2,10,4,ink)
		if set_.size()>0 and set_[0]>=0:
			_badge(p-Vector2(0,7),34,set_[0],set_.slice(1))
		else:
			Crew.portrait(self,p,id,mark.strategy,32.,Crew.COLORS[id-1],1. if active else .69,mark.frame)
		_label(p.x-97,p.y+89,mark.name,24,WHITE if active else FAINT,194,CENTER)
		if not set_.is_empty():
			var label := _name(set_[0]) if set_[0]>=0 else L.msg("share_dial_skipped")
			_label(p.x-96,p.y+121,label,20,ink,192,CENTER)

func _readout() -> void:
	var x := 1104
	var tint := Color(Colors[selected]) if selected>=0 else COLD
	var here := turn==mine
	if turn==0:
		_reveal(x)
		return
	var title := L.msg("share_dial_your_turn") if here else L.msg("share_dial_their_turn")%pilots[turn].name
	_label(x,192,title,31,CYAN if here else FAINT,688)
	var merge := winners.has(selected)
	if selected>=0:
		var prior: Array = winners.get(selected,[0,0])
		var item := Share.merge(prior,levels[selected])
		var rank := _advanced(selected,item[0])
		deck.title(Vector2(x-2,302),_name(selected),69,336.,WHITE)
		var start := x+362
		var tier := L.msg("share_dial_advanced") if rank else L.msg("share_dial_base")
		if merge: tier = L.msg("share_dial_merged_rank")%tier
		_label(start,257,tier,23,tint,702+x-start)
		_label(start,303,_value(item),34,tint,702+x-start)
		_effect(x,selected,item,rank)
		if merge:
			_label(x,540,L.msg("share_dial_team")%_value(prior),24,FAINT,678)
	else:
		_label(x,302,L.msg("share_dial_empty") if synced else L.msg("share_dial_sync"),56,WHITE,689)
	deck.beam(Vector2(x,340),Vector2(x+693,340),1.8,tint,Color(tint,.0))
	deck.spark(Vector2(x,340),tint)
	if can_confirm():
		var caption := L.msg("share_dial_merge") if merge else L.msg("share_dial_share")
		_action(caption if can_share else L.msg("share_dial_skip"))
	elif synced and here:
		var status := L.msg("share_dial_locked" if locked else "share_dial_other")
		_label(1110,924,status,28,FAINT,680,CENTER)

func _effect(x: int,tag: int,item: Array,rank: bool) -> void:
	var key := Vector2i(tag,item[1])
	if preview_key!=key:
		preview_key = key
		var preview := P.new()
		preview.layers[tag] = item[1]
		preview_lines = Effects.describe(preview,tag)
	var lines := preview_lines
	_label(x+2,390,lines[0],27,WHITE,730)
	if tag in [P.LUCK,P.PAY]: _label(x+2,441,L.msg("share_dial_economy"),23,GOLD,730)
	elif tag==P.SHARE: _label(x+2,441,L.msg("share_dial_departure"),23,CYAN,730)
	elif rank:
		var flags := TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
		var font := Type.body()
		var pt := 24
		while pt>17 and font.get_multiline_string_size(lines[1],HORIZONTAL_ALIGNMENT_LEFT,730,pt,-1,flags).y>86:
			pt -= 1
		draw_multiline_string(font,Vector2(x+2,438),lines[1],HORIZONTAL_ALIGNMENT_LEFT,730,pt,-1,FAINT,flags)

func _reveal(x: int) -> void:
	_label(x,202,L.msg("share_dial_ready"),42,CYAN,695)
	_line(Vector2(x,239),Vector2(x+690,239),Color(COLD,.57),1.25)
	_star(Vector2(x,239),7,COLD)
	if tags.is_empty(): _label(x,369,L.msg("share_dial_empty"),32,FAINT,697)
	for i in tags.size():
		var tag := tags[i]
		var y := 307+i*71
		var item: Array = winners[tag]
		var rank := _advanced(tag,item[0])
		var ink := Color(Colors[tag])
		draw_texture_rect(Icons[tag],Rect2(x,y-40,49,49),false,ink)
		_label(x+66,y,_name(tag),30,WHITE,172)
		_label(x+252,y,L.msg("share_dial_advanced") if rank else L.msg("share_dial_base"),22,ink,123)
		_label(x+392,y,_value(item),27,ink,304,RIGHT)

func _action(caption: String) -> void:
	deck.action(CONFIRM,caption,hover=="send_share",true,GOLD)

func _draw() -> void:
	draw_set_transform(inset)
	Chart.glow(self,Vector2(1470,535),Vector2(833,860),Color("010b1ae3"))
	_header()
	_instrument(Color(Colors[selected]) if selected>=0 else COLD)
	for j in tags.size(): _socket(j)
	_readout()
	_roster()

func _header() -> void:
	deck.heading(15,L.msg("share_dial_title"),GOLD,717.)
