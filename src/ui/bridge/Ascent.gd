extends "res://src/ui/bridge/art.gd"

# One lens and one powered pass for the bridge flyby and the first dock.
# The two cameras diverge only after the engines are in full view.
const Ship := preload("res://src/render/Starfighter.gd")
const IGNITION := 2.355
var age:=-1.
var u:=0.
var size_factor:=1.
var follow:=0.
var location:=Vector2.ZERO
var rotation_flight:=0.
var direction:=Vector2.ZERO
var steady:=false

static func window(t: float,origin: Vector2,zoom: float) -> Vector3:
	var push := smoothstep(.49,1.67,t)
	var settle := smoothstep(1.49,2.92,t)
	var p := origin+Vector2(32,97)*push-Vector2(121,216)*settle
	return Vector3(p.x,p.y,zoom+.112*push-.22*settle)

func centerline(t:float) -> Vector2:
	var proj:=1.-exp(-1.88*maxf(-.16,t))
	return Vector2(-455.+2224.*proj,1448.-1273.*proj-153.*proj*proj)
func scale_at(t:float) -> float:
	return 1.+23.7*exp(-pow(maxf(t,.0)*2.329,1.59))

func ion(side:int,life:float) -> void:
	var port:=Ship.NOZZLE*Vector2(side,1.)
	var p:=location+port.rotated(rotation_flight)*size_factor
	var n:=direction.orthogonal()
	var reach:=(2140.*(1.-follow)+86.*follow)*smoothstep(.05,.65,u)*(1.-smoothstep(1.26,2.61,u))
	reach*=clampf(1620./size_factor,.4,1.)
	if reach<=1. or life<.002:return
	var width:=maxf(1.,size_factor*4.3)
	var gleam:=1.+.065*sin(age*88+side*1.7)
	var vector:=-direction*reach
	var deflect:=n*reach*.009
	for j in 24:
		var f:=fposmod(j*.618+u*(.781+.03*(j%6)),1.)
		var q:=p+vector*f+deflect*f*f+n*(side*width+f*38.*sin(9.1*j+side))
		beam(q,q+vector*.029,1.+.06*width,Color(Ice,(1.-f)*life*.71),Color(Ice,0.))

func aperture_flash() -> void:
	var open:=exp(-absf(age-1.345)*27.)
	var rise:=smoothstep(1.06,1.39,age)*(1.-smoothstep(1.4,1.99,age))
	if rise>.001:
		var o:=Vector2(1061.,508.)
		for j in 162:
			var d:=Vector2.from_angle(2.396*j)
			var r:=fposmod(127.*j+(age-1.32)*(1380.+37.*(j%7)),1237.)
			var p:=o+d*r
			var k:=.64*rise*r/1300.
			beam(p,p+d*r*.123,1.3,Color(Ice,0.),Color(Lit,k))
		if not steady:
			draw_rect(Rect2(0,0,1920,1080),Color(.73,.88,1.,open*.196))
			halo(o,2010.,15.+open*318.,Color(Frost,open*.4))

func flyby_stars() -> void:
	if u<-.35:return
	var glare:=smoothstep(-.25,.14,u)*(1.-smoothstep(.17,.65,u))
	halo(Vector2(277,1097),1001,499,Color("167ddd",.9*glare))
	var f:=smoothstep(.04,.27,u)*(1.-smoothstep(1.46,2.56,u))
	if f>.001:
		for j in 140:
			var p:=Vector2(fposmod(257.58*j-1638.*u,2230.)-150.,fposmod(745.3*j+1183.*u,1330.)-80.)
			var k:=f*.54*clampf((470.-absf((p-location).dot(direction.orthogonal())))/405.,.0,1.)
			if k>.001:beam(p,p-direction*(11.+(j%9)*13.)*(1.-follow),1.,Color(Lit,k),Color(Ice,.0))
		for side:int in [-1,1]:ion(side,f)
