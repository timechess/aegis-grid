extends "res://src/ui/bridge/dossier.gd"

# The heading follows the same localized name as its navigation key.
const BRIEFS:=[
	[MODES[0][0],Msg.bridge_first_body],
	[MODES[1][0],Msg.bridge_deep_body],
	[MODES[2][0],Msg.bridge_auto_body],
	[MODES[3][0],Msg.bridge_ace_body],
	[MODES[4][0],Msg.bridge_range_body],
]
const FLEET_BRIEFS:=[
	[MODES[0][0],Msg.bridge_team_body],
	[MODES[2][0],Msg.bridge_team_auto_body]
]
const RISK_TEXT:=[Msg.bridge_sector_note_1,Msg.bridge_sector_note_2,Msg.bridge_sector_note_3]
const BRIEF_WIDTH:=786.
var brief_clock:=1.
var brief_body:=""
var brief_rows:=PackedStringArray()
var brief_size:=27

# These are optional end-of-line cues, never extra text. Use the complete
# translated paragraph as the source, and reflow if the copy or font changes.
const LINE_ENDS:={
	Msg.bridge_first_body:["迎敌，","改装。","自由编组；","部分协议，"],
	Msg.bridge_deep_body:["推进。","敌群，","执行——","配装。"],
	Msg.bridge_auto_body:["执行，","调度、","操作干扰，"],
	Msg.bridge_ace_body:["波次，","不提供","连战，"],
	Msg.bridge_range_body:["防线","操舵手感"],
	Msg.bridge_team_body:["整备。","残余敌群","拦截；","波次时，"],
	Msg.bridge_team_auto_body:["休整期","联防机制：","拦截，","共享"],
}

func _typeset(body:String,lead:String,rest:String) -> PackedStringArray:
	var rows:=PackedStringArray([lead])
	for cue:String in LINE_ENDS[body]:
		var stop:=rest.find(cue)
		if stop<0:return PackedStringArray()
		rows.append(rest.left(stop+cue.length()))
		rest=rest.substr(stop+cue.length())
	rows.append(rest)
	for row in rows:
		if row.is_empty() or F.get_string_size(row,0,-1,brief_size).x>BRIEF_WIDTH:return PackedStringArray()
	return rows

# Shape on selection only. Respect CJK punctuation, Latin word breaks and
# explicit newlines while keeping the last line above the sector readout.
func brief_lines(body:String) -> PackedStringArray:
	if body==brief_body:return brief_rows
	brief_body=body
	brief_rows.clear()
	brief_size=26 if Copy.english else 27
	var layout:=TextParagraph.new()
	layout.width=BRIEF_WIDTH
	layout.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
	# Let the readiness sentence stand on its own, without changing copy.
	var end:=body.find(". " if Copy.english else "。")+1
	var paragraph:=body
	if end>0 and end<body.length():
		var rest:=body.substr(end).strip_edges()
		if LINE_ENDS.has(body):
			brief_rows=_typeset(body,body.left(end),rest)
			if not brief_rows.is_empty():return brief_rows
		paragraph=body.left(end)+"\n"+rest
	while true:
		layout.clear()
		layout.add_string(paragraph,F,brief_size)
		if layout.get_line_count()<=6 or brief_size<=20:break
		brief_size-=1
	# A full-width paragraph can leave only a few characters at the
	# horizon. Balance short final lines without adding another row.
	var count:=layout.get_line_count()
	while layout.get_line_count()==count:
		brief_rows.clear()
		for i in count:
			var span:=layout.get_line_range(i)
			brief_rows.append(paragraph.substr(span.x,span.y-span.x).strip_edges())
		if count<=1 or layout.width<BRIEF_WIDTH*.88 or layout.get_line_size(count-1).x>=layout.width*.6:break
		layout.width-=brief_size
	return brief_rows

func brief_entry() -> Array:
	if multi:return FLEET_BRIEFS[chosen if page=="multi" else int(mode==Voyage.Mode.AUTO)]
	return BRIEFS[chosen if page=="solo" else mode]

func reading_head(subject:String,s:int,total:int) -> Vector2:
	var p:=(Vector2(850.,209.)+view*Vector2(10.,6.)).round()
	var text_:=localize(subject)
	var ink:=Color("9cbdcf")
	# The short CJK section name is a vertical margin note, set upright.
	# English keeps its own horizontal baseline.
	if Copy.english:
		draw_string(index_font,p+Vector2(0.,8.),text_.to_upper(),0,-1,22,ink)
	else:
		for j in text_.length():
			draw_string(F,p+Vector2(1.,19.+23.*j),text_[j],0,-1,21,ink)
	var pos:=p+Vector2(BRIEF_WIDTH-128.,77.)
	draw_string(figures,pos,"%02d"%(s+1),0,-1,66,Color(Lit,.89))
	draw_line(pos+Vector2(76.,4.),pos+Vector2(92.,-44.),Color(Lit,.6),1.8,true)
	draw_string(figures,pos+Vector2(95.,0.),"%02d"%total,0,-1,32,ink)
	return p

func exercise() -> void:
	var data:=brief_entry()
	var s:=chosen if page in ["solo","multi"] else (int(mode==Voyage.Mode.AUTO) if multi else mode)
	var p:=reading_head(Msg.bridge_crew if multi else Msg.bridge_drill,s,2 if multi else BRIEFS.size())
	var headline:=localize(data[0])
	if Copy.english:headline=headline.to_upper()
	var face:Font=deck_english if Copy.english else Faces.legend(headline)
	var point:=Copy.fitted(face,headline,BRIEF_WIDTH-206.,83)
	var lines_:=brief_lines(localize(data[1]))
	# The opening sentence announces readiness. Keep the actual briefing
	# when there is no qualifying build for a sortie.
	var locked:bool=not multi and s==Voyage.Mode.RUSH and flow.session.trial_builds.is_empty()
	if locked:lines_=lines_.slice(1)
	var k:=1. if prefs.steady else brief_clock
	var alpha:=smoothstep(.0,.59,k)
	var anchor:=p+Vector2(0.,89.) if Copy.english else p+Vector2(48.,80.)
	draw_string(face,(anchor+Vector2(19.*(1.-alpha),0.)).round(),headline,0,-1,point,Color(Frost,alpha))
	var leading:=46.
	for i in lines_.size():
		var delay:=.10+.35*i/maxi(1,lines_.size()-1)
		var t:=smoothstep(delay,delay+.54,k)
		var ink:=Color("9fd6eb") if i==0 and not locked else Color("d7e3ed")
		var y:=150.+i*leading if locked else (150. if i==0 else 211.+(i-1)*leading)
		draw_string(F,(p+Vector2(14.*(1.-t),y)).round(),lines_[i],0,-1.,brief_size,Color(ink,t))
	if page=="mission" and mode!=Voyage.Mode.RUSH:
		var hue:Color=SECTOR_COLORS[category]
		var q:=p+Vector2(0.,491.)
		for j in 3:
			var h:=7.+5.*j
			var u:=q+Vector2(9.*j,0.)
			draw_line(u,u-Vector2(0,h),hue if j<=category else Color(Dim,.36),4.8,true)
		label(q.x+44.,q.y,RISK_TEXT[category],24,hue,611.)

func manifest() -> void:
	var saved:Dictionary=flow.session.profile(mode).progress
	var subject:String=MODES[mode][0]
	var info:=""
	if page=="confirm" and confirmation=="lesson":
		subject=Msg.bay_first_sortie
		info=Msg.bay_seven_flight_lessons
	elif not saved.is_empty():
		info=Modes.progress(saved)
		if mode!=Voyage.Mode.RUSH:info=Copy.t(COURSE_LEVELS[saved.difficulty])+"    /    "+info
		if page=="confirm":
			if confirmation=="rescue":
				subject=Msg.bay_rescue_pending
				info+="    "+Lex.legend("rescue_02d")%saved.rescues
			else:subject=Msg.bay_replace_progress
	var p:=Vector2(138.,270.)+near_plane()
	label(p.x,p.y,subject,43,Frost,477)
	label(p.x,p.y+67.,info,26,Pale,476)
	exercise()

const Strategies:=preload("res://src/build/Strategies.gd")
const Pennant:=preload("res://src/ui/StrategyMarks.gd")
const Readout:=preload("res://src/ui/bridge/TrialReadout.gd")

func destination() -> void:
	if mode!=Voyage.Mode.RUSH:
		_level_dial()
		exercise()
	elif trial_count()==0:
		var no_history:bool=flow.session.archive.reports().is_empty() and flow.session.profile(Voyage.Mode.AUTO).reports().is_empty()
		var p:=difficulty_stop(0)
		dot(p,Color("071829"),41.)
		arc(p,35.,.0,TAU,Color(Dim,.65),1.5)
		glyph(p,"m3",Dim,.91)
		label(p.x-481.,p.y-24.,Msg.clear_records_no_clears_yet if no_history else Msg.bridge_trial_incompatible,36,Pale,416.,2)
		label(p.x-481.,p.y+37.,Msg.bridge_trial_required,21,Dim,416.,2)
		exercise()
	else:
		_trial_dial()

func _trial_dial() -> void:
	var selected:int=flow.session.selection
	var sigil:=trial.emblems[selected]
	var total:int=flow.session.trial_builds.size()
	var q:=near_plane()
	var mid:=Formation.CENTER+q
	var tone:=Readout.hue(sigil.lead)
	var title_y:=mid.y-367.
	var title:=localize(Msg.bridge_trial_builds)
	if Copy.english:title=title.to_upper()
	var face:Font=deck_english if Copy.english else Faces.legend(title)
	var pt:=Copy.fitted(face,title,424.,52)
	var width:=face.get_string_size(title,0,-1,pt).x
	tag(mid.x-width*.5,title_y+pt*(.35 if Copy.english else .39),title,pt,Frost,-1.,0,face)
	var half:=width*.5+40.
	for sign_:int in [-1,1]:
		var h:=Vector2(mid.x+sign_*half,title_y)
		var side:=Vector2.RIGHT*sign_
		beam(h,h+side*157.,1.45,Color(Lit,.62),Color(Lit,0.))
		draw_line(h-side*12.+Vector2.DOWN*5.,h+side*3.-Vector2.DOWN*10.,SIGNAL,3.,true)
	# Each side of the projected field settles independently on entry.
	var open:=1. if prefs.steady else smoothstep(.0,.276,tick-spread_at)
	var settle:=1. if prefs.steady else smoothstep(.0,.186,tick-trace)
	var lift:=ignition_depth()
	halo(mid,1086.,868.,Color(Ice,.074))
	_trial_guides(mid,open)
	for j in trial_count():
		if j!=selected:_emblem(j,false,open,settle,lift)
	_emblem(selected,true,open,settle,lift)
	var fit:Dictionary=flow.session.trial_builds[selected]
	_trial_hull(fit,sigil,tone,settle,lift)
	_trial_gear(fit,settle)
	if trial_latched():
		tag(mid.x-320.,mid.y+419.,localize(Msg.ace_advance),24,Ice,640.,1)
	if total<=1:return
	# The limb arrives below the index. Let its bright edge pass first.
	var opacity:=1. if prefs.steady else smoothstep(.235,.339,tick-enter_time)
	var nav:=mid+Vector2(0.,361.)
	var w:=70.
	tag(nav.x-w-16.,nav.y+9.,"%02d"%(flow.session.selection+1),31,Color(Frost,opacity),w,2,figures)
	tag(nav.x+16.,nav.y+9.,"%02d"%total,31,Color(Dim,opacity),w,0,figures)
	line(nav.x-5.,nav.y+11.,nav.x+5.,nav.y-11.,Color(Dim,.81*opacity),1.7)

func _trial_guides(mid:Vector2,open:float) -> void:
	# Extend only the four outer tangents of the actual arrangement.
	for x:int in [-1,1]:
		for y:int in [-1,1]:
			var normal:=Vector2(x,y).normalized()
			var edge:=0.
			for pos:Vector2 in trial.centers:
				edge=maxf(edge,(pos-Formation.CENTER).dot(normal))
			var a:=mid+normal*(edge+trial.radius*.71+13.)
			var along:=normal.orthogonal()
			# Fade each ray before it can cross the caption or readout.
			var length_x:=minf(267.,(433.-absf(a.x-mid.x))*sqrt(2.))*open
			var length_y:=minf(267.,(324.-absf(a.y-mid.y))*sqrt(2.))*open
			if along.y*y<0.:along=-along
			beam(a-along*length_x,a,1.3,Color(Ice,.0),Color(Ice,.28))
			beam(a,a+along*length_y,1.3,Color(Ice,.28),Color(Ice,.0))
			var u:=.46+.31*sin(anim*.82+x+y)
			var rider:=a+along*lerpf(-length_x,length_y,u)
			draw_line(rider-along*13.,rider+along*13.,Color(Lit,.61*open),1.55,true)

func _emblem(slot:int,on:bool,open:float,settle:float,lift:float) -> void:
	var e:=trial.emblems[slot]
	var id:="fit"+str(slot)
	var pin:=trial_pin(slot)
	var radius_:=trial.radius
	var poly:=PackedVector2Array()
	for axis:Vector2 in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
		poly.append(pin+axis*radius_)
	buttons.append([Rect2(pin-Vector2.ONE*radius_,Vector2.ONE*radius_*2.),id,poly])
	var reach:=(pin-Formation.CENTER-near_plane()).length()/360.
	var seat:=smoothstep(reach*.32,1.,open)
	var p:=Formation.CENTER+near_plane()
	p=p.lerp(pin,.78+.22*seat)
	var seal:=lock_depth()
	var hue:=Readout.hue(e.lead)
	if on:hue=hue.lerp(TEAL,seal*.79)
	var pressed:=armed==id
	var kick:=sin(PI*settle) if on else 0.
	var r:=(radius_-5.)*(.85+.15*seat)
	if on:r+=4.+4.*kick+lift*6.-float(pressed)*6.
	var a:=1. if on else (1.-.84*lift)*(1.-seal*(.46))
	var accent:=hue.lerp(Frost,.13 if on else .01)
	var north:=p+Vector2.UP*r
	var west:=p+Vector2.LEFT*r
	var east:=p+Vector2.RIGHT*r
	var south:=p+Vector2.DOWN*r
	var edge:=Color(hue,(.7 if on else .42)*a)
	var base:=Color("071323",.89*a)
	var face:=PackedVector2Array([north,east,south,west])
	var tint:=.46+seal*.22 if on else .155
	var glass:=base.lerp(Color(hue,.95*a),tint+lift*.16)
	draw_polygon(face,PackedColorArray([glass,base.lerp(glass,.49),base,base.lerp(glass,.24)]))
	# A polished upper edge and a darker face under the digits.
	var bevel:=4. if on else 2.3
	var corners:=PackedVector2Array([west,north,east,east-Vector2(bevel,0.),north+Vector2(0.,bevel),west+Vector2(bevel,0.)])
	var rim_:=Color(accent,(.43 if on else .14)*a)
	draw_colored_polygon(corners,rim_)
	var cut:=p+Vector2(0.,r*.304)
	var base_ink:=Color(hue.lerp(Ink,.27),a*.39) if on else Color(Ink,a*.45)
	var flank:=Vector2(.696*r,0.)
	draw_polygon(PackedVector2Array([cut-flank,cut+flank,south]),PackedColorArray([base_ink,base_ink,Color(hue,(.86 if on else .21)*a)]))
	draw_polyline(PackedVector2Array([west,north,east]),edge,1.9 if on else 1.46,true)
	draw_polyline(PackedVector2Array([west,south,east]),Color(edge,.75*a if on else .25*a),1.5,true)
	if on:
		halo(p,r*3.2,r*2.41,Color(hue,.19+lift*.46))
		var offset:=r+2.+12.*(1.-settle)-seal*2.
		if seal>0.:
			diamond(p,r-7.,Color(hue,.75*seal),false)
		for axis:Vector2 in [Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT]:
			var tip:=p+axis*offset
			var l:=axis.orthogonal()
			var d:=r*(.24+.12*kick+.26*seal)
			var ink:=Frost if axis.y==0. else SIGNAL
			draw_polyline(PackedVector2Array([tip-(axis+l)*d,tip,tip-(axis-l)*d]),ink,3.37,true)
		var scanner:=fposmod(anim*.38,1.)
		var spark:=west.lerp(north,scanner)
		if not prefs.steady:shine(spark,Color(Frost,.8*sin(scanner*PI)),2.5)
	var sz:=roundf(r*(.84 if on else .78))
	var c:=(p-Vector2(0.,r*.137)).round()
	var fade:=1.-smoothstep(.0,.5,seal) if on else 1.
	sz*=.69+.31*fade
	if fade>.001:
		if e.lead>=0:
			draw_texture_rect(Badges[e.lead],Rect2(c-Vector2.ONE*sz*.5,Vector2.ONE*sz),false,Color(accent,fade*a if on else .87*a))
		else:
			glyph(c,"m3",Color(Pale,a*fade),sz/65.)
	if on:_launch_mark(c,r,seal,hue)
	var size_:=clampi(roundi(r*.334),25,49)
	if e.total>=10000:size_=mini(size_,roundi(r*.265))
	tag(p.x-r*.56,roundf(p.y+r*.586),str(e.total),size_,Color(Frost if on else Pale,a),r*1.12,1,figures)

# Two swept wings lock onto a common nose. Their exhaust is aligned with
# the ship on the left; the numeric stack total never moves out of its seat.
func _launch_mark(c:Vector2,r:float,seal:float,tone:Color) -> void:
	var f:=smoothstep(.18,.95,seal)
	if f<=.001:return
	var axis:=Vector2.UP
	var size_:=r*.92
	var p:=c+axis*size_*.015
	var depth:=.47+.53*f
	var apex:=p+axis*(.53*size_*depth)
	for side:int in [-1,1]:
		var right:=Vector2.RIGHT*side
		var offset:=right*size_*.245*(1.-f)
		var top:=apex+right*size_*.017+offset
		var wing:=p+(right*.428-axis*.33)*size_*depth+offset
		var engine:=p+(right*.053-axis*.136)*size_*depth+offset
		var crease:=p+(right*.176-axis*.043)*size_*depth+offset
		var fin:=PackedVector2Array([top,wing,crease,engine])
		draw_polygon(fin,PackedColorArray([Color(Frost,f),Color(tone.lerp(Frost,.62),f),Color(Frost,f),Color(Frost,.91*f)]))
		draw_line(top,wing,Color(Frost,f),1.5,true)
		beam(engine,engine-axis*size_*.25,2.,Color(Lit,f),Color(tone,0.))
	var length:=.215+.046*sin(anim*4.)
	var flame:=p-axis*.191*size_
	draw_colored_polygon(PackedVector2Array([flame-Vector2.RIGHT*size_*.067,flame+Vector2.RIGHT*size_*.067,flame-axis*size_*length]),Color(SIGNAL,f))
	if not prefs.steady:shine(apex,Color(Frost,sin(PI*f)),r*.054)

func _trial_hull(fit:Dictionary,e:Formation.Emblem,hue:Color,settle:float,lift:float) -> void:
	var shift:=near_plane()
	var station:=Vector2(309.,286.)+shift
	var pitch:=0. if prefs.steady else (.036*sin(anim*.78)+.062*view.x)
	var turn:=.78+pitch+.056*float(e.lead%6-2)-.27*(1.-settle)+.32*lift
	var charge:=lock_depth()
	turn=lerpf(turn,0.,charge)
	var axis:=Vector2.UP.rotated(turn)
	var craft:=station+axis*(lift*57.-24.*(1.-settle)-10.*charge)
	var projection_color:=hue.lerp(Lit,.48)
	halo(station,672.,536.,Color(projection_color,.15))
	# The illuminated lengths add up to the stack total on the emblem.
	var bearing_:=turn-PI*.5
	arc(station,159.,.0,TAU,Color(Lit,.19),1.33)
	arc(station,166.,.0,TAU,Color(Lit,.12),2.82)
	if e.total>0:
		var theta:=bearing_
		for t:int in e.protocols:
			var fraction:=float(fit.layers[t])/e.total
			var end:=theta+TAU*fraction
			var gap:=minf(.024,fraction*.41)
			if fraction>0.:
				arc(station,166.,theta+gap,end-gap,Color(Readout.hue(t),.83),3.11)
			theta=end
	for side:int in [-1,1]:
		var p:=station+axis*(side*166.)
		draw_line(p-axis*8.,p+axis*8.,Color(Pale,.93),2.,true)
	for side:int in [-1,1]:
		var engine:=craft+Vector2(8.5*side,29.).rotated(turn)*3.01
		beam(engine,engine-axis*(101.+lift*69.+6.*charge),2.6+1.9*charge,Color(projection_color,.83),Color(Ice,.0))
	hull(0,craft,3.01,phase,turn,.12+.41*(1.-settle)+.4*lift)
	var x:=114.+shift.x
	var base:=529.+shift.y
	var plan:int=fit.strategy
	if plan:
		Pennant.paint(self,plan,Vector2(x+36.,base-12.),72.,Frost,fit.frame)
	var text_:=localize(Strategies.CARDS[plan].name if plan else Msg.voyage_ace_trial)
	if Copy.english:text_=text_.to_upper()
	var face:Font=deck_english if Copy.english else Faces.legend(text_)
	var pt:=Copy.fitted(face,text_,321. if plan else 406.,43)
	tag(x+(91. if plan else 0.),base+3.,text_,pt,Frost,-1.,0,face)
	Readout.protocols(self,Vector2(x,base+71.),fit,e,projection_color)

func _trial_gear(fit:Dictionary,settle:float) -> void:
	var origin:=Vector2(1427.,193.)+near_plane()
	Readout.equipment(self,origin,fit,Lit,false,roundf((1.-settle)*11.))

func _level_dial() -> void:
	for j in stops():
		var p:=difficulty_stop(j)
		var id:="level"+str(j)
		var hi:=area(thumb_sector(j),id)
		var on:=j==category
		var title:String=COURSE_LEVELS[j]
		_inscription(p,[title,Copy.t(title),id],j,1. if on else (.36 if hi else 0.),on)
	# Leave a continuous capture zone between the three curved stops.
	var a:=difficulty_stop(0)
	var b:=difficulty_stop(2)
	area(Rect2(144.,a.y-63.,maxf(a.x,b.x)-82.,b.y-a.y+126.),"lever")
