extends "Glass.gd"

# The same optical plane as the briefing, below the safe area of the controls.
# The projection can also draw in a child view without allocating another sky.
const Field := preload("../BriefingField.gd")
const SIZE := Vector2(1920,1080)
var sky: Field
var age := 0.
var time := 0.
var steady := false

func mount(owner: Control) -> void:
	c = owner
	sky = Field.new()
	c.add_child(sky)

func begin(bridge: Control,reduced_motion: bool,economy: bool) -> void:
	steady = reduced_motion
	age = 0.
	time = 0.
	sky.inherit_view(bridge,economy)
	sky.travel(1,true)
	c.queue_redraw()

func advance(delta: float) -> void:
	age += delta
	if steady and age>delta: return
	var aim := (c.get_local_mouse_position()-c.size*.5)/SIZE*2.
	if not steady:
		time += delta
		sky.advance(delta,aim.clamp(-Vector2.ONE,Vector2.ONE))
	c.queue_redraw()

func screen() -> void:
	var offset := (c.size-SIZE)*.5
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("01091849"))
	c.draw_set_transform(offset)
	beam(Vector2(960,862),Vector2(960,c.size.y-offset.y),c.size.x,Color(DEEP,0),Color("0107158c"))

func reveal(delay := 0.,period := .22) -> float:
	return 1. if steady else smoothstep(delay,delay+period,age)

func sight(p: Vector2,radius: float,hue: Color,angle: float,weight := 1.) -> void:
	halo(p,radius*1.67,radius*1.56,Color(hue,.096*weight))
	halo(p,radius*1.15,radius*1.15,Color(DEEP,.56))
	arc(p,radius-6.,0.,TAU,Color(hue,.17*weight))
	var span := reveal() * (PI-.14)
	for half in 2:
		var a := angle+PI*half
		arc(p,radius,a,a+span,Color(hue,.48*weight))
		arc(p,radius+6.,a+.07,a+span*.23,Color(hue,.71*weight),1.9)
		if half==0: spark(p+Vector2.from_angle(a)*radius,Color(hue,weight),.93)
		else: dot(p+Vector2.from_angle(a)*radius,2.75,Color(hue,weight))

func tab(b: Rect2,msg: String,selected: bool,over: bool,pt := 29) -> void:
	var p := b.get_center()
	var width := b.size.x-32.
	var ink := WHITE if selected else (ICE if over else DIM)
	title(p+Vector2(-width*.5,pt*.34),msg,pt,width,ink,MID)
	if not selected and not over: return
	var base := p+Y*(pt*.85)
	var u := X*minf(width*.5,pt*2.43)
	for side: int in [-1,1]:
		beam(base,base+u*side,1.6,ICE,Color(ICE,0.))
	if selected: spark(base,ICE,.82)

func return_link(b: Rect2,over: bool,msg := "") -> void:
	var p := b.position+Y*b.size.y*.5
	var ink := WHITE if over else PALE
	nav_mark(p+X*22.,"bridge" if msg==Msg.ban_panel_bridge else "back",ink,42.,over)
	write(p+Vector2(55,8),Msg.relay_console_back if msg.is_empty() else msg,24,b.size.x-55,ink)

func launch(b: Rect2,msg: String,over: bool,mark := "launch") -> void:
	var p := b.end-Vector2(47,b.size.y*.5)
	var ink := ICE if over else PALE
	title(Vector2(b.position.x,p.y+13.),msg,36,b.size.x-113.,WHITE,RIGHT)
	beam(p+Vector2(-260,31),p+Vector2(-38,31),1.5,Color(ink,0.),Color(ink,.82))
	arc(p,38.,-.67,2.33,Color(ink,.71))
	arc(p,38.,2.49,4.87,Color(AMBER,.96),2.4)
	spark(p+Vector2.from_angle(2.33)*38.,AMBER,.88)
	if over:
		halo(p,86,82,Color(ICE,.21))
		arc(p,43.,-.58,1.05,ICE,2.)
	nav_mark(p+X*(2. if over else 0.),mark,WHITE,46.,over)
