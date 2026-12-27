extends RefCounted

# The housing and moving read head use the port palette. The offer itself
# keeps the exact faction or module colour used on the battlefield.
const Chart := preload("StarChart.gd")
const R := Vector2.RIGHT
const D := Vector2.DOWN
const ACTIVE := Color("89d8ff")
const DIAL_Y := 170

static func deck(c: Control,offset: Vector2) -> void:
	c.draw_rect(Rect2(-offset,c.size),Color("0209148a"))
	var left := Vector2(-offset.x,804)
	var right := Vector2(1920+offset.x,804)
	c.draw_polygon(PackedVector2Array([left,right,right+D*(276+offset.y),left+D*(276+offset.y)]),
		PackedColorArray([Color("0b1924c7"),Color("0b1924d6"),Color("040b12d9"),Color("040b12da")]))
	c.draw_line(left,right,Color("5e849e96"),1.6,true)
	c.draw_line(Vector2(139,804),Vector2(304,804),Chart.MINT,3.1,true)

static func offer(c: Control,b: Rect2,ink: Color,lit: bool,fitted: bool,settle: float) -> void:
	var p := b.position
	var low := p+D*b.size.y
	var top := p+R*b.size.x
	var center := p+Vector2(b.size.x/2,DIAL_Y)
	var light := Color("152d45").lerp(ink,0.11 if lit else 0.04)
	var dark := Color("081526").lerp(ink,0.018 if lit else 0.0)
	Chart.plate(c,Rect2(p+Vector2(0,10),b.size),Color("00050ab0"),Color.TRANSPARENT,23)
	Chart.plate(c,b,dark,ACTIVE if lit else Color(ink,0.45),23,2.9 if lit else 1.5)
	var edge := Chart.outline(b.grow(-4),21)
	edge[2] = p+Vector2(b.size.x-4,276)
	edge[3] = edge[2]-Vector2(16,0)
	edge[4] = p+Vector2(4,276)
	c.draw_polygon(edge,PackedColorArray([light,light,dark,dark,dark,light]))
	Chart.glow(c,center,Vector2(256,165),Color(ink,0.28 if lit else 0.17))
	# Light breaking across the oil-dark housing and a subtle dust field.
	for j in 62:
		var f := fposmod(0.754877*j,1.0)
		var v := Vector2(19+484*f,60+214*fposmod(0.569841*j,1.0))
		c.draw_circle(p+v,1.0+j%3*0.34,Color(ink,0.11+0.17*sin(j*7.2)*sin(j*7.2)),true,-1,true)
	for s: int in [-1,1]:
		var side := R*s
		for j: int in [-1,1]:
			var a := center+side*251+D*(j*81)
			var b1 := a-side*(42+j*16)
			var b2 := b1-side*53-D*(j*53)
			c.draw_polyline(PackedVector2Array([a,b1,b2,center+side*115+D*(j*28)]),Color(ink,0.14),1.65,true)
			c.draw_circle(b2,3.0,Color(ink,0.4))
		var pin := center+side*209
		c.draw_line(pin-side*48,pin+side*37,Color(ink,0.33),1.8,true)
		c.draw_line(pin+side*18,pin+side*37,ink,2.2,true)
		Chart.flare(c,pin-side*54,6.5,Color(ink,0.72))
	if lit:
		for j in 32:
			var a := PI*(j-15.5)/66.
			var axis := Vector2.from_angle(a)
			var hot := maxf(0.,1.-absf(j-31.*settle)*.19)
			for side: int in [-1,1]:
				var v := axis*side
				c.draw_line(center+v*144,center+v*(154+hot*9),Color(ACTIVE,0.24+hot*.69),1.8,true)
	if not fitted:
		for j in 6:
			var v := PI*j/3.0+(1.-settle)*.36
			c.draw_arc(center,102,v+0.098,v+0.95,18,Color(ink,0.52),1.9,true)
			c.draw_arc(center,111,v+0.30,v+0.75,10,Color(ink,0.18),1.3,true)
			var ray := Vector2.from_angle(v)
			c.draw_line(center+ray*99,center+ray*110,Color(ink,0.62),3.5,true)
	else:
		var w := Vector2(224,212)
		Chart.plate(c,Rect2(center-w*0.5,w),Color("07142285"),Color(ink,0.35),36,1.7)
		for s: int in [-1,1]:
			c.draw_line(center+Vector2(116*s,-48),center+Vector2(116*s,48),Color(ink,0.5),1.9,true)
	var seam := p+D*290
	c.draw_line(seam+R*34,seam+R*488,Color(ink,0.22),1.55,true)
	c.draw_line(seam+R*34,seam+R*99,ink,2.8,true)
	if lit:
		c.draw_line(p+R*23,p+R*148,ACTIVE,5.6,true)
		var tip := b.end-Vector2(83,0)
		c.draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(22,-31),b.end-D*31,b.end-D*23,b.end-R*23]),ACTIVE)
		Chart.chevron(c,b.end-Vector2(34,15),7,Chart.INK,3.2)
		Chart.chevron(c,b.end-Vector2(46,15),7,Color("235080"),3.2)
	else:
		c.draw_line(p+R*23,p+R*105,Color(ink,0.8),3.8,true)
	c.draw_line(low+R*2,low+R*115,Color(ink,0.32),2.0,true)
	c.draw_line(top+D*12,top+D*51,ink,2.6,true)

static func mount(c: Control,b: Rect2,full: bool,lit: bool) -> void:
	Chart.plate(c,b,Color("0c1821") if full else Color("06111aae"),ACTIVE if lit else Chart.LINE,11,2.8 if lit else 1.6)
	if full:
		Chart.glow(c,b.get_center(),b.size*0.6,Color("6fbee62d"))
	else:
		var p := b.get_center()
		c.draw_line(p-R*8,p+R*8,Chart.LINE,2,true)
		c.draw_line(p-D*8,p+D*8,Chart.LINE,2,true)
