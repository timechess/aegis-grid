extends "PortConsole.gd"

# The protocol column ends above chat even with every faction expanded.
# Keep the market hint and the four transient call signs on separate rows.
const CREW_CHAT := Rect2(49,988,274,65)
const CREW_HINT := Rect2(365,993,1080,31)
const CREW_SIGNALS := Rect2(354,1027,1112,50)

const T := preload("AegisTokens.gd")

# Polished rings have broad reflections from the canopy and a narrower
# glint from the horizon. Reverse the light on each inside chamfer.
func _band(radius: float,width: float,low: Color,high: Color,inside := false) -> void:
	for i in 145:
		var a := i*TAU/144.0
		var u := Vector2.from_angle(a)
		var light := 0.32-0.24*u.y+0.22*cos(2*a+1.7)
		if inside: light = 0.7-light
		light += 0.56*pow(0.5+0.5*cos(5*a+1.8),14)
		var ink := low.lerp(high,clampf(light,0,1))
		strip(T.HUB+u*radius,T.HUB+u*(radius+width),ink,ink.darkened(0.28),i==0)

func astrolabe(fitted: PackedByteArray) -> void:
	var p := T.HUB
	disc(p+Vector2(0,6),140,Color(VOID,0.83))
	disc(p,139,BLACK)
	_band(133,6,Color("142233"),Color("f6f5ea"))
	_band(128,5,Color("081321"),Color("8daabb"),true)
	_band(127,1.7,Color("593c21"),Color("ffe3a5"))
	disc(p,125,Color("0a1726"))
	_band(99,5,Color("513d27"),Color("ffe3a0"))
	_band(93,6,VOID,Color("86acc6"),true)
	disc(p,93,Color("031123"))
	halo(p,96,Color("146da4"))
	arc(p,88,Color("3a7189"),1.5)
	for i in 120:
		var u := Vector2.from_angle(TAU*i/120.0)
		var major := i%10==0
		var length := 13 if major else (8 if i%5==0 else 4)
		edge(p+u*(124-length),p+u*124,Color("ffe1a2") if major else SCALE,2.9 if major else 1.4)
		if major:
			edge(p+u*79,p+u*88,Color("538bab"),1.5)
	for i in 4:
		var a := PI*i/2
		arc(p,91,Color("50d6fa"),2.1,a+0.22,a+1.35)
		var u := Vector2.from_angle(a)
		var v := u.orthogonal()
		var base := p+u*135
		sheet(base-v*17-u*5,base+v*17-u*5,base-v*11+u*7,base+v*11+u*7,BLUE,BLACK)
		tri(base-u*10,base+v*6+u*2,base-v*6+u*2,ICE,BRASS,Color("ffdf94"))
		var pivot := p+Vector2.from_angle(a+PI/4)*133
		screw(pivot,5)
	for i in 8:
		var u := p.direction_to(T.slot(i).get_center())
		var a := u.angle()
		var ink := Color("8bfaff") if fitted[i] else Color("35455a")
		arc(p,110,BLACK,11,a-0.057,a+0.057)
		arc(p,110,ink,4.5,a-0.049,a+0.049)
		if fitted[i]: halo(p+u*110,16,Color(SIGNAL,0.5))
	for side: int in [-1,1]:
		halo(p+Vector2(side*16,54),34,Color(SIGNAL,0.45),0.34)
	halo(p+Vector2(-93,-97),24,Color(ICE,0.32),2.7)
	flush()

# Thin bevels on two diagonally opposed corners catch the light.
func _facet(b: Rect2,cut: float,top: Color,bottom: Color) -> void:
	var a := b.position
	var z := b.end
	var w := b.size.x
	var h := b.size.y
	var d := cut/h
	strip(a,a+Vector2(w-cut,0),top,top,true)
	strip(a+Vector2(0,cut),a+Vector2(w,cut),top.lerp(bottom,d),top.lerp(bottom,d),false)
	strip(z-Vector2(w,cut),z-Vector2(0,cut),top.lerp(bottom,1-d),top.lerp(bottom,1-d),false)
	strip(z-Vector2(w-cut,0),z,bottom,bottom,false)

func _lip(b: Rect2,cut: float,rim: Color) -> void:
	_facet(Rect2(b.position+Vector2.DOWN*3,b.size),cut,BLACK,Color(VOID,0.81))
	_facet(b,cut,rim,rim.darkened(0.65))
	rule(b.position.x,b.position.y,b.size.x-cut,rim.lightened(0.32),0.22)

func switch_face(b: Rect2,ink: Color,lit: bool,down: bool) -> void:
	var face := Color("23394e").lerp(ink,0.19 if lit else 0.015)
	var rim := ink if lit else Color("485f78")
	_facet(b,9,BLACK,Color("374f63"))
	var plate := b.grow(-2)
	if down:
		plate.position.y += 2
		plate.size.y -= 2
	_lip(plate,7,rim)
	_facet(plate.grow(-1.5),6,face,face.darkened(0.48))
	if lit:
		halo(b.get_center(),b.size.y*0.62,Color(ink,0.17),b.size.x/b.size.y)
		lamp(b.position+Vector2(8,11),Vector2(b.position.x+8,b.end.y-14),ink,2.5)
	flush()

func ignition(b: Rect2,over: bool,held: bool) -> void:
	var p := b.get_center()
	halo(p,93,Color("ffad4344") if over else Color("ffad4320"),2.45)
	_facet(b.grow(4),17,Color("050b14"),Color("4c4336"))
	_facet(b.grow(2),15,BLACK,BLACK)
	_facet(b,13,Color("ffd88a"),Color("885026"))
	var face := b.grow(-2)
	face.size.y -= 4
	if held: face.position.y += 4
	var amber := Color("ffcc71") if over else Color("ecab51")
	_facet(face,11,Color("ffe4a4"),amber)
	var a := face.position
	var z := face.end
	rule(a.x,a.y,face.size.x-14,Color.WHITE)
	edge(Vector2(a.x+12,z.y),z,Color("ffdc92"),2)
	var hinge := a+Vector2(27,face.size.y*0.5)
	for i in 2:
		var v := hinge+Vector2(i*12,0)
		var ink := Color("654218") if i==0 else Color("211c1b")
		edge(v-Vector2(5,12),v+Vector2(4,0),ink,5)
		edge(v+Vector2(4,0),v+Vector2(-5,12),ink,5)
	edge(a+Vector2(206,52),a+Vector2(220,12),Color("64462174"),1.5)
	flush()

func socket(b: Rect2,cargo: bool,empty: bool,lit: bool,ink: Color) -> void:
	var p := b.get_center()
	var a := b.position
	var w := b.size.x
	var cut := 9.0 if cargo else 13.0
	if empty:
		if cargo:
			_facet(b,cut,Color("020911"),Color("405670"))
			_facet(b.grow(-2),cut-1,Color("030710"),Color("0e1d2f"))
		else:
			# A smoked window between the two mounting rails.
			_facet(b,cut,Color("020813cc"),Color("13293b80"))
			_facet(b.grow(-2),cut-1,Color("03091208"),Color("05122330"))
			edge(a+Vector2(13,b.size.y-1),b.end-Vector2.DOWN,Color("506984"),1.5)
			edge(a+Vector2(w-cut,0),a+Vector2(w,cut),Color("4c6174"),1.4)
			for sign_: int in [-1,1]:
				var u := Vector2(sign_,0)
				var inset := p+u*(w/2-4)
				var center := p
				var h := Vector2(0,b.size.y*0.5-4)
				strip(inset-h+Vector2(0,9 if sign_>0 else 0),inset+h-Vector2(0,9 if sign_<0 else 0),VOID,DEEP,true)
				strip(inset-u*17-h,inset-u*17+h,Color("010610"),Color("05101f"),false)
				strip(center-h,center+h,Color("08162865"),Color("0b1c2e9a"),false)
		for i: int in [-1,1]:
			var u := Vector2(i,0)
			var t := p+u*(w*0.5-8)
			edge(t-Vector2(0,17),t+Vector2(0,17),Color("030813"),6)
			edge(t-Vector2(0,14),t+Vector2(0,14),Color("334b62"),2.5)
			if not cargo:
				for k in range(-2,3):
					var loc := t+Vector2(0,8*k)-u*7
					edge(loc,loc-u*(8 if k==0 else 4),Color("425b70"),1.6)
			var axis := p+Vector2(0,i*(b.size.y/2-8))
			edge(axis-u*6,axis+u*6,Color("385065"),1.5)
	else:
		_facet(b,cut,Color("030912"),Color("435971"))
		var base := Color("314a63") if lit else Color("233b53")
		var rim := ink if lit else Color("567088")
		_lip(b.grow(-1.5),cut-1,rim)
		_facet(b.grow(-3),cut-2,base,Color("0b182a"))
		if not cargo:
			var center := a+Vector2(39,53)
			halo(center,48,Color("4e99ba49"))
			rule(a.x+72,a.y+53,w-78,Color("57728c"))
			rule(a.x+18,a.y+2,w-36,Color("95bcd4"))
		else:
			halo(p-Vector2(0,18),40,Color("6da7d044"))
			edge(a+Vector2(12,69),a+Vector2(w-12,69),Color("334e66"),1.3)
	if lit:
		halo(p,b.size.y*0.57,Color(ink,0.12),w/b.size.y)
	flush()

func display_case(b: Rect2,center: Vector2,metal: Color,lit: bool) -> void:
	var a := b.position
	var w := b.size.x
	var base := Color("263950") if not lit else Color("34526c")
	var trim := Color("ffdb94") if lit else metal
	_lip(b,14,trim)
	_facet(b.grow(-2),12,base.lerp(metal,0.12),base.darkened(0.25))
	film(Rect2(a+Vector2(3,20),Vector2(w-6,116)),Color(BLACK,0),Color(BLACK,0.57))
	film(Rect2(a+Vector2(3,136),Vector2(w-6,57)),Color(BLACK,0.57),Color(BLACK,0))
	halo(center,73,Color(metal,0.38),minf(1.15,w/175))
	var foot := center+Vector2(0,37)
	halo(foot,11,Color(metal,0.63),4.8)
	rule(foot.x-50,foot.y,100,Color(metal,0.86),0.5)
	var cap := a+Vector2(w*0.5-8,3)
	rule(cap.x-46,cap.y,92,trim.lightened(0.4),0.5)
	for j: int in [-1,1]:
		var ray := Vector2(j*45,0)
		var tip := foot+ray
		tri(tip,foot-ray,center+ray*1.25-Vector2(0,57),Color(metal,0.17),Color(metal,0.015),Color(metal,0))
		edge(tip,tip+Vector2(5*j,-6),Color(metal,0.7),1.7)
		edge(tip+Vector2(j*6,-11),tip+Vector2(j*6,-14),metal,1.6)
	flush()

func purchase(b: Rect2,ink: Color,solid: bool) -> void:
	_facet(b,7,BLACK,Color("52687c"))
	if solid:
		_facet(b.grow(-1.5),6,ink.lightened(0.51),ink)
	else:
		_facet(b.grow(-1.5),6,Color("16293d"),Color("081326"))
		rule(b.position.x+9,b.position.y+2,b.size.x-19,Color("455f76"))
	flush()

func crest(p: Vector2) -> void:
	halo(p,39,Color("ffd09336"))
	arc(p,17,Color("d6a867"),1.6,-1.35,1.35)
	arc(p,17,Color("d6a867"),1.6,PI-1.35,PI+1.35)
	for i in 4:
		var u := Vector2.from_angle(PI*0.5*i)
		var v := u.orthogonal()
		var tip := p+u*(26 if i%2 else 23)
		tri(p,tip,p+u*5+v*5,Color("ffce79"),ICE,Color("ffdf99"))
		tri(p,tip,p+u*5-v*5,Color("936436"),Color("f2bf69"),BRASS)
	disc(p,4,BLACK)
	disc(p,2.7,Color("ffe7a8"))
	flush()

func protocol(b: Rect2,ink: Color,hot: bool) -> void:
	if hot:
		film(b,Color(ink,0.21),Color(ink,0.016),true)
		lamp(b.position+Vector2(1,5),Vector2(b.position.x+1,b.end.y-5),ink,3.0)
	rule(b.position.x,b.end.y,b.size.x,Color(ink,0.48 if hot else 0.16))
	flush()

func lens(p: Vector2,metal: Color) -> void:
	halo(p,100,Color(metal,0.27))
	for i in 4:
		var a := PI*i/2
		arc(p,51,Color(SCALE,0.57),1.4,a+0.12,a+1.45)
		arc(p,55,metal,2,a-0.14,a+0.14)
		var u := Vector2.from_angle(a)
		edge(p+u*46,p+u*60,NICKEL,1.8)
	for i in 24:
		var v := Vector2.from_angle(TAU*i/24)
		edge(p+v*47,p+v*49,Color(SCALE,0.55),1.5)
	flush()

func grade_band(x: float,y: float,ink: Color) -> void:
	film(Rect2(x,y,346,37),Color(ink,0.13),Color(ink,0.0),true)
	lamp(Vector2(x,y+8),Vector2(x,y+29),ink,3)
	flush()

func clamps(b: Rect2,ink: Color,arm := 15.0) -> void:
	for i: int in [-1,1]:
		var p := b.get_center()+i*(b.size*0.5-Vector2.ONE*1.5)
		var u := Vector2(i,0)
		var v := Vector2(0,i)
		edge(p-u*arm,p,ink,3.5)
		edge(p-v*arm,p,ink,3.5)
		var q := p-Vector2(i*(b.size.x-3),0)
		var cut := 8 if b.size.x<110 else 12
		edge(q+u*cut,q-v*cut,ink,3.0)
		halo(p,18,Color(ink,0.4))
	flush()

func pad(b: Rect2,ink: Color) -> void:
	var p := b.get_center()
	var u := Vector2(b.size.x*0.5-5,0)
	var v := Vector2(0,b.size.y*0.5-5)
	var cut := 9.0
	c.draw_dashed_line(p-u-v,p+u-v-Vector2(cut,0),ink,2,8)
	c.draw_dashed_line(p+u+v,p-u+v+Vector2(cut,0),ink,2,8)
	c.draw_dashed_line(p-u-v,p-u+v-Vector2(0,cut),ink,2,8)
	c.draw_dashed_line(p+u+v,p+u-v+Vector2(0,cut),ink,2,8)
	edge(p+u-v-Vector2(cut,0),p+u-v+Vector2(0,cut),ink,2)
	edge(p-u+v+Vector2(cut,0),p-u+v-Vector2(0,cut),ink,2)
	halo(p,57,Color(ink,0.27))
	flush()

func instrument_key(mark: String,p: Vector2,ink: Color) -> void:
	match mark:
		"lock":
			for i in 6:
				var u := Vector2.from_angle(i*TAU/6-PI/2)
				edge(p,p+u*13,ink,1.9)
				for j: int in [-1,1]: edge(p+u*7,p+u*10+u.orthogonal()*j*3.6,ink,1.8)
		"roll":
			for i in 2:
				var a := PI*i+0.52
				arc(p,10.5,ink,2.3,a,a+2.55)
				var q := p+Vector2.from_angle(a+2.55)*10.5
				var u := Vector2(1-2*i,0)
				tri(q-Vector2(0,u.x*3),q+u*6+Vector2(0,u.x*4),q-u*4+Vector2(0,u.x*5),ink,ink,ink)
		"up":
			for i in 2:
				var q := p+Vector2(0,-8+9*i)
				edge(q+Vector2(-10,6),q,ink,3)
				edge(q+Vector2(10,6),q,ink,3)
	flush()

func observatory(crew := false) -> void:
	var port := T.rect(T.RECT_DOCK_HORIZON)
	var floor_y := CREW_CHAT.position.y-6 if crew else 1009.0
	# Backlit service platform in the foreground, traffic beyond the gantry.
	film(Rect2(40,floor_y-86,298,86),Color(VOID,0),Color("081529"))
	for i in 24:
		var p := Vector2(48+i*12.25,floor_y)
		var h := 11+fposmod(i*37.7,21)
		film(Rect2(p-Vector2(6,h),Vector2(13,h)),Color("203349"),VOID)
		if i%3!=0:
			lamp(p-Vector2(3,h-4),p+Vector2(1,4-h),BRASS if i%2 else GLASS,1.6)
	for i in 3:
		var p := Vector2(219+20*i,881+8*(i%2))
		edge(p-Vector2(3,0),p+Vector2(5,-3),VOID,2.4)
		edge(p-Vector2(1,4),p+Vector2(2,2),VOID,2.0)
		halo(p-Vector2(4,0),8,Color(BRASS,0.7))
	for j in 2:
		var p := Vector2(99+184*j,floor_y)
		var u := Vector2(1-2*j,0)
		var v := Vector2.UP*((0.75 if crew else 1.0) if j==0 else 0.49)
		var bridge := p+v*109
		for i: int in [-1,1]:
			var foot := p+u*i*25
			var apex := bridge+u*i*9
			edge(foot,apex,VOID,8)
			edge(foot+u*3,apex+u*3,BLUE,1.8)
		for k in 6:
			var h := p+v*(k*17+6)
			var w := u*(24-2.5*k)
			edge(h-w,h+w,VOID,4)
			edge(h-w,h+w+v*17,VOID,2.6)
			edge(h+w,h-w+v*17,VOID,2.3)
			if k%2==0:
				edge(h-w-u*7,h+w+u*7,VOID,6.5)
				edge(h-w-u*7+v*3,h+w+u*7+v*3,BLUE,1.4)
				lamp(h+w,h+w+u*6,BRASS,2.3)
		sheet(p-u*12,p+u*9,bridge-u*5,bridge+u*6,BLACK,Color("132336"))
		edge(p+u*8,bridge+u*4,Color("698094"),1.5)
		edge(bridge-u*6,bridge-u*6+v*40,VOID,2.6)
		edge(bridge+u*4,bridge+u*4+v*21,VOID,4.5)
		var boom := bridge+u*86
		edge(bridge+v*27,boom,VOID,1.5)
		edge(bridge+v*21,boom-u*32,VOID,1.2)
		edge(bridge-u*32,boom,VOID,7)
		edge(bridge-u*32+v*4,boom+v*4,NICKEL,1.2)
		edge(boom-u*12,boom-u*12-v*22,VOID,1.6)
		sheet(bridge-u*19,bridge+u*20,bridge-u*14+v*11,bridge+u*13+v*11,BLACK,Color("273441"))
		lamp(bridge-u*11+v*6,bridge+u*9+v*6,Color("ffcf85"),2.3)
		for point: Vector2 in [bridge-u*6+v*40,boom,bridge-u*31]:
			halo(point,15,Color("ff8044"))
			disc(point,1.8,Color("fff0be"))
	film(Rect2(40,floor_y-11,298,11),BLACK,VOID)
	for i in 13:
		var point := Vector2(47+i*23,floor_y-11)
		disc(point,1.6,BRASS)
		halo(point,9,Color(BRASS,0.7))
	flush()
	c.draw_rect(port,Color("597089"),false,2)
	c.draw_rect(port.grow(-2),Color(VOID,0.59),false,2)

func gauge(p: Vector2, key: int) -> void:
	var ink := Color("8faab4")
	var x := Vector2(10,0)
	var y := Vector2(0,10)
	match key:
		0:
			for dx: int in [-1,1]:
				for dy: int in [-1,1]:
					var pt := p+Vector2(dx,dy)*5.6
					tick(pt,5,5,ink)
		1:
			tick(p,4.5,11.2,ICE)
			for d: int in [-1,1]: edge(p+x*0.7*d,p+x*0.7*d+y*0.87,ink,1.9)
		2:
			for i in range(-1,2):
				var t := p+Vector2(i*6,0)
				edge(t+y*0.61,t-y*0.83,ink,1.9)
				edge(t+y*0.88,t+y,ink,1.9)
		3:
			arc(p,8.1,ink,1.7)
			for i in 4:
				var d := Vector2.from_angle(i*PI/2)
				edge(p+d*5,p+d*12,ink,1.9)
			disc(p,2.5,ICE)
		4:
			for i in range(-1,2):
				var t := p+Vector2(i*3.5,i*3.5)
				edge(t+Vector2(-7,8),t+Vector2(5,0)-y*0.9,ink,1.8)
			disc(p+Vector2(6,-8),3,ICE)
		5:
			stroke(PackedVector2Array([p-y,p-x*0.9-y*0.66,p-x*0.72+y*0.44,p+y,p+x*0.72+y*0.44,p+x*0.9-y*0.66,p-y]),ink,1.7)
			edge(p-x*0.45,p+x*0.45,ICE,1.7)
			edge(p-y*0.45,p+y*0.45,ICE,1.7)
		6:
			arc(p,9.5,ink,1.9,-1.1,4.6)
			edge(p,p-y*0.62,ICE,1.7)
			edge(p,p+x*0.56+y*0.28,ICE,1.7)
	rule(p.x+14,p.y+21,321,Color(RIM,0.31),0.65)
	flush()
