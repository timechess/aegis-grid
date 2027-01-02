extends "port/Exhibit.gd"

const S := Run.Survival

# Expedition picks share the dock's projection plane. The short label is
# permanent so all three offers can be compared, even with a full rack.
func backdrop(offset: Vector2,swapping: bool) -> void:
	c.draw_rect(Rect2(-offset,c.size),Color("020b16a4"))
	halo(Vector2(968.,765.),2854.,938.,Color(DEEP,.86))
	if not swapping: beam(Vector2(156.,817.),Vector2(1910.,817.),1.3,Color(ICE,.34),Color(ICE,0.))

func action(b: Rect2,caption: String,lit: bool,tone: Color,mark := "") -> void:
	var hot: bool = c.highlights.over(b)
	channel(b,tone,lit,hot)
	var tint := WHITE if lit or hot else PALE
	var p := b.position+Y*b.size.y*.5
	if mark:
		nav_mark(p+X*27.,mark,tint,38.,hot or lit)
		write(p+Vector2(58.,9.),caption,25,b.size.x-62.,tint,LEFT)
	else: write(p+Y*9.,caption,25,b.size.x,tint,MID)

func offer(b: Rect2,card: Dictionary,lit: bool,settle: float) -> Color:
	var id: int = card.id
	var module: bool = card.kind==S.FIT
	var tone: Color = Grades[DATA[id].tier].lerp(WHITE,.4) if module else Color(Effects.ACCENT[id]).lerp(WHITE,.2)
	var label: String = DATA[id].name if module else P.NAMES[id]
	var category: String = [Msg.mode_panel_activate_faction,Msg.modules_strengthen_faction,Msg.mode_panel_combat_module,Msg.mode_panel_promote_faction][card.kind]
	var x := b.get_center().x
	var lift := settle if lit else .0
	var curve := 26.*pow((x-960.)/560.,2.)
	var p := Vector2(x,348.-curve-14.*lift)
	var radius := 137.+6.*lift
	for s in 2:
		var a := PI*s-.92+.28*lift
		arc(p,radius,a,a+1.44,Color(tone,.22+.49*lift),1.55)
		if lit:
			arc(p,radius+7.,a+.15,a+.73,tone,2.27)
			spark(p+Vector2.from_angle(a)*radius,tone,.85)
	_project(p,tone,210.,lift,x*.03+lift,445.-curve*.58-p.y)
	if module:
		Marks.paint(c,id,p,188.+20.*lift)
		rank_at(Vector2(x-172.,230.),DATA[id].tier)
	else: badge(id,p,166.+19.*lift)
	var head := Vector2(b.position.x,523.)
	module_title(head,label,42,b.size.x,WHITE if lit else PALE,MID)
	if card.kind==S.GROW: category = L.t(category)+"   +%d"%S.amount(card)
	write(head+Y*48.,category,24,b.size.x,tone,MID)
	if lit: focus_mark(Vector2(x,559.),151.,tone)
	return tone

func readout(body: String,ink: Color,x: float) -> void:
	axis(615.,x,ink)
	var pt := 29
	var lines := Effects.effect_lines(body,BRIEF_WIDTH,pt)
	while lines.size()>4 and pt>19:
		pt -= 1
		lines = Effects.effect_lines(body,BRIEF_WIDTH,pt)
	var y := 721.-(lines.size()-1)*(pt+10.)*.5
	for line_ in lines:
		var at := Vector2(roundf(960.-Effects.text_width(line_,pt)*.5),roundf(y))
		Effects.amounts(c,at,line_,pt,PALE,ink.lerp(WHITE,.25))
		y += pt+10.

func mount(b: Rect2,n: int,hot: bool) -> void:
	var p := b.get_center()
	if not n:
		line(p-X*9.,p+X*9.,Color(DIM,.44))
		line(p-Y*9.,p+Y*9.,Color(DIM,.44))
		return
	if hot: halo(p,151.,123.,Color(ICE,.22))
	Marks.paint(c,n,p,81. if hot else 74.)
	if hot: beam(p+Vector2(-33,45),p+Vector2(33,45),2.,ICE,Color(ICE,0.))
