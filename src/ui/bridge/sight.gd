extends Node2D
# The local eye has no cursor while looking outside. An input on the instrument
# brings the acquisition mark back. Hit areas always use the unaltered pointer.
const Ink:=Color("06131f")
const Ice:=Color("79dfff")
const White:=Color("ecfcff")
var spot:=Vector2.ZERO
var last_motion:=-100.
var pushed:=-100.
var time:=-1.
var held:=false
var kind:=""
var aim_angle:=0.
var pulse:=0.
var damped:=false
var outside:=false
func _ready() -> void:
	z_index=2
	hide()
	get_window().mouse_exited.connect(leave)
	get_window().focus_exited.connect(leave)
func leave() -> void:
	outside=true
	held=false
	hide()
func handle(e:InputEvent) -> void:
	if e is InputEventKey or e is InputEventJoypadButton:
		if e.is_pressed():last_motion=-100.
		return
	if not e is InputEventMouse:return
	outside=false
	spot=e.position
	last_motion=time
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		held=e.pressed
		if held:pushed=time
func acquire(panel:Control,active:bool) -> void:
	time=panel.tick
	damped=panel.prefs.steady
	var recent:=time-last_motion
	visible=active and not outside and (held or recent<2.24)
	if not visible:return
	position=spot
	scale=Vector2.ONE*clampf(1550./get_window().size.x,1.,1.49)
	var at:Vector2=(spot-panel.position)/panel.scale
	var id:String=panel.armed if held and panel.armed!="" else panel.point(at)
	kind="arrow"
	if id in ["wheel","turn","gain"]:kind="dial"
	elif id in ["lever","window"]:kind="lever"
	elif id!="":kind="select"
	aim_angle=(at-panel.hub).angle()
	modulate.a=1. if held else 1.-smoothstep(1.41,2.22,recent)
	pulse=1. if damped else smoothstep(.0,.247,time-pushed)
	queue_redraw()
func _draw() -> void:
	var r:=11. if held else 14.
	var here:=Vector2.ZERO
	var tint:=Ice if held else White
	if pulse<1.:
		draw_arc(here,13.+20.*pulse,0.,TAU,46,Color(Ice,.7*(1.-pulse)),1.7,true)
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
