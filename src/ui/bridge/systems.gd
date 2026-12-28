extends "res://src/ui/bridge/bay.gd"
var audio_pos:=1.
var rail_tab:=0
var pad_focus:=""
func display_values() -> Array[String]:
	var d:=draft
	var size:=Pref.SIZES[d.resolution] as Vector2i
	var native:=d.native_resolution()
	return [
		Lex.line("settings_english",d.english),
		Lex.line("settings_fullscreen" if d.fullscreen else ("settings_in_page" if OS.has_feature("web") else "settings_windowed"),d.english),
		Lex.line("settings_native",d.english) if native else "%d × %d"%[size.x,size.y],
		Lex.line("settings_reduced" if d.steady else "settings_full",d.english),
		Lex.line("settings_performance" if d.economy else "settings_full_detail",d.english),
	]

func equipment() -> void:
	var d:=draft
	var prefs_tab:=rail_tab==0
	if digit<0:digit=5
	var active_row:=posmod(digit,Settings.BIND)
	var muted:=d.muted or (active_row==6 and d.music_off)
	var level:=0. if muted else float(d.levels[clampi(active_row-5,0,3)])*.01
	var opts:=display_values()
	var c:=hub
	var labels:=Settings.FIELDS if prefs_tab else Settings.ACTIONS
	var title:=Lex.line(labels[active_row],d.english)
	var dial_flag:=prefs_tab and active_row>=Settings.MASTER and active_row<=Settings.VOICE
	keycap(118,453,160,Msg.systems_a_v,"av",prefs_tab,23)
	keycap(118,557,160,Msg.systems_input,"controls",not prefs_tab,23)
	keycap(118,723,160,Msg.settings_defaults,"default",pad_focus=="default",21)
	tag(c.x-177,c.y-225,Lex.legend("bus_02d")%(active_row+1),16,Ice,354,1,mono)
	tag(1210,252,Lex.legend("system")+(Lex.legend("audiovisual") if prefs_tab else Lex.legend("pilot_control")),18,Ice)
	rule(1210,275,534,Dim)
	var a:=.74*PI
	var extent:=1.52*PI
	var v:=a+extent*audio_pos
	if dial_flag:
		# A second grip inside the lens changes the current audio channel.
		area(Rect2(c-Vector2(233,218),Vector2(466,439)),"gain")
		arc(c,204.,a,a+extent,Color(Ice,.21),5.)
		arc(c,208.,a,a+extent,Color(Ice,.42))
		if audio_pos>.001:
			arc(c,204.,a,v,Ice,4.)
			arc(c,191.,maxf(a,v-.41),v,Color(iceblue,.33),11.)
		for j in 101:
			var n:=Vector2.from_angle(a+j*extent/100.)
			draw_line(c+n*213.,c+n*(226. if j%10==0 else 218.),Lit if j*.01<=audio_pos else Line,1.45,true)
		var tip:=c+Vector2.from_angle(v)*204.
		shine(tip,Frost,5.)
		dot(tip,Ink,2.4)
		if muted:tag(c.x-179,c.y+12,Lex.legend("mute"),74,Frost,358,1,heavy)
		else:
			tag(c.x-179,c.y+12,"%03d"%roundi(level*100.),95,Frost,358,1,heavy)
			tag(c.x+109,c.y+9,"%",26,Lit,-1,0,head)
		# Audio response test curve, driven by the three trim levels.
		for k in 3:
			var wave:=PackedVector2Array()
			for j in 154:
				var u:=float(j)/153.
				var y:=c.y+72+sin(PI*u)*level*(18.*sin(19*u+anim*2.5+k*.23)+13*cos(33.*u-anim*1.7+.25*k)+7.*sin(66.*u+anim*4.+.53*k))
				wave.append(Vector2(c.x-157.+314.*u,y))
			draw_polyline(wave,Color(Ice,1.-k*.34),1.54,true)
		label(c.x-133,c.y-105,title,27,Lit,266,1)
		tag(c.x-133,c.y+210,[Lex.legend("master"),Lex.legend("music"),Lex.legend("effects"),Lex.legend("voice")][active_row-5],17,Lit,266,1,small)
	elif active_row==Settings.CAPTIONS and prefs_tab:
		for i in 2:
			var dir_:=1. if i==0 else -1.
			var x0:=c.x-151.*dir_
			var y0:=c.y-111.*dir_-22.
			stroke([x0+dir_*44,y0,x0,y0,x0,y0+dir_*40],Lit,2.4)
		tag(c.x-116,c.y,Lex.legend("captions"),78,Dim if d.captions_off else Frost,232,1,heavy)
		label(c.x-171,c.y+58,Settings.audio_option(active_row,d),24,Ice,342,1)
		label(c.x-171,c.y+192,title,24,Lit,342,1)
	elif prefs_tab:
		if active_row in [1,2]:
			for sign_:int in [-1,1]:
				for side:int in [-1,1]:
					var p:=c+Vector2(sign_*183,side*107)-Vector2(0,32)
					stroke([p.x-sign_*72,p.y,p.x,p.y,p.x,p.y-side*37],Lit,2.8)
			for n in 8:
				line(c.x-132+n*33,c.y,c.x-132+n*33,c.y-55,Color(Ice,.15+.1*n),19.)
			tag(c.x-170,c.y+50,"16   /   9",18,Ice,340,1,mono)
		elif active_row==0:
			project_globe(c-Vector2(0,29),121,0)
		else:
			hull(0,c-Vector2(0,19),2.41,1.,.0,0. if d.steady else .29+.24*sin(tick*3.))
			reticle(c-Vector2(0,19),113.)
		var value:String=Settings.audio_option(active_row,d) if active_row==Settings.ASSISTANT else opts[active_row]
		label(c.x-225,c.y+150,value,33,Pale,450,1)
		label(c.x-171,c.y+201,title,23,Lit,342,1)
	else:
		hull(0,c+Vector2(0,-54),2.6,1.,0,.0)
		var name_:String=Pref.caption(d.keys[active_row],d.english)
		var w:=minf(311.,maxf(143.,F.get_string_size(name_,0,-1,27).x+61.))
		keycap(c.x-w*.5,c.y+104,w,Msg.settings_listening if capture.action>=0 else name_,"opt"+str(active_row+Settings.BIND),true,27)
		label(c.x-178,c.y+187,title,24,Lit,356,1)
	for j in labels.size():
		var id:="opt"+str(j+Settings.BIND*rail_tab)
		var disabled:=prefs_tab and j==2 and d.native_resolution()
		var adv:=not disabled and j==active_row and pad_focus==""
		var theta:=option_angle(j,not prefs_tab)
		var n:=Vector2.from_angle(theta)
		var p:=c+n*466.
		var x:=p.x+33.
		var y:=p.y+6.
		var half:=25. if prefs_tab else 32.
		var hit:=not disabled and area(Rect2(p.x-12.,p.y-half,1745.-p.x+12.,half*2.),id)
		var col:=Pale if adv or hit else Color("9cb8cc")
		if disabled: col=Dim
		diamond(p,6.,Ice if adv else Dim,adv)
		line(p.x+10,p.y,x-7,p.y,Ice if adv else Line)
		label(x,y,Lex.line(labels[j],d.english),24,col,1429.-x)
		if adv:
			rule(x,y+17,1745.-x,Color(Ice,.68))
			halo(p,27,27,Color(Ice,.53))
		if not prefs_tab:
			label(1436,y,Msg.systems_bind_a_new_key if capture.action==j else Pref.caption(d.keys[j],d.english),24,Ice if adv else Dim,298,2)
		elif j<Settings.MASTER or j in [Settings.CAPTIONS,Settings.ASSISTANT]:
			var value:String=opts[j] if j<Settings.MASTER else Settings.audio_option(j,d)
			if disabled:label(1440,y,value,23,Dim,295,2)
			else:label(1440,y,"‹    "+value+"    ›",23,Ice if adv else Lit,295,2)
		else:
			var off:=d.muted or (j==6 and d.music_off)
			for z in 24:
				var b:=1452.+z*8.2
				line(b,y,b+2.4,y-14,Ice if not off and z<float(d.levels[j-5])*.24 else Line,4.)
			tag(1641,y,Lex.legend("off") if off else "%d%%"%d.levels[j-5],21,Lit,93,2,mono)
	if warning!="":label(1188,883,warning,19,Ice,550,1)
	keycap(1195,936,243,Msg.relay_console_cancel,"back",pad_focus=="back")
	keycap(1487,936,252,Msg.settings_apply,"apply",pad_focus in ["","apply"])
	if pad_focus=="apply":rule(1509,971,207,Ice,2.)
var drum_next:=0.
var drum_pos:=0.
var drum_speed:=0.
func wind(delta:float) -> void:
	var steps:=ceili(delta/.008)
	if prefs.steady or steps==0:
		drum_pos=drum_next
		drum_speed=0.
		return
	for j in steps:
		var dt:=delta/steps
		drum_speed+=((drum_next-drum_pos)*511.-drum_speed*36.)*dt
		drum_pos+=drum_speed*dt
func drum_select(which:int) -> void:
	var new:=posmod(which,RELEASES.size())
	if item==new:return
	var half:=RELEASES.size() >> 1
	var diff:=posmod(new-item+half,RELEASES.size())-half
	drum_next+=float(diff)
	trace=tick
	item=new
	sfx.play("scan",-1.2,.82 if diff>0 else 1.26)
func spindle(c:Vector2) -> void:
	var glow:=Color(iceblue,.17)
	var scale_h:=.396
	var field:=207.
	var separation:=field*sin(scale_h)
	for side:int in [-1,1]:
		var strip:=c.x+side*193.
		for k in range(-15,16):
			var t:=fposmod(k-drum_pos*6.+15.5,31.)-15.5
			var a:=t*scale_h/6.
			var y:=c.y+field*sin(a)
			var x:=strip-side*14.*(1.-cos(a))
			var value:=cos(a)
			line(x,y,x-side*16.*value,y,Color(Dim,value*.54),3.*value)
		var a:=c+Vector2(side*11.,0.)
		var b:=c+Vector2(side*242.,0.)
		beam(a,b,68,glow,Color(iceblue,.0))
		var x:=c.x+side*211.
		var y:=c.y
		stroke([x+10*side,y-13,x-4*side,y,x+10*side,y+13],Ice,2.3)
		shine(Vector2(x,y),Ice,2.8)
		for k:int in [-1,1]:
			beam(Vector2(c.x,c.y+k*36.),Vector2(x,c.y+k*36.),1.54,Color(Ice,.79),Color(Ice,.23))
	for j in range(-3,4):
		var logical:=roundi(drum_pos)+j
		var d:=logical-drum_pos
		if absf(d)>2.49:continue
		var k:=posmod(logical,RELEASES.size())
		var a:=d*scale_h
		var y:=c.y+sin(a)*field
		var alpha:=(1.-smoothstep(1.8,2.49,absf(d)))
		var z:=cos(a)
		var over:=area(Rect2(c.x-170,y-separation*z*.45,340,separation*z*.92),"note"+str(k))
		var f:=pow(z,16.)
		var ink:=Color(Dim.lerp(Frost,f),alpha*(.51+.49*f))
		if over:ink=Lit
		var scale_:=Vector2(.85+.15*z,lerpf(.23,1.,z))
		draw_set_transform(Vector2(c.x,y),0.,scale_)
		tag(-163,17,"V "+str(RELEASES[k][0]),49,ink,326,1,head)
	draw_set_transform(Vector2.ZERO)
	for i in 2:
		var y:=i*186.+493.
		keycap(136,y,118,Msg.systems_previous if i==0 else Msg.systems_next,"note"+str(posmod(item-1+i*2,RELEASES.size())),false,21)
func notes() -> void:
	var c:=hub
	var f:=1. if prefs.steady else smoothstep(.0,.315,tick-trace)
	# Five visible detents on an endless service drum. The read head stays on the same line.
	tag(c.x-142,c.y-223,Lex.legend("revision"),18,Ice,284,1,small)
	var cur:=posmod(item,RELEASES.size())
	spindle(c)
	var entry:Array=RELEASES[cur]
	tag(c.x-141,c.y+235,"%02d    /    %02d"%[item+1,RELEASES.size()],17,Lit,282,1,mono)
	draw_set_transform(Vector2(0,(1.-f)*19.))
	var left:=1222.
	side_title(entry[1],Lex.legend("ag_syslog")+str(entry[0]),left,290.)
	if entry[0]=="0.10.0":
		var y:=373.
		for key: String in ["systems_cockpit","systems_formations","systems_protocols"]:
			label(left,y,Lex.line(key,Copy.english),26,Ice)
			y=paragraph(left,y+39,Lex.line(key+"_body",Copy.english),554,22)+12.
	elif entry[0]=="0.9.2":
		for j in range(1,4):
			label(left,282+j*136,MODES[j][0],28,Ice)
			paragraph(left,334+j*136,Copy.t(Modes.COPY[j]),554,24)
	elif entry[0]=="0.9.3":
		label(left,416,Lex.line("systems_strategy_and_difficulty",Copy.english),26,Ice)
		paragraph(left,465,Lex.line("systems_review_the_available_factions_then_choose",Copy.english),550,24)
		label(left,645,Lex.line("systems_loadout_and_fleet",Copy.english),26,Ice)
		paragraph(left,694,Lex.line("systems_the_database_now_contains_modules_in",Copy.english),550,24)
	else:paragraph(left,451,Copy.t(entry[2]),548,27)
	tape_marks(left,908,245,item*19+3)
	tag(left+265,908,Lex.legend("end_of_record"),15,Dim,274,2,mono)
	draw_set_transform(Vector2.ZERO)
