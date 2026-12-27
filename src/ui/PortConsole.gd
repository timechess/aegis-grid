extends "DeckArt.gd"

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Text := preload("FlightText.gd")

# The same metal lip, indexed optic and spring-loaded key appear on the
# manifest, at the strategy station, and on the ship's departure control.
const Type := preload("bridge/Type.gd")
const FROST := Color("e7f7ff")
const ACTIVE := Color("75ceff")
const CAUTION := Color("ffac92")
const SCALE := Color("87abc5")
const EDGE := Color("365573")
const BLACK := Color("030813")
const DEEP := Color("081423")
const FACE := Color("13283c")

func stamp_id(p: Vector2, text: String, pt := 17, color := SCALE, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	c.draw_string(Type.tech(),p,text,align,width,pt,color)

func frame_light(a: Vector2,b: Vector2,ink: Color) -> void:
	edge(a,b,Color(BLACK,0.9),5.0)
	edge(a,b,ink,1.7)
	edge(a+Vector2.DOWN*3,b+Vector2.DOWN*3,Color(ink,0.2),1.3)

# Lock against a stationary fiducial as the ring settles. Only the inner
# graduations move, keeping labels and the optical axis perfectly steady.
func collar(p: Vector2,r: float,ink: Color,turn := 0.0,divisions := 60) -> void:
	var k := clampf(r/100.0,0.62,1.8)
	halo(p,r*1.82,Color(ink,0.17))
	disc(p,r+6*k,BLACK)
	arc(p,r+5*k,Color(EDGE,0.72),1.3)
	arc(p,r,FACE,8*k)
	arc(p,r+3*k,SCALE,1.3,3.49,5.36)
	arc(p,r-4*k,Color(ink,0.39),1.3)
	disc(p,r-9*k,DEEP)
	halo(p,r,Color(ink,0.19))
	arc(p,r-17*k,Color(ink,0.37),1.2)
	for i in divisions:
		var u := Vector2.from_angle(TAU*i/divisions+turn)
		var major := i%5==0
		edge(p+u*(r-6*k),p+u*(r-k*(14 if major else 9)),Color(ink,0.83 if major else 0.42),1.5 if major else 1.0)
	for i in 4:
		var a := i*PI/2
		var arm := Vector2.from_angle(a)
		var at := p+arm*(r-5*k)
		var side := arm.orthogonal()*4*k
		arc(p,r,Color(ink,0.83),2.0,a-0.31,a+0.31)
		tri(at+side,at-side,at-arm*8*k,FROST,ink,ink)
		halo(at,22*k,Color(ink,0.47))
		screw(p+arm.rotated(PI/4)*r,3.1*k)

func bed(view: Rect2) -> void:
	film(view,Color("0b1726"),Color("030912"))
	halo(Vector2(668,235),612,Color("19457271"),2.2)
	halo(Vector2(1360,1084),637,Color("17355465"),1.6)
	side_rails(view)

func side_rails(view: Rect2) -> void:
	for side: int in [-1,1]:
		var at := Vector2(960+side*922,118)
		var end := at+Vector2(0,914)
		edge(at,end,BLACK,7.2)
		edge(at+Vector2(side*4,0),end+Vector2(side*4,0),Color(EDGE,0.52),1.5)
		for j in 73:
			var p := at+Vector2(0,24+j*12)
			edge(p,p+Vector2(side*(11 if j%6==0 else 5),0),Color(SCALE,0.41),1.24)
		for j in 2:
			var v := Vector2(0,1-j*2)
			var p := at if j==0 else end
			edge(p,p+v*82,EDGE,4.0)
			edge(p,p+v*32,ACTIVE,2)
			edge(p,p+Vector2(-side*21,0)-v*21,EDGE,2)
	rib(Vector2(view.position.x,1065),Vector2(view.end.x,1065),14,EDGE,BLACK)
	frame_light(Vector2(135,1056),Vector2(1785,1056),EDGE)
	flush()

func header(view: Rect2,step: int,phase: float) -> void:
	film(Rect2(view.position.x,0,view.size.x,110),Color("162639"),BLACK)
	edge(Vector2(view.position.x,108),Vector2(view.end.x,108),BLACK,8)
	rule(view.position.x,110,view.size.x,SCALE,0.26)
	rule(58,104,470,ACTIVE)
	var hub := Vector2(68,61)
	arc(hub,26,EDGE,2)
	arc(hub,20,ACTIVE,1.5,-2.74,0.38)
	arc(hub,20,ACTIVE,1.5,PI-2.74,PI+0.38)
	tick(hub,5,17,ICE)
	tick(hub,17,5,ICE)
	halo(hub,57,Color(ACTIVE,0.48))
	flush()
	if step<0: return
	var start := Vector2(476,61)
	var codes := [Lex.legend("tag_01_manifest"), Lex.legend("tag_02_strategy"), Lex.legend("tag_03_berth")]
	for j in codes.size():
		var p := start+Vector2(228*j,0)
		var ink := FROST if j==step else (ACTIVE if j<step else SCALE)
		if j<2: edge(p+Vector2(151,0),p+Vector2(207,0),ACTIVE if j<step else EDGE,1.4)
		tick(p,5,7,ink)
		if j==step:
			halo(p,38,Color(ACTIVE,0.72),1.6)
			rule(p.x-31,91,183,Color(ACTIVE,phase),0.47)
		flush()
		stamp_id(p+Vector2(19,6),codes[j],18,ink)

static func key_offset(width: float) -> float:
	return 0.0 if width<=164 else 15.0

# A low-profile key for secondary actions. The light pipe is on the fixed
# left rim, not behind the label; it remains visible in both languages.
func key(b: Rect2,ink: Color,lit: bool,over: bool) -> void:
	var a := b.position
	var q := b.end
	var cut := minf(b.size.y*0.19,12)
	film(b,BLACK,EDGE)
	film(b.grow(-2),Color("132335"),BLACK)
	var hi := Color("29445e") if lit or over else Color("182837")
	var low := Color("0d243a") if lit or over else Color("070f1a")
	var x := a.x+4
	var y := a.y+3
	var w := q.x-4
	var h := q.y-6
	sheet(Vector2(x+cut,y),Vector2(w,y),Vector2(x,h),Vector2(w-cut,h),hi,low)
	var glow := ink if lit or over else EDGE
	edge(Vector2(x+cut,y),Vector2(w,y),glow,1.4)
	edge(Vector2(w,y),Vector2(w-cut,h),glow,1.4)
	var off := key_offset(b.size.x)
	var base := Vector2(x+cut+off,y+6)
	lamp(base,Vector2(x+off+2,h-6),glow,2.2)
	if over:
		halo(base,31,Color(ink,0.33),2.4)
		edge(Vector2(x,h),Vector2(w-cut,h),ink,2.6)
	flush()

# Short controls use narrower jaws. Hit bounds stay fixed when the jaws
# move and the label always clears the innermost stripe.
static func jaw_scale(width: float) -> float:
	return clampf(width/455.0,0.68,1.0)

static func caption_width(width: float,primary: bool) -> float:
	var margin := 6+89*jaw_scale(width) if primary else 19+key_offset(width)
	return width-2*margin

func command(b: Rect2,caption: String,primary: bool,focused: bool,tone := SCALE,pt := 26) -> void:
	if primary: release_key(b,focused)
	else: key(b,CAUTION if tone==CAUTION else ACTIVE,false,focused)
	var width := caption_width(b.size.x,primary)
	var face := Type.display() if primary else Type.body()
	var size_ := Text.fitted(face,caption,width,pt)
	var pos := b.get_center()+Vector2(-width*0.5,roundf(size_*0.31))
	var ink := FROST if primary or (focused and tone!=CAUTION) else tone
	c.draw_string(face,pos,caption,HORIZONTAL_ALIGNMENT_CENTER,width,size_,ink)

# Twin release jaws share their stroke and light-pipe geometry with the
# cockpit's ignition switch. The key face moves down within its fixed well.
func release_key(b: Rect2,hot: bool,down := false,enabled := true) -> void:
	hot = enabled and hot
	down = enabled and down
	var p := b.get_center()
	var a := b.size.x*0.5-4
	var h := b.size.y*0.5-3
	var ink := (FROST if hot else ACTIVE) if enabled else EDGE
	var drop := Vector2(0,4 if down else 0)
	var hl := Color("225988") if hot else (Color("193c5b") if enabled else FACE)
	var face := Rect2(p-Vector2(a-14,h-7)+drop,Vector2(2*a-28,2*h-16))
	film(b,BLACK,Color("172536"))
	film(face,hl,DEEP)
	edge(face.position,Vector2(face.end.x,face.position.y),ink,1.9)
	edge(Vector2(face.position.x,face.end.y),face.end,Color(ink,0.58),1.4)
	halo(p+drop,h*1.8,Color(ink,0.22 if hot else 0.12),a/h)
	for s: int in [-1,1]:
		var u := Vector2(s*jaw_scale(b.size.x),0)
		var v := Vector2(0,h)
		var end := p+Vector2(s*a,0)
		var start := end-u*(42 if down else (54 if hot else 69))
		var lo := start-v
		var hi := start+v+u*26
		sheet(lo,end-v-u*12,hi,end+v-u*12,Color("365269"),BLACK)
		sheet(end-v-u*12,end-v*0.7,end+v-u*12,end+v*0.7,EDGE,BLACK)
		edge(lo,end-v-u*12,SCALE,1.5)
		edge(lo,hi,ink,1.8)
		lamp(lo+u*7+v*0.13,hi+u-v*0.16,ink,2)
		for j in 3:
			var at := end-u*(12+6*j)
			edge(at-v*0.24,at+v*0.24,BLACK,3)
			edge(at+u*2-v*0.24,at+u*2+v*0.24,EDGE,1.2)
		if enabled:
			for j in 3:
				var at := end-u*(84-8*j)+drop
				edge(at+u*4-v*0.25,at-u*4+v*0.25,Color(ink,1.0 if hot else 0.88-0.23*j),2.3)
	flush()
