extends "res://src/ui/bridge/FlightDisplay.gd"

var proximity:=PackedFloat32Array([1.,0.,0.,0.,0.,0.])
var press_bounds:=Rect2()
var press_id:=""

func reset_keys() -> void:
	proximity.fill(0.)
	proximity[chosen]=1.

func glide(dt:float) -> void:
	var step:=1. if prefs.steady else 1.-exp(-dt*23.)
	key_pressure=lerpf(key_pressure,float(armed=="solo"),step)
	if page not in NAV:return
	for i in menu().size():
		proximity[i]=lerpf(proximity[i],float(chosen==i),step)

const GUIDES:=["lesson","book"]
const GUIDE_LABELS:=[Msg.bridge_self,Msg.bridge_dock]
var guides_open:=false
var guide_index:=0
var guide_at:=-10.
var clock_face:=""
var clock_read:=-1
var controls_face:=Faces.controls()

# Small controls stay upright under the larger, raked course names.
func _control(x:float,y:float,title:String,ink:Color,width:float) -> void:
	var text_:=localize(title)
	var font:Font=F if Copy.english else controls_face
	tag(x,y,text_,Copy.fitted(font,text_,width,25),ink,width,0,font)

func nav_box(i:int,_count:int) -> Rect2:
	var id:String=menu()[i][2]
	if armed==id and press_bounds.has_area():return press_bounds
	if page=="home":
		var rect:=home_key(i)
		return rect.grow(6.*proximity[i]) if i<primary_count() else rect
	return row_region(contact(i))

func header() -> void:
	var main:=page in NAV or page=="mission"
	var alpha:=smoothstep(.04,.34,control_z) if page=="home" and not prefs.steady else 1.
	if page!="home":
		var foot:=Vector2(194.,963.)+near_plane() if main else Vector2(322.,974.)
		if page in DB:foot=Vector2(564.,932.)
		var back:=area(Rect2(foot-Vector2(91,31),Vector2(126 if page in DB else 178,65)),"back")
		var tint:=WHITE if back else STEEL
		glyph(foot-Vector2(52.,0.),"back",tint,.72,float(back))
		_control(foot.x-17.,foot.y+9.,Msg.relay_console_back,tint,110)
		if back:rule(foot.x-68.,foot.y+26.,104.,Ice)
		# The return lever already reaches the console from first-level views.
		if history.size()>1:
			var hub_key:=foot+Vector2(73. if page in DB else 139.,0.)
			var home_focus:=area(Rect2(hub_key-Vector2(34.,32.),Vector2(68.,65.)),"root")
			glyph(hub_key,"root",WHITE if home_focus else Dim,.84,float(home_focus))
			if home_focus and page not in DB:label(hub_key.x+38.,foot.y+9.,Msg.instrument_console,23,Pale,144.)
		if status!="":label(580,963,status,20,AQUA,745,1)
	if not main or (page=="mission" and mode==Voyage.Mode.RUSH):return
	if int(tick)!=clock_read:
		clock_read=int(tick)
		clock_face=Time.get_time_string_from_system()
	var y:=96.+near_plane().y
	var right:=1804.+near_plane().x
	var glow:=.72+.2*sin(anim*1.63)
	dot(Vector2(right-130.,y),Color(TEAL,alpha*glow),4.)
	tag(right-117.,y+9.,clock_face,28,Color(Pale,alpha),120.,2,figures)
	if page in ["solo","multi"]:
		_access(right-641.,y,Msg.bridge_record,"records",menu()[chosen][2]!="m4")
	if page in ["home","solo","multi","db"]:
		_access(right-410.,y,Msg.bridge_guides,"procedures",true,alpha)

func _access(x:float,y:float,title:String,id:String,available:=true,opacity:=1.) -> void:
	var over:=available and area(Rect2(x,y-36.,213.,72.),id)
	if id=="procedures":over=over or guides_open
	var ink:=Color(WHITE if over else (STEEL if available else Color("597486")),opacity)
	glyph(Vector2(x+24.,y),id,ink,.73,float(over))
	_control(x+56.,y+9.,title,ink,157.)
	if over:rule(x+9.,y+30.,183.,ink)

func _guides() -> void:
	# All hit tests go to the open list until it closes.
	buttons.clear()
	var p:=Vector2(1284.,144.)+near_plane()
	var f:=1. if prefs.steady else smoothstep(0.,.124,tick-guide_at)
	p.y-=10.*(1.-f)
	var w:=321.
	area(Rect2(Vector2(1394,60)+near_plane(),Vector2(213.,72.)),"procedures")
	draw_rect(Rect2(p,Vector2(w,173.)),Color("071623",.983*f))
	beam(p,p+Vector2(w,0.),1.9,Color(Lit,.21*f),Color(TEAL,f))
	for i in GUIDES.size():
		var at:=p+Vector2(0.,9.+78.*i)
		var on:=guide_index==i
		var tint:=Color(Frost if on else STEEL,f)
		area(Rect2(at,Vector2(w,78.)),GUIDES[i])
		if on:
			beam(at+Vector2(0.,39.),at+Vector2(w,39.),75.,Color(Ice,.18*f),Color(Ice,0.))
			draw_line(at+Vector2.DOWN*11.,at+Vector2.DOWN*67.,Color(SIGNAL,f),3.)
		glyph(at+Vector2(45.,39.),GUIDES[i],tint,.65)
		label(at.x+88.,at.y+48.,GUIDE_LABELS[i],26,tint,219.)
	area(Rect2(0.,0.,1920.,1080.),"dismiss")

func flight_deck() -> void:
	header()
	match page:
		"home":home()
		"db":library()
		"mission":destination()
		"solo","multi":
			selector()
			exercise()
		"profile","confirm":
			selector()
			manifest()
	if guides_open:_guides()

func home_ink(i:int) -> float:
	if prefs.steady:return 1.
	var start:=.158+.084*i
	return smoothstep(start,start+.28,control_z)

func home() -> void:
	var rows:=menu()
	for i in rows.size():
		var rect:=nav_box(i,rows.size())
		var row:Array=rows[i]
		var id:String=row[2]
		var k:=proximity[i]
		var alpha:=home_ink(i)
		if alpha<=.001:continue
		buttons.append([rect,id])
		if i<primary_count():
			_inscription(contact(i),row,i,k,chosen==i,i==0,alpha)
			continue
		var ink:=Color(STEEL.lerp(WHITE,k),alpha)
		var p:=rect.position+Vector2(28.,40.+3.*float(armed==id)-lift*16.*float(id=="window"))
		glyph(p,id,ink,.73+k*.052,k)
		_control(p.x+37.,p.y+9.,row[0],ink,rect.size.x-69.)
		if k>.005:
			var a:=p+Vector2(-16.,29.)
			beam(a,a+Vector2((rect.size.x-39.)*k,0.),2.04,Color(SIGNAL,k*alpha),Color(SIGNAL,0.))
	if status!="":label(124,872,status,22,AQUA,707,0)

func library() -> void:
	selector()
	var group:String=INDEX[chosen][2]
	var key:Variant=gallery[group]
	if group=="plugins":
		var modules:=catalog if filter_id<0 else files.by_faction[filter_id]
		key=modules[clampi(gallery.plugins,0,modules.size()-1)]
	elif group=="enemies":
		key=files.targets[gallery.enemies]
		if not identified(key):
			for candidate:String in files.targets:
				if identified(candidate):
					key=candidate
					break
	var point:=hub
	specimen(group,key,point,1.12,.0)
	if group=="enemies":
		var total:=files.targets.size()
		var known:int=flow.session.encounters().size() if flow else 0
		var base:=point+Vector2(-165.,344.)
		for j in total:
			var a:=base+Vector2(j*330./total,0.)
			draw_line(a,a+Vector2(330./total-3.,0.),TEAL if j<known else Color(Dim,.37),3.26,true)
		if not identified(key):
			label(point.x-246.,point.y+310.,Copy.msg("dossier_seen")%[known,total],26,Pale,492.,1)
			return
	var title:String
	match group:
		"plugins":title=Copy.module_text(key,"name")
		"factions":title=Copy.t(Pact.NAMES[key])
		_:title=Copy.t(Enemy.caption(key)).get_slice(" · ",0)
	label(point.x-268.,point.y+314.,title,30,Frost,536.,1)

func selector() -> void:
	var rows:=menu()
	for i in rows.size():
		var rect:=nav_box(i,rows.size())
		var row:Array=rows[i]
		_inscription(contact(i),row,i,proximity[i],i==chosen)
		buttons.append([rect,row[2]])
