extends "../ui/PortConsole.gd"

const Msg: Dictionary = Lex.ZH.messages

const Chart := preload("res://src/ui/StarChart.gd")
const LOBBY_CHAT := Rect2(108,881,180,62)
const DRAFT_CHAT := Rect2(1648,39,182,61)

# A continuous equipment rail ties adjacent seats and draft slots together.
func rail(x: float,y: float,w: float) -> void:
	var p := Vector2(x,y)
	var q := p+Vector2(w,0)
	rib(p,q,10,Color("395875"),BED)
	edge(p-Vector2(0,5),q-Vector2(0,5),RIM,1.4)
	screw(p+Vector2(9,0))
	screw(q-Vector2(9,0))

# Fifteen notches grouped by boss encounters. The wave count is also
# printed on the glass so the bar is optional for understanding the result.
func journey(p: Vector2,wave: int,amount: float,ink: Color) -> void:
	var end := p+Vector2(351,0)
	rib(p,end,18,EDGE,BLACK)
	for i in 15:
		var at := p+Vector2(6+23*i,0)
		var high := 10.0 if i%5==4 else 6.0
		var lit := i<wave and i<15*amount
		var light := ink if lit else EDGE
		var a := at+Vector2(3,-high)
		var b := at+Vector2(-1,high)
		sheet(a,a+Vector2(17,0),b,b+Vector2(17,0),light,light.darkened(0.37))
		if lit and i==wave-1:
			halo(at+Vector2(9,0),30,Color(ink,0.50),1.8)
			edge(a,a+Vector2(17,0),FROST,2)
	flush()

func share_bar(p: Vector2,w: float,fraction: float,ink: Color) -> void:
	var base := Rect2(p-Vector2(0,8),Vector2(w,16))
	film(base.grow(3),BLACK,EDGE)
	film(base,Color("07121e"),FACE)
	if fraction>0:
		var fill := Rect2(base.position,Vector2(w*fraction,16))
		film(fill,ink,ink.darkened(0.36))
		edge(fill.position,fill.position+Vector2(fill.size.x,0),Color(FROST,0.62),1.8)
		halo(p+Vector2(fill.size.x,0),25,Color(ink,0.36),1.8)
	for i in range(1,10):
		var at := p+Vector2(i*w/10,0)
		edge(at-Vector2(0,8),at+Vector2(0,8),BLACK,2 if i!=5 else 4)
	flush()

func stations(b: Rect2,n: int) -> void:
	film(b,Color("162c41"),Color("08131e"))
	rail(b.position.x,b.position.y,b.size.x)
	rail(b.position.x,b.end.y,b.size.x)
	for j in range(1,n):
		var x := b.position.x+b.size.x*j/n
		edge(Vector2(x,b.position.y+6),Vector2(x,b.end.y-6),BED,5)
		edge(Vector2(x+3,b.position.y+7),Vector2(x+3,b.end.y-7),Color("285071"),1.4)
	flush()

func station(b: Rect2,ink: Color,focus: bool,taken: bool,confirm: bool) -> void:
	var p := b.position
	var q := b.end
	var base := Vector2(p.x,q.y)
	var extent := Vector2(b.size.x,0)
	if focus:
		film(b,Color(ink,0.13),Color(ink,0.03))
		lamp(p+Vector2(0,7),base-Vector2(0,7),ink,4)
		pointer(q-Vector2(16,29 if confirm else 117),8,ink)
	if taken or confirm: edge(base-Vector2(0,57),q-Vector2(0,57),Color("364751"),1.6)
	if taken:
		film(Rect2(base-Vector2(0,57),Vector2(b.size.x,55)),Color(ink,0.12),Color(ink,0.02),true)
		slashes(q-Vector2(72,21),3,Color(ink,0.7),11,16)
	else:
		var a := p+Vector2(17,12)
		edge(a,a+extent*0.074,ink if focus else RIM,3.3)
	flush()

# The same fixed dial carries a breach, a departure or a lost link. Its
# silhouette still identifies the message when warning colors look alike.
func prompt_dial(p: Vector2,mode: String,ink: Color) -> void:
	collar(p,92,ink)
	halo(p,74,Color(ink,0.31))
	match mode:
		"watch":
			var tip := p+Vector2(0,49)
			for side: int in [-1,1]:
				var a := p+Vector2(side*42,-31)
				var b := p+Vector2(side*37,10)
				var d := p+Vector2(side*25,32)
				var top := p+Vector2(0,-46)
				tri(top,a,p,Color(ink,0.33),Color(ink,0.55),Color(ink,0.04))
				tri(p,a,b,Color(ink,0.04),Color(ink,0.55),Color(ink,0.25))
				tri(p,b,tip,Color(ink,0.04),Color(ink,0.25),Color(ink,0.08))
				stroke(PackedVector2Array([top,a,b,d,tip]),ink,3.5)
			var split := PackedVector2Array([p+Vector2(14,-48),p+Vector2(-10,-3),p+Vector2(10,-6),p+Vector2(-12,45)])
			stroke(split,BLACK,10)
			stroke(split,FROST,2.6)
		"cancel":
			stroke(PackedVector2Array([p+Vector2(6,-22),p+Vector2(6,-41),p+Vector2(-36,-41),p+Vector2(-36,41),p+Vector2(6,41),p+Vector2(6,22)]),ink,3.5)
			edge(p-Vector2(16,0),p+Vector2(44,0),FROST,4)
			stroke(PackedVector2Array([p+Vector2(25,-19),p+Vector2(44,0),p+Vector2(25,19)]),FROST,4)
		"reconnect":
			for i in 2:
				for angle: float in [0.0,PI]:
					arc(p,27+18*i,ink,4-i,angle-0.93,angle+0.93)
			disc(p,8,FROST)
			halo(p,38,Color(ink,0.74))
			edge(p+Vector2(0,9),p+Vector2(0,43),FROST,4)
			edge(p+Vector2(-14,43),p+Vector2(14,43),FROST,3)
	flush()

static func chat_button(canvas: CanvasItem,b: Rect2,over: bool,opacity: float) -> void:
	var small := b.size.x<=110
	var tint := Color(Color("c2edff" if over else "9fc5de"),opacity)
	var at := b.get_center() if small else b.position+Vector2(52,b.size.y*0.5)
	if small:
		Chart.plate(canvas,b,Color("193442" if over else "0d1b23",0.92*opacity),tint if over else Color(Chart.LINE,opacity),8)
	else:
		Chart.control(canvas,b,ACTIVE,false,over)
	# An open speech balloon and three luminous pips.
	canvas.draw_polyline(PackedVector2Array([at+Vector2(-6,11),at+Vector2(-16,11),at+Vector2(-16,-8),at+Vector2(-12,-12),at+Vector2(16,-12),at+Vector2(16,8),at+Vector2(12,11),at+Vector2(2,11),at+Vector2(-6,17),at+Vector2(-6,10)]),tint,2,true)
	for i in 3: canvas.draw_circle(at+Vector2.RIGHT*7*(i-1),2.1,tint)
	if not small:
		Chart.L.draw(canvas,Type.body(),at+Vector2(22,7),Msg.crew_deck_crew_comms,HORIZONTAL_ALIGNMENT_CENTER,b.size.x-94,21,tint)
