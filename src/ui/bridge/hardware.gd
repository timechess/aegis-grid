extends "res://src/ui/bridge/optics.gd"
# The carriage and index pointer share one angular coordinate. All stops are
# projected from that angle, including the shortened self-pilot quadrant.
var drag_rail:=false
var launching_at:=-100.
func stops() -> int:
	return 3 if mode!=0 else Voyage.LEVELS.size()
func stop_angle(i:int) -> float:
	return (i-(stops()-1)*.5)*.247
func detent(i:int) -> void:
	i=clampi(i,0,stops()-1)
	if category==i:return
	category=i
	flow.session.selection=i
	sfx.play("lock",-2.1,.938+.065*i)
	trace=tick
func follow_pointer(pointer:Vector2) -> void:
	var closest:=0
	var best:=INF
	for j in stops():
		var err:=absf(hub.y+492.*sin(stop_angle(j))-pointer.y)
		if err<best:
			best=err
			closest=j
	detent(closest)
func clips(x:float,y:float,width:float,depth:float) -> void:
	# Shallow highlights on the two lips of a slot.
	for s:int in [-1,1]:
		var n:=x+width*s
		var h:=y-depth
		var b:=y+depth
		stroke([n-15*s,h,n,h+15,n,b-15,n-15*s,b],Color("01050c"),6.)
		stroke([n-15*s,h,n,h+15,n,b-15,n-15*s,b],Color("476378"),1.4)
		line(n-3*s,h+21,n-3*s,b-21,Color("20364c"),1.4)
func quadrant() -> void:
	var x:=1664.
	var y:=hub.y
	var h:=492.*sin(stop_angle(stops()-1))+25.
	var grip:=area(Rect2(x-86,y-h-21,163,2.*h+42),"lever")
	var pos:=Vector2(x,y+492.*clampf(sin(bearing),sin(stop_angle(0)),sin(stop_angle(stops()-1))))
	var z:=Color("030810")
	var metal:=Color("526b80")
	var ind:=Color("162536")
	slab([x-38,y-h+14,x-23,y-h,x+23,y-h,x+38,y-h+14,x+38,y+h-14,x+23,y+h,x-23,y+h,x-38,y+h-14],[ind,z,z,ind,z,ind,ind,z])
	clips(x,y,38,h)
	for side:int in [-1,1]:
		var u:=x+18*side
		line(u,y-h+10,u,y+h-10,z,14.)
		line(u,y-h+10,u,y+h-10,Line,6.)
		line(u-2,y-h+10,u-2,y+h-10,Dim,1.)
		line(u+3,y-h+10,u+3,y+h-10,ind,1.5)
	for j in (stops()-1)*10+1:
		var f:=j/10.
		var a:=lerpf(stop_angle(0),stop_angle(stops()-1),f/float(stops()-1))
		var yy:=y+492.*sin(a)
		var offset:=19. if j%10==0 else (10. if j%5==0 else 5.)
		line(x+48,yy,x+48+offset,yy,Color(Dim,.94 if j%5==0 else .49),1.22)
		line(x-43,yy,x-43-offset*.74,yy,Color(Dim,.59),1.)
		line(x-7,yy,x+7,yy,Color("0a1b2c"),4.)
	beam(Vector2(x,y-h),pos,3.,Color(iceblue,.11),Color(Ice,.7))
	for j in stops():
		var on:=category==j
		var text_:String=Voyage.LEVELS[j]
		var d:=Vector2.from_angle(stop_angle(j))
		var p:=hub+d*492.
		var id:="level"+str(j)
		var hi:=area(Rect2(p.x-31,p.y-46,x-60-p.x,92),id)
		var bright:=pow(maxf(0.,cos(bearing-stop_angle(j))),148.)
		var ink:=Lit if hi else Dim.lerp(Frost,bright)
		draw_line(hub+d*455.,p-d*11.,Ice if on else Line,1.5,true)
		diamond(p,6.,Ice if on else Dim,on)
		if on:halo(p,45,44,Color(Ice,.45))
		var base:=p.x+37.
		var v:=p.y
		var b:=x-62.
		var span:=b-base
		var top:=Color(iceblue,.007+.071*bright)
		var tint:=Color(iceblue,.015+.19*bright+.051*float(hi))
		slab([base-20,v,base-5,v-28,b,v-28,b,v+28,base-5,v+28],[top,top,tint,tint,top])
		if bright>.035:
			for sg:int in [-1,1]:beam(Vector2(base,v+sg*28),Vector2(b,v+sg*28),1.55,Color(Ice,0),Color(Ice,.72*bright))
		tag(base+2,v+7,"%02d"%(j+1),17,Ice if on else Dim,-1,0,mono)
		label(base+58,v+10,text_,25+roundi(bright*3.),ink,span-104.)
		for m in j+1:
			var z0:=b-17.-8.*m
			line(z0,v-9,z0-5,v+9,ink if on or hi else Line,2.5)
	draw_set_transform(pos,0,Vector2.ONE*(.96 if drag_rail else 1.))
	var light_:=Frost if grip or drag_rail else Ice
	halo(Vector2.ZERO,101,84,Color(iceblue,.28+.2*heat))
	slab([-70,-24,-58,-36,52,-36,63,-25,63,26,51,38,-57,38,-70,25],[z,ind,ind,metal,z,metal,ind,z])
	slab([-66,-23,-55,-33,50,-33,60,-23,60,20,48,32,-57,32,-66,22],[ind,Lit,metal,ind,z,ind,ind,z])
	slab([-61,-20,-51,-27,47,-27,55,-19,55,18,48,25,-51,25,-61,17],[ind,metal,metal,ind,ind,z,z,ind])
	stroke([-63,-21,-53,-30,48,-30,58,-20],Color(Lit,.82),1.4)
	for j in 6:
		var offset:=-16.+j*6.3
		line(-32,offset,39,offset,z,3.3)
		line(-32,offset+1.7,39,offset+1.7,metal,1.1)
	halo(Vector2(-54,0),27,61,Color(Ice,.4))
	line(-51,-16,-51,16,light_,3.5)
	stroke([-62,-9,-73,0,-62,9],light_,2.2)
	shine(Vector2(-74,0),light_,2.3)
	draw_set_transform(Vector2.ZERO)
func ignition(x:float,y:float,w:float,title:String,legend:String) -> void:
	var h:=area(Rect2(x,y-59,w,118),"engage")
	var c:=Vector2(x+w*.5,y)
	var age:=tick-launching_at
	var fired:=locked and age>=0.
	var touch:=.24 if h else .0
	if armed=="engage":touch=.64
	var opening:=smoothstep(.005,.216,age) if fired else touch
	var pressed:=(1.-smoothstep(.05,.18,age)) if fired else float(armed=="engage")
	var z:=Color("030710")
	var f:=Color("293b50")
	var rim:=Color("4a7896")
	var lit:=Frost if h or fired else Ice
	var p:=w*.5-6.
	draw_set_transform(c)
	slab([-p,-31,-p+18,-49,p-17,-49,p,-31,p,31,p-17,49,-p+18,49,-p,31],[z,f,f,z,z,rim,rim,z])
	slab([-p+3,-30,-p+20,-46,p-19,-46,p-3,-30,p-3,30,p-19,46,-p+20,46,-p+3,30],[Ink,z,z,Ink,Ink,z,z,Ink])
	draw_set_transform(c+Vector2(.0,4.*pressed))
	var a:=p-46.
	var k:=Color("1a4164").lerp(Color("579abd"),opening*.93)
	var dark:=Color("0a2438").lerp(Color("193e5f"),opening)
	slab([-a,-37,a,-37,a-15,37,-a+15,37],[k,k,dark,dark])
	line(-a,-37,a,-37,lit,2.1)
	line(-a+11,35,a-11,35,Color(Ice,.51),1.4)
	halo(Vector2.ZERO,a*1.2,62,Color(iceblue,.16+.42*opening))
	for side:int in [-1,1]:
		var ext:=side*(p-121.+opening*55.)
		var end:=side*(p-9.)
		var col:=Color("314e64")
		var base:=Color("122033")
		for j in 5:
			var off:=112.+12.*j
			var alpha:=clampf(1.3+(opening*4.)-j*.32+.19*sin(tick*3.4-.8*j),.15,1.)
			line(side*off,-13,side*(off-9),13,Color(lit,alpha),3.)
		slab([ext,-43,end-side*14,-43,end,-27,end,29,end-side*12,41,ext+side*32,41],[rim,col,base,z,base,z])
		slab([ext+side*4,-40,end-side*16,-40,end-side*3,-26,end-side*3,26,end-side*16,38,ext+side*34,38],[col,col,base,base,z,base])
		stroke([ext+side*32,41,ext,-43,end-side*14,-43],Color(Lit,.72),1.63)
		line(ext+side*5,-34,ext+side*30,30,lit,3.)
		halo(Vector2(ext+side*16,-6),29,54,Color(Ice,.28+.24*opening))
		for j in 4:
			var u:=end-side*(14.+6.*j)
			line(u,-13,u,13,z,3.)
			line(u-1,-13,u-1,13,rim,1.)
	label(-p,3,Msg.effect_text_ignition if fired else title,32,Frost,p*2,1)
	tag(-p,27,Lex.legend("ignition") if fired else legend,14,Lit,p*2,1,small)
	draw_set_transform(Vector2.ZERO)
