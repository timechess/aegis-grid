extends "res://src/ui/bridge/art.gd"
# The pilot HUD and the hull are the same 2D nodes as in combat.
const ShipPacts:=preload("res://src/build/Pacts.gd")
const Ship:=preload("res://src/render/Starfighter.gd")
const HUD:=preload("res://src/render/DiegeticHUD.gd")
const ArenaShader:=preload("res://assets/shaders/Space.gdshader")
const CENTER:=Vector2(960,540)
var age:=-1.
var u:=0.
var fighter:=preload("res://src/render/FlightHull.gd").new()
var ring:=HUD.new()
var sky:=ColorRect.new()
var flame:=ColorRect.new()
var close_up:=Ship.new()
var sky_mat:=ShaderMaterial.new()
var size_factor:=1.
var follow:=0.
var location:=Vector2.ZERO
var rotation_flight:=0.
var direction:=Vector2.ZERO
var steady:=false
var arc_segment:=0.
const HANDOVER:=4.625
var landing:=CENTER
var size_end:=1.
var attitude:=.0

# PilotFlow has committed the loadout and spawned the live arena. Read the
# actual camera and ship, without simulating a second fighter or spending ticks.
func align_to(lab:Node2D) -> void:
	size_end=lab.camera.current_zoom.x
	landing=CENTER+(lab.ship.pos-lab.camera.center)*size_end
	attitude=lab.ship.heading.angle()+PI*.5
	ring.read_ship(lab.ship,lab.duel.shield,lab.tick,lab.steady,lab.duel.pulse>0)
	fighter.servo=lab.ship.heading.angle_to(lab.ship.gun)
	fighter.integrity(lab.duel.shield,ring.heat_ratio,lab.ship.locked,lab.tick,lab.steady,
		ring.overload_at,lab.ship.pacts.active_layers(ShipPacts.HEAT),lab.duel.hit_fx>0)
	sky_mat.set_shader_parameter("sector_id",float(lab.stage_id))
	sky_mat.set_shader_parameter("economy",lab.economy)

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	sky.size=Vector2(1920.,1080.)
	sky.mouse_filter=MOUSE_FILTER_IGNORE
	sky_mat.shader=ArenaShader
	sky.material=sky_mat
	sky_mat.set_shader_parameter("extent",sky.size)
	sky_mat.set_shader_parameter("origin",Vector2.ZERO)
	sky_mat.set_shader_parameter("sector_id",0.)
	sky.show_behind_parent=true
	add_child(sky)
	flame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	flame.size=sky.size
	flame.material=ShaderMaterial.new()
	flame.material.shader=preload("res://src/ui/bridge/plume.gdshader")
	flame.show_behind_parent=true
	add_child(flame)
	add_child(close_up)
	close_up.showroom=true
	close_up.set_process(false)
	add_child(fighter)
	fighter.set_process(false)
	add_child(ring)
func centerline(t:float) -> Vector2:
	var proj:=1.-exp(-1.88*maxf(-.16,t))
	return Vector2(-455.+2224.*proj,1448.-1273.*proj-153.*proj*proj)
func scale_at(t:float) -> float:
	return 1.+23.7*exp(-pow(maxf(t,.0)*2.329,1.59))
# Preserve the silhouette of the planet while the flight chart closes over it.
# This is the first passage's centre and radius in the game's Space shader.
const GLOBE:=CENTER+Vector2(.47+.10*cos(2.1),.34*sin(1.8))*1080.
const RADIUS:=.267*1080.
func register_chart(origin:Vector2,zoom:float) -> void:
	if not sky.visible:
		sky.position=Vector2.ZERO
		sky.scale=Vector2.ONE
		return
	sky.scale=Vector2.ONE*maxf(1.,1048.*zoom/RADIUS)
	sky.position=origin-GLOBE*sky.scale
func advance(t:float) -> void:
	age=t
	u=age-2.355
	follow=smoothstep(.964,2.08,u)
	fighter.visible=u>=.74
	rotation_flight=lerpf(1.017-.068*smoothstep(.18,.9,u),attitude,smoothstep(.94,2.08,u))
	location=centerline(u).lerp(landing,follow)
	direction=Vector2.UP.rotated(rotation_flight)
	size_factor=scale_at(u)+(size_end-1.)*follow
	fighter.position=location
	fighter.rotation=rotation_flight
	fighter.scale=Vector2.ONE*size_factor
	fighter.showroom=false
	fighter._time=age
	fighter.sweep=smoothstep(.14,.65,u)*(1.-smoothstep(1.16,2.36,u))*.86
	fighter.queue_redraw()
	var shade:=1.-smoothstep(.22,.498,u)
	close_up.visible=u>-.16 and u<1.
	close_up.position=location
	close_up.rotation=rotation_flight
	close_up.scale=Vector2.ONE*size_factor
	close_up._time=age
	close_up.sweep=fighter.sweep
	close_up.modulate=Color.WHITE.lerp(Color(.18,.34,.51),shade)
	close_up.modulate.a=1.-smoothstep(.86,.99,u)
	close_up.queue_redraw()
	fighter.modulate.a=smoothstep(.74,.86,u)
	flame.visible=u>.04 and u<2.61
	var life:=smoothstep(.04,.27,u)*(1.-smoothstep(1.46,2.56,u))
	flame.material.set_shader_parameter("power",life)
	flame.material.set_shader_parameter("time",u)
	flame.material.set_shader_parameter("course",direction)
	flame.material.set_shader_parameter("nozzle",location-direction*Ship.NOZZLE.y*size_factor)
	flame.material.set_shader_parameter("aperture",size_factor*4.)
	flame.material.set_shader_parameter("length_",(2140.*(1.-follow)+86.*follow)*smoothstep(.05,.65,u)*(1.-smoothstep(1.26,2.61,u)))
	# Optical hand-off. As the pilot slows to flight scale the matched HUD closes on the ship.
	arc_segment=smoothstep(1.16,2.41,u)
	ring.visible=u>1.58
	ring.position=location
	ring.scale=Vector2.ONE*lerpf(1.,size_end,follow)
	ring.rotation=rotation_flight-attitude
	ring.modulate.a=smoothstep(1.64,2.29,u)
	ring.queue_redraw()
	sky.visible=u>.815
	sky.modulate.a=smoothstep(1.06,2.094,u)
	var ease:=smoothstep(.83,2.076,u)
	sky_mat.set_shader_parameter("travel_time",maxf(.0,t-HANDOVER))
	sky_mat.set_shader_parameter("shift",Vector2(889.,-380.)*(1.-ease))
	sky_mat.set_shader_parameter("extent",sky.size/lerpf(.926,size_end,ease))
	sky_mat.set_shader_parameter("pilot",(location-CENTER)/size_end)

	queue_redraw()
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
func _draw() -> void:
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
	if arc_segment>.0 and arc_segment<.999:
		var r:=lerpf(345.,HUD.R_SHIELD*size_end,arc_segment)
		var alpha:=.94*sin(PI*arc_segment)
		for i in 4:
			var a:=PI*.5*i+.28*arc_segment
			arc(location,r,a+.22,a+1.41,Color(Ice,alpha),1.44)
			var a1:=Vector2.from_angle(a)
			draw_line(location+a1*(r-9),location+a1*(r+17),Color(Pale,alpha),1.95,true)
			shine(location+a1*r,Color(Ice,alpha),2.13)
		for j in 80:
			var n:=Vector2.from_angle(j*TAU/80.+.28*arc_segment)
			draw_line(location+n*(r+7),location+n*(r+(13 if j%5==0 else 10)),Color(Ice,alpha*.5),1.11,true)
