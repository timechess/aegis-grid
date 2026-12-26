extends Control
const DIR := "res://src/ui/bridge/"
const glow_draw := preload("res://src/ui/StarChart.gd")
const Chart := glow_draw
const Faces := preload("res://src/ui/bridge/Type.gd")
const Language := preload("res://src/ui/FlightText.gd")
var F := Faces.body()
const Ink := Color("06101a")
const Ice := Color("69ceff")
const Lit := Color("a9e6ff")
const Pale := Color("e0f7ff")
const Dim := Color("82a7bc")
const Line := Color("385870")
const Seal := Color("162c42")
const Frost := Color("f3fbff")
const iceblue := Color("268eff")
const PUNCH := Color("61e8ff")
const HEADER := preload("res://assets/bridge/type/oxanium/Oxanium.ttf")
const MONOSPACE := preload("res://assets/bridge/type/kodemono/KodeMono.ttf")

static func latin(raw: Font, weight := 500, tracking := 0) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = raw
	font.fallbacks = [Faces.body()]
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"):weight}
	font.spacing_glyph = tracking
	return font

var mono:=latin(MONOSPACE,520)
var tech:=Faces.tech()
var head:=latin(HEADER,600,2)
var heavy:=latin(HEADER,700,1)
var small:=latin(HEADER,550,3)

const LABELS := {
	"启动":"Launch", "数据库":"Database", "日志":"Log", "主控台":"Console",
	"断开连接":"Disconnect", "单人":"Solo", "联机":"Multiplayer",
	"星轨协议":"Aegis Grid", "独立驾驶":"Solo pilot", "协同联防":"Joint defense",
	"飞行教程":"Tutorial", "控制台":"Bridge", "轨道待命":"Standby",
	"航程准备":"Preflight", "航线存档":"Flight data", "视听":"A/V", "操控":"Input",
	"恢复默认":"Reset", "完整":"Full", "精简":"Low", "减弱":"Reduced", "标准":"Standard",
	"抬窗":"Raise", "选择目标":"Target", "窗口":"Windowed", "点火":"Ignition",
	"航程规则":"Rules", "等待输入":"Listening", "按下新按键":"Bind a new key",
	"简体中文":"简体中文", "主控菜单":"Main console", "接入航程":"Begin route",
	"装配训练":"Configure", "难度":"Level", "更新日志":"Changelog",
	"请检查按键":"Check binding", "该按键不可用，请重新输入。":"Key unavailable. Try another.",
	"启动新航程":"Start new", "继续航程":"Continue", "调取档案":"Review",
	"目标":"Target", "通关记录":"Records", "阵营图鉴":"Factions", "插件图鉴":"Modules",
	"敌人图鉴":"Enemies", "出击":"Launch", "休整教学":"Port guide",
	"首次出击":"First sortie", "等待救援":"Rescue pending", "覆盖当前进度？":"Replace progress?"
}

static func localize(s:String) -> String:
	if not Language.english: return s
	return LABELS.get(s,Language.t(s))

func line(x:float,y:float,x2:float,y2:float,c:=Line,weight:=1.) -> void:
	draw_line(Vector2(x,y),Vector2(x2,y2),c,weight,true)
func label(x:float,y:float,s:String,z:=27,color:=Pale,w:=-1.,align:=0,code:=false) -> void:
	var face: Font = mono if code else (Faces.display() if z>=30 else F)
	var value:=s if code else localize(s)
	var point:=Language.fitted(face,value,w,z) if w>0. else z
	draw_string(face,Vector2(roundf(x),roundf(y)),value,align,w,point,color)
func tag(x:float,y:float,s:String,z:=16,color:=Dim,w:=-1.,align:=0,font:Font=null) -> void:
	draw_string(head if font==null else font,Vector2(roundf(x),roundf(y)),s,align,w,z,color)
func dot(p:Vector2,c:Color,r:=2.) -> void:draw_circle(p,r,c,true,-1,true)
func arc(c:Vector2,r:float,lo:float,hi:float,col:Color,w:=1.) -> void:
	draw_arc(c,r,lo,hi,clampi(ceili((hi-lo)*r/7.),6,270),col,w,true)
func shine(p:Vector2,c:Color,r:float) -> void:
	halo(p,r*12,r*6,Color(c,.16*c.a))
	halo(p,r*4,r*3,Color(c,.67*c.a))
	halo(p,r*21,r*.51,Color(c,.88*c.a))
	halo(p,r*.48,r*9,Color(c,.73*c.a))
	dot(p,c,r)
	dot(p,Color(Frost,c.a),r*.51)
func beam(a:Vector2,b:Vector2,w:float,c:Color,d:Color) -> void:
	var n:=(b-a).normalized().orthogonal()*w*.5
	if (b-a).length()<1:return
	draw_polygon(PackedVector2Array([a+n,b+n,b-n,a-n]),PackedColorArray([c,d,d,c]))
func rule(x:float,y:float,w:float,c:Color,reversed:=false) -> void:
	var a:=Vector2(x,y)
	var b:=Vector2(x+w,y)
	beam(b if reversed else a,a if reversed else b,1.32,c,Color(c,0.))
func diamond(p:Vector2,r:float,c:Color,fill:=true) -> void:
	var v:=PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r])
	if fill:draw_colored_polygon(v,c)
	else:
		v.append(v[0])
		draw_polyline(v,c,1.4,true)
func points(xy:Array) -> PackedVector2Array:
	var a := PackedVector2Array()
	for j in range(0,xy.size(),2):a.append(Vector2(xy[j],xy[j+1]))
	return a
func stroke(xy:Array,c:Color,w:=1.) -> void:
	draw_polyline(points(xy),c,w,true)
func slab(xy:Array,colors:Array) -> void:
	draw_polygon(points(xy),PackedColorArray(colors))
func halo(p:Vector2,x:float,y:float,color:Color) -> void:
	glow_draw.glow(self,p,Vector2(x,y),color)

func ellipse(p:Vector2,rx:float,ry:float,a:float,b:float,col:Color,w:=1.,count:=120) -> void:
	var pts := PackedVector2Array()
	for j in count+1:pts.append(p+Vector2.from_angle(lerpf(a,b,float(j)/count))*Vector2(rx,ry))
	draw_polyline(pts,col,w,true)

func star(p:Vector2,r:float,c:Color) -> void:
	for i in 4:
		var a:=Vector2.from_angle(i*TAU/4.)
		var n:=a.orthogonal()
		draw_polygon(PackedVector2Array([p,p+(a-n)*r*.21,p+a*r,p+(a+n)*r*.21]),PackedColorArray([Frost,c,c,c]))
func logo(p:Vector2,r:float,active:=false) -> void:
	var col:=Frost if active else Lit
	draw_set_transform(p,-.54)
	ellipse(Vector2.ZERO,r,r*.236,-3.48,.92,col,1.68,80)
	ellipse(Vector2.ZERO,r,r*.236,1.28,2.39,col,1.12,32)
	draw_set_transform(Vector2.ZERO)
	halo(p,r*1.48,r,Color(Ice,.48 if active else .19))
	star(p,r*.73,col)
	dot(p+Vector2(.82,-.51)*r,Ice,2.05)
func cross(p:Vector2,r:float,col:Color) -> void:
	draw_line(p+Vector2.LEFT*r,p+Vector2.RIGHT*r,col,1.,true)
	draw_line(p+Vector2.UP*r,p+Vector2.DOWN*r,col,1.,true)
