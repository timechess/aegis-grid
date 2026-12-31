extends RefCounted

const Sector := preload("res:///src/combat/Sector.gd")
const FleetUnit := Sector.Unit
const Pen := preload("LineShips.gd")
const Effects := preload("DuelEffects.gd")
const History := preload("HullHistory.gd")
const X := Vector2.RIGHT
var pilot: Vector2
var canvas: Transform2D
var fraction: float
var ceiling: float
var rays := PackedVector2Array()

func begin(scene: Node2D) -> void:
	pilot = scene.hull.position
	canvas = scene.fleet_art.get_global_transform_with_canvas()
	ceiling = scene.get_viewport_rect().size.y*0.103
	fraction = scene.fraction
	rays.clear()
	# Aimed lines can extend to the edge of the arena, while only the
	# visible leading segment should ever displace a gauge.
	if scene.clock_show and scene.clock_show.stage.visible:
		var stage: Variant = scene.clock_show.stage
		for shot: Variant in stage.rays:
			var age: float = stage.clock-shot.delay
			if not shot.surface.visible or age<=0.0 or age>=0.232: continue
			rays.append(shot.src)
			rays.append(shot.src.lerp(shot.dst,clampf(age/0.085,0.0,1.0)))
	if scene.fx:
		for ray: Dictionary in scene.fx.rays:
			if ray.kind!=93 or ray.radius>0 or not ray.get("first",false): continue
			var age: float = (ray.life-maxf(0.0,ray.end-scene.fx.now))/60.0
			if age<=0.0 or age>=0.48: continue
			rays.append(ray.a)
			rays.append(Vector2(ray.a).lerp(ray.b,smoothstep(0.0,0.05,age)))

func offset(d: Sector,u: FleetUnit,at: Vector2) -> Vector2:
	var end := at+X*(u.radius*1.44)
	var extra := 13.0 if u.exposed>0 else 0.0
	# 灼烧标记在机身外侧。上方另有火种菱槽，移到舰首上方时一并留出。
	var embers := Effects.active_marks(u.scorch,d.style.now)
	var heat_border := 0.0
	if embers>0:
		heat_border = 19.0 if u.etch.stacks or u.etch.pulse else 0.0
		extra = maxf(extra,(25.0 if embers>=2 else 17.0)+heat_border)
	# 飞梭在冲刺中途留下补能环，滑过出口的前后几帧平滑让位。
	if u.k=="V" and u.ray>0:
		var approach := 1.0-smoothstep(2.0,8.0,absf(float(u.ray)-18.0))
		extra = lerpf(extra,maxf(47.0,extra),approach)
	var delta := Vector2.DOWN*extra
	var other := Vector2.UP*(2.0*u.radius+28.0+(maxf(43.0+heat_border,extra) if embers>0 else extra))
	if not u.prize and u.disruption<=0 and (canvas*(at+other)).y>ceiling:
		var bottom := clearance(at+delta,end+delta)
		var top := clearance(at+other,end+other)
		var missiles := shot_clearance(d,at+delta,end+delta)
		var clear_top := shot_clearance(d,at+other,end+other)>12.0
		if clear_top and ((bottom<25.0 and top>=maxf(29.0,bottom+9.0)) or (missiles<11.0 and top>=25.0)): delta = other
	# 母舰与上下炮舱间距比任一单舰的标记还小。外侧炮舱各自向外，
	# 母舰若正下方还有挂舱，则在右舷保留一条自下向上读的槽。避免把同一根血条读给两艘舰。
	if u.k=="pod" and u.parent:
		var arm: Vector2 = u.p-u.parent.p
		if arm.y<0.0:
			delta = Vector2.UP*(2.0*u.radius+28.0+(maxf(43.0+heat_border,extra) if embers>0 else maxf(10.0,extra)))
		else: delta = Vector2.DOWN*maxf(10.0,extra)
	if u.k=="M":
		for child: FleetUnit in d.units:
			if child.parent!=u or child.hp<=0 or child.p.y<=u.p.y: continue
			delta = Vector2(u.radius*1.72+9.0+extra,-u.radius*0.28-14.0)
			break

	return delta

func shot_clearance(d: Sector,a: Vector2,b: Vector2) -> float:
	var space := INF
	for shot: Sector.Threat in d.active:
		if shot.kind>1 or shot.radius<=0: continue
		var at: Vector2 = shot.previous.lerp(shot.pos,fraction)
		if absf(at.y-a.y)>shot.radius+18.0 or at.x<a.x-shot.radius-24.0 or at.x>b.x+shot.radius+24.0: continue
		space = minf(space,Geometry2D.get_closest_point_to_segment(at,a-X*6.0,b+X*6.0).distance_to(at)-shot.radius)
	return space

func clearance(a: Vector2,b: Vector2) -> float:
	var margin := Geometry2D.get_closest_point_to_segment(pilot,a,b).distance_to(pilot)-67.0
	for i in range(0,rays.size(),2):
		var crossing := Geometry2D.get_closest_points_between_segments(a,b,rays[i],rays[i+1])
		margin = minf(margin,crossing[0].distance_to(crossing[1]))
	return margin

func draw(pen: Pen,d: Sector,u: FleetUnit,here: Vector2,sample: History.Sample,tick: int,quiet: bool) -> void:
	if u.cap<=0 or u.hp<=0: return
	var anchor := here+Vector2(-u.radius*0.72,u.radius+14.0)
	var by := offset(d,u,anchor)
	var a := anchor+by
	var tall := by.x>0
	var total := 1.44*u.radius
	var span := total*clampf(u.hp/float(u.cap),0.0,1.0)
	var along := Vector2.UP if tall else X
	var end := a+along*total
	var b := a+along*span
	var h := X if tall else Vector2.DOWN
	var up := a-h*2.0
	var right := end-h*2.0
	var dark := Color("050915",0.99)
	var lip := Color("8493ad")
	var off := Color("2c3447",0.9)
	var past := sample.remaining(tick)*total/float(u.cap) if sample else span
	var flash := smoothstep(0.1,1.0,float(u.flash)/6.0)*(0.27 if quiet else 0.93)
	# 钢槽两端是斜切收口。顶沿灰白，背面保持暗色。
	pen.edge(a-along*3.0,end+along*3.0,dark,8.44)
	pen.edge(a,end,off,4.5)
	for j: int in [-1,1]:
		var at := a if j<0 else end
		var out := along*j
		var p := at+out*6.8-h*4.0
		var q := at+out*0.45+h*3.64
		pen.tri(p,at+out*0.35-h*4.0,q,Color("7c8da9"),Color("41516b"),Color("303547"))
		pen.edge(p,at-h*3.58,lip,1.15)
		pen.edge(p,q,Color("515f78"),1.34)
	pen.edge(up-h*1.26,right-h*1.26,Color("354053",0.8),0.83)
	if past>span+1.0 and not quiet:
		pen.edge(b,a+along*past,Color("c34045",0.78),3.67)
	var base := Color("dd6c31").lerp(Pen.PEARL,flash*0.65)
	var rim := Color("ffdb86").lerp(Pen.PEARL,flash*0.97)
	var gold := Color("ffac4f").lerp(Pen.PEARL,flash)
	if span>0.0:
		pen.tri(a-h*2.39,b-h*2.39,b+h*2.12,gold,rim,base)
		pen.tri(a-h*2.39,b+h*2.12,a+h*2.12,gold,base,Color("ce6422"))
		pen.edge(a-h*1.21,b-h*1.21,rim,1.54)
		pen.edge(b-h*1.82,b+h*1.82,Color("fff4c1"),minf(1.58,span))
