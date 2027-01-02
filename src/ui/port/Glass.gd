extends RefCounted

const Inlay := preload("../ModuleArt.gd")
const Grades := preload("../AegisTokens.gd").TIER_METALS
const Layout := preload("Layout.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const P := Run.P
const DATA := Run.DATA
const Flight := preload("../CampaignText.gd")
const Effects := preload("../EffectText.gd")
const L := preload("../FlightText.gd")
const Msg: Dictionary = L.Lex.ZH.messages
const Face := preload("../bridge/Type.gd")
const Marks := preload("../PortMarks.gd")
const BADGES := preload("res://src/render/FactionBadges.gd").BADGES
const Chart := preload("../StarChart.gd")
const Forecast := preload("../DockForecast.gd")
const Dialog := preload("../DockDialog.gd")
const WHITE := Color("f2fcff")
const PALE := Color("d3eafb")
const ICE := Color("85deff")
const BLUE := Color("3daceb")
const DIM := Color("a1bdcf")
const SOFT := Color("739ab6")
const DEEP := Color("041325")
const AMBER := Color("ffb665")
const GOLD := Color("ffce84")
const MINT := Color("81f2d3")
const RED := Color("ff9681")
const LEFT := HORIZONTAL_ALIGNMENT_LEFT
const MID := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const X := Vector2.RIGHT
const Y := Vector2.DOWN
var c: Control
var r: Run:
	get: return c.r
var now: float:
	get: return c.sky.clock
var figures := Face.caption(0,true)
var english := Face.caption(1)
var alpha := 1.

func title(at: Vector2,msg: String,pt: int,width: float,ink := WHITE,alignment := LEFT) -> void:
	var phrase := L.t(msg)
	var font := english if L.english else Face.legend(phrase)
	if L.english: phrase = phrase.to_upper()
	write(at,phrase,pt,width,ink,alignment,font)

# Item names use the same upright family as their fitted and cargo labels,
# even when every character happens to exist in the cut-lettering subset.
func module_title(at: Vector2,msg: String,pt: int,width: float,ink := WHITE,alignment := LEFT) -> void:
	if L.english: title(at,msg,pt,width,ink,alignment)
	else: write(at,msg,pt,width,ink,alignment,Face.display())

func write(at: Vector2,msg: String,pt: int,width: float,ink := PALE,alignment := LEFT,font: Font = null) -> void:
	if not font: font = Face.body()
	var phrase := L.t(msg)
	var actual := L.fitted(font,phrase,width,pt)
	c.draw_string(font,at.round(),phrase,alignment,width,actual,fade(ink))

func num(at: Vector2,msg: String,pt: int,width: float,ink := WHITE,alignment := LEFT) -> void:
	c.draw_string(figures,at.round(),msg,alignment,width,L.fitted(figures,msg,width,pt),fade(ink))

func rank_at(at: Vector2,tier: int) -> void:
	var metal: Color = Grades[tier].lerp(WHITE,.47)
	var tag := (L.msg("build_panel_tier")%"").strip_edges()
	if L.english:
		write(at-Y*3.,tag.to_upper(),18,40.,metal,LEFT,english)
		at += X*43.
	else:
		write(at+Vector2(25.,-2.),tag,21,28.,metal,LEFT,Face.display())
	num(at,str(tier),34,26.,metal)

func fade(ink: Color,amount := 1.) -> Color:
	return Color(ink,ink.a*alpha*amount)

func beam(a: Vector2,b: Vector2,w: float,u: Color,v: Color) -> void:
	if a.distance_squared_to(b)<.15: return
	var n := (b-a).normalized().orthogonal()*w*.5
	c.draw_polygon(PackedVector2Array([a+n,b+n,b-n,a-n]),PackedColorArray([fade(u),fade(v),fade(v),fade(u)]))

func line(a: Vector2,b: Vector2,ink: Color,w := 1.4) -> void:
	c.draw_line(a,b,fade(ink),w,true)

func halo(p: Vector2,x: float,y: float,ink: Color) -> void:
	Chart.glow(c,p,Vector2(x,y),fade(ink))

func arc(p: Vector2,radius: float,a: float,b: float,ink: Color,w := 1.4) -> void:
	if b<=a or radius<1.: return
	c.draw_arc(p,radius,a,b,clampi(ceili((b-a)*radius/4.5),8,162),fade(ink),w,true)

func dot(p: Vector2,radius: float,ink: Color) -> void:
	c.draw_circle(p,radius,fade(ink),true,-1,true)

func spark(p: Vector2,ink: Color,s := 1.) -> void:
	halo(p,57.*s,5.*s,Color(ink,.5*ink.a))
	halo(p,23.*s,23.*s,Color(ink,.47*ink.a))
	dot(p,2.6*s,ink)
	dot(p,1.4*s,Color(WHITE,ink.a))

func trace(p: Vector2,path: PackedVector2Array,ink: Color,w := 1.8) -> void:
	var points := Transform2D(0.,p)*path
	c.draw_polyline(points,fade(ink),w,true)

func badge(t: int,p: Vector2,side: float,amount := 1.) -> void:
	var tint := Color(Effects.ACCENT[t]).lerp(WHITE,.17)
	c.draw_texture_rect(BADGES[t],Rect2((p-Vector2.ONE*side*.5).round(),Vector2.ONE*side),false,fade(tint,amount))

func coin(p: Vector2,ink: Color,scale_ := 1.) -> void:
	var radius := 10.*scale_
	for i in 2: arc(p,radius,i*PI+.14,(i+1)*PI-.14,ink,2.*scale_)
	var x := X*3.25*scale_
	var y := Y*6.2*scale_
	c.draw_colored_polygon(PackedVector2Array([p-y,p+x,p+y,p-x]),fade(ink))

func arrow(p: Vector2,ink: Color,side := 1.,scale_ := 1.) -> void:
	var x := X*scale_*side
	var y := Y*scale_
	line(p-16*x,p+15*x,ink,2.)
	c.draw_polyline(PackedVector2Array([p+4*x-10*y,p+15*x,p+4*x+10*y]),fade(ink),2.,true)

func seal(p: Vector2,kind: String,ink: Color) -> void:
	match kind:
		"strategy":
			trace(p,[Vector2(-13,-6),Vector2(0,2),Vector2(13,-6)],ink)
			trace(p,[Vector2(-13,2),Vector2(0,10),Vector2(13,2)],ink)
		"bans":
			for i in 3:
				var u := Vector2.from_angle(TAU*i/3.-PI*.5)*12.
				var v := u.rotated(TAU/3.)
				line(p+u.lerp(v,.26),p+u.lerp(v,.74),ink,1.8)
				arc(p+u,3.6,.0,TAU,ink,1.8)
			dot(p,2.4,ink)
		"receipt","tag":
			for j in 3:
				trace(p+Y*(j-1)*7,[Vector2(-14,-4),Vector2(0,1),Vector2(14,-4)],ink)
		"exit","close","overview":
			arrow(p,ink,-1.)
		"intel":
			trace(p,[Vector2(-13,11),Vector2(0,-13),Vector2(13,11),Vector2(0,5),Vector2(-13,11)],ink,1.7)
			dot(p,2.2,ink)
		"stats":
			for i in 3:
				line(p+X*(-9+9*i)+Y*11,p+X*(-9+9*i)-Y*(i*6-1),ink,4.)
		"target":
			for i in range(4):
				var a := i*PI*.5
				arc(p,12.,a+.24,a+1.33,ink,1.65)
				var axis := Vector2.from_angle(a)
				line(p+axis*8.,p+axis*16.,ink,1.65)
			dot(p,2.65,ink)
		"shop":
			trace(p,[Vector2(-13,-6),Vector2.ZERO,Vector2(13,-6),Vector2(0,-13),Vector2(-13,-6),Vector2(-13,7),Vector2(0,14),Vector2(13,7),Vector2(13,-6)],ink)
			line(p,p+Y*14,ink)
		"roll":
			for i in 2:
				var s := 1.-i*2.
				arc(p,13.,i*PI-.16,i*PI+2.48,ink,2.)
				var pt := p+Vector2(-10,8)*s
				trace(pt,[Vector2(1,-8)*s,Vector2.ZERO,Vector2(8,1)*s],ink,2.)
		"lock":
			for i in 6:
				var dir := X.rotated(PI/6.+PI*i/3.)
				line(p,p+dir*16.,ink,1.75)
				for side: int in [-1,1]:
					line(p+dir*7.,p+dir*11.+dir.orthogonal()*4.*side,ink,1.55)
		"up":
			for j in 2: trace(p+Y*(j*8-4),[Vector2(-11,4),Vector2(0,-3),Vector2(11,4)],ink,2.2)

func button(b: Rect2,key: String,msg: String,glyph := "",tint := PALE,pt := 22) -> bool:
	var hot: bool = c.zone(b,key)
	var ink := WHITE if hot else tint
	var at := b.position+Y*b.size.y*.5
	if hot:
		halo(b.get_center(),b.size.x*1.24,71.,Color(ICE,.122))
		beam(at+Vector2(7.,21.),at+Vector2(b.size.x-13.,21.),1.45,AMBER,Color(AMBER,0.))
	if glyph!="":
		seal(at+X*23.,glyph,ink)
		write(at+Vector2(52.,pt*.36),msg,pt,b.size.x-58.,ink,LEFT)
	else: write(at+Y*pt*.36,msg,pt,b.size.x,ink,MID)
	return hot

func roles(tags: Array,p: Vector2,width: float,pt := 21) -> void:
	var labels := tags.size()<=3
	var span := minf(154. if labels else pt*1.85,width/maxi(1,tags.size()))
	for i in tags.size():
		var a := p+X*span*i
		var icon := minf(span-2.,pt*1.48)
		badge(tags[i],a+X*icon*.5,icon)
		if labels: write(a+Vector2(icon+5.,pt*.35),P.NAMES[tags[i]],pt,span-icon-14.,Color(Effects.ACCENT[tags[i]]).lerp(WHITE,.39))

func back(key := "close") -> void:
	button(Layout.BACK,key,Msg.relay_console_back,"close",PALE,24)

func page(title_: String,return_key := "close") -> void:
	title(Vector2(116.,163.),title_,51,1355.)
	back(return_key)
	beam(Vector2(119.,200.),Vector2(1667.,200.),1.42,Color(ICE,.48),Color(ICE,0.))
	spark(Vector2(122.,200.),ICE,.78)

func channel(b: Rect2,tone: Color,selected: bool,over: bool) -> void:
	var anchor := Vector2(b.position.x,b.get_center().y)
	if over or selected:
		beam(anchor,anchor+X*b.size.x,b.size.y*.84,Color(tone,.125),Color(tone,0.))
		line(anchor-Y*b.size.y*.25,anchor+Y*b.size.y*.25,tone,2.56)
	beam(b.end-X*b.size.x,b.end,1.4,Color(tone,.52 if selected or over else .18),Color(tone,0.))

func orbit(p: Vector2,rad: float,hue: Color,selected := false) -> void:
	halo(p,rad*3.9,rad*3.7,Color(hue,.131 if selected else .078))
	for side in 2:
		var a := side*PI+.32+(.02*now if selected else 0.)
		arc(p,rad,a,a+PI-.15,Color(hue,.55 if selected else .34),1.42)
		arc(p,rad+6.,a+.67,a+1.42,Color(hue,.84),1.92)
		if selected: spark(p+Vector2.from_angle(a)*(rad),hue,.8)
