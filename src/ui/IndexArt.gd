extends "InstrumentCase.gd"

# A fixed pointer marks the selected record even for identical coats.
func entry(b: Rect2, ink: Color, chosen: bool, over: bool) -> void:
	var a := b.position
	var q := b.end
	var w := b.size.x
	var h := b.size.y
	var y := b.get_center().y
	var value := ink if chosen else (COLD if over else BLUE)
	var foot := q.y-2
	var v := Vector2(0,h*0.5-10)
	var p := Vector2(a.x+2,y)
	film(b,Color(VOID,0.45),Color(VOID,0.16),true)
	film(b,Color(ink,0.24 if chosen else (0.15 if over else 0.056)),Color(ink,0),true)
	rule(a.x,foot,w,value if chosen else Color(value,0.66),0.26)
	if over or chosen:
		edge(p-v,p+v,value,2.9)
		edge(p-v,p-v+Vector2(19,-8),value,1.9)
		edge(p+v,p+v+Vector2(19,8),value,1.9)
		tick(p,5.5,9.0,ICE)
		halo(p,38,Color(ink,0.74))
		halo(Vector2(q.x-12,y),51,Color(ink,0.24),1.8)
		for dir: int in [-1,1]:
			var t := Vector2(q.x-9,y)
			edge(t,t+Vector2(-7,8*dir),ink,2.1)
	if b.size.x>300:
		var t := a+Vector2(42,0)
		edge(t,t+Vector2(63,0),Color(ink,0.39),1.6)
	flush()
