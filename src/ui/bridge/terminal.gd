extends "res://src/ui/bridge/systems.gd"
signal look_up
var on_scale:=false
var touch_angle:=0.
func engage_crown() -> void:
	on_scale=false
	var n:=menu().size()
	if n<2:return
	var low:=to_polar(0,n)
	var high:=to_polar(n-1,n)
	if drag_angle<low-.138 or drag_angle>high+.138:return
	# Inside the marked arc each position selects the corresponding key directly.
	# On the rest of the ring the same grip advances the current choice relatively.
	on_scale=true
	touch_angle=drag_angle
	choose(clampi(roundi((touch_angle-low)/(to_polar(1,n)-low)),0,n-1))
func turn_crown(turn:float) -> void:
	if on_scale:
		var n:=menu().size()
		if n<2:return
		var a:=to_polar(0,n)
		var b:=to_polar(n-1,n)
		var step:=to_polar(1,n)-a
		touch_angle=clampf(touch_angle+turn,a-.09,b+.09)
		if absf(touch_angle-to_polar(chosen,n))>step*.57:
			choose(clampi(roundi((touch_angle-a)/step),0,n-1))
		return
	delta_angle+=turn
	while absf(delta_angle)>.262:
		var step:=1 if delta_angle>0. else -1
		roll(-step if page in DB else step)
		delta_angle-=step*.262
var scrubbing:=false
var drum_distance:=0.
var drag_start:=Vector2.ZERO
var drag_angle:=0.
var delta_angle:=0.
var restore:=0

var spin_delta:=0.
var access_at:=-99.
var close_t:=-100.
var shift_duration:=.45
var speed:=0.
var lift_animate:=-100.
var settle_s:=-100.
var aperture:ColorRect
var settle_pitch:=1.
var key_travel:=-10.
var previous_touch:=Vector2.INF
func install() -> void:
	archive_link.connect(transfer)
	get_window().focus_exited.connect(_focus_lost)
	get_window().mouse_exited.connect(release)
	material=shader("paper")
	attach_projector()
	aperture=ColorRect.new()
	aperture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	aperture.size=Vector2(1920,1080)
	aperture.z_index=1
	aperture.material=shader("shutter")
	add_child(aperture)
func clock(value:float,k:float) -> void:
	if aperture==null:install()
	var dt:=clampf(value-tick,0.,.12)
	tick=value
	anim=0. if prefs.steady else tick
	sfx.clock=tick
	sfx.muted=flow.lab.audio.muted
	visible=k>.005
	if not visible:return
	control_z=k
	# The instrument is below and forward of the eye. Match the screen plane of
	# the surrounding shell as the head tips toward it and settles on its stop.
	var tilt:=1.-k
	scale=Vector2(1.-.102*tilt,1.-.48*tilt)
	position=Vector2(960.*(1.-scale.x),1120.*tilt)
	power=smoothstep(.51,.91,k)
	modulate=Color(1.,1.,1.,smoothstep(.36,.91,k))
	var quiet:bool=prefs.steady
	var elapsed_wake:=tick-access_at if not quiet else 66.
	boot_wave=smoothstep(.47,1.27,elapsed_wake)
	lens_read=smoothstep(.81,1.71,elapsed_wake)
	entering=smoothstep(.52,1.19,elapsed_wake)
	var u:=(tick-close_t)/shift_duration
	if requested!="" and u>=.405:
		var dst:=requested
		requested=""
		change(dst,backwards)
		if backwards:chosen=restore
		if backwards:sfx.play("back",-1.4,settle_pitch)
		elif dst in DB:sfx.play("scan",-2.,.86)
		elif dst in ["mission","settings","confirm","profile"]:sfx.play("lock",-1.3,settle_pitch)
		else:sfx.play("seat",-.65,settle_pitch)
	if tick-settle_s>=0. and tick-settle_s<1.:
		sfx.play("dock",-1.1)
		settle_s=-100.
	if lift_animate>0. and tick-lift_animate>.14:
		lift_animate=-100.
		look_up.emit()
	if armed!="window":lift=lerpf(lift,1. if lift_animate>0 else 0.,1.-exp(-22.*dt))
	phase=(1.-smoothstep(.035,.405,u) if u<.405 else smoothstep(.405,.962,u))*entering
	journey=smoothstep(.015,1.,u)
	if u>=1.:path_pair=""
	var here:=journey if not backwards else (1.-journey)
	drive_mode=here if path_pair=="ship" else float(page=="launch")
	gate=(smoothstep(.0,.385,u)*(1.-smoothstep(.44,.998,u))) if not quiet and path_pair=="" else 0.
	latch=clampf((.77 if armed!="" else 0.)+1.-smoothstep(.024,.149,tick-press_time),0.,1.)
	var look:=Vector2.ZERO if not hovered.is_finite() or quiet else (hovered-Vector2(960,540))/Vector2(960,540)
	view=view.lerp(look.clamp(-Vector2.ONE,Vector2.ONE),1.-exp(-8.*dt))
	var prev:=bearing
	aim=target_angle()
	if quiet or dt==0. or tick-enter_time>10. and absf(aim-bearing)<.0001:
		bearing=aim
		speed=0.
	else:
		var steps:=ceili(dt/.008)
		for j in steps:
			var step:=dt/steps
			speed+=(angle_difference(bearing,aim)*620.-speed*39.)*step
			bearing+=speed*step
	heat=clampf(absf(angle_difference(prev,bearing))*11.,0.,1.)
	spin_delta=lerpf(spin_delta,-.34*bearing,1.-exp(-dt*8.))
	spin=spin_delta+(.0 if quiet else .013*sin(.39*tick))
	var sheet:=smoothstep(.05,.84,u)
	var det:=page in DB
	if requested!="" and requested in DB or det and requested=="":sheet=sheet if requested!="" or u<1. else 1.
	elif det and requested!="":sheet=1.-sheet
	elif not det and requested=="" and last_layout=="archive":sheet=1.-sheet
	else:sheet=0.
	if quiet:sheet=1. if det else 0.
	hub=Vector2(730.,589.).lerp(Vector2(821.,562.),sheet)
	radius=lerpf(393.,298.,sheet)
	normal=radius/393.
	aperture.visible=gate>.001
	if aperture.visible:
		aperture.material.set_shader_parameter("center",hub)
		aperture.material.set_shader_parameter("radius",332.*normal)
		aperture.material.set_shader_parameter("closure",gate)
		aperture.material.set_shader_parameter("rotation",dir*.25*gate)
	material.set_shader_parameter("phase",phase)
	material.set_shader_parameter("inside",phase if path_pair in ["ship","catalog"] else 1.)
	material.set_shader_parameter("keep_left",1. if path_pair in ["ship","catalog"] and page not in DB and page!="db" else .0)
	material.set_shader_parameter("nav",1. if page in NAV else 0.)
	material.set_shader_parameter("offset",global_position)
	material.set_shader_parameter("screen_scale",scale)
	material.set_shader_parameter("side",dir)
	material.set_shader_parameter("center",hub)
	material.set_shader_parameter("radius",radius)
	if armed!="turn":
		rotate_target+=angular_speed*dt
		angular_speed*=exp(-5.*dt)
	rotate_view=rotate_target if quiet else lerpf(rotate_view,rotate_target,1.-exp(-21.*dt))
	rise=smoothstep(.01,.37,tick-picked_at) if path_pair!="map" else 1.
	var index_n:=mode
	if page in ["solo","multi"]:index_n=int(menu()[chosen][2].right(1))
	vector=lerpf(vector,-.39+.174*index_n,1. if quiet else 1.-exp(-13.*dt))
	spread_wing=lerpf(spread_wing,1. if page=="launch" and chosen==1 else .0,1. if quiet else 1.-exp(-11.*dt))
	if page=="log":wind(dt)
	if page=="settings":
		var aim_level:float=.01*draft.levels[clampi(digit-5,0,3)]
		audio_pos=lerpf(audio_pos,aim_level,1. if quiet else 1.-exp(-18.*dt))
	queue_redraw()
var last_layout:=""
func enter_console(t:float) -> void:
	sfx.clock=t
	sfx.play("link",-1.)
	access_at=t
	settle_s=t+.92
	enter_time=t+.68
	hot=""
	release()
	lift=.0
func transfer(dest:String,prev:=false) -> void:
	if requested!="" or locked:return
	if dest==page and (dest!="confirm" or confirmation==flow.session.prompt):return
	if page in NAV and not prev:key_travel=tick
	path_pair=""
	if (page=="home" and dest=="launch") or (dest=="home" and page=="launch"):path_pair="ship"
	if (page=="solo" and dest=="mission") or (page=="mission" and dest=="solo"):path_pair="map"
	if (page=="db" and dest in DB) or (dest=="db" and page in DB):path_pair="catalog"
	if page in DB:gallery[page]=item
	last_layout="archive" if page in DB else "general"
	requested=dest
	backwards=prev
	dir=-1. if prev else 1.
	close_t=tick
	shift_duration=.16 if prefs.steady else (.385 if prev else .466)
	if path_pair=="map" and not prefs.steady:shift_duration=.32
	if path_pair=="catalog" and not prefs.steady:shift_duration=.493
	press_time=tick
	settle_pitch=1.09 if prev else float({"launch":.88,"solo":1.13,"multi":1.055,"settings":1.05,"db":1.22,"log":.94}.get(dest,.99))
	if path_pair=="map":sfx.play("tune",-3.,.72)
	elif path_pair=="catalog":sfx.play("slide",-3.4,.74)
	elif dest in DB or dest=="db" or dest=="log":sfx.play("iris",-3.5 if prev else -1.4,1.14 if prev else .94)
	elif not prev or page in DB:sfx.play("slide",-4.5 if prev else -2.8,1.22 if prev else settle_pitch)
	release()
func change(dest:String,prev:=false) -> void:
	if not prev and page!="confirm":history.append([page,chosen])
	page=dest
	confirmation=flow.session.prompt if page=="confirm" else ""
	previous_touch=hovered if page in NAV else Vector2.INF
	chosen=0
	item=0
	detail=0
	sector=1
	capture.action=-1
	warning=""
	status=""
	hot=""
	angular_speed=0.
	rotate_view=0.
	rotate_target=0.
	enter_time=tick
	trace=tick
	picked_at=tick
	buttons.clear()
	if page=="settings":
		draft=Settings.snapshot(flow.lab,get_window())
		pad_focus=""
		rail_tab=0
		digit=5
	if page in ["solo","multi"]:multi=page=="multi"
	if page in DB:archive_enter()
	if page=="log":drum_next=0.;drum_pos=0.;drum_speed=0.
	if page=="mission":category=clampi(category,0,Voyage.max_level(mode))

func previous() -> bool:
	if locked or requested!="":return true
	if page in DB and archive_back():return true
	if capture.action>=0:
		capture.action=-1
		warning=""
		sfx.play("back")
		return true
	if page=="settings":flow.lab.preview_mix(prefs)
	if page in ["confirm","mission"]:flow.session.prompt=""
	if history.is_empty():return false
	var h:Array=history.pop_back()
	restore=h[1]
	transfer(h[0],true)
	return true
func reset_home() -> void:
	if page=="settings":flow.lab.preview_mix(prefs)
	flow.session.prompt=""
	history.clear()
	restore=0
	transfer("home",true)
func point(pos:Vector2) -> String:
	for pair:Array in buttons:
		var b:Rect2=pair[0]
		if b.has_point(pos):return str(pair[1])
	if absf(pos.distance_to(hub)-radius)<56. and (page in NAV or page in DB or page in ["settings","log"] or (page=="mission" and mode!=Voyage.Mode.RUSH)):return "wheel"
	if page in DB and pos.distance_to(hub)<radius*.82:return "turn"
	return ""
func choose(idx:int) -> void:
	var rows:=menu()
	if rows.is_empty():return
	idx=posmod(idx,rows.size())
	if idx==chosen:return
	chosen=idx
	picked_at=tick
	trace=tick
	sfx.play("step",-1. if armed=="wheel" else 0.,1.+.018*idx)
func pick_id(id:String) -> void:
	# The new tray can unfold under the pointer that operated the last one.
	# Ignore only that overlapping hover while the keys settle. A press always wins.
	if previous_touch.is_finite():
		if id!="" and tick-enter_time<.47 and id==point(previous_touch):return
		previous_touch=Vector2.INF
	if hot==id:return
	hot=id
	if not _choose_row(id) and id not in ["","wheel","turn"]:sfx.play("step",-4.)

func _choose_row(id:String) -> bool:
	var rows:=menu()
	for i in rows.size():
		if rows[i][2]==id:
			choose(i)
			return true
	return false

func roll(step:int) -> void:
	var rows:=menu()
	if not rows.is_empty():choose(chosen+step)
	elif page in DB:archive_step(step)
	elif page=="log":drum_select(item+step)
	elif page=="settings":
		if armed=="gain" or pressed_volume>=0:release()
		var actions:=["default","back","apply"]
		var count:=Settings.FIELDS.size() if rail_tab==0 else Settings.ACTIONS.size()
		var current:=count+actions.find(pad_focus) if pad_focus!="" else digit%Settings.BIND
		var next:=posmod(current+step,count+actions.size())
		if rail_tab==0 and next==2 and draft.native_resolution(): next+=signi(step)
		pad_focus=actions[next-count] if next>=count else ""
		if next<count:digit=next+rail_tab*Settings.BIND
		sfx.play("step")
	elif page=="mission" and mode!=Voyage.Mode.RUSH:
		detent(posmod(category+step,stops()))
func nav_box(i:int,count:int) -> Rect2:
	var a:=to_polar(i,count)
	var k:=pow(maxf(0.,cos(bearing-a)),102.)
	var move:=1.-smoothstep(.09*i,.64+.09*i,phase)
	var offset:=k*(10.-latch*7.)-move*75.
	var pt:=hub+Vector2.from_angle(a)*501+Vector2(offset,0.)
	var edge:=hub.x+offset+sqrt(865.*865.-pow(pt.y-hub.y,2.))
	return Rect2(pt.x-55,pt.y-58,edge-pt.x+104,115)

func navigation() -> void:
	var rows:=menu()
	for i in rows.size():
		var row:Array=rows[i]
		var a:=to_polar(i,rows.size())
		var d:=Vector2.from_angle(a)
		var on:=i==chosen
		var k:=pow(maxf(0.,cos(bearing-a)),102.)
		var move:=1.-smoothstep(.09*i,.64+.09*i,phase)
		var bounds:=nav_box(i,rows.size())
		var pt:=bounds.position+Vector2(55,58)
		var dy:=pt.y-hub.y
		var y:=pt.y
		var x:=pt.x-d.x*501.
		var start:=x+sqrt(568.*568.-dy*dy)
		var end:=bounds.end.x-49.
		var power_:=(1.-move)*(1.-.21*k*latch)
		var col:=Color(Dim.lerp(Frost,k),power_)
		var sub:=Color(Dim.lerp(Ice,k),power_)
		area(bounds,row[2])
		if on:halo(pt,61,51,Color(iceblue,.19*power_))
		if page=="home":symbol(pt,i,col)
		else:route_symbol(pt,row[2],col,k)
		tag(end-18,y+6,"%02d"%(i+1),19,sub,36,1,mono)
		var title:=str(row[1]) if Copy.english else str(row[0])
		var z:=int(42.+6.*k)
		var face: Font=heavy if Copy.english else Faces.display()
		var span:=end-start-78.
		z=Copy.fitted(face,title,span,z)
		draw_string(face,Vector2(roundf(start),roundf(y+(z*.34 if Copy.english else 5.))),title,0,span,z,col)
		if not Copy.english:tag(start+2,y+36,str(row[1]).to_upper(),17,sub,-1,0,small)
		if k>.05:
			var pos:=Vector2(end-55,y)
			halo(pos,31.,31.,Color(Ice,.14*k*power_))
			shine(pos,Color(Ice,k*power_),2.75)
			rule(pos.x-66,pos.y,65,Color(Ice,k*power_*.75),true)
func route_symbol(p:Vector2,id:String,ink:Color,k:float) -> void:
	draw_set_transform(p,.0,Vector2.ONE*.82)
	var w:=2.32
	var a:=Color(ink,ink.a*.68)
	match id:
		"first","resume":
			arc(Vector2.ZERO,19.,-.35,5.27,ink,2.)
			stroke([6,-24,10,-15,0,-12],ink,w)
			stroke([-5,-10,9,0,-5,10,-5,-10],ink,2.)
		"second","new":
			diamond(Vector2.ZERO,23,ink,false)
			line(-10,0,10,0,ink,2.4)
			line(0,-10,0,10,ink,2.4)
		"solo":
			stroke([-17,19,0,-23,17,19,0,11,-17,19],ink,w)
			line(.0,-14.,.0,17.,ink,w)
			line(-6.,23.,6.,23.,a,w)
		"multi":
			for s:int in [-1,0,1]:
				var x:=s*16
				var y:=-11+absi(s)*(21+k*3)
				stroke([x-8,y+9,x,y-12,x+8,y+9,x,y+5,x-8,y+9],ink,w)
		"m0":mark(Vector2.ZERO,18.,ink)
		"m1":
			for j in 3:
				var u:=-14.+j*13.
				line(-22.,u,-6.,u,Color(ink,ink.a*(.46+.21*j)),w)
			stroke([-5,20,21,0,-5,-20,4,0,-5,20],ink,w)
		"m2":
			diamond(Vector2.ZERO,16,ink,false)
			diamond(Vector2.ZERO,5,ink)
			for s:int in [-1,1]:
				for n in 3:
					var y:=-10.+10.*n
					line(s*15.,y,s*25.,y,ink,w)
		"m3":
			stroke([-21,-12,-11,9,11,9,21,-12,8,-3,0,-19,-8,-3,-21,-12],ink,w)
			line(-11,16,11,16,ink,w)
		"m4":
			arc(Vector2.ZERO,17,.0,TAU,ink,w)
			diamond(Vector2.ZERO,4.5,ink)
			for j in 4:
				var d:=Vector2.from_angle(j*PI*.5)
				draw_line(d*11,d*25,ink,w,true)
		"plugins":
			for m:float in [11.,22.]:
				var chain:=PackedVector2Array()
				for j in 7:chain.append(Vector2.from_angle(TAU*j/6.-PI*.5)*float(m))
				draw_polyline(chain,ink,w,true)
			for j in 3:
				var n:=Vector2.from_angle(j*TAU/3.+PI*.5)
				draw_line(n*11,n*22,ink,w,true)
		"factions":
			for i in 3:
				var theta:=i*TAU/3.-PI*.5+.21*k
				arc(Vector2.from_angle(theta)*11.,12.,theta-2.63,theta+2.63,ink,w)
			dot(Vector2.ZERO,ink,3.)
		"enemies":
			stroke([-24,-14,-13,8,0,21,13,8,24,-14,11,-4,0,-9,-11,-4,-24,-14],ink,w)
			diamond(Vector2(0,4),6.,ink)
	draw_set_transform(Vector2.ZERO)
func symbol(p:Vector2,k:int,c:Color) -> void:
	draw_set_transform(p,0,Vector2.ONE*.75)
	match k:
		0:
			stroke([0,-25,23,19,5,10,0,23,-5,10,-23,19,0,-25,0,8],c,2.6)
		1:
			stroke([0,-22,24,-11,0,0,-24,-11,0,-22],c,2.5)
			for y:int in [0,11]:
				stroke([-20,y-2,-24,y,0,y+11,24,y,20,y-2],c,2.3)
		2:
			var pts := PackedVector2Array()
			for j in 49:
				var a := j/48.*TAU
				pts.append(Vector2.from_angle(a)*(24 if j%6 in [1,2,3] else 19))
			draw_polyline(pts,c,2.56,true)
			draw_arc(Vector2.ZERO,8,0,TAU,44,c,2.64,true)
		3:
			stroke([-6,-20,-17,-20,-17,21,17,21,17,-20,6,-20],c,2.4)
			stroke([-7,-24,7,-24,7,-16,-7,-16,-7,-24],c,2.)
			for j in 3:stroke([-9,-7+j*8,9,-7+j*8],c,2.)
		4:
			for s:int in [1,-1]:
				draw_set_transform(p,-PI/4+PI*float(s<0),Vector2.ONE*.75)
				draw_arc(Vector2(16,0),8.,-PI/2,PI/2,26,c,2.7,true)
				stroke([4,-8,16,-8],c,2.6)
				stroke([4,8,16,8],c,2.6)
			stroke([-9,0,9,0],c,2.3)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	buttons.clear()
	displayed.clear()
	chassis()
	if page in NAV:window_label()
	print_scale()
	rail()
	header()
	if page in NAV:navigation()
	match page:
		"home":blueprints()
		"plugins","factions","enemies":dossier()
		"launch":formation()
		"solo","multi":planet_map(int(menu()[chosen][2].right(1)))
		"db":database()
		"settings":equipment()
		"log":notes()
		"profile","confirm":manifest()
		_:destination()
	# Only toggle changed instruments. Hiding a canvas discards its drawing.
	fleet.visible = fleet in displayed
	projection.visible = projection in displayed
	map_light.visible = map_light in displayed
	for ship in ships: ship.visible = ship in displayed

func _focus_lost() -> void:
	release()
	if capture.action>=0:
		capture.action=-1
		warning=""

func release() -> void:
	scrubbing=false
	pressed_volume=-1
	on_scale=false
	armed=""

func handle(event:InputEvent) -> void:
	if locked or not visible or requested!="" or phase<.71 or control_z<.97:
		if event is InputEventMouseButton and not event.pressed:release()
		return
	if event is InputEventKey and event.keycode==KEY_ESCAPE:return
	if capture.action>=0:
		match capture.handle(event,draft):
			Settings.KeyCapture.Change.RESERVED,Settings.KeyCapture.Change.CONFLICT:
				warning=Msg.terminal_key_unavailable_try_another
				sfx.play("deny")
			Settings.KeyCapture.Change.ASSIGNED:
				warning=""
				sfx.play("seat",-2.)
		return
	if Settings.ignore_shortcut(event):return
	if event is InputEventMouse:
		hovered=(event.position-position)/scale
		if event is InputEventMouseMotion:_move_pointer(event)
		elif event is InputEventMouseButton:_pointer_button(event)
	elif event is InputEventKey and event.pressed:
		_menu_key(event.keycode)

func _move_pointer(event:InputEventMouseMotion) -> void:
	if page=="log" and armed.begins_with("note") and drag_start.distance_to(hub)<radius*.83:
		var finger:=(drag_start.y-hovered.y)/78.
		if absf(finger)>.16:scrubbing=true
		if scrubbing:
			var delta:=roundi(finger-drum_distance)
			if delta!=0:
				drum_select(item+delta)
				drum_distance+=delta
			return
	if pressed_volume>=0 and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		act("opt"+str(pressed_volume))
		return
	match armed:
		"lever":follow_pointer(hovered)
		"gain":turn_dial(hovered)
		"window":lift=clampf((drag_start.y-hovered.y)/110.,0.,1.)
		"wheel","turn":_rotate_pointer()
		_:pick_id(point(hovered))

func _rotate_pointer() -> void:
	var angle:=(hovered-hub).angle()
	var turn:=angle_difference(drag_angle,angle)
	drag_angle=angle
	if armed=="wheel":
		turn_crown(turn)
		return
	rotate_target+=turn
	angular_speed=clampf(turn*35.,-2.8,2.8)
	delta_angle+=turn
	if absf(delta_angle)>.134:
		sfx.play("tune",-5.5)
		delta_angle=fmod(delta_angle,.134)

func _pointer_button(event:InputEventMouseButton) -> void:
	if not event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.is_canceled():release()
			else:_end_press()
		return
	match event.button_index:
		MOUSE_BUTTON_LEFT:_begin_press()
		MOUSE_BUTTON_RIGHT:
			if not previous():act("window")
		MOUSE_BUTTON_WHEEL_UP:roll(-1)
		MOUSE_BUTTON_WHEEL_DOWN:roll(1)

func _begin_press() -> void:
	# A fresh left press always replaces the previous gesture. The armed
	# control determines which drag to track until release or cancellation.
	release()
	previous_touch=Vector2.INF
	var id:=point(hovered)
	if id!=hot and page in NAV:_choose_row(id)
	hot=id
	armed=id
	key_down(id)
	drag_start=hovered
	drag_angle=(hovered-hub).angle()
	drum_distance=0.
	delta_angle=0.
	match id:
		"gain":
			pad_focus=""
			turn_dial(hovered)
		"lever":follow_pointer(hovered)
		"wheel":engage_crown()
		"opt5","opt6","opt7","opt8":
			if hovered.x>=1440.:act(id)

func _end_press() -> void:
	var id:=armed if armed==point(hovered) else ""
	if armed=="window" and (lift>.58 or hovered.distance_to(drag_start)<9.):id="window"
	var direct:=pressed_volume>=0 or scrubbing or armed in ["gain","lever","wheel","turn"]
	release()
	if not direct and id!="":act(id,true)

func _menu_key(key:Key) -> void:
	if page in DB and archive_press(key):return
	if page=="mission" and mode!=Voyage.Mode.RUSH and key>=KEY_1 and key<KEY_1+stops():
		detent(key-KEY_1)
		return
	if key==KEY_U and page=="home":act("log");return
	if key==KEY_TAB and page=="home":choose(2 if chosen!=2 else 0);return
	if page=="settings" and key==KEY_TAB:act("controls" if rail_tab==0 else "av");return
	match key:
		KEY_UP:roll(-1)
		KEY_DOWN:roll(1)
		KEY_LEFT,KEY_RIGHT:
			var step:=1 if key==KEY_RIGHT else -1
			if page in DB:act("next" if step>0 else "prev")
			elif page=="settings" and pad_focus=="" and digit in [5,6,7,Settings.VOICE]:
				draft.levels[digit-5]=clampi(draft.levels[digit-5]+5*step,0,100)
				sfx.play("tune")
				preview_levels(digit)
			elif page=="settings" and pad_focus=="" and digit==Settings.ASSISTANT:
				act("opt"+str(digit))
			else:roll(step)
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			var rows:=menu()
			if not rows.is_empty():act(rows[chosen][2])
			elif page=="mission":act("engage")
			elif page=="settings" and digit>=0:act(pad_focus if pad_focus!="" else "opt"+str(digit))
			elif page in DB and sector>1:act("more")

func key_down(id:String) -> void:
	if id in ["","wheel","turn","gain","opt5","opt6","opt7","opt8"]:return
	if id.begins_with("pick") or id.begins_with("note"):return
	if id in ["prev","next","more","less","target+","target-"]:return
	press_time=tick
	if id in ["lever","engage","window","quit"]:sfx.play("down",-1.9,.81)
	elif id in ["root","back"]:sfx.play("down",-4.2,1.32)
	elif not id.begins_with("opt"):sfx.play("down",-1.7)
func act(id:String,from_press:=false) -> void:
	if id=="":return
	if id=="opt2" and draft.native_resolution():return
	if not from_press:key_down(id)
	press_time=tick
	if page in DB and archive_act(id):return
	if id=="apply":sfx.play("seat",-2.)
	elif id.begins_with("opt"):sfx.play("tune")
	if id=="back":previous();return
	if id=="root":reset_home();return
	if id in ["av","controls"]:
		release()
		buttons.clear()
		pad_focus=""
		rail_tab=int(id=="controls")
		digit=Settings.BIND if rail_tab==1 else Settings.MASTER
		warning=""
		trace=tick
		return
	if id in ["quit","window"]:
		if id=="quit":
			key_travel=tick
			sfx.play("shutdown")
			exit_requested.emit()
		else:
			lift_animate=tick
			sfx.play("link",-1.,.93)
		return
	if id in ["records","lesson","book","new","resume","first","second","engage"]:
		if id=="records":
			if page not in ["solo","multi"] or menu()[chosen][2]=="m4":return
			mode=int(menu()[chosen][2].right(1))
		if id=="engage":sfx.play("dock")
		route_selected.emit(id)
		return
	if NAMES.has(id):transfer(id);return
	if id in ["m0","m1","m2","m3","m4"]:
		mode=int(id.right(1))
		if multi:route_selected.emit("crew")
		elif mode==4:route_selected.emit("training")
		elif not flow.session.profile(mode).progress.is_empty():transfer("profile")
		else:route_selected.emit("new")
		return
	if id.begins_with("note"):
		var slot:=int(id.substr(4))
		if item==slot:sfx.play("tune",-2.)
		else:drum_select(slot)
	if id.begins_with("level"):detent(int(id.right(1)))
	if id=="default":
		draft=Settings.snapshot(flow.lab,get_window(),true)
		warning=""
		flow.lab.preview_mix(draft)
	if id=="apply":
		if not Settings.commit_preferences(flow.lab,get_window(),draft):
			warning=Lex.line("terminal_could_not_save_preferences",draft.english)
			sfx.play("deny")
			return
		prefs=draft
		previous()
	if id.begins_with("opt"):
		var k := int(id.substr(3))
		digit=k
		pad_focus=""
		warning=""
		match k:
			0:draft.english=not draft.english
			1:draft.fullscreen=not draft.fullscreen
			2:
				var step:=-1 if from_press and hovered.x<1580 else 1
				draft.resolution=posmod(draft.resolution+step,Pref.max_index(Pref.usable(get_window()).size)+1)
			3:draft.steady=not draft.steady
			4:draft.economy=not draft.economy
			5,6,7,Settings.VOICE:
				if armed!="":
					pressed_volume=k
					draft.levels[k-5]=clampi(roundi((hovered.x-1452)/1.89),0,100)
				elif k in [Settings.MASTER,Settings.MUSIC]:
					if k==5:draft.muted=not draft.muted
					else:draft.music_off=not draft.music_off
					flow.lab.preview_mix(draft)
					return
			Settings.CAPTIONS:draft.captions_off=not draft.captions_off
			Settings.ASSISTANT:draft.use_ash=not draft.use_ash
			_:
				release()
				capture.action=k-Settings.BIND
		if k in [5,6,7,Settings.VOICE]:preview_levels(k)

func preview_levels(k:int) -> void:
	if k==5:draft.muted=false
	if k==6:draft.music_off=false
	flow.lab.preview_mix(draft)

func turn_dial(p:Vector2) -> void:
	if p.distance_to(hub)<60. or digit<Settings.MASTER or digit>Settings.VOICE:return
	var theta:=fposmod((p-hub).angle()-PI*.74,TAU)
	if theta>PI*1.76:theta=.0
	var next:=clampi(roundi(theta*100./(1.52*PI)),0,100)
	if draft.levels[digit-5]!=next:sfx.play("tune",-1.)
	draft.levels[digit-5]=next
	preview_levels(digit)
