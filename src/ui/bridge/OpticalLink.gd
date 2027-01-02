extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")

const Art := preload("res://src/ui/bridge/art.gd")
const Faces := Art.Faces
const L := Art.Language

class Bridge extends Control:
	const ICE := Color("7cefff")
	const TEAL := Color("62f4d4")
	const PAPER := Color("e3f5ff")
	var mono:=Art.latin(Art.MONOSPACE,500)
	var display:=Faces.caption(2)
	var mode_label:=Faces.caption(3)
	var t := 0.0
	var origin := Vector2.ZERO
	var zoom := 1.0
	var hint_since := 3.94
	var launching := false
	var tilt := 0.

	func hint_alpha() -> float:
		if launching or tilt>=.32 or t<3.94: return 0.
		var fade := 1.-smoothstep(9.,11.,t-hint_since)
		return (.86+.14*cos((t-4.4)*3.19))*smoothstep(3.94,4.38,t)*(1.-smoothstep(0.,.32,tilt))*fade

	func _draw() -> void:
		var pulse:=hint_alpha()
		if pulse<=0.:return
		var at:=Vector2(960.,921.)
		var text_:=Lex.line("bridge_standby",L.english)
		var font:Font=display if L.english else Faces.legend(text_)
		if L.english:text_=text_.to_upper()
		Art.glow_draw.glow(self,at,Vector2(479.,132.),Color("020915",.95*pulse))
		Art.glow_draw.glow(self,at,Vector2(322.,109.),Color("000510",.83*pulse))
		draw_string(mode_label,at+Vector2(-256.,-31.),"BRIDGE TERMINAL   /   STANDBY",HORIZONTAL_ALIGNMENT_CENTER,512.,21,Color("acdbef",pulse))
		var width:=font.get_string_size(text_,0,-1,47).x
		draw_string(font,at+Vector2(-width*.5,30.),text_,HORIZONTAL_ALIGNMENT_LEFT,-1,47,Color(PAPER,pulse))
		var reach:=width*.5+39.-12.*pulse
		for side:int in [-1,1]:
			var p:=at+Vector2(side*reach,16.)
			draw_line(p,p+Vector2(side*44.,0.),Color(PAPER,pulse*.49),1.39,true)
			draw_line(p,p+Vector2(side*10.,0.),Color("8cdfff",pulse),2.95,true)

class Boot extends Control:

	func optical_status(value:String,y:float,em:float,space:float,ink:Color,age:float) -> void:
		var width:=(value.length()-1)*(em+space)+em
		var x:=(1920.-width)*.5
		if L.english:
			draw_string(view.mono,Vector2(722.,y+em*.29),value,HORIZONTAL_ALIGNMENT_CENTER,476,int(em*.82),Color(ink,ink.a*smoothstep(0.,.24,age)))
			return
		var font:=Faces.display() if em>30 else Faces.body()
		for j in value.length():
			var k:=smoothstep(.0,.133,age-.025*j)
			var q:=Vector2(x+j*(em+space),y+em*.36+(1.-k)*4.)
			draw_string(font,q,value[j],HORIZONTAL_ALIGNMENT_LEFT,-1,int(em),Color(ink,ink.a*k))

	func handoff(t:float) -> void:
		var c:=Vector2(960,538)
		var amp:=1.-smoothstep(9.03,9.34,t)
		var k:=smoothstep(6.74,7.04,t)
		var b:=smoothstep(7.39,7.73,t)
		var pap:=Color(Bridge.PAPER,amp)
		var sky:=Color(Bridge.ICE,amp)
		optical_status(L.msg("boot_link_online"),505,48.,15.,pap,t-6.72)
		optical_status(L.msg("boot_optics"),592,28.,10.,sky,t-7.5)
		for side:int in [-1,1]:
			var z:=k*amp
			var a:=c+Vector2(side*(284.-30.*k),-31)
			for j in 2:
				var arm:=Vector2(.0,1.-2.*j)
				var p:=a+arm*33.
				draw_line(p,p-Vector2(13.*side,0),Color(pap,z*.52),1.5,true)
				draw_line(p,p-13.*arm,Color(sky,z*.51),1.5,true)
			var v:=c+Vector2(side*7.,96.)
			draw_line(v,v+Vector2(side*53.*b,0.),Color(sky,z*.3),1.,true)
		var f:=smoothstep(7.65,9.,t)
		var v:=c+Vector2(0,96)
		if b>0.:
			draw_arc(v,4.1,-PI*.5,TAU*maxf(.002,f)-PI*.5,25,Color(sky,b*amp),1.5,true)
	const STEPS := [.45,1.62,2.09,2.45,2.93,3.62,3.96,4.16,4.30,4.41,4.51,4.60,4.71,4.84,5.05,5.50]
	var view: Bridge
	var elapsed := 0.

	func present(t: float) -> void:
		elapsed = t
		visible = t>=.18 and t<=11.35
		if visible: queue_redraw()

	func _draw() -> void:
		var t := elapsed
		var paper := Bridge.PAPER
		var ice := Bridge.ICE
		if t<6.6:
			var ink := 1.-smoothstep(6.35,6.56,t)
			var first := Vector2(466,324)
			var records: Array = Lex.EN.boot if L.english else Lex.ZH.boot
			var shift := 0.
			for i in range(9,STEPS.size()):shift+=smoothstep(STEPS[i],float(STEPS[i])+.17,t)*51.
			if t<.45:draw_rect(Rect2(first+Vector2(0,-20),Vector2(11,23)),paper)
			for i in STEPS.size():
				var tm := float(STEPS[i])
				var age := t-tm
				if age<0.:break
				var row := 51.*i-shift
				if row< -27.:continue
				var pos := first+Vector2(0,round(row))
				var tag := str(records[i][0])
				var body := str(records[i][1])
				var latest := i==STEPS.size()-1 or t<float(STEPS[i+1])
				var weight := (1. if latest else .74)*ink*smoothstep(-28.,0.,row)
				var color := Bridge.TEAL if tag=="recv" else ice
				var rate := 55 if i==0 else (90 if i<7 or i>=14 else 255)
				var snippet := body.left(1+int(age*rate))
				draw_string(view.mono,pos,"[%05.3f]"%tm,0,-1,24,Color(ice,.56*weight))
				draw_string(view.mono,pos+Vector2(176,0),tag.to_upper(),0,-1,28,Color(color,weight))
				draw_string(view.mono,pos+Vector2(327,0),snippet,0,-1,31,Color(paper,weight))
				if latest:
					var w := view.mono.get_string_size(snippet,HORIZONTAL_ALIGNMENT_LEFT,-1,31).x
					draw_rect(Rect2(pos+Vector2(334+w,-23),Vector2(13,26)),Color(ice,ink*.88))
		if t>6.72 and t<9.36:handoff(t)
		t-=7.23
		var a := smoothstep(2.31,2.60,t)*(1.-smoothstep(3.16,3.82,t))
		if a>0:
			var centre := Vector2(960,540)
			var v := 121.+195.*(1.-smoothstep(2.16,3.28,t))
			for i in 4:
				var dir := Vector2.from_angle(i*PI/2+PI/4)
				var p := centre+dir*v
				draw_line(p,p-Vector2(sign(dir.x)*19,0),Color(ice,a*.8),1.6,true)
				draw_line(p,p-Vector2(0,sign(dir.y)*19),Color(ice,a*.8),1.6,true)
				draw_line(centre+dir.rotated(PI/4)*12,centre+dir.rotated(PI/4)*4,Color(paper,a*.65),1.25,true)
			draw_string(view.mono,Vector2(760,515-v*.71),Lex.legend("optics_03d")%int(100*smoothstep(2.23,3.25,t)),HORIZONTAL_ALIGNMENT_CENTER,400,16,Color(paper,a*.78))
