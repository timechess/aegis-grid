extends "Glass.gd"

# A stock model, reward or bounty uses the same projected base.
func _field(b: Rect2,ink: Color,linked: bool,light: float,frost := 0.,baseline := 233.) -> void:
	var top := b.position
	var w := b.size.x
	var h := b.size.y
	var middle := top+X*w*.5
	var left := top+Y*h
	var right := b.end
	var color := ink if linked else Color("6696b8")
	var foot := color.lerp(ICE,frost*.42)
	var k := .16 if linked else .05
	var shade := Color("030e1c",.94)
	var chin := 17.
	var corners := PackedVector2Array([top+Y*chin,top+X*chin,top+X*w,right-Y*chin,right-X*chin,left])
	c.draw_colored_polygon(corners,shade)
	# Two transparent facets meet at the base of the displayed model.
	var rim := Color(color,.045+light*.083)
	var low := Color(color,k+.07+light*.16)
	var well := Color(color,.012)
	c.draw_polygon(corners,PackedColorArray([rim,rim,well,low,low,well]))
	var heel := middle+Y*baseline
	c.draw_polygon(PackedVector2Array([top+Y*42.,heel-X*w*.5,heel+X*w*.5,top+Vector2(w,42.)]),PackedColorArray([well,Color(color,k*.61+light*.08),Color(color,k*.9+light*.13),well]))
	var u := left-Y*2.
	beam(u,u+X*(w-chin),2.2,Color(foot,.26),Color(foot,.82))
	line(right-X*chin-Y*2.,right-Y*(chin+2.),foot,2.)
	beam(right-Y*(chin+2.),right-Y*133.,1.55,foot,Color(foot,0.))
	beam(top+Y*chin,top+Y*134.,1.4,Color(foot,.55),Color(foot,0.))
	line(top+Y*chin,top+X*chin,Color(foot,.88),1.7)
	beam(top+X*chin,top+X*(w-17.),1.4,Color(foot,.88),Color(foot,.05))
	if light>.001:
		var f := 9.*light
		var a := top+Vector2(-f,-f)
		trace(a,[Vector2(0,35),Vector2(0,17),Vector2(17,0),Vector2(56,0)],Color(WHITE,light),2.1)
		trace(right+Vector2(f,f),[Vector2(0,-35),Vector2(0,-17),Vector2(-17,0),Vector2(-56,0)],Color(WHITE,light),2.1)
		spark(heel,Color(ink,light),1.)
	if frost>.01:
		var edge := middle-Y*4.
		var span := (w*.5-18.)*frost
		line(edge-X*span,edge+X*span,Color(ICE,.91*frost),2.5)
		halo(edge,w*1.05,25.,Color(ICE,.32*frost))
		beam(middle,middle+Y*83.,span*2.,Color(ICE,.19*frost),Color(ICE,0.))
		for side: int in [-1,1]:
			line(edge+X*span*side,edge+X*span*side+Vector2(-6.*side,7.),Color(WHITE,frost),1.85)

func _project(p: Vector2,tone: Color,side: float,light: float,age: float,rise := 91.) -> void:
	var floor_ := p+Y*rise
	var span := (side*.45+7.*light)
	halo(p,side*1.86,side*1.7,Color(tone,.21+.12*light))
	halo(floor_,span*2.58,23.,Color(tone,.33+.15*light))
	var half := Color(tone,.54+light*.37)
	for i in 2:
		var path := PackedVector2Array()
		for n in 34:
			var a := PI*i+.102+(PI-.204)*n/33.
			path.append(floor_+Vector2(cos(a)*span,sin(a)*9.))
		c.draw_polyline(path,half,1.35,true)
	var phase := age*1.32
	var lens_point := floor_+Vector2(span*cos(phase),9.*sin(phase))
	spark(lens_point,Color(tone,.72),.9)

func heading(n: int,caption: String,accent := AMBER,width := 417.) -> void:
	var start := Vector2(72.,87.)
	num(start,"%02d"%n,31,46.,accent)
	line(start+Vector2(52.,10.),start+Vector2(65.,-26.),Color(DIM,.8),1.7)
	title(start+Vector2(86.,5.),caption,50,width)

func focus_mark(p: Vector2,span: float,ink: Color,held := false) -> void:
	# Opposed, cut corners hold the caption without implying a page turn.
	for s: int in [-1,1]:
		var end := p+X*(span-(6. if held else 0.))*s
		trace(end,[Vector2(0,-9)*s,Vector2(0,6)*s,Vector2(-7,13)*s,Vector2(-15,13)*s],ink,2.1)
		line(end+X*(4.*s)-Y*(5.*s),end+X*(4.*s)+Y*(3.*s),Color(ink,.61*ink.a),1.65)
# One effect readout follows the focus. Keep the primary gallery legible
# even when the longest module in a five-way discovery is highlighted.
const BRIEF_WIDTH := 1280.
static func brief_size(n: int) -> int:
	var pt := 28
	while pt>20 and Effects.effect_lines(L.effect(n),BRIEF_WIDTH,pt).size()>3: pt -= 1
	return pt

func axis(y: float,x: float,hue: Color) -> void:
	var at := Vector2(x,y)
	beam(Vector2(95.,y),at,1.42,Color(hue,0.),Color(hue,.63))
	beam(at,Vector2(1825.,y),1.42,Color(hue,.63),Color(hue,0.))
	beam(at-X*43.,at,2.7,Color(hue,0.),hue)
	beam(at,at+X*43.,2.7,hue,Color(hue,0.))
	spark(at,hue,1.35)

func brief(n: int,hue: Color,center := 878.) -> void:
	var data: Dictionary = DATA[n]
	var pt := brief_size(n)
	var lines := Effects.effect_lines(L.effect(n),BRIEF_WIDTH,pt)
	var limit := Effects.limits(data)
	var offset := center-(lines.size()-1)*(pt+11.)*.5-(10. if limit else -9.)
	var accent := hue.lerp(WHITE,.34)
	halo(Vector2(960.,center),2293.,458.,Color(DEEP,.92))
	for i in lines.size():
		var origin := Vector2(roundf(960.-Effects.text_width(lines[i],pt)*.5),roundf(offset+i*(pt+11.)))
		Effects.amounts(c,origin,lines[i],pt,PALE,accent)
	if limit: write(Vector2(460.,offset+lines.size()*(pt+11.)+9.),limit,22,1000.,DIM,MID)
