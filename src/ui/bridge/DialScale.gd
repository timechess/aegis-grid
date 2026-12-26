extends RefCounted

# The radio and the master console share one etched bezel. The moving inner
# dial and the outer selector have separate axes and use the caller's clock.
const Art := preload("res://src/ui/bridge/art.gd")
const Ice := Art.Ice
const Lit := Art.Lit
const Frost := Art.Frost
const Dim := Art.Dim
const Ink := Art.Ink
const iceblue := Art.iceblue
const PUNCH := Art.PUNCH

static func paint(canvas: Art,hub: Vector2,radius: float,spin: float,t: float,boot_wave := 1.0) -> void:
	var v := radius/393.
	var a := spin+.21-(1.-boot_wave)*.7
	var c := hub
	# Inner compass, measured in degrees. Only this gimbal turns with the pointer.
	canvas.arc(c,318*v,0,TAU,Color(Ice,.39),1.26)
	canvas.arc(c,285*v,0,TAU,Color(Ice,.14))
	canvas.arc(c,265*v,0,TAU,Color(Ice,.15))
	for j in 180:
		var ang := a+j*TAU/180.
		var d := Vector2.from_angle(ang)
		var major := j%15==0
		var length_:float=16 if major else (10 if j%5==0 else 4)
		var cyan := Lit if major else Color(Ice,.69 if j%5==0 else .36)
		if boot_wave<1.:
			var b := absf(angle_difference(-PI*.5,ang))/PI
			cyan=Color(cyan,cyan.a*(.13+.87*smoothstep(-.07,.0,boot_wave-b)))
			if absf(b-boot_wave)<.009:canvas.shine(c+d*312*v,Lit,3.1)
		canvas.draw_line(c+d*(318.-length_)*v,c+d*318.*v,cyan,2.1 if major else 1.,true)
		if major:
			var h := c+d*(289.*v)
			canvas.draw_set_transform(h,ang+PI*.5)
			canvas.tag(-28,4,"%03d"%(j*2),15,Color(Lit,.91),56,1,canvas.tech)
			canvas.draw_set_transform(Vector2.ZERO)
		if j%15==5:canvas.arc(c,324*v,ang,ang+.111,Color(Ice,.76),1.76)
	for j in 4:
		var angle := j*PI*.5
		var d := Vector2.from_angle(angle)
		var n := d.orthogonal()
		var p := c+d*325.*v
		canvas.draw_colored_polygon(PackedVector2Array([p-n*6,p+n*6,p-d*11]),Frost if j==3 else Dim)
		canvas.draw_line(p-d*40,p-d*64,Color(Ice,.59),1.,true)
		canvas.rule(p.x-3,p.y,6,Ice)
	for j in 12:
		var h := j*PI/6.+.2618
		var d := Vector2.from_angle(h)
		var p := c+d*396.*v
		canvas.dot(p,Ink,3.4)
		canvas.draw_line(p-d*2,p+d*2,Dim,1.1,true)
		if j in [3,4,6,7]:canvas.arc(c,413.*v,h,h+.104,Color(Ice,.41),2.15)
	for side:int in [1,-1]:
		var deg := PI*.5*side-.29
		canvas.arc(c,343.*v,deg,deg+.58,Color(PUNCH,.67),1.33)
		for j in 5:
			var d := Vector2.from_angle(deg+.188+.049*j)
			canvas.draw_line(c+d*342*v,c+d*346*v,Lit,3.,true)
		var a1 := deg+t*.055
		canvas.arc(c,271.*v,a1,a1+.84,Color(Ice,.61))
		canvas.dot(c+Vector2.from_angle(a1+.84)*271.*v,Lit,2.)

static func rail(canvas: Art,hub: Vector2,radius: float,bearing: float,latch: float,heat: float,left := 0.0,reach := 0.91) -> void:
	var c := hub
	var r := radius+40
	var t := bearing
	var d := Vector2.from_angle(t)
	var n := d.orthogonal()
	var q := c+d*r
	var u0 := left-reach
	var u1 := left+reach
	canvas.arc(c,r-10,u0,u1,Color(Ice,.29))
	canvas.arc(c,r+9,u0,u1,Color(Ice,.21))
	for i in 81:
		var u := Vector2.from_angle(lerpf(u0,u1,i/80.))
		canvas.draw_line(c+u*(r-7.),c+u*(r+(6 if i%5==0 else 0)),Color(Ice,.53 if i%5==0 else .22),1.1,true)
	for a:float in [u0,u1]:
		var u := Vector2.from_angle(a)
		canvas.draw_line(c+u*(r-13),c+u*(r+14),Dim,2.,true)
	# Slider on the outside of the scale.
	var f := 1.-.39*latch
	var s := .119*f
	for side:int in [1,-1]:
		var lo := t+side*s
		var hi := t+side*(s+.065)
		canvas.arc(c,r-23,minf(lo,hi),maxf(lo,hi),Color(Ice,.41),2.)
		canvas.arc(c,r-29,t-s,t+s,Color(Ice,.68),1.)
		var x := c+Vector2.from_angle(lo)*(r-18.)
		canvas.shine(x,Ice,1.85)
	canvas.halo(q,76,71,Color(iceblue,.42+.24*heat))
	canvas.arc(c,r-7.,t-s,t+s,Ice,2.5)
	canvas.arc(c,r-7.,t-s*.39,t+s*.39,Frost,3.25)
	var verts := PackedVector2Array([q-d*3.-n*20,q+d*19.,q-d*3.+n*20.,q+d*4.])
	canvas.draw_polygon(verts,PackedColorArray([Lit,Frost,Lit,PUNCH]))
	canvas.shine(q+d*19.,PUNCH,3.8)
