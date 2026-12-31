extends "res://src/render/PlateHull.gd"

const LACQUER := Color("bc4f43")
const NICKEL := Color("e6c9a7")
const WELD := Color("dfff9b")
const SCARLET := Color("982e47")
const OXIDE := Color("7b413d")

# Unit radius is 50 design units. Rig joints and their travel are local
# to each hull, including in the dossier, at approach and after recoil.
func build(u: Unit,clock: float,delay: int) -> void:
	var wind := smoothstep(0,54,54-delay) if delay>=0 and u.disruption<=0 else 0.0
	var thrust := clampf(u.p.distance_to(u.prev)*0.10,0,1)
	var flash := WHITE if u.flash else NICKEL
	match u.k:
		"B": _bastion(u,wind,flash)
		"V","C","S": assemble(u,delay)
		"L": _railgun(u,wind,thrust,flash)
		"T": _kiln(u,wind,clock,flash)
		"H": _mender(u,wind,clock,flash)
		"M": _carrier(u,wind,flash)

# Five sockets run along the working arc, with the central barrel set
# behind the shield. The two banks peel away during vulnerability.
func _bastion(u: Unit,wind: float,flash: Color) -> void:
	var breach := smoothstep(0.0,16.0,float(u.exposed))
	var cock := wind*0.8+minf(0.2,u.load*0.04)
	var ink := AMBER.lerp(ROSE,wind)
	lance(-X*12,0,46,39,METAL)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var joint := -X*6+y*26
		var tip := X*(37-15*breach)+y*(29+12*breach)
		var fang := X*(14-16*breach)+y*49
		var elbow := -X*23+y*43
		var root := X*(49-5*breach)+y*(7+23*breach)
		var a := -X*35+y*16
		drive(a,X,0.16+0.14*cock,AMBER,6)
		plate(a-X*9,joint+y*9,elbow+y*2,-X*37+y*28,OXIDE)
		plate(elbow,-X*6+y*44,-X*4+y*21,-X*22+y*11,METAL)
		for i in 3:
			var vent := a+y*(8+i*5)+X*i*5
			edge(vent,vent+X*9-y*6,BRASS,2.8)
		plate(root,tip,elbow,joint-y*16,LACQUER)
		plate(root,tip,joint,X*23+y*(9+11*breach),flash)
		plate(tip,fang,elbow,joint,COPPER)
		edge(fang,elbow,BRASS,2.0)
		edge(tip.lerp(fang,0.18),fang.lerp(elbow,0.22),INK,4.1)
		conduit(joint+y*3,tip-X*4,0.2+0.8*wind,ink)
		hinge(joint,5,BRASS)
		var barrel := X*(34+14*wind-7*u.recoil)+y*5
		edge(y*5,barrel,INK,9)
		edge(y*5,barrel,flash,5)
		edge(barrel-X*5,barrel,ink,5.1)
	plate(X*17,-X*9+Vector2.UP*23,-X*35,-X*9+Vector2.DOWN*23,OXIDE)
	iris(-X*9,13,ink,wind*2.5)
	if u.exposed==0:
		var bound := acos(0.28)
		arc(Z,55,Color(INK,0.95),6.5,-bound,bound)
		arc(Z,55,Color(ink,0.78),2.3,-bound,bound)
		for i in 5:
			var angle := (i-2)*bound*0.4
			var a := angle-bound*0.18
			var b := angle+bound*0.18
			var lit := i<u.load
			arc(Z,55,WHITE if lit else Color(BRASS,0.33),4.5,a,b)
			if lit: arc(Z,58,ink,2.4,a,b)
	if wind>0.02: glow(X*42,2+5*wind,ink)

# A captive charge slides to the tips of the two rails.
func _railgun(u: Unit,wind: float,thrust: float,flash: Color) -> void:
	var charge := smoothstep(0,110,110-u.cd) if u.disruption<=0 else 0.0
	var hot := AMBER.lerp(ROSE,wind)
	lance(-X*18,0,31,22,IRON)
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var rear := -X*36+y*17
		var rail := y*(15-6*charge)
		var muzzle := rail+X*(49+8*wind-10*u.recoil)
		var fin := rear-X*6+y*6
		edge(fin,rear+X*23,BRASS,4.4)
		var blade := -X*21+y*(35+7*charge)
		drive(rear,X,thrust,HOT,5.0)
		plate(X*19+y*18,blade,-X*45+y*21,-X*19+y*10,SCARLET)
		plate(X*23+y*13,blade,-X*21+y*18,-X*4+y*7,flash)
		plate(rail+X*21,rail+X*5+y*9,rail-X*22,rail+X*3-y*5,SCARLET)
		edge(blade,blade+X*12-y*4,BRASS,2.9)
		plate(muzzle,rail+X*13+y*6,rail-X*24,rail-X*5-y*6,METAL)
		edge(rail-X*7,muzzle,INK,6)
		conduit(rail-X*12,muzzle,0.12+0.88*charge,hot,3.5)
		for i in 3:
			var lug := rail+X*(19+9*i)
			edge(lug-y*4,lug+y*6,flash,2.7)
		edge(muzzle-X*6,muzzle,WHITE,4)
		if wind>0: glow(muzzle,2.2+2*wind,hot)
	plate(X*6,-X*21+Vector2.UP*17,-X*51,-X*21+Vector2.DOWN*17,COPPER)
	iris(-X*18,11,hot,charge*3.2)
	if wind>0.05:
		edge(-X*7,X*(54*wind),Color(ROSE,wind),2.6)
		glow(X*44*wind,wind*5,WHITE)

# A three-jaw rotor turns around a hollow firing chamber.
func _kiln(u: Unit,wind: float,t: float,flash: Color) -> void:
	var heat := AMBER.lerp(HOT,wind)
	var spread := wind*7+u.recoil*4
	var angle := t*0.56+maxf(wind,u.recoil)*0.82
	disc(Z,32,IRON)
	arc(Z,27,METAL,5.0)
	arc(Z,21,INK,3.4)
	for j in 3:
		var a := angle+j*TAU/3
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var root := v*(26+spread)
		var tip := v*(40+spread)+n*30
		var toe := v*(31+spread)-n*28
		var wide := v*(48+spread)-n*11
		plate(wide,root+n*10,v*15,root-n*8,METAL)
		edge(v*17,wide,INK,8)
		edge(v*17,wide,BRASS,3.1)
		plate(tip,wide,toe,root,flash)
		plate(tip,v*(40+spread)-n*7,toe-n*3,v*(24+spread),LACQUER)
		edge(wide,tip,BRASS,2.5)
		hinge(root+n*2,5.5,flash)
		arc(Z,27,heat,2.4,a+0.2,a+1.18)
		var gate := v*16
		plate(gate+n*17,gate+v*7,gate-n*11,gate-v*4,COPPER)
		if not economy:
			for i in 3:
				var vane := wide+n*(7*i)-v*6
				edge(vane,vane+n*3-v*7,INK,2.4)
	var chamber := X*(12*wind-6*u.recoil)
	arc(chamber,14+6*wind,Color(heat,0.62),2.4)
	disc(chamber,13+4*wind,INK)
	halo(chamber,45,Color(HOT,0.40+0.45*wind))
	glow(chamber,5+8*wind,heat)

# Split service grippers leave the ceramic cross unobstructed.
func _mender(u: Unit,wind: float,t: float,flash: Color) -> void:
	var linked: bool = u.link!=null and u.link.hp>0 and not u.disruption
	var active := WELD if linked else (ROSE if wind>0.3 else AMBER)
	disc(Z,24,IRON)
	for i in 4:
		var a := PI*0.25+i*PI*0.5+0.12*sin(t*2.6)
		var v := Vector2.from_angle(a)
		var n := v.orthogonal()
		var p := v*(37+(5 if linked else -2))
		edge(v*16,p,INK,11)
		edge(v*16,p,JADE,5.0)
		var tip := p+v*11
		plate(tip,p+n*16,p-v*14,p-n*16,JADE)
		plate(tip+v*4,p+n*14,p-v*7,p-n*14,METAL)
		edge(p+n*14,tip,flash,3.1)
		edge(p-n*14,tip,BRASS,2.6)
		hinge(p,5.6,active)
		arc(Z,28,Color(active,0.76),2.6,a+0.49,a+1.08)
	arc(Z,22,flash,2.6)
	disc(Z,20,INK)
	halo(Z,25,Color(active,0.64))
	for v: Vector2 in [X,Vector2.DOWN]:
		edge(v*-14,v*14,active,9.1)
		edge(v*-12,v*12,WHITE,4.0)

# The two outer rails extend mechanically before the pod launches.
func _carrier(u: Unit,wind: float,flash: Color) -> void:
	for j: int in [-1,1]:
		var y := Vector2(0,j)
		var well := y*29
		var cap := well+y*(13+7*wind)
		plate(X*33+y*5,X*24+cap,-X*32+well,-X*39+y*11,METAL)
		plate(X*27+y*11,X*25+cap,-X*3+well,-X*13+y*10,flash)
		plate(-X*16+well,-X*5+cap,-X*32+cap,-X*38+y*14,COPPER)
		edge(cap-X*24,cap+X*17,INK,8)
		edge(cap-X*22,cap+X*15,BRASS,2.5)
		disc(well,13,IRON)
		arc(well,12,AMBER,2.8)
		for i in 4:
			var v := Vector2.from_angle(i*PI/2+wind*0.78)
			edge(well+v*4,well+v*10,BONE,2.7)
		glow(well,3.4+3.1*wind,ROSE)
		drive(-X*32+y*12,X,0.26,AMBER)
	plate(X*47,Vector2.UP*17,-X*45,Vector2.DOWN*17,LACQUER)
	plate(X*45,Vector2.UP*8,-X*8,Vector2.DOWN*8,flash)
	iris(-X*12,13,AMBER,wind*1.5)
