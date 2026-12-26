extends "../ui/DeckArt.gd"

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const Chart := preload("res://src/ui/StarChart.gd")
const Type := preload("res://src/ui/bridge/Type.gd")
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

static func chat_button(canvas: CanvasItem,b: Rect2,over: bool,opacity: float) -> void:
	var small := b.size.x<=110
	var tint := Color(Color("c2edff" if over else "9fc5de"),opacity)
	var at := b.get_center() if small else b.position+Vector2(33,b.size.y*0.5)
	Chart.plate(canvas,b,Color("193442" if over else "0d1b23",0.92*opacity),tint if over else Color(Chart.LINE,opacity),8)
	# An open speech balloon and three luminous pips.
	canvas.draw_polyline(PackedVector2Array([at+Vector2(-6,11),at+Vector2(-16,11),at+Vector2(-16,-8),at+Vector2(-12,-12),at+Vector2(16,-12),at+Vector2(16,8),at+Vector2(12,11),at+Vector2(2,11),at+Vector2(-6,17),at+Vector2(-6,10)]),tint,2,true)
	for i in 3: canvas.draw_circle(at+Vector2.RIGHT*7*(i-1),2.1,tint)
	if not small:
		Chart.L.draw(canvas,Type.body(),at+Vector2(20,8),Msg.crew_deck_crew_comms,HORIZONTAL_ALIGNMENT_CENTER,b.size.x-65,21,tint)
