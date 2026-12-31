extends "res://src/render/ArmorInk.gd"

# The three folding hulls and their loose plates use the same local joints.
const Unit := preload("res://src/enemies/FleetUnit.gd")
const VOID := Color("050913")
const CUT := Color("0c1525")
const PEARL := Color("fff0d8")
const COAL := Color("ff5641")
const LOOM := Color("ffc659")
var contacts := PackedVector3Array()
var directions := PackedVector2Array()
var quiet := false
var in_pieces := false
var splits: Array[Array] = []
var contact := Vector2.ZERO
var impact_normal := Vector2.ZERO
var wing := 1.0
var mount := Vector2.ZERO
var spin := 0.0
var heating := 0.0
var struck := 0.0
var screen_light := Vector2.ZERO
var surge := 0.0
var fine := false
var reading := ""

func point(x: float,y: float) -> Vector2:
	return mount+Vector2(x,y*wing).rotated(spin*wing)

func side(j: int) -> void:
	wing = float(j)
	mount = Vector2.ZERO
	spin = 0.0

func _web(values: Array,one: Color = CUT,two: Color = VOID) -> void:
	if in_pieces: return
	var ring := PackedVector2Array()
	var palette := PackedColorArray()
	var hi := -9999.0
	var lo := 9999.0
	for i in range(0,values.size(),2):
		var p := point(values[i],values[i+1])
		ring.append(p)
		hi = maxf(hi,p.dot(screen_light))
		lo = minf(lo,p.dot(screen_light))
	for p in ring:
		palette.append(two.lerp(one,(p.dot(screen_light)-lo)/maxf(hi-lo,0.1)).lerp(PEARL,struck*0.22))
	for j in range(2,ring.size()):
		tri(ring[0],ring[j-1],ring[j],palette[0],palette[j-1],palette[j])

func assemble(u: Unit,delay: int) -> void:
	reading = u.k
	var frames := 48.0 if u.k=="V" else 54.0
	heating = smoothstep(0.0,frames,frames-float(delay)) if delay>=0 and u.disruption<=0 else 0.0
	surge = clampf(u.p.distance_to(u.prev)*0.10,0.0,1.0)
	struck = clampf(u.flash/6.0,0.0,1.0)
	var heading := u.lock if u.k=="C" and u.ray>0 else u.face
	impact_normal = contact.rotated(-heading.angle()) if struck>0 else Vector2.ZERO
	if in_pieces: struck = 0.0
	screen_light = Vector2(-0.47,-0.88).rotated(-heading.angle())
	fine = pixel<0.86 and not economy
	side(1)
	if not in_pieces: before_hull(u,heading)
	match u.k:
		"C": driver(u)
		"S": battery(u)
		"V": shuttle(u)
	if not in_pieces:
		after_hull(u)
		separate(u,heading)
const ALLOY := 0
const IRON_RED := 1
const INSET := 2
const OCHRE := 3
const FIN_STEEL := 4
# 冲锋舰。正面劈开成两把咬合的刀，后座和肩甲之间保留负形。
func driver(u: Unit) -> void:
	var active := u.ray>0
	var open := smoothstep(0.0,14.0,float(u.exposed))
	var cock := 1.0 if active else heating
	var press := 0.0 if active else 9.5*heating
	var tip := 49.7 if active else 48.5-press-6.0*open
	for j: int in [-1,1]:
		side(j)
		_web([-23,0,-27,12,-16,19,9,12,26,0])
		bend([[-44,8,-41,24,0.42],[-30,3,-29,29,0.72],[-19,7,-20,27,0.85],[-7,9,-8,17,0.55]],INSET)
		bend([[-35,19,-29,34,0.52],[-26,11,-20,44,0.69],[-15,9,-9,41,0.94],[-7,12,2,28,0.72]],IRON_RED)
		bend([[-24,0,-30,9,0.48],[-16,0,-18,13,0.57],[8,0,11,10,0.94],[tip-0.24,0,tip-0.34,0.22,0.78]],INSET)
		var gap := 4.5*(1.0-cock)+4.0*open
		bend([[-6-press,11+gap,6-press,22+gap,0.55],[9-press,5+gap,17-press,19+gap,0.94],[19-press,1.3+gap*0.72,25-press,14.5+gap*0.52,0.98],[tip-0.45,0,tip,0.0,0.91]],ALLOY,0.61)
# 扫射艇。两边炮匣向外张开，宽横臂位于炮膛后。中线保持实弹发射轴不变。
func battery(u: Unit) -> void:
	var recoil := pow(u.recoil,0.39)
	var outer := heating*6.0-recoil*7.0
	var mid := 8.0*heating-9.0*recoil
	var center := 9.2*heating-11.5*recoil
	for j: int in [-1,1]:
		side(j)
		_web([-30,0,-18,24,0,42,7,40,20,6,15,0])
		bend([[-36,2,-32,18,0.5],[-30,3,-25,19,0.64],[-16,3,-11,26,0.73],[6,9,3,21,0.57]],INSET)
		bend([[-13,21,-19,39,0.63],[-6,15,-10,47,0.8],[3,15,-2,49,0.93],[9,18,6,42,0.72]],OCHRE,0.58)
		bend([[-8,25,-8,38,0.57],[2,27,4,40,0.84],[14+outer,29,9+outer,45,0.9],[22+outer,36,15+outer,42,0.65]],ALLOY,0.46)
		bend([[-18,8,-11,25,0.5],[-10,7,-2,27,0.84],[5,8,9,24,0.95],[16,6,13,22,0.72]],OCHRE,0.43)
		bend([[7,10,3,22,0.67],[16,13,14,24,0.94],[32+mid,16,29+mid,26,0.78]],ALLOY)
		bend([[-36,0,-36,9,0.58],[-19,0,-14,13,0.72],[8,0,12,10,0.9],[20,0,20,6,0.95],[38+center,0,38+center,5,0.65]],INSET)
# 飞梭。中轴短，翼根穿过腹下再向两侧分开。翼尖的截面与突进的折叠方向一致。
func shuttle(u: Unit) -> void:
	var fold := 1.0 if u.ray>0 else heating*0.86
	for j: int in [-1,1]:
		side(j)
		bend([[-24,0,-24,5,0.38],[-16,0,-10,9,0.59],[24,0,17,10,0.91],[42,0,32,4,0.72]],INSET)
		bend([[-17,0,-12,6,0.5],[-4,0,3,9,0.78],[20,0,22,7,0.99],[46,0,46,0,0.66]],ALLOY)
		mount = Vector2(16,7*wing)
		spin = 0.40*fold
		bend([[-17,10,-20,24,0.7],[-8,0,-10,17,0.71],[0,-2,0,11,0.9],[11,-2,11,1,0.52]],INSET)
		bend([[-50,18,-44,29,0.63],[-34,14,-31,32,0.74],[-21,10,-21,26,0.96],[-8,6,-8,17,0.86],[11,-1,11,1,0.61]],FIN_STEEL,0.63)
		bend([[-50,18,-46,25,0.82],[-34,15,-34,22,0.72],[-24,12,-25,19,0.96],[-7,8,-7,13,0.61]],ALLOY,0.72)

# 轧制板材由纵向几条硬边组成。相同的窄切口、折面、冷暗面和翻边宽度。
# 横向的亮暗跟世界光线走。亮度跟关节行程联动，光带不代替装甲。
const TABLE := [
	["22283b","96b6c9","fffde7","e0eafb","bbd0df","fff8dc","72869e","253053","8b9aaf","b6cad2"],
	["2a1d29","dfa27d","ffedcc","cd6f5b","af3939","ef9366","7d2534","321b2a","6a2936","d27d68"],
	["090f1d","7390ad","ded9ca","3d526d","213145","87929e","222e42","101322","383847","89695b"],
	["1d212e","cad8e3","fffbef","8393ac","546077","e4ebf5","4c5370","181d2c","5e708e","c4cadd"],
	["191729","b2b6d1","fffcff","e4e2ea","88859c","e1dbf0","5f5979","201e35","747188","cacedc"]
]
var swatches: Array[PackedColorArray] = []

func tone_at(dye: Color,level: float,glint: float) -> Color:
	var hue := CUT.lerp(dye,clampf(level,0.0,1.0))
	if level>1.0: hue = hue.lerp(PEARL,minf(0.82,(level-1.0)*1.72))
	if glint>0.01: hue = hue.lerp(PEARL,minf(0.82,glint))
	return hue.lerp(PEARL,struck*0.23)

func bend(rows: Array,metal: int,ridge := 0.55,power := 1.0) -> void:
	if swatches.is_empty():
		for values: Array in TABLE:
			var layer := PackedColorArray()
			for rgb: String in values: layer.append(Color(rgb))
			swatches.append(layer)
	var intervals := [0.0,0.037,0.076,0.116,ridge-0.038,ridge-0.014,ridge+0.006,0.848,0.935,1.0]
	var ramps := swatches[metal]
	var side_light := 0.921+0.255*wing*screen_light.y+0.116*screen_light.x
	var first_vertex := verts.size()
	var centroid := Vector2.ZERO
	var prev_points := PackedVector2Array()
	var prev_colors := PackedColorArray()
	for k in rows.size():
		var row: Array = rows[k]
		var pa := point(row[0],row[1])
		var pb := point(row[2],row[3])
		if in_pieces: centroid += pa+pb
		var value_at_joint := float(row[4])*side_light*power
		var lift := 0.56 if metal in [ALLOY,FIN_STEEL] else (0.39 if metal in [IRON_RED,OCHRE] else 0.21)
		var level := lerpf(value_at_joint,1.0,lift)
		var strip := PackedVector2Array()
		var gradient := PackedColorArray()
		var sheen := clampf(0.72+screen_light.dot((pb-pa).normalized())*0.34,0.26,1.19)
		for j in intervals.size():
			var t: float = intervals[j]
			var p := pa.lerp(pb,t)
			var value := level
			var flash := 0.0
			if j in [1,2,5,9]:
				value *= 1.12
				flash = clampf((level-0.60)*0.52,0.0,0.32)*sheen
			elif j in [6,7]:
				value *= 0.92
			elif j in [3,4]:
				value *= 0.96+0.12*sheen
			var dye := tone_at(ramps[j],value,flash)
			if reading=="S" and metal in [OCHRE,ALLOY] and j in [2,3,4,5,9]:
				dye = dye.lerp(Color("f2f5ff"),0.08+0.24*smoothstep(-6.0,24.0,p.x))
			if reading=="S" and metal in [OCHRE,ALLOY] and j in [4,6,7,8]:
				dye = dye.lerp(Color("252738"),0.23 if j==4 else 0.36)
			if struck>0.0 and not impact_normal.is_zero_approx():
				var response := smoothstep(-23.0,46.0,impact_normal.dot(p))
				dye = dye.lerp(Color("fff4df"),response*struck*0.72)
			strip.append(p)
			gradient.append(dye)
		# A 10-stop strip has 20 shared vertices instead of 54 independent
		# triangle corners. Keep the original painter order at the seams.
		if k:
			var first := verts.size()
			verts.append_array(prev_points)
			verts.append_array(strip)
			colors.append_array(prev_colors)
			colors.append_array(gradient)
			var uv := coords.size()
			coords.resize(uv+20)
			for i in range(uv,uv+20): coords[i] = SOLID
			for j in 9:
				var root := first+j
				idx.append(root)
				idx.append(root+10)
				idx.append(root+11)
				idx.append(root)
				idx.append(root+11)
				idx.append(root+1)
			var binding := 0.48 if fine else 1.04
			edge(prev_points[0],strip[0],Color(gradient[2],0.88),binding)
			edge(prev_points[9],strip[9],Color(gradient[9],0.86),binding)
			if fine: edge(prev_points[5],strip[5],Color(gradient[5],0.88),0.51)
		if k==0 or k==rows.size()-1:
			edge(pa,pb,Color(gradient[1],0.61),0.41 if fine else 0.95)
		prev_points = strip
		prev_colors = gradient
	if in_pieces: splits.append([first_vertex,verts.size(),centroid/(rows.size()*2.0),metal])

func seam(x: float,y: float,xx: float,yy: float,hue: Color,thick := 1.3) -> void:
	edge(point(x,y),point(xx,yy),hue,thick)

func etch(x: float,y: float,xx: float,yy: float,hue: Color = VOID,thick := 0.69) -> void:
	if fine: seam(x,y,xx,yy,hue,thick)

func clasp(x: float,y: float,r: float,fill: Color) -> void:
	var at := point(x,y)
	disc(at,r+0.27,VOID)
	arc(at,r-0.12,Color("e3ab6b"),r*0.27,-2.81,1.05)
	arc(at,r*0.86,Color("ffe9c1"),r*0.3,-2.61,-0.68)
	disc(at,0.52*r,fill)
	if fine: edge(at-X*0.6,at+X*0.6,VOID,0.54)

func wire(x: float,y: float,xx: float,yy: float,hue: Color,width: float,hot: float) -> void:
	var a := point(x,y)
	var b := point(xx,yy)
	if hot>0.03:
		halo(a.lerp(b,0.45),width*6.3,Color(hue,hot*0.55))
		edge(a,b,Color(hue,0.36*hot),width*2.55)
	edge(a,b,hue,width)
	edge(a,b,hue.lerp(PEARL,0.51+0.49*hot),width*(0.4+0.12*hot))

func stream(at: Vector2,delta: Vector2,width: float,dye: Color,light: float) -> void:
	if delta.length_squared()<0.01: return
	var n := delta.normalized().orthogonal()*width
	var tail := at+delta
	var faded := Color(dye,0.0)
	tri(at-n,at+n,tail,Color(dye,light),Color(dye,light),faded)
	tri(at-n*0.44,at+n*0.44,at.lerp(tail,0.77),Color(PEARL,light),Color(dye,light),faded)
	halo(at,width*4.2,Color(dye,light*0.8))

# 以实际引擎和飞行方向为轴。喷口白热，向后变窄并变暗，远端透明，无漂浮的亮点。
func unobstructed(u: Unit,heading: Vector2,nozzle: Vector2,travel: Vector2,width: float) -> Vector2:
	if u.radius<=0.0 or contacts.is_empty(): return travel
	var axis := travel.normalized()
	var length := travel.length()
	var squash := Vector2.ONE if u.k=="S" else Vector2(1.0-u.recoil*0.12,1.0+u.recoil*0.055)
	var unit := 50.0/u.radius
	# 实弹前后一圈空间留给弹头。尾气与弹位半径相切时连续减短，避免骤然截断。
	for ball: Vector3 in contacts:
		if absf(ball.x-u.p.x)>length+ball.z+u.radius*2.0+40.0 or absf(ball.y-u.p.y)>length+ball.z+u.radius*2.0+40.0: continue
		var rel := (Vector2(ball.x,ball.y)-u.p).rotated(-heading.angle())*unit/squash-nozzle
		var along := rel.dot(axis)
		if along<=0.0: continue
		var margin := ball.z*unit+width+17.0
		var cross := absf(rel.cross(axis))
		if cross>margin*1.62: continue
		var near := maxf(2.0,along-margin)
		length = minf(length,lerpf(near,length,smoothstep(margin*0.84,margin*1.62,cross)))
	return axis*length

func plume(u: Unit,nozzle: Vector2,travel: Vector2,half_span: float,dye: Color,running: bool,less: float) -> void:
	var dir := travel.normalized()
	if dir.is_zero_approx(): return
	var normal := dir.orthogonal()
	var pass_rate := 1.0 if running else 0.19+0.075*heating+0.13*surge
	if u.k=="C" and not running: pass_rate *= 1.0-heating*0.39
	if not running and u.exposed>0: pass_rate *= 0.38
	pass_rate *= smoothstep(0.0,16.0,travel.length())
	var foot := nozzle-dir*4.2
	var front := foot+dir*4.3
	var origin := foot+travel*0.12
	var reach := travel.length()
	var vapor := Color(dye,0.36*pass_rate*less)
	var ignition := Color(dye,0.71*pass_rate*less)
	halo(origin,half_span*8.3,vapor,1.36)
	halo(front,half_span*5.7,ignition,1.21)
	const steps := [0.0,0.057,0.147,0.244,0.465,0.76,1.0]
	const spans := [0.72,1.0,0.65,0.82,0.53,0.29,0.0]
	const levels := [1.0,1.0,0.80,0.68,0.46,0.12,0.0]
	const widths := [1.0,0.53,0.19]
	for l in 3:
		var last := front
		var prev := normal*half_span*float(widths[l])*0.61
		var start := Color(PEARL,0.0)
		for i in steps.size():
			var t: float = steps[i]
			var center := foot+travel*t
			var width := normal*half_span*float(spans[i])*float(widths[l])*(1.0-0.29*t)
			var light := dye
			match l:
				0: light = dye.lerp(Color("c61948"),0.22*t)
				1: light = dye.lerp(Color("ffe6c0"),pow(1.0-t,2.0)*0.95)
				2: light = PEARL.lerp(dye,t*0.94)
			light.a = float(levels[i])*(0.93 if l!=1 else 0.85)*less*pass_rate
			if i>0:
				tri(last-prev,last+prev,center+width,start,start,light)
				tri(last-prev,center+width,center-width,start,light,light)
			last = center
			prev = width
			start = light
	if running:
		halo(foot+travel*0.32,half_span*7.9,Color(dye,0.18*pass_rate*less),1.83)
		stream(foot+normal*half_span*0.78,dir*reach*0.88,0.93,dye,0.52*pass_rate*less)
		stream(foot-normal*half_span*0.78,dir*reach*0.73,0.91,dye,0.38*pass_rate*less)
		if u.k=="C": stream(foot+normal*half_span*0.25,dir*reach*1.05,1.1,Color("fc9267"),0.61*less)
	else:
		stream(foot+normal*half_span*0.24,dir*reach*0.74,1.33,PEARL,0.46*pass_rate*less)

func before_hull(u: Unit,heading: Vector2) -> void:
	var running := u.ray>0 and u.k in ["V","C"]
	var push := (u.prev-u.p).rotated(-heading.angle())*50.0/maxf(1.0,u.radius)
	var less := 0.48 if quiet else 1.0
	var dye := Color("fc3653") if u.k=="C" else (Color("ed9538") if u.k=="S" else Color("fc4975"))
	halo(Vector2(-6,0),104.0,Color("030512",0.88))
	var fire := pow(u.recoil,0.49)
	for j: int in [-1,1]:
		side(j)
		var at := point(-42,16)
		if u.k=="S": at = point(-33,10)
		if u.k=="V":
			mount = Vector2(16,7*wing)
			spin = 0.4*(1.0 if running else heating*0.86)
			at = point(-47,22)
		var span := 1.15+0.67*surge
		var delta := -X*(32.0-7.0*heating)
		if running: delta = push*4.31-X*29.0
		else: delta += push*span-X*5.5
		if u.k=="S": delta *= 0.77
		delta *= less
		var width := 8.7 if u.k!="V" else 6.18
		delta = unobstructed(u,heading,at,delta,width)
		plume(u,at,delta,width,dye,running,less)
		if u.k=="S":
			# 发射排只向炮口背面返光，给弹墙留空。
			halo(point(16,28),54.0,Color("ec7a22",(0.09+0.33*fire+0.14*heating)*less))
			halo(point(24,24),34.0,Color("ff963c",(0.59*fire+0.14*heating)*less))
	side(1)
# 三种动力装置使用相同的钢、冷却涂层和警示红。亮芯嵌在真实关节中。
const BLACK := Color("090c18")
const SILVER := Color("d5e5ed")
const DARK_STEEL := Color("465269")
const FIRED := Color("ff4835")
const LINER := Color("ad7156")

func lift_pin(x: float,y: float,r: float) -> void:
	var pivot := point(x,y)
	disc(pivot,r,BLACK)
	arc(pivot,r*0.82,DARK_STEEL,r*0.3,-0.29,2.88)
	arc(pivot,r*0.79,SILVER,r*0.19,-2.98,-0.37)
	disc(pivot,r*0.53,Color("607883"))
	if fine: edge(pivot-Vector2(0.46,0.34)*r,pivot+Vector2(0.4,0.26)*r,CUT,0.65)

func bar(x: float,y: float,xx: float,yy: float,w: float,hue: Color,lip: Color) -> void:
	var a := point(x,y)
	var b := point(xx,yy)
	edge(a,b,VOID,w+0.92)
	edge(a,b,hue,w)
	var n := a.direction_to(b).orthogonal()*w*0.32*wing
	edge(a+n,b+n,lip,w*0.25)

func anvil(u: Unit,less: float) -> void:
	var moving := u.ray>0
	var cock := 1.0 if moving else heating
	var stroke := 0.0 if moving else 9.5*heating
	var open := smoothstep(0.0,14.0,float(u.exposed))
	var gap := 4.5*(1.0-cock)+4.0*open
	var tip := 49.7 if moving else 48.5-stroke-6.0*open
	var heat := heating if not moving else (0.27+u.recoil*0.43)
	var key := -7.0-stroke*0.66
	for j: int in [-1,1]:
		side(j)
		# 背负的两台推进器。只用两块大折板压住尾座，不让细小亮点切碎外形。
		_web([-39,10,-26,11,-15,20,-26,23,-36,21],Color("27364a"),VOID)
		bar(-38,12,-25,14,3.4,DARK_STEEL,Color("9ca6ad"))
		_web([-34,19,-25,27,-14,30,-9,19,-20,16],Color("aa4336"),Color("4a1d2b"))
		_web([-28,24,-15,32,-13,39,-21,41],Color("642838"),Color("301825"))
		seam(-32,21,-19,35,Color("ea7160"),1.5)
		seam(-19,35,-17,40,Color("f4ba81"),1.0)
		_web([-21,33,-16,23,-10,20,-7,26,-14,31],Color("f17956"),Color("882431"))
		_web([-11,28,-6,18,-2,21,-6,29],SILVER,DARK_STEEL)
		_web([-29,22,-18,16,-13,18,-17,23,-27,25],Color("221b2a"),BLACK)
		for i in 3:
			var x := -26.0+i*3.9
			etch(x,22.0-1.27*i,x+2.0,24.0-1.34*i,Color("fa935b"),1.34)
		seam(-39,9,-38,23,BLACK,4.5)
		bar(-41,10,-40,22,4.0,DARK_STEEL,SILVER)
		wire(-42,11,-40,21,COAL,2.7,maxf(0.35,heat))
		etch(-34,16,-25,18,Color("a39c98"))
		# 侧面夹轨、滑块和刀口。空隙只随真实蓄力钟收紧。
		_web([-24,2,-23,8,-12,13,3,9,13,4],Color("37485e"),VOID)
		bar(-24,6,14.0-stroke,5.0,3.2,Color("5e5261"),Color("ccad8e"))
		_web([key-9,1,key-8,7,key-2,10,key+6,7,key+8,1],Color("213347"),VOID)
		_web([key-7,5,key-1,8,key+4,6,key-2,4],Color("d9afa0"),DARK_STEEL)
		etch(key-6,6,key-2,8,PEARL)
		# 低饱和度背折面。切口贴着钢面，亮斑从刀根扫向刀尖。
		_web([-3.0-stroke,11+gap,7.0-stroke,18+gap,13.0-stroke,14+gap*0.83,7.0-stroke,8+gap],Color("778696"),Color("24334c"))
		seam(1.0-stroke,14.0+gap,7.0-stroke,18.0+gap,SILVER,1.0)
		seam(10.0-stroke,15+gap*0.93,17.0-stroke,11+gap*0.79,Color("495364"),0.98)
		etch(10.0-stroke,14.0+gap*0.93,18.0-stroke,10.0+gap*0.79,Color("f4f2ec"),0.64)
		var end_y := 0.71
		var begin_y := 6.0+gap*0.84
		var start := 6.0-stroke
		seam(start-3.0,begin_y+1.0,tip-3.0,end_y,Color("251426"),3.5)
		seam(start-2.0,begin_y+0.7,tip-3.0,end_y,Color("6f2636"),2.3)
		wire(start,begin_y,tip-3.0,end_y,FIRED,1.26+0.89*heat,heat*0.64*less)
		if heat>0.04:
			var edge_point := point(25.0-stroke,14.5+gap*0.52)
			var tip_point := point(tip,0.0)
			edge(edge_point,tip_point,Color(FIRED,0.91*heat),2.27)
			edge(edge_point.lerp(tip_point,0.26),tip_point,Color(PEARL,0.9*heat),1.25)
		if fine:
			etch(17.0-stroke,17.0+gap,22.0-stroke,14.0+gap*0.45,Color("ffe7c2"))
			etch(5.0-stroke,12.0+gap,9.0-stroke,10.0+gap,Color("202c37"))
	side(1)
	# 炽白线芯在撞条内发亮，突进时破风芒只沿中轴，没有额外的箭头。
	var end := tip-7.0
	bar(-25,0,end,0,4.3,Color("283b52"),DARK_STEEL)
	wire(key-5.0,0,end,0,Color("f34038"),1.98+heat*1.54,heat*0.8*less)
	_web([key-6,-4,key+2.0,-4,key+7,0,key+2.0,4,key-6,4],Color("441522"),Color("130f1f"))
	wire(key-4.0,0,key+4.0,0,FIRED,5.12+1.16*heat,(0.7+0.3*heat)*less)
	halo(X*key,23.0,Color(FIRED,(0.45+0.47*heat)*less))
	disc(X*(key-1.2),1.72+heat*1.7,PEARL)
	# 蓄力沿刀根至刃尖渐红。刃尖不放光球，不将原有中缝填成新弹头。
	if not moving and heat>0.01:
		var lock := smoothstep(0.08,0.92,heat)
		var amount := (0.27*heat+0.73*lock)*(0.72 if quiet else 1.0)
		var apex := X*(tip-2.0)
		halo(X*(tip-17.0),31.0,Color("fc202c",amount*0.79))
		for j: int in [-1,1]:
			var root := Vector2(5.0-stroke,j*(13.7+gap))
			var heel := Vector2(10.0-stroke,j*(4.5+gap))
			var outer := Vector2(24.0-stroke,j*(13.9+gap*0.52))
			var edge_tip := apex+Vector2(0,j*1.1)
			var high := root.lerp(outer,0.44+lock*0.56)
			var rose := Color("ff1a2a",0.91*amount)
			var orange := Color("ff6857",amount)
			tri(root,high,edge_tip,Color("f81926",0.23*amount),orange,rose)
			tri(root,edge_tip,heel,Color("ed1027",0.33*amount),rose,Color("fe4551",0.83*amount))
			edge(high,edge_tip,Color("ffcab5",0.92*amount),1.76)
			edge(heel,heel.lerp(edge_tip,0.45+0.4*lock),Color("fff2dd",0.92*amount),2.05)
		edge(X*(tip-28.0),apex,Color("65162a",amount),2.63)
	if moving:
		var front := X*tip
		var length := 5.0+14.0*u.recoil
		stream(front,X*length,2.45,Color("ff5446"),less)
		tri(front+Vector2(-4,2.0),front+Vector2(-4,-2.0),front+X*length,Color(FIRED,0.95),PEARL,Color(PEARL,0.03))
		halo(front,17.0,Color(FIRED,0.78*less))
		edge(front-X*4.0,front+X*(3.0+5.0*u.recoil),Color(PEARL,0.96),1.51)
# 滑动炮闩。对应当前齐射的后坐量，外侧短炮与中央长炮的行程不同。
func bore(x: float,y: float,direction: float,diam: float,heat: float) -> void:
	var saved_pos := mount
	var saved_spin := spin
	mount = point(x,y)
	spin = direction
	var w := diam*0.5
	_web([-6,-w,-4,-w-1.4,0.1,-w-1.4,0.1,w+1.4,-4,w+1.4,-6,w],DARK_STEEL,Color("1a2132"))
	seam(-4,-w,-4,w,Color("8fa0b4"),1.0)
	seam(-5.4,-w,-5.4,w,SILVER,0.73)
	seam(-1,-w,-1,w,VOID,3.73)
	wire(-0.86,-w*0.83,-0.86,w*0.83,Color("fa6439"),1.72+1.15*heat,heat)
	mount = saved_pos
	spin = saved_spin

func volley(u: Unit,less: float) -> void:
	var recoil := pow(u.recoil,0.39)
	var outer := heating*6.0-recoil*7.0
	var mid := 8.0*heating-9.0*recoil
	var center := 9.2*heating-11.5*recoil
	var heat := maxf(heating,u.recoil*0.8)
	var progress := heat*less
	for j: int in [-1,1]:
		side(j)
		# 铰接炮臂上的套筒与尾端冷却口。
		_web([-15,29,-10,42,0,44,3,34,-4,31],Color("627692"),Color("161929"))
		_web([-11,34,-7,43,-4,43,1,36],Color("c6d2e5"),CUT)
		seam(-9,34,-6,41,VOID,1.62)
		etch(-6,34,-3,40,VOID,1.5)
		seam(-15,11,-22,15,VOID,2.3)
		bar(-31,6,-21,8,4.5,DARK_STEEL,Color("ced9e7"))
		wire(-33,6,-32,15,Color("fa763b"),2.31,surge*0.61)
		bar(1,31,18.0+outer,39.0,4.0,Color("46516b"),Color("eff3ff"))
		wire(6,33,17.0+outer,38.0,Color("e38a3b"),1.62,progress)
		bar(3,14,30.0+mid,21,5.0,Color("475970"),Color("f6fbfe"))
		wire(9,16,29.0+mid,21,Color("fda234"),2.6,progress)
		bore(18.5+outer,39.0,0.77,8.4,progress)
		bore(30.5+mid,21,0.28,9.7,progress)
		_web([-13,10,-13,18,-4,25,9,26,12,13,0,10],Color("524964"),Color("16192a"))
		_web([-7,16,-5,22,5,24,6,15],Color("b7c0d5"),Color("37415a"))
		seam(-2,23,6,25,Color("d6dcf2"),1.29)
		seam(7,13,6,23,Color("e9f6ff"),1.5)
		# 五个炮位各有独立冷切面，热色只留在炮膛和动力芯。
		_web([3,14,9,11,15,11,11,23,7,24],Color("edf4ff"),Color("646b86"))
		_web([7,28,11,27,13,34,9,37,5,34],Color("ecf3fc"),Color("38445e"))
		seam(6.0,12.0,11.0,13.0,Color("fbf7ff"),1.72)
		seam(9.0,25.0,12.0,19.0,DARK_STEEL,1.82)
		lift_pin(-5,17.5,4.08)
		etch(-16,11,-19,5)
		_web([2,1,6,9,15,9,24+center*0.31,4,22+center*0.31,1],DARK_STEEL,VOID)
		seam(9,7,19+center*0.31,5,Color("dfe5fc"),1.43)
	side(1)
	bar(7,0,36.0+center,0,6.6,Color("4c6077"),Color("dae6fa"))
	wire(8,0,36+center,0,LOOM,3.28,progress)
	bore(38.0+center,0.0,0.0,10.7,progress)
	# 齿式炮闩。转动只随蓄力和退栓发生。
	var hub := Vector2(-10.0,0.0)
	var phase := heating*0.85-recoil*1.18
	disc(hub,15.2,VOID)
	arc(hub,14.0,Color("92abc7"),1.22)
	arc(hub,12.7,Color("aebccc"),1.9,-2.9,0.76)
	arc(hub,12.7,Color("4f617a"),1.9,0.9,3.09)
	for i in 6:
		var a := phase+i*TAU/6.0
		var normal := Vector2.from_angle(a)
		var p := hub+normal*11.0
		var width := normal.orthogonal()*3.9
		tri(p+width,p-width,hub+normal*6.3,Color("54323c"),Color("ffd58e"),Color("192335"))
		if fine: arc(hub,10.5,Color("e6c48c"),0.78,a-0.22,a+0.22)
	disc(hub,7.0,Color("7a1a32"))
	arc(hub,7.55,Color("f54e35"),1.94)
	halo(hub,30.0,Color("ff3623",0.62+progress*0.33))
	disc(hub,4.5+heat*1.24,Color("ff9464"))
	disc(hub,3.1+heat*1.77,PEARL)
	if u.recoil>0.01:
		var muzzle := X*(38.0+center)
		halo(muzzle,52.0,Color(COAL,recoil*0.78*less))
		stream(muzzle,X*(8.0+21.0*recoil),5.2,LOOM,recoil*less)
		for j: int in [-1,1]:
			stream(muzzle,Vector2(5,19.0*j),1.08,LOOM,u.recoil*less)

func rudder(u: Unit,less: float) -> void:
	var fold := 1.0 if u.ray>0 else heating*0.86
	for j: int in [-1,1]:
		side(j)
		bar(5,4,-4.0,16.0,4.4,DARK_STEEL,Color("c6ae92"))
		mount = Vector2(16,7*wing)
		spin = 0.40*fold
		_web([-36,14,-37,21,-27,26,-18,18],Color("77738b"),Color("211e34"))
		_web([-43,25,-39,28,-33,27,-34,22],SILVER,Color("4c4559"))
		seam(-49,19,-45,28,VOID,4.2)
		wire(-49,19,-45,28,Color("ff5750"),2.65,maxf(0.41,fold)*less)
		bar(-42,20,-24,16,3.4,Color("30263a"),Color("73748a"))
		_web([-44.0,18,-29.0,14.0,-21.0,15.0,-25.0,18.0,-41.0,22.0],Color("aa1935"),Color("3b1630"))
		wire(-41,20,-24,16,Color("c8354c"),2.2,fold*less)
		seam(-43,27,-31,30,Color("eee9fc"),1.71)
		etch(-32,20,-26,24)
		etch(-33,20,-27,24,Color("ffedf5"),0.55)
		etch(-6,10,-1,5,Color("192635"),0.73)
		lift_pin(-14,10.0,3.12)
		side(j)
		_web([-19,2,-11,9,9,8,19,3],Color("ef4d34"),Color("522035"))
		_web([-12,4,-5,8,10,7,20,3],Color("fd6651"),Color("981231"))
		seam(-4,8,13,6,Color("e78f61"),1.24)
		seam(-17,2,23,3,Color("132333"),1.89)
		etch(27,3,38,1,PEARL,0.69)
		_web([-16,2,-18,5,-13,6,-9,4],SILVER,DARK_STEEL)
	side(1)
	wire(-24,-4,-24,4,COAL,2.0,0.6*surge)
	_web([-15,0,-3,-5,12,-4.2,39,0,12,4.2,-3,5],Color("59192b"),VOID)
	_web([-11,0,-0.2,-3.7,30,0,-0.2,3.7],Color("ff3851"),Color("940b36"))
	wire(-8,0,34,0,FIRED,3.76+fold*1.4,fold*less)
	halo(Vector2(4.0,0.0),33.3,Color("fc113e",0.94))
	disc(Vector2(2.0,0.0),3.25+1.44*fold,PEARL)

func after_hull(u: Unit) -> void:
	var less := 0.46 if quiet else 1.0
	side(1)
	match u.k:
		"C": anvil(u,less)
		"S": volley(u,less)
		"V": rudder(u,less)
	if struck>0.01:
		var normal := impact_normal
		halo(normal*31,57.0,Color("fff0cd",struck*0.36*less))
		if not normal.is_zero_approx():
			var point_on_hull := normal*42.0
			var tangent := normal.orthogonal()
			var first := struck*struck
			var edge_color := Color("ffedd4",first*less)
			tri(point_on_hull-tangent*20,point_on_hull+tangent*20,point_on_hull-normal*7.0,Color(edge_color,0.0),Color(edge_color,0.0),edge_color)
			halo(point_on_hull,28.0,Color("ffcc8b",first*less))
			edge(point_on_hull-tangent*9.0,point_on_hull+tangent*9.0,edge_color,1.74)
			# 入射侧的一小截高温断线沿外甲打开，避免受击和解体成为同一个大光团。
			var amount := smoothstep(0.04,0.77,struck)*less
			for j: float in [-1.0,1.0]:
				var dv := tangent*float(j)
				var peak := point_on_hull+dv*9.0-normal*3.0
				var tail := point_on_hull+dv*(49.0-19.0*struck)-normal*18.0
				tri(peak+normal*4.0,peak-normal*7.0,tail,Color("ffe398",amount),Color("fffecd",amount),Color("ff7b31",0.0))
				edge(peak,peak.lerp(tail,0.49),Color("fffad0",0.87*amount),1.93)
			halo(point_on_hull,42.0,Color("ff992f",0.53*amount))
	side(1)
# 遮挡只在敌方舰体绘制层，弹、导弹、航迹、提示和自机都仍用原来的上层。
func separate(u: Unit,heading: Vector2) -> void:
	if u.radius<=0: return
	var squash := Vector2.ONE if u.k=="S" else Vector2(1.0-u.recoil*0.12,1.0+u.recoil*0.055)
	var scale_in := 50.0/u.radius
	for k in contacts.size():
		var v := contacts[k]
		var dist := Vector2(v.x,v.y)-u.p
		var guard := u.radius+v.z+12.0
		if dist.length_squared()>guard*guard: continue
		var a := dist.rotated(-heading.angle())*scale_in/squash
		var reach := scale_in*(v.z+4.5)
		var weight := 1.0-smoothstep(u.radius+v.z,u.radius+v.z+12.0,dist.length())
		var incoming: Vector2 = directions[k].rotated(-heading.angle())/squash
		edge(a,a-incoming*reach*1.83,Color(VOID,0.66*weight),reach*0.96)
		disc(a,reach*1.45,Color(VOID,0.42*weight))
		disc(a,reach*1.18,Color(VOID,0.72*weight))
		disc(a,reach,Color(VOID,0.93*weight))
