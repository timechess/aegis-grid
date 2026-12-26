extends RefCounted

const Art := preload("res://src/ui/bridge/art.gd")
const Faces := Art.Faces
const L := Art.Language

class Bridge extends Control:
	const ICE := Color("7cefff")
	const TEAL := Color("62f4d4")
	const PAPER := Color("e3f5ff")
	const GOLD := Color("ffc377")
	const Chart := preload("res://src/ui/StarChart.gd")
	var mono:=Art.latin(Art.MONOSPACE,500)
	var t := 0.0
	var origin := Vector2.ZERO
	var spin := 1.1
	var zoom := 1.0
	var sweep := 1.8
	func rail(a:float,rad:=1720.0,z:=19.0) -> Vector2:
		var c := 715.0/1720
		var s := sqrt(1-c*c)
		var p := Vector2(rad*cos(a),rad*sin(a)*c-z*s)
		return origin+p.rotated(spin)*zoom*5600/(5600-rad*sin(a)*s-z*c)
	func light(p:Vector2,r:float,c:Color) -> void:
		Chart.glow(self,p,Vector2.ONE*r,c)
	func flare(p:Vector2,r:float,ink:Color) -> void:
		light(p,r*7,Color(ink,ink.a*.27))
		light(p,r*2.8,Color(ink,ink.a*.9))
		draw_circle(p,r*.61,Color(PAPER,ink.a),true,-1,true)
		for k in 4:
			var a := Vector2.from_angle(k*PI*.5)
			var w := a.orthogonal()*r*.34
			draw_polygon(PackedVector2Array([p-w,p+a*r*(6.6 if k%2==0 else 3.4),p+w]),PackedColorArray([ink,Color(ink,0),ink]))
	func docking_bay(a:float) -> void:
		var b := rail(a,1766)
		var tip := rail(a,1819)
		var axis := (rail(a+.004,1766)-b).normalized()
		var span := 14. if a<PI else 10.
		var edge := axis*span
		var bottom := rail(a,1819,-7)
		draw_polygon(PackedVector2Array([tip-edge,tip+edge,bottom+edge,bottom-edge]),PackedColorArray([Color("315472"),Color("385675"),Color("102643"),Color("09162a")]))
		draw_polygon(PackedVector2Array([b-edge*.53,tip-edge,tip+edge,b+edge*.53]),PackedColorArray([Color("172a45"),Color("82a0bc"),Color("415f81"),Color("132038")]))
		for k in 5:
			var arm := b.lerp(tip,.12+.18*k)
			var side := edge*(.47+.075*k)
			draw_line(arm-side,arm+side,Color("0a2033"),2.5,true)
		draw_line(tip-edge,tip+edge,ICE,1.5,true)
		flare(tip-edge,1.85,ICE)
		flare(tip+edge,1.85,ICE)
	func _draw() -> void:
		if t<1.93:return
		for j in range(29,75):
			var a := j*TAU/112
			var p := rail(a)
			if a>PI and p.distance_to(origin)<1052*zoom: continue
			if not Rect2(-60,-60,2040,1200).has_point(p): continue
			var dir := (rail(a,1790)-p).normalized()
			var ext := 83.0 if a<PI else 55.0
			if j%7==0:
				docking_bay(a)
			if j%3==0:
				var end := p+dir*ext
				draw_line(p+dir*20,end,Color("172c47"),4,true)
				draw_line(p+dir*20,end,Color("8bacca"),1,true)
				draw_line(end-dir*9,end,Color("141c33"),4,true)
				flare(end,2.1+.7*sin(t*2-j),GOLD)
			var strength := .54+.18*sin(1.9*t+j)+.28*cos(6.0*a+1.4*t)
			flare(p,2.75 if a<PI else 1.9,Color(GOLD,strength))
		if sweep>1.71 and sweep<3.97:
			var p := rail(sweep)
			var tail := PackedVector2Array()
			for i in 24: tail.append(rail(sweep-i*.001))
			draw_polyline(tail,Color(ICE,.85),2.6,true)
			flare(p,6.4,ICE)
		var sun := origin+Vector2(-.425,-.90519)*1048*zoom
		light(sun,34.,Color(1.,1.,.95,.45))
		if t>=3.94 and tilt<.12 and not launching:
			var pulse := (.70+.30*cos((t-4.4)*4.2))*smoothstep(3.94,4.48,t)*(1.-smoothstep(.0,.12,tilt))
			var w:=30.
			for i in 2:
				var ink:=Color(PAPER if i else Color("01050e"),pulse)
				var msg:="CONNECT" if L.english else "确认接入"
				var face:Font=mono if L.english else Faces.display()
				draw_string(face,Vector2(858,932.+2-i*2),msg,HORIZONTAL_ALIGNMENT_CENTER,204,int(w)+3,ink)
			for s:int in [-1,1]:
				var p:=Vector2(960+s*108,922)
				var width:=7.+3.*pulse
				draw_line(p,p+Vector2(s*width,-6.),Color(PAPER,pulse*.83),1.8,true)
				draw_line(p,p+Vector2(s*width,6.),Color(PAPER,pulse*.83),1.8,true)
	var launching:=false
	var tilt := 0.

class Boot extends Control:

	func optical_status(value:String,y:float,em:float,space:float,ink:Color,age:float) -> void:
		var width:=(value.length()-1)*(em+space)+em
		var x:=(1920.-width)*.5
		if L.english:
			var en:="PILOT LINK ONLINE" if em>30 else "WAKING OPTICS"
			draw_string(view.mono,Vector2(722.,y+em*.29),en,HORIZONTAL_ALIGNMENT_CENTER,476,int(em*.82),Color(ink,ink.a*smoothstep(0.,.24,age)))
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
		optical_status("远程驾驶已接通",505,48.,15.,pap,t-6.72)
		optical_status("正在启动光学义眼",592,28.,10.,sky,t-7.5)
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
	const STEPS := [
		[.45,"sys","Aegis Grid  /  remote pilot runtime"],
		[1.62,"init","local terminal"],
		[2.09,"read","flight controls"],
		[2.45,"link","orbital relay"],
		[2.93,"send","remote pilot request"],
		[3.62,"recv","pilot unit online"],
		[3.96,"sync","flight clock"],
		[4.16,"bind","attitude control"],
		[4.30,"bind","port thruster"],
		[4.41,"bind","starboard thruster"],
		[4.51,"read","hull telemetry"],
		[4.60,"read","shield array"],
		[4.71,"read","fuel supply"],
		[4.84,"load","targeting system"],
		[5.05,"mount","optical sensors"],
		[5.50,"recv","control granted"]
	]
	var view: Bridge
	var elapsed := 0.
	func _draw() -> void:
		var t := elapsed
		if t<.18 or t>11.35:return
		var paper := Bridge.PAPER
		var ice := Bridge.ICE
		if t<6.6:
			var ink := 1.-smoothstep(6.35,6.56,t)
			var first := Vector2(466,324)
			var shift := 0.
			for i in range(9,STEPS.size()):shift+=smoothstep(STEPS[i][0],float(STEPS[i][0])+.17,t)*51.
			if t<.45:draw_rect(Rect2(first+Vector2(0,-20),Vector2(11,23)),paper)
			for i in STEPS.size():
				var tm := float(STEPS[i][0])
				var age := t-tm
				if age<0.:break
				var row := 51.*i-shift
				if row< -27.:continue
				var pos := first+Vector2(0,round(row))
				var tag := str(STEPS[i][1])
				var body := str(STEPS[i][2])
				var latest := i==STEPS.size()-1 or t<float(STEPS[i+1][0])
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
			draw_string(view.mono,Vector2(760,515-v*.71),"OPTICS   /   %03d"%int(100*smoothstep(2.23,3.25,t)),HORIZONTAL_ALIGNMENT_CENTER,400,16,Color(paper,a*.78))
