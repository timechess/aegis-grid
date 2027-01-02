extends Control
# Scene continuity only. WaveCue owns the centred announcements. The shop
# warning is driven by the room's remaining time even while reconnecting.
const Rules := preload("res://src/coop/Routes.gd")
const Voyage := preload("res://src/campaign/Voyage.gd")
const Chart := preload("StarChart.gd")
const CYAN := Color("6cd8f0")
const GOLD := Color("dda66a")
signal launched

enum { IDLE, PORT, BLEND, LAUNCH, RELEASE, RETRIEVE }
var art := preload("TransitArt.gd").new()
var mode := IDLE
var steady := false
var port_clock := preload("port/CrewClock.gd").new()
var port_crew: Control
var port_ms := 0
var projected := 1.
var previous: Texture2D
var afterimage := PackedVector2Array()
var blend_time := 0.0
var instruments: Control
var hull: Node2D
var fading: Array[CanvasItem] = []
var flight := preload("port/Departure.gd").new()
var vessel := Node2D.new()
var sound: Node
var dispersion := preload("bridge/Dispersion.gd").new()
var surface := Sprite2D.new()
var coating := ShaderMaterial.new()
var start := Vector2.ZERO
var time := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	art.c = self
	add_child(flight)
	flight.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dispersion)
	add_child(vessel)
	coating.shader = preload("port/projection.gdshader")
	surface.material = coating
	surface.texture_filter = TEXTURE_FILTER_LINEAR
	vessel.add_child(surface)
	surface.scale = Vector2.ONE/preload("port/Projection.gd").DENSITY
	finish()

func finish() -> void:
	mode = IDLE
	port_crew = null
	dispersion.close()
	afterimage.clear()
	previous = null
	if flight.visible: flight.release()
	if is_instance_valid(sound): sound.stop_passage()
	sound = null
	for node in fading:
		if is_instance_valid(node): node.modulate.a = 1.0
	fading.clear()
	if is_instance_valid(instruments): instruments.modulate.a = 1.
	instruments = null
	hull = null
	hide()
	vessel.hide()
	surface.hide()
	surface.texture = null
	modulate.a = 1.0
	set_process(false)

var supply := false

# The virtual controls stay registered with the glass as they disperse.
func undock() -> void:
	dissolve(1.12)
	if not previous: return
	mode = RELEASE
	dispersion.expose(previous)

func recover(route: int,reduced: bool) -> void:
	supply = route==Voyage.Mode.SURVIVAL
	dissolve(0.13 if reduced else (0.54 if supply else 0.42))
	if previous and not reduced: mode = RETRIEVE

func port(ms: int, reduced: bool,crew: Control = null) -> void:
	if ms>Rules.PORT_WARN_MS or ms<0:
		if mode==PORT: finish()
		return
	if mode!=PORT:
		finish()
		mode = PORT
		show()
	steady = reduced
	port_ms = ms
	port_crew = crew
	queue_redraw()

# Only the game's last rendered frame is retained during a dissolve.
# The new scene is already interactive. No viewport is copied per frame.
func dissolve(duration := 0.27) -> void:
	finish()
	if DisplayServer.get_name()=="headless" or Engine.get_frames_drawn()<2: return
	var shot := get_viewport().get_texture().get_image()
	if not shot or shot.is_empty(): return
	previous = ImageTexture.create_from_image(shot)
	blend_time = duration
	mode = BLEND
	begin()

# Keep the combat clock stopped while the camera catches the departing
# ship. The exact hull and input state are already staged behind the glass.
func departing() -> bool:
	return mode==LAUNCH and is_instance_valid(hull)

func release(lab: Variant=null, berth: Node2D=null) -> void:
	dissolve(.13 if lab and lab.steady else (.79 if berth else .22))
	if not previous or not lab or lab.steady: return
	mode = LAUNCH
	if not berth: return
	hull = lab.hull
	start = berth.position
	projected = berth.modulate.a if berth.visible else 0.
	sound = lab.flow.bridge.panel.sfx
	flight.embark(berth,lab.flow.dock.sky,lab.sky)
	dispersion.expose(previous)
	surface.texture = berth.plane.texture
	coating.set_shader_parameter("gaze",berth.light.get_shader_parameter("gaze"))
	vessel.show()
	surface.show()
	instruments = lab.instruments
	fading.assign([hull,lab.rings,lab.wake])
	_fly(0.)

func _fly(p: float) -> void:
	var dest := hull.get_global_transform_with_canvas()
	vessel.transform = flight.trace_flight(p,dest)
	coating.set_shader_parameter("clock",flight.optical_clock+flight.age)
	coating.set_shader_parameter("orientation",flight.rotation_flight)
	coating.set_shader_parameter("optics",flight.size_factor)
	coating.set_shader_parameter("coating",flight.coat)
	var handover := smoothstep(.884,.961,p)
	surface.modulate.a = lerpf(projected,1.,smoothstep(.0,.116,p))*(1.-handover)
	for node in fading: node.modulate.a = handover
	instruments.modulate.a = smoothstep(.916,.996,p)

func follow_room(left_ms: int) -> void:
	if left_ms<=0:
		handoff()
		return
	var position_s := flight.RETURN-left_ms*.001
	if position_s>time: _process(position_s-time)

func handoff() -> void:
	if not departing(): return
	finish()
	launched.emit()

func handle(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		handoff()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		handoff()

func begin() -> void:
	time = 0.0
	show()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	var before := time
	time += delta
	if previous and time>=blend_time:
		previous = null
		dispersion.close()
	elif dispersion.visible:
		dispersion.advance(time/blend_time)
	if departing():
		if time>=flight.RETURN:
			handoff()
			return
		sound.clock = flight.optical_clock+time
		if before<.28 and time>=.28: sound.play("thrust",-4.,1.04)
		if before<1.46 and time>=1.46: sound.play("pass",-2.,.91)
		if before<3.61 and time>=3.61: sound.play("seat",-6.,.99)
		_fly(time/flight.RETURN)
		return
	if time>=(.64 if mode==LAUNCH else blend_time):
		finish()
		return
	queue_redraw()

func _draw() -> void:
	match mode:
		RETRIEVE:
			if previous: _retrieve()
		PORT:
			if is_instance_valid(port_crew) and port_crew.in_session():
				draw_set_transform(((size-port_clock.Layout.FRAME)*.5).round())
				port_clock.display(self,port_crew,port_ms)
		BLEND,LAUNCH:
			if previous and not hull:
				draw_texture_rect(previous,Rect2(Vector2.ZERO,size),false,Color(Color.WHITE,1.0-smoothstep(0,blend_time,time)))
			if not afterimage.is_empty(): _last_bearing()
			if mode==LAUNCH and not hull: art.launch(size,time)

# Echo the confirmed route on the outgoing frame only. The session and
# the incoming controls never wait for the optical animation.
func chart_release(path: PackedVector2Array, origin: Vector2) -> void:
	if mode!=BLEND or not previous: return
	afterimage = Transform2D(0.0,origin)*path

func _last_bearing() -> void:
	var u := smoothstep(0.0,blend_time,time)
	var last := clampi(roundi(u*(afterimage.size()-1)),1,afterimage.size()-1)
	var light := Color(CYAN,1.0-u)
	draw_polyline(afterimage.slice(maxi(0,last-16),last+1),light,2.2,true)
	Chart.glow(self,afterimage[last],Vector2(83,28),light)
	draw_circle(afterimage[last],4.5,Color(Color.WHITE,light.a))

func _retrieve() -> void:
	# Supply retracts to the cargo strip; an ace encounter opens from the nose.
	var u := smoothstep(0,blend_time,time)
	var span := size.x*0.5
	var lift := u*size.y*0.17 if supply else 0.0
	for side: int in [-1,1]:
		var x := 0.0 if side<0 else span
		var region := Rect2(x,0,span,size.y)
		var delta := Vector2(side*span*u*(0.23 if supply else 1.0),lift)
		var scale_to_image := previous.get_size()/size
		var source := Rect2(region.position*scale_to_image,region.size*scale_to_image)
		draw_texture_rect_region(previous,Rect2(region.position+delta,region.size),source,Color(Color.WHITE,1.-u))
		var p := Vector2(span,0)+delta
		var color := Color(CYAN if supply else GOLD,0.65*sin(PI*u))
		draw_line(p,p+Vector2(0,size.y),color,1.7)
		for i in 16:
			var a := p+Vector2(0,i*size.y/16.)
			draw_line(a,a+Vector2(side*(31 if i%4==0 else 11),0),color,1.4)
