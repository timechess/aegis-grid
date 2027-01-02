extends Control
# Scene continuity only. WaveCue owns the centred announcements. The shop
# warning is driven by the room's remaining time even while reconnecting.
const Rules := preload("res://src/coop/Routes.gd")
const Voyage := preload("res://src/campaign/Voyage.gd")
const Chart := preload("StarChart.gd")
const CYAN := Color("6cd8f0")
signal launched(from_port: bool)

enum { IDLE, PORT, BLEND, LAUNCH, RELEASE, RETRIEVE }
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

# The bridge and the first arrival have their own flight clocks.
func undock() -> void:
	dissolve(1.12)
	if not previous: return
	mode = RELEASE
	dispersion.expose(previous)

func recover(route: int,reduced: bool) -> void:
	# A debrief on the same field only needs the short, intact fade.
	var duration := .26
	if route==Voyage.Mode.SURVIVAL: duration = .64
	elif route==Voyage.Mode.RUSH: duration = .56
	dissolve(.13 if reduced else duration)
	if not previous: return
	mode = RETRIEVE
	if not reduced and route in [Voyage.Mode.SURVIVAL,Voyage.Mode.RUSH]:
		dispersion.expose(previous,true)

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
# Ordinary page blends remain interactive. Passages own the controls.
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
	return mode==LAUNCH

func release(lab: Variant, berth: Node2D=null) -> void:
	# The crew's final dial has no departure interval on the room clock.
	var live: bool = not berth and lab.current_plan and lab.current_plan.cooperative
	var duration := 1.12 if lab.training or lab.lesson else .79
	dissolve(.13 if lab.steady else (.22 if live else duration))
	if not previous or lab.steady or live: return
	mode = LAUNCH
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	dispersion.expose(previous)
	if not berth: return
	hull = lab.hull
	start = berth.position
	projected = berth.modulate.a if berth.visible else 0.
	sound = lab.flow.bridge.panel.sfx
	flight.embark(berth,lab.flow.dock.sky,lab.sky)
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
	var from_port := is_instance_valid(hull)
	finish()
	launched.emit(from_port)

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
		if not hull:
			if time>=blend_time: handoff()
			return
		if time>=flight.RETURN:
			handoff()
			return
		sound.clock = flight.optical_clock+time
		if before<.28 and time>=.28: sound.play("thrust",-4.,1.04)
		if before<1.46 and time>=1.46: sound.play("pass",-2.,.91)
		if before<3.61 and time>=3.61: sound.play("seat",-6.,.99)
		_fly(time/flight.RETURN)
		return
	if time>=blend_time:
		finish()
		return
	queue_redraw()

func _draw() -> void:
	match mode:
		PORT:
			if is_instance_valid(port_crew) and port_crew.in_session():
				draw_set_transform(((size-port_clock.Layout.FRAME)*.5).round())
				port_clock.display(self,port_crew,port_ms)
		BLEND,RETRIEVE:
			if previous and not dispersion.visible:
				draw_texture_rect(previous,Rect2(Vector2.ZERO,size),false,Color(Color.WHITE,1.0-smoothstep(0,blend_time,time)))
			if not afterimage.is_empty(): _last_bearing()

# Echo a confirmed route only during an interactive page blend.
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
