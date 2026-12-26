extends "res://src/ui/bridge/bay.gd"
var audio_pos:=1.
var rail_tab:=0
var pad_focus:=""
var gain_drag:=false
func equipment() -> void:
	var d:=draft
	var prefs_tab:=rail_tab==0
	if digit<0:digit=5
	var active_row:=posmod(digit,8)
	var muted:=d.muted or (active_row==6 and d.music_off)
	var level:=0. if muted else float(d.levels[clampi(active_row-5,0,2)])*.01
	var opts:=["English" if d.english else "简体中文","全屏" if d.fullscreen else "窗口","%d × %d"%[Pref.SIZES[d.resolution].x,Pref.SIZES[d.resolution].y],"减弱" if d.steady else "标准","精简" if d.economy else "完整"]
	if d.fullscreen or OS.has_feature("web"):
		opts[2]="Native" if d.english else "桌面分辨率"
	var c:=hub
	var labels:=Settings.FIELDS if prefs_tab else Settings.ACTIONS
	var title:String=labels[active_row][int(d.english)]
	var dial_flag:=prefs_tab and active_row>=5
	keycap(118,453,160,"视听","av",prefs_tab,23)
	keycap(118,557,160,"操控","controls",not prefs_tab,23)
	keycap(118,723,160,"恢复默认","default",pad_focus=="default",21)
	tag(c.x-177,c.y-225,"BUS   /   %02d"%(active_row+1),16,Ice,354,1,mono)
	tag(1210,252,"SYSTEM   /   "+("AUDIOVISUAL" if prefs_tab else "PILOT CONTROL"),18,Ice)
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
		if muted:tag(c.x-179,c.y+12,"MUTE",74,Frost,358,1,heavy)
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
		tag(c.x-133,c.y+210,["MASTER","MUSIC","EFFECTS"][active_row-5],17,Lit,266,1,small)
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
		label(c.x-225,c.y+150,opts[active_row],33,Pale,450,1)
		label(c.x-171,c.y+201,title,23,Lit,342,1)
	else:
		hull(0,c+Vector2(0,-54),2.6,1.,0,.0)
		var name_:String=Pref.caption(d.keys[active_row],d.english)
		var w:=minf(311.,maxf(143.,F.get_string_size(name_,0,-1,27).x+61.))
		keycap(c.x-w*.5,c.y+104,w,"等待输入" if capture>=0 else name_,"opt"+str(active_row+8),true,27)
		label(c.x-178,c.y+187,title,24,Lit,356,1)
	for j in 8:
		var id:="opt"+str(j+8*rail_tab)
		var adv:=j==active_row and pad_focus==""
		var theta:=(j-3.5)*.177
		var n:=Vector2.from_angle(theta)
		var p:=c+n*466.
		var x:=p.x+33.
		var y:=p.y+6.
		var hit:=area(Rect2(p.x-12.,p.y-31.,1745.-p.x+12.,64.),id)
		var col:=Pale if adv or hit else Color("9cb8cc")
		diamond(p,6.,Ice if adv else Dim,adv)
		line(p.x+10,p.y,x-7,p.y,Ice if adv else Line)
		label(x,y,labels[j][int(d.english)],24,col)
		if adv:
			rule(x,y+17,1745.-x,Color(Ice,.68))
			halo(p,27,27,Color(Ice,.53))
		if not prefs_tab:
			label(1436,y,"按下新按键" if capture==j else Pref.caption(d.keys[j],d.english),24,Ice if adv else Dim,298,2)
		elif j<5:
			label(1440,y,"‹    "+str(opts[j])+"    ›",23,Ice if adv else Lit,295,2)
		else:
			var off:=d.muted or (j==6 and d.music_off)
			for z in 24:
				var b:=1452.+z*8.2
				line(b,y,b+2.4,y-14,Ice if not off and z<float(d.levels[j-5])*.24 else Line,4.)
			tag(1641,y,"OFF" if off else "%d%%"%d.levels[j-5],21,Lit,93,2,mono)
	if warning!="":label(1188,883,warning,19,Ice,550,1)
	keycap(1195,936,243,"取消","back",pad_focus=="back")
	keycap(1487,936,252,"应用","apply",pad_focus in ["","apply"])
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
	var diff:=posmod(new-item+2,RELEASES.size())-2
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
		keycap(136,y,118,"上卷" if i==0 else "下卷","note"+str(posmod(item-1+i*2,RELEASES.size())),false,21)
func notes() -> void:
	var c:=hub
	var f:=1. if prefs.steady else smoothstep(.0,.315,tick-trace)
	# Five detents on an endless service drum. The read head stays on the same line.
	tag(c.x-142,c.y-223,"REVISION",18,Ice,284,1,small)
	var cur:=posmod(item,RELEASES.size())
	spindle(c)
	var entry:Array=RELEASES[cur]
	tag(c.x-141,c.y+235,"%02d    /    %02d"%[item+1,RELEASES.size()],17,Lit,282,1,mono)
	draw_set_transform(Vector2(0,(1.-f)*19.))
	side_title(entry[1],"AG   /   SYSLOG      "+str(entry[0]),1191.,290.)
	if cur==1:
		for j in range(1,4):
			label(1190,282+j*136,MODES[j][0],28,Ice)
			paragraph(1190,334+j*136,Modes.COPY[j],554,24)
	elif cur==0:
		label(1190,416,"Strategy and difficulty" if Copy.english else "策略与难度",26,Ice)
		paragraph(1190,465,"Review the available factions, then choose one of 21 strategies. Extreme and Ace are available in solo manual flight." if Copy.english else "开局先查看本局阵营，再从 21 项策略中选一项。单人星轨协议开放极限和王牌难度。",550,24)
		label(1190,645,"Loadout and fleet" if Copy.english else "装配与联机",26,Ice)
		paragraph(1190,694,"The database now contains 148 modules. In a fleet, pilots draft in random order. Each turn lasts 30 seconds with one pass on your first turn." if Copy.english else "插件从 129 款增至 148 款。联机策略按随机顺序轮选，每人有 30 秒，首次选择可以让选一次。",550,24)
	else:paragraph(1190,451,entry[2],548,27)
	tape_marks(1190,908,245,item*19+3)
	tag(1455,908,"END OF RECORD",15,Dim,274,2,mono)
	draw_set_transform(Vector2.ZERO)
