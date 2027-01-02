extends "../ui/port/Exhibit.gd"

const LOBBY_CHAT := Rect2(1514.,31.,83.,73.)
const DRAFT_CHAT := Rect2(1769.,36.,79.,76.)

func action(b: Rect2,caption: String,hot: bool,primary: bool,hue: Color) -> void:
	var p := b.get_center()
	var ink := WHITE if hot else (hue if primary else PALE)
	var small := b.size.x<301.
	var pt := (25 if small else 34) if primary else (22 if small else 29)
	var span := minf(b.size.x*.44,174.)
	if hot or primary:
		halo(p,b.size.x*1.25,b.size.y*1.88,Color(hue,.16 if hot else .064))
		var a := p+Y*31.
		beam(a-X*span,a,1.68,Color(hue,0.),hue)
		beam(a,a+X*span,1.68,hue,Color(hue,0.))
		if hot: spark(a,hue,.88)
	if hot: focus_mark(p,span-8.,hue)
	title(p+Vector2(15.-span,pt*.36),caption,pt,span*2.-30.,ink,MID)

# The opening and final states use a broken orbit. Its moving ends show
# the remaining handoff or reconnect interval, never a decorative scale.
func sweep(p: Vector2,radius: float,hue: Color,left: float) -> void:
	var arc_left := clampf(left,0.,1.)*(PI-.17)
	halo(p,radius*3.4,radius*3.1,Color(hue,.107))
	for i in 2:
		var start := PI*i-1.48
		arc(p,radius,start,start+PI-.17,Color(hue,.23),1.52)
		arc(p,radius,start,start+arc_left,Color(hue,.91),2.27)
		arc(p,radius-7.,start+.48,start+2.52,Color(hue,.18),1.4)
		spark(p+Vector2.from_angle(start+arc_left)*radius,hue,.84)

func prompt_dial(p: Vector2,mode: String,ink: Color,t: float) -> void:
	match mode:
		"watch":
			for side: int in [-1,1]:
				var side_x := X*side
				var split := p+side_x*6.
				trace(split,[-Y*39.,side_x*33.-Y*26.,side_x*28.+Y*11.,Y*42.],ink,4.)
			trace(p,[Vector2(8,-39),Vector2(-8,0),Vector2(6,-5),Vector2(-7,39)],WHITE,2.7)
		"cancel":
			trace(p,[Vector2(7.,-20.),Vector2(7.,-37.),Vector2(-21.,-37.),Vector2(-33.,-25.),Vector2(-33.,37.),Vector2(7.,37.),Vector2(7.,20.)],ink,3.1)
			nav_mark(p+X*18.,"launch",WHITE,63.)
		"reconnect":
			dot(p,6.,WHITE)
			for i in 3:
				var k := fposmod(t*.67+float(i)/3.,1.)
				for side in 2:
					arc(p,9.+42.*k,PI*side-.81,PI*side+.81,Color(ink,1.-k*.69),3.7-k)
