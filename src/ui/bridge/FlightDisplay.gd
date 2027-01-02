extends "res://src/ui/bridge/systems.gd"

const WHITE:=Color("eefaff")
const STEEL:=Color("aac3d4")
const AQUA:=Color("8bdcff")
const TRACK_TIME:=.28
const RECHART_TIME:=.225
const PLANNING:=["solo","multi","mission","profile","confirm"]
const LOUPE:=Vector2(1270.,511.)
# The view out of the visor remains continuous as a different exercise
# takes focus. Each pose gives the briefing a clear strip of sky.
const VISTAS:=[
	Vector3(2046,1662,1127), Vector3(1704,933,253), Vector3(1623,1828,1103),
	Vector3(1975,858,404), Vector3(1702,1238,511)
]
const LIGHT_ANGLES:=[-2.018,-2.244,-1.77,-2.344,-2.007]
const FILTERS:=[Color("91cffd"),Color("8bbcff"),Color("83ebe5"),Color("ff9462"),Color("b8caff")]
var orrery:=preload("res://src/ui/bridge/OrbitRelays.gd").new()
var source_hub:=Vector2.ZERO
var source_radius:=0.
var source_detail:=0.
var source_exposure:=0.
var detail_shade:=0.
var exposure:=0.
var origin_key:=Vector2.ZERO
var longitude:=0.
var drag_longitude:=0.
var roll_tilt:=0.
var drag_tilt:=0.
var camera_travel:=1.
var key_pressure:=0.
var press_point:=Vector2.ZERO
var chart_id:=""
var chart_mode:=-1
var change_at:=-100.
var changing_mode:=false
var solar_angle:=-2.462
var source_angle:=solar_angle
var spectrum:=FILTERS[0] as Color
var source_spectrum:=spectrum
var home_weight:=1.
var library_weight:=0.
var source_home:=1.
var source_library:=0.

func world_frame() -> Vector3:
	return Vector3(hub.x,hub.y,maxf(radius,1.))

func snapshot(dest:String,prev:bool,index:int) -> void:
	origin_key=press_point
	if dest=="home" and prev:origin_key=home_key(index).get_center()
	elif page=="home":origin_key=home_key(chosen).get_center()
	path_pair=""
	var parent:=dest if prev else page
	var child:=page if prev else dest
	if parent=="home":path_pair="route" if child in ["solo","multi","db"] else child
	elif parent in PLANNING and child in PLANNING:path_pair="map"
	elif parent=="db" and child in DB:path_pair="catalog"
	elif dest=="home":path_pair="return"

func route_number(target:String,index:int) -> int:
	if target=="solo":return index
	if target=="multi":return index*2
	if target in PLANNING:return mode
	return -1

func _frame_goal(target:String,n:int) -> Vector3:
	match target:
		"home":return Vector3(1525,584,625.+key_pressure*12.)
		"db":return Vector3(LOUPE.x,LOUPE.y,231.)
		"plugins","factions","enemies":return Vector3(821,562,298)
		"settings":return Vector3(730,589,393)
	if shows_trials(target):return Vector3(960.,2210.,1260.)
	var f:Vector3=VISTAS[clampi(n,0,4)]
	if target=="mission":
		f+=Vector3(48.,119.,99.)
		if n==Voyage.Mode.RUSH:f+=Vector3(86.,61.,34.)
	return f

func aim_table(target:String,index:int,u:float,dt:float) -> void:
	var n:=route_number(target,index)
	if chart_id!=target or n!=chart_mode:
		# Carry the actual mid-travel lens position into an interruption.
		mount_snapshot()
		source_hub=hub
		source_radius=radius
		source_detail=detail_shade
		source_exposure=exposure
		source_home=home_weight
		source_library=library_weight
		source_angle=solar_angle
		source_spectrum=spectrum
		changing_mode=target==chart_id and n!=chart_mode
		change_at=tick-dt
		chart_id=target
		chart_mode=n
	var travel:=clampf((tick-change_at)/RECHART_TIME,0.,1.) if changing_mode else clampf(u,0.,1.)
	if prefs.steady:travel=1.
	var f:=smoothstep(.0,1.,travel)
	var bow:=sin(PI*f)
	aim_mount(target,index,f,dt)
	var frame:=_frame_goal(target,n)
	var goal:=Vector2(frame.x,frame.y)
	if target in NAV or target=="mission":goal+=view*Vector2(17.,10.)
	if target=="home":
		goal+=Vector2(-18.,17.)*key_pressure
		goal+=Vector2(21.,-29.)*(engaged+.49)
		frame.z+=11.*sin(engaged*3.)
		if not prefs.steady:
			goal+=Vector2(34.,60.)*(1.-smoothstep(.0,.91,control_z))
			frame.z-=38.*(1.-smoothstep(.0,.84,control_z))
	hub=source_hub.lerp(goal,f)
	radius=lerpf(source_radius,frame.z,f)
	if changing_mode:hub.y+=53.*bow
	elif path_pair=="route":
		hub+=Vector2(29.,-62.)*bow
		radius+=87.*bow
	elif path_pair=="map":
		hub+=Vector2(-51.,20.)*bow
		radius+=71.*bow
	camera_travel=f
	var tool:=(target not in NAV and target!="mission") or shows_trials(target)
	detail_shade=lerpf(source_detail,float(tool),f)
	var map_on:=target in PLANNING or target=="home"
	exposure=lerpf(source_exposure,float(map_on),f)
	home_weight=lerpf(source_home,float(target=="home"),f)
	library_weight=lerpf(source_library,float(target=="db"),f)
	var angle:float=LIGHT_ANGLES[n] if n>=0 else -2.462
	if shows_trials(target):angle=-PI*.5
	elif target=="mission" and n!=Voyage.Mode.RUSH:
		angle+=.053*(engaged+.06)
	elif target=="home":angle-=.275*(engaged+.493)
	solar_angle=lerpf(source_angle,angle,f)
	spectrum=source_spectrum.lerp(FILTERS[maxi(0,n)],f)
	if path_pair=="catalog":
		lift_sample=f if target!="db" else 1.-f
		taken=(LOUPE+view*Vector2(17.,10.)).lerp(Vector2(821.,562.)+view*5.,lift_sample)
		taken.y-=118.*bow
	brief_clock=travel if changing_mode else 1.
	orrery.advance()

func primary_count() -> int:
	return 2 if OS.has_feature("web") else 3

func home_key(i:int) -> Rect2:
	var id:String=(WEB_HOME if OS.has_feature("web") else HOME)[i][2]
	if id in ["solo","multi","db"]:
		return row_region(detent_point(angle_at("home",i)),i==0)
	var offset:=near_plane()
	match id:
		"settings":return Rect2(Vector2(110,923)+offset,Vector2(196,81))
		"window":return Rect2(Vector2(325,923)+offset,Vector2(195,81))
		_:return Rect2(Vector2(1593,923)+offset,Vector2(220,81))

func anchor_star() -> Vector2:
	return hub+Vector2.from_angle(solar_angle)*radius
