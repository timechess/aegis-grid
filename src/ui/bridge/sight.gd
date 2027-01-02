extends Node2D
# The local eye has no cursor while looking outside. An input on the instrument
# brings the acquisition mark back. Hit areas always use the unaltered pointer.
const Ink:=Color("06131f")
const Ice:=Color("79dfff")
const White:=Color("ecfcff")
var spot:=Vector2.ZERO
var last_motion:=-100.
var time:=-1.
var held:=false
var kind:=""
var aim_angle:=0.
var damped:=false
var outside:=false
var charge:=0.
# Sample at draw time so a high polling rate never grows the trail.
var trace:=PackedVector3Array()
func _ready() -> void:
	z_index=2
	hide()
	get_window().mouse_exited.connect(leave)
	get_window().focus_exited.connect(leave)
func leave() -> void:
	outside=true
	trace.clear()
	held=false
	hide()
func handle(e:InputEvent) -> void:
	if e is InputEventKey:
		if e.is_pressed():last_motion=-100.
		return
	if not e is InputEventMouse:return
	outside=false
	spot=e.position
	last_motion=time
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		held=e.pressed
func follow(now:float,steady:bool,active:bool) -> void:
	time=now
	damped=steady
	var recent:=time-last_motion
	visible=active and not outside and (held or recent<2.24)
	if not visible or damped:trace.clear()
	if not visible:return
	if not damped:
		while not trace.is_empty() and (time-trace[0].z>.158 or trace.size()>=22):trace.remove_at(0)
		if trace.is_empty() or (trace[-1]-Vector3(spot.x,spot.y,time)).length_squared()>10.:
			trace.append(Vector3(spot.x,spot.y,time))
	position=spot
	scale=Vector2.ONE*clampf(1550./get_window().size.x,1.,1.49)
	modulate.a=1. if held else 1.-smoothstep(1.41,2.22,recent)
	queue_redraw()

func acquire(panel:Control,active:bool) -> void:
	follow(panel.tick,panel.prefs.steady,active)
	if not visible:return
	var at:Vector2=(spot-panel.position)/panel.scale
	var id:String=panel.armed if held and panel.armed!="" else panel.point(at)
	kind="arrow"
	if id in ["wheel","turn","gain"]:kind="dial"
	elif id in ["lever","window"]:kind="lever"
	elif id=="globe":
		kind="drive"
		charge=float(held)
	elif id not in ["","dismiss"]:kind="select"
	aim_angle=(at-panel.hub).angle()
func _afterglow() -> void:
	var prev:=Vector2.ZERO
	for i in range(trace.size()-1,-1,-1):
		var pt:=trace[i]
		var pos:=(Vector2(pt.x,pt.y)-spot)/scale
		var k:=1.-smoothstep(.0,.158,time-pt.z)
		if prev.distance_squared_to(pos)>65536.:break
		if prev!=pos:
			draw_line(prev,pos,Color(Ice,.18*k),3.7*k+.7,true)
			draw_line(prev,pos,Color(White,.58*k),1.2,true)
			draw_circle(pos,1.+.91*k,Color(Ice,.83*k))
		prev=pos

func _draw() -> void:
	var r:=11. if held else 14.
	var here:=Vector2.ZERO
	var tint:=Ice if held else White
	if not damped:_afterglow()
	if kind=="drive":
		draw_arc(here,16.,0.,TAU,44,Color(Ink,.73),4.5,true)
		draw_arc(here,16.,0.,TAU,44,Color(Ice,.55),1.35,true)
		if charge>.002:draw_arc(here,16.,-PI*.5,TAU*charge-PI*.5,54,White,3.4,true)
		draw_circle(here,3.1,Ink)
		draw_circle(here,1.86,White)
		for i in 4:
			var u:=Vector2.from_angle(PI*i*.5+.71+charge*.91)
			draw_line(u*12.,u*22.,Ink,4.,true)
			draw_line(u*12.,u*22.,Ice,1.68,true)
		return
	if kind=="arrow" or kind=="select":
		var z:=.81 if held else 1.
		draw_set_transform(here,-.596,Vector2(z,z))
		var tip:=PackedVector2Array([here,Vector2(-10,26),Vector2(0,20),Vector2(10,26),here])
		draw_polyline(tip,Color(Ink,.86),4.8,true)
		draw_colored_polygon(tip.slice(0,4),Color(Ink,.93))
		draw_polyline(tip,tint,1.85,true)
		draw_colored_polygon(PackedVector2Array([here,Vector2(-6.,20.),Vector2(0,16.)]),Ice)
		if kind=="select":
			draw_line(Vector2(0,6),Vector2(0,17),White,2.,true)
			draw_line(Vector2(-4,27),Vector2(4,27),Ice,2.33,true)
		return
	draw_circle(here,4.,Ink)
	draw_circle(here,2.32,tint)
	draw_set_transform(here,aim_angle if kind=="dial" else 0.)
	for side:int in [-1,1]:
		var x:=1. if kind=="dial" else 0.
		var q:=Vector2(x*4.,r*side)
		var v:=PackedVector2Array([q+Vector2(-7,-6*side),q,q+Vector2(7,-6*side)])
		draw_polyline(v,Ink,5.,true)
		draw_polyline(v,tint,2.22,true)
	if kind=="dial":
		draw_arc(here,r,-.79,.79,14,Ink,4.,true)
		draw_arc(here,r,-.79,.79,14,Ice,1.65,true)
