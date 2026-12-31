extends "res://src/render/ArmorInk.gd"

# Everything uses the transmitted clock and position. A fragment loses
# its hot edge before coasting to a stop. It has no independent lifetime.
func scatter(origin: Vector2,r: float,life: float,steady: bool) -> void:
	var elapsed := clampf(1-life/31.0,0,1)
	var quick: float = 1.0-pow(1.0-elapsed,4.0)
	var split: float = 1.0-pow(1.0-elapsed,2.0)
	var flare := 1-smoothstep(0.03,0.38,elapsed)
	var scale := clampf(r,18,87)
	var push := 0.50 if steady else 1.0
	var seed_angle := fposmod(origin.x*0.075+origin.y*0.032+scale*0.12,TAU)
	var small := r<=32 or economy
	var count := 4 if small else (8 if r>60 else 6)
	var fin := Color("559eaa") if r==39 else (JADE if r==41 else COPPER)
	if flare>0.01:
		halo(origin,scale*(1.6+quick),Color(HOT,0.84*flare*push))
		halo(origin,scale*1.06,Color(AMBER,0.90*flare))
		disc(origin,scale*0.24*flare,Color(WHITE,flare*push))
	for i in count:
		var angle := seed_angle+i*TAU/count+sin(i*1.39)*0.23
		var axis := Vector2.from_angle(angle)
		var wing := axis.orthogonal()
		var at := origin+axis*scale*(0.26+split*(0.82+fmod(0.44*i,0.93)))
		var alpha := 1.0-smoothstep(0.42,0.88+0.06*(i%3),elapsed)
		var blade := axis.rotated((0.6+1.3*split)*(1 if i%2 else -1))*scale*(0.13+0.047*(i%4))*(1.0-0.75*elapsed)
		var side := blade.orthogonal()
		var tip := at+blade
		var base := at-blade*0.84
		var corner := at+side*0.74
		var hot := Color(BONE if i%2 else fin,alpha)
		tri(tip,corner,base,hot,Color(METAL,alpha),Color(IRON,alpha))
		tri(tip,base,at-side*0.47,hot,Color(IRON,alpha),Color(fin,alpha))
		edge(tip,corner,Color(WHITE,alpha*(0.4+flare*0.6)),1.8)
		if elapsed<0.53:
			var fall := 1.0-smoothstep(0.17,0.53,elapsed)
			var spark := origin+axis*scale*(0.37+(1.4+0.19*(i%4))*quick)
			var start := spark-axis*fall*scale*0.52
			tri(start-wing*1.9,start+wing*1.9,spark,Color(HOT,0),Color(AMBER,fall),Color(WHITE,fall))
			edge(spark,spark-axis*fall*scale*0.22,Color(BRASS,fall),2.3)
			if not small:
				arc(origin,scale*(0.24+quick*1.28),Color(AMBER,0.68*fall),2.0+2*fall,angle,angle+0.44*fall)

const History := preload("HullHistory.gd")
const Metal := preload("PlateHull.gd")

# Cache the original vertex data with the life of the actual blast. Rotate
# each plate rigidly about its own pivot. No simulation or random calls here.
func spread(origin: Vector2,row: History.Sample,life: float,steady: bool) -> void:
	var u := row.hull
	var normal := row.normal
	var t := clampf(1.0-life/31.0,0.0,1.0)
	if t>0.90: return
	var heading := u.lock.angle() if u.k=="C" and u.ray>0 else u.face.angle()
	var k := u.radius/50.0
	var punch := 1.0-pow(1.0-t,4.0)
	var move := 1.0-pow(1.0-t,3.13)
	var fade := 1.0-smoothstep(0.235,0.78,t)
	var peak := 1.0-smoothstep(0.016,0.39,t)
	var less := 0.48 if steady else 1.0
	var old_v := (u.p-u.prev).limit_length(13.0)*move*4.5
	var direction := -normal
	var axis := direction if direction.length_squared()>0.6 else Vector2.from_angle(heading)
	var pressure := direction*move*32.0
	var center := origin+old_v+pressure
	var body := row.plates as Metal
	if not body:
		body = Metal.new()
		body.in_pieces = true
		body.pixel = pixel
		body.assemble(u,u.cd)
		row.plates = body
	var turned := body.verts.duplicate()
	var cooled := body.colors.duplicate()
	var color := Color("ff4f31") if u.k=="C" else (Color("ff9249") if u.k=="S" else Color("b2a9bf"))
	# 击穿的前三帧让断面保持热金色，再退回各自的甲色。飞梭的断面也使用钢灰色。
	var shock := 1.0-smoothstep(0.038,0.129,t)
	color = color.lerp(Color("ff8426"),shock)
	halo(center,96.0*k,Color(color,0.56*peak*less))
	halo(center,68.0*k,Color("ffab4a",0.72*peak*less))
	flush()
	# 原来的每块硬折板作为刚体，沿自身装配方位甩开并翻滚。散开时外刃先暗下去。
	for i in body.splits.size():
		var data: Array = body.splits[i]
		var pivot: Vector2 = data[2]
		var radial := pivot.normalized().rotated(heading)
		var turn := sin(i*4.697+2.14+u.radius*0.53)
		var torque := sin(i*7.327+1.9)
		var drift := radial.rotated(turn*0.39)*move*(58.0+19.0*torque)*k*less
		var mid := center+pivot.rotated(heading)*k+drift
		var spin := heading+move*(turn*1.56+torque*0.81)
		var size := k*(1.0-0.32*punch)
		var shade := 1.0-0.34*move
		var alpha := fade*(1.0-smoothstep(0.25,0.58+0.09*turn,t)*0.6)
		var camber := Vector2(1.0,1.0-0.52*absf(sin(move*(2.3+turn*2.1))))
		var pose := Transform2D(spin,mid).scaled_local(camber*size)
		var out := pivot.normalized()
		for n in range(int(data[0]),int(data[1])):
			var local: Vector2 = body.verts[n]-pivot
			var before: Color = body.colors[n]
			var hot := (1.0-smoothstep(-7.0,25.0,local.dot(out)))*peak
			turned[n] = pose*local
			var tone := Color("090c16").lerp(before,shade)
			cooled[n] = Color(tone.lerp(Color("ffb36d"),hot*0.42),before.a*alpha)
		if t<0.48:
			var v := radial.orthogonal().rotated(turn*move)
			var tail := mid-radial*9.0
			tri(tail-v*6.0,tail+v*7.0,tail+radial*3.0,Color(color,0),Color(Metal.PEARL,fade*less),Color(color,fade*0.88*less))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),body.idx,turned,cooled,body.coords,PackedInt32Array(),PackedFloat32Array(),atlas.get_rid())
	if peak>0.005:
		if shock>0.005: thermal(center,axis,k,shock,punch,less)
		halo(center,27.0*k,Color("ffb851",peak*0.94*less))
		var lean := axis.orthogonal()*(24.0+41.0*move)*k*less
		halo(center,115.0*k,Color(color,0.36*peak*less))
		halo(center,74.0*k,Color("ffc984",0.62*peak*less))
		halo(center,48.0*k,Color("ffe9c8",0.96*peak*less))
		for j: int in [-1,1]:
			var along := axis*j
			var span := along*(18.0+45.0*punch)*k*less
			tri(center+lean*0.084,center-lean*0.084,center+span,Color("fff4da",0.93*peak*less),Color(color,0.76*peak*less),Color(color,0.0))
			var flying := center+lean*(1.7 if j<0 else 1.26)*j
			tri(center-along*4.1*k,center+along*4.1*k,flying,Color("ff9a3f",0.76*peak*less),Color("fffadc",0.84*peak*less),Color(color,0.0))
			tri(center-along*1.5*k,center+along*1.5*k,flying,Color("fff4d7",peak*less),Color("fff4d7",peak*less),Color(color,0.0))
		var edge_color := Color(Metal.PEARL,peak*less)
		tri(center-lean,center+lean,center+axis*5.0,Color(color,0.0),Color(color,0.0),edge_color)
		edge(center-lean*0.35,center+lean*0.35,edge_color,2.21)
		disc(center,8.9*peak*k*less,Metal.PEARL)
	# 局部短屑的离开方向取自接触点，热量先退，钢片稍后才消失。
	var sparks := (1.0-smoothstep(0.095,0.41,t))*less
	if sparks<0.015: return
	for i in (6 if steady else 16):
		var offset := cos(i*12.37+0.77*u.radius)
		var v := Vector2.from_angle(i*2.399+heading+offset*0.36)
		var dir := (v+axis*0.36).normalized()
		var tail := origin+dir*k*(14.0+punch*(78.0+43.0*offset))*less+pressure+old_v
		var start := tail-dir*(9.0+14.0*sparks+offset*5.0)*k
		var a := dir.orthogonal()*(0.5+0.59*sparks)
		tri(start+a,start-a,tail,Color(color,0),Color("ed8737",sparks*0.58),Color(Metal.PEARL,sparks))
		edge(tail-dir*4.0,tail,Color(Metal.PEARL,sparks*0.77),0.87)

func thermal(at: Vector2,through: Vector2,scale_: float,shock: float,push: float,subdued: float) -> void:
	var light := shock*subdued
	var deep := Color("ff6b20",light)
	var fire := Color("ffb041",light)
	var pale := Color("fff2ba",light)
	var size := (24.0+push*50.0)*scale_
	halo(at,124.0*scale_,Color("ff6715",0.75*light))
	halo(at,76.0*scale_,Color("ff9c21",0.66*light))
	for j: int in [-1,1]:
		var cut := through.orthogonal()*j
		var n := through*j
		var a := at+cut*size*0.32-n*size*0.59
		var b := at+cut*size*0.93-n*size*0.24
		var d := at+cut*size*0.73+n*size*0.38
		var end := at+cut*size*0.43+n*size*0.79
		tri(a,b,at+cut*size*0.32,Color(deep,0.1*light),fire,Color(deep,0))
		tri(b,d,at,Color(fire,0.8*light),Color(deep,0.34*light),Color(deep,0))
		tri(d,end,at+cut*size*0.34,fire,Color(deep,0.2*light),Color(fire,0))
		edge(a,b,fire,2.84)
		edge(a.lerp(b,0.28),b,pale,1.78)
		edge(b,d,deep,3.5)
		edge(d,end,pale,1.43)
		var aim := cut.rotated(0.31)
		tri(at+aim*size*0.67+n*2.0,at+aim*size*0.67-n*3.0,at+aim*size*2.26,fire,pale,Color(deep,0))
		var wing := through.rotated(0.25*j)
		tri(at+wing*size*0.57,at+wing*size*0.53+cut*4.0,at+wing*size*1.76,pale,fire,Color(fire,0))
