extends "res://src/ui/bridge/OrbitMenu.gd"
signal look_up
func turn_crown(turn:float) -> void:
	delta_angle+=turn
	while absf(delta_angle)>.262:
		var step:=1 if delta_angle>0. else -1
		roll(-step if page in DB else step)
		delta_angle-=step*.262
var drag_start:=Vector2.ZERO
var drag_angle:=0.
var delta_angle:=0.
var restore:=0

var spin_delta:=0.
var close_t:=-100.
var shift_duration:=.45
var clear_time:=.11
var speed:=0.
var access_at:=-99.
var lift_animate:=-100.
var settle_s:=-100.
var settle_pitch:=1.
var rolled_at:=-10.
var previous_touch:=Vector2.INF
func install() -> void:
	archive_link.connect(transfer)
	get_window().focus_exited.connect(_focus_lost)
	get_window().mouse_exited.connect(release)
	material=shader("paper")
	attach_projector()
	orrery.deck=self
	orrery.show_behind_parent=true
	orrery.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(orrery)

func clock(value:float,k:float) -> void:
	if not orrery.is_inside_tree():install()
	var dt:=clampf(value-tick,0.,.12)
	tick=value
	anim=0. if prefs.steady else tick
	sfx.clock=tick
	sfx.muted=flow.lab.audio.muted
	visible=k>.006
	if not visible:return
	control_z=k
	var quiet:=prefs.steady
	# Inscriptions settle independently once the scan has crossed them.
	var elapsed_wake:=tick-access_at if not quiet else 66.
	boot_wave=smoothstep(.29,.76,elapsed_wake)
	var entering:=1. if quiet or page=="home" else smoothstep(.47,1.,k)
	var elapsed:=tick-close_t
	var u:=elapsed/shift_duration
	var camera_delay:=clear_time if backwards and not quiet else 0.
	var camera_time:=(elapsed-camera_delay)/(shift_duration-camera_delay)
	if requested!="" and elapsed>=clear_time:
		var dst:=requested
		requested=""
		change(dst,backwards)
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
	# Outgoing labels are gone before a return zoom can cross them.
	phase=(1.-smoothstep(.0,clear_time,elapsed) if elapsed<clear_time else smoothstep(clear_time+.024,shift_duration*.94,elapsed))*entering
	if u>=1.:path_pair=""
	gate=(smoothstep(.0,.385,u)*(1.-smoothstep(.44,.998,u))) if not quiet else 0.
	latch=clampf((.77 if armed!="" else 0.)+1.-smoothstep(.024,.149,tick-press_time),0.,1.)
	var look:=Vector2.ZERO if not hovered.is_finite() or quiet else (hovered-Vector2(960,540))/Vector2(960,540)
	view=Vector2.ZERO if quiet else view.lerp(look.clamp(-Vector2.ONE,Vector2.ONE),1.-exp(-8.*dt))
	glide(dt)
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
	# In a page transition the same optics move between the two layouts.
	var target:=page if requested.is_empty() else requested
	var index:=chosen if requested.is_empty() else (restore if backwards else 0)
	aim_table(target,index,camera_time,dt)
	material.set_shader_parameter("offset",global_position)
	material.set_shader_parameter("phase",phase)
	material.set_shader_parameter("steady",quiet)
	material.set_shader_parameter("retiring",requested!="")
	var preview:bool=mode==Voyage.Mode.RUSH and not flow.session.trial_builds.is_empty()
	material.set_shader_parameter("hold_brief",path_pair=="map" and not preview)
	var approaching:=path_pair=="route" and not backwards and page in PLANNING
	material.set_shader_parameter("clearance",camera_travel if approaching else 1.)
	if armed!="turn":
		rotate_target+=angular_speed*dt
		angular_speed*=exp(-5.*dt)
	rotate_view=rotate_target if quiet else lerpf(rotate_view,rotate_target,1.-exp(-21.*dt))
	if page=="settings":
		var aim_level:float=.01*draft.levels[clampi(digit-5,0,3)]
		audio_pos=lerpf(audio_pos,aim_level,1. if quiet else 1.-exp(-18.*dt))
	queue_redraw()
func enter_console(t:float) -> void:
	sfx.clock=t
	sfx.play("link",-1.)
	access_at=t
	settle_s=t+.665
	enter_time=t+.36
	hot=""
	release()
	lift=.0
func transfer(dest:String,prev:=false) -> void:
	if requested!="" or locked:return
	if dest==page and (dest!="confirm" or confirmation==flow.session.prompt):return
	snapshot(dest,prev,restore)
	if page in DB:gallery[page]=item
	requested=dest
	backwards=prev
	close_t=tick
	clear_time=.045 if prefs.steady else (.092 if prev else .118)
	shift_duration=.14 if prefs.steady else (.395 if prev else .45)
	if path_pair in ["settings","route","catalog","return"] and not prefs.steady:
		shift_duration=.473 if prev else .528
	press_time=tick
	settle_pitch=1.09 if prev else float({"solo":1.13,"multi":1.055,"settings":1.05,"db":1.22}.get(dest,.99))
	if path_pair=="map":sfx.play("tune",-3.,.72)
	elif path_pair=="catalog":sfx.play("slide",-3.4,.74)
	elif dest in DB or dest=="db":sfx.play("iris",-3.5 if prev else -1.4,1.14 if prev else .94)
	elif not prev or page in DB:sfx.play("slide",-4.5 if prev else -2.8,1.22 if prev else settle_pitch)
	release()
func change(dest:String,prev:=false) -> void:
	if not prev and page!="confirm":history.append([page,chosen])
	guides_open=false
	page=dest
	confirmation=flow.session.prompt if page=="confirm" else ""
	previous_touch=hovered if page in NAV else Vector2.INF
	chosen=clampi(restore,0,maxi(0,menu().size()-1)) if prev else 0
	reset_keys()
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
	buttons.clear()
	if page=="settings":
		draft=Settings.snapshot(flow.lab,get_window())
		pad_focus=""
		rail_tab=0
		digit=5
	if page in ["home","solo","multi"]:multi=page=="multi"
	if page in DB:archive_enter()
	if page=="mission":
		if mode==Voyage.Mode.RUSH:
			load_trials()
			previous_touch=hovered
		else:category=clampi(category,0,Voyage.max_level(mode))

func previous() -> bool:
	if locked or requested!="":return true
	if guides_open:
		_set_guides(false)
		return true
	if shows_trials(page) and trial_latched():
		disarm_trial()
		sfx.play("back")
		return true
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
	disarm_trial()
	flow.session.prompt=""
	history.clear()
	restore=0
	transfer("home",true)
func point(pos:Vector2) -> String:
	if armed!="" and armed==press_id and press_bounds.has_point(pos):return armed
	for pair:Array in buttons:
		var b:Rect2=pair[0]
		if pair.size()>2:
			if Geometry2D.is_point_in_polygon(pos,pair[2]):return str(pair[1])
		elif b.has_point(pos):return str(pair[1])
	if guides_open:return "dismiss"
	if page in NAV:
		if page=="home" and not prefs.steady and pos.distance_to(hub)<radius-12.:return "globe"
	elif page in DB or page=="settings":
		if absf(pos.distance_to(hub)-radius)<56.:return "wheel"
	if page in DB and pos.distance_to(hub)<radius*.82:return "turn"
	return ""
func choose(idx:int,turn:=true) -> void:
	var rows:=menu()
	if rows.is_empty():return
	idx=posmod(idx,rows.size())
	if idx==chosen:return
	chosen=idx
	if turn:
		if page in NAV:
			rolled_at=tick
			previous_touch=hovered
			hot=""
	trace=tick
	sfx.play("step",-1. if armed=="wheel" else 0.,1.+.018*idx)
func pick_id(id:String) -> void:
	# A new contact can arrive beneath the pointer that opened the chart.
	# Ignore its initial hover until the camera lands. A press always wins.
	if previous_touch.is_finite():
		if rolled_at>=enter_time and tick-rolled_at<TRACK_TIME and hovered.distance_to(previous_touch)<11.:return
		if id!="" and tick-enter_time<.47 and id==point(previous_touch):return
		previous_touch=Vector2.INF
	if hot==id:return
	if guides_open and id in GUIDES:guide_index=GUIDES.find(id)
	hot=id
	if page=="mission" and id.begins_with("fit"):
		select_trial(int(id.substr(3)))
		return
	if page=="mission" and id.begins_with("level"):
		detent(int(id.right(1)))
		return
	if not _choose_row(id) and id not in ["","wheel","turn","globe","dismiss"]:sfx.play("step",-4.)

func _choose_row(id:String) -> bool:
	var rows:=menu()
	for i in rows.size():
		if rows[i][2]==id:
			choose(i,false)
			return true
	return false

func _set_guides(open:bool) -> void:
	release()
	buttons.clear()
	guides_open=open
	hot=""
	guide_index=0
	guide_at=tick
	previous_touch=Vector2.INF
	sfx.play("seat" if open else "back",-3.)
	queue_redraw()

func roll(step:int) -> void:
	if guides_open:
		guide_index=posmod(guide_index+step,GUIDES.size())
		sfx.play("step")
		return
	var rows:=menu()
	if not rows.is_empty():choose(chosen+step)
	elif page in DB:archive_step(step)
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
	elif page=="mission":
		if armed!="":release()
		if mode==Voyage.Mode.RUSH:select_trial(flow.session.selection+step)
		else:detent(posmod(category+step,stops()))
		rolled_at=tick
		previous_touch=hovered
func _draw() -> void:
	buttons.clear()
	displayed.clear()
	if page in NAV or page=="mission":
		flight_deck()
	else:
		surround()
		header()
		print_scale()
	match page:
		"plugins","factions","enemies":dossier()
		"settings":equipment()
	# Only toggle changed instruments. Hiding a canvas discards its drawing.
	fleet.visible = fleet in displayed
	projection.visible = projection in displayed
	map_light.visible = map_light in displayed
	for ship in ships: ship.visible = ship in displayed
	# Projections travel separately from the inscriptions on the glass.
	if map_light.visible:map_light.material.set_shader_parameter("phase",phase)
	for node in displayed:
		if node==map_light:continue
		node.self_modulate.a=orrery.open if page in PLANNING or path_pair=="catalog" else phase

func _focus_lost() -> void:
	release()
	disarm_trial()
	if capture.action>=0:
		capture.action=-1
		warning=""

func release() -> void:
	pressed_volume=-1
	armed=""

func accepts_navigation() -> bool:
	return not locked and visible and requested=="" and lift_animate<=0. and phase>=.71 and control_z>=.97

func handle(event:InputEvent) -> void:
	if not accepts_navigation():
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
	# A map drag never activates the control underneath the release.
	if armed=="globe" and not event is InputEventMouseMotion:
		if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			hovered=(event.position-position)/scale
			release()
		return
	if event is InputEventMouse:
		hovered=(event.position-position)/scale
		if event is InputEventMouseMotion:_move_pointer(event)
		elif event is InputEventMouseButton:_pointer_button(event)
	elif event is InputEventKey and event.pressed:
		_menu_key(event.keycode)

func _move_pointer(event:InputEventMouseMotion) -> void:
	if page=="mission" and armed.begins_with("level") and drag_start.distance_to(hovered)>9.:
		armed="lever"
	if pressed_volume>=0 and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		act("opt"+str(pressed_volume))
		return
	match armed:
		"globe":
			longitude=drag_longitude-(hovered.x-drag_start.x)/maxf(1.,radius)
			roll_tilt=clampf(drag_tilt+(hovered.y-drag_start.y)*.00071,-.14,.14)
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
			if event.is_canceled():
				release()
				disarm_trial()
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
	if page in NAV:_choose_row(id)
	hot=id
	armed=id
	if id.begins_with("level"):detent(int(id.right(1)))
	elif id.begins_with("fit"):select_trial(int(id.substr(3)))
	elif id=="" and trial_latched():
		disarm_trial()
	key_down(id)
	drag_start=hovered
	drag_angle=(hovered-hub).angle()
	delta_angle=0.
	match id:
		"gain":
			pad_focus=""
			turn_dial(hovered)
		"lever":follow_pointer(hovered)
		"opt5","opt6","opt7","opt8":
			if hovered.x>=1440.:act(id)

func _end_press() -> void:
	var id:=armed if armed==point(hovered) else ""
	if armed=="window" and (lift>.58 or hovered.distance_to(drag_start)<9.):id="window"
	var direct:=pressed_volume>=0 or armed in ["gain","lever","wheel","turn"]
	release()
	if not direct and id!="":act(id,true)
	elif id=="" and trial_latched():
		disarm_trial()

func _menu_key(key:Key) -> void:
	if key==KEY_F1 and page in ["home","solo","multi","db"]:
		act("procedures")
		return
	if guides_open:
		match key:
			KEY_UP,KEY_LEFT:roll(-1)
			KEY_DOWN,KEY_RIGHT:roll(1)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:act(GUIDES[guide_index])
		return
	if page in DB and archive_press(key):return
	if shows_trials(page):
		if key in [KEY_UP,KEY_DOWN,KEY_PAGEUP,KEY_PAGEDOWN]:
			release()
			if key in [KEY_PAGEUP,KEY_PAGEDOWN]:select_trial(0 if key==KEY_PAGEUP else trial_count()-1)
			else:select_trial(trial.neighbor(flow.session.selection,1 if key==KEY_DOWN else -1),true)
			rolled_at=tick
			previous_touch=hovered
			return
	if page=="mission" and mode!=Voyage.Mode.RUSH and key>=KEY_1 and key<KEY_1+stops():
		detent(key-KEY_1)
		return
	if key==KEY_TAB and page=="home":
		var shortcut:=2 if OS.has_feature("web") else 3
		choose(shortcut if chosen!=shortcut else 0)
		return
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
			elif page=="mission":
				if mode==Voyage.Mode.RUSH:
					if trial_count()>0:act("fit"+str(flow.session.selection))
					else:sfx.play("deny",-3.)
				else:act("level"+str(category))
			elif page=="settings" and digit>=0:act(pad_focus if pad_focus!="" else "opt"+str(digit))
			elif page in DB and sector>1:act("more")

func key_down(id:String) -> void:
	press_id=id
	press_bounds=Rect2()
	if id=="globe":
		drag_longitude=longitude
		drag_tilt=roll_tilt
		return
	press_point=hub
	for entry:Array in buttons:
		if entry[1]==id:
			# Diamond corners belong to neighbouring records, even on release.
			if not id.begins_with("fit"):press_bounds=entry[0]
			press_point=hovered if armed==id and hovered.is_finite() else entry[0].get_center()
			break
	if id in ["","dismiss","wheel","turn","gain","opt5","opt6","opt7","opt8"]:return
	if id.begins_with("pick"):return
	if id in ["prev","next","more","less","target+","target-"]:return
	press_time=tick
	if id in ["lever","window","quit"] or id.begins_with("level"):sfx.play("down",-1.9,.81)
	elif id in ["root","back"]:sfx.play("down",-4.2,1.32)
	elif not id.begins_with("opt"):sfx.play("down",-1.7)
# A launch is a second act on the same source, never a timer or a hover.
func _select_fit(index:int) -> bool:
	if index<0 or index>=trial_count():return false
	select_trial(index)
	var id:String=flow.session.trial_builds[index].source
	if flow.session.trial_lock==id:return true
	flow.session.trial_lock=id
	lock_at=tick
	sfx.play("lock",-1.5,1.13)
	return false

func act(id:String,from_press:=false) -> void:
	if id=="":return
	if id=="procedures":
		_set_guides(not guides_open)
		return
	if guides_open:
		_set_guides(false)
		if id not in GUIDES:return
	if id=="opt2" and draft.native_resolution():return
	if page in NAV:_choose_row(id)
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
		if page!="home" or lift_animate>0.:return
		if id=="quit":
			sfx.play("shutdown")
			exit_requested.emit()
		else:
			lift_animate=tick
			sfx.play("link",-1.,.93)
		return
	if page=="mission" and (id.begins_with("level") or id.begins_with("fit")):
		if mode==Voyage.Mode.RUSH:
			if not id.begins_with("fit") or not id.substr(3).is_valid_int() or trial_count()==0:return
			if not _select_fit(int(id.substr(3))):return
		else:
			if not id.begins_with("level"):return
			detent(int(id.right(1)))
		sfx.play("dock")
		var path:=orrery.discharge_path()
		route_selected.emit("engage")
		if mode!=Voyage.Mode.RUSH and not prefs.steady and flow.gate.previous:
			flow.gate.chart_release(path,flow.bridge.position)
		return
	if id in ["records","lesson","book","new","resume","first","second"]:
		if id=="records":
			if page not in ["solo","multi"] or menu()[chosen][2]=="m4":return
			mode=int(menu()[chosen][2].right(1))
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
