extends Control
# Scene continuity only. WaveCue owns the centred announcements. The shop
# warning is driven by the room's remaining time even while reconnecting.
const Rules := preload("res://src/coop/Routes.gd")
const Voyage := preload("res://src/campaign/Voyage.gd")
const Chart := preload("StarChart.gd")
const CYAN := Color("6cd8f0")
const GOLD := Color("dda66a")
enum { IDLE, PORT, BLEND, LAUNCH, RELEASE, RETRIEVE }
var art := preload("TransitArt.gd").new()
var mode := IDLE
var steady := false
var seconds := 0.0
var previous: Texture2D
var blend_time := 0.0
var hull: Node2D
var fading: Array[CanvasItem] = []
var origin_size := 1.0

const Fighter := preload("res://src/render/Starfighter.gd")
var vessel := Fighter.new()
var shutters := TextureRect.new()
var aperture := ShaderMaterial.new()
var start := Vector2.ZERO
var time := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	art.c = self
	aperture.shader = preload("bridge/release.gdshader")
	shutters.material = aperture
	shutters.show_behind_parent = true
	shutters.mouse_filter = MOUSE_FILTER_IGNORE
	shutters.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(shutters)
	shutters.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vessel.showroom = true
	add_child(vessel)
	finish()

func finish() -> void:
	mode = IDLE
	previous = null
	shutters.texture = null
	shutters.hide()
	for node in fading:
		if is_instance_valid(node): node.modulate.a = 1.0
	fading.clear()
	hull = null
	vessel.modulate.a = 1.0
	hide()
	vessel.hide()
	vessel.set_process(false)
	modulate.a = 1.0
	set_process(false)

var supply := false

# Lift the actual dock surface out of the line of sight. The window, orbit
# and fighter are already moving underneath; no extra viewport is recorded.
func undock() -> void:
	dissolve(1.12)
	if previous: mode = RELEASE

func recover(route: int,reduced: bool) -> void:
	supply = route==Voyage.Mode.SURVIVAL
	dissolve(0.13 if reduced else (0.54 if supply else 0.42))
	if previous and not reduced: mode = RETRIEVE

func port(ms: int, reduced: bool) -> void:
	if ms>Rules.PORT_WARN_MS or ms<0:
		if mode==PORT: finish()
		return
	if mode!=PORT:
		finish()
		mode = PORT
		show()
	steady = reduced
	seconds = ms/1000.0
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

func release(lab: Variant=null, berth: Node2D=null) -> void:
	dissolve(0.345 if berth else 0.22)
	if not previous or not lab or lab.steady: return
	mode = LAUNCH
	if not berth: return
	# Track the actual combat hull so steering during the reveal never
	# leaves a second ship behind, even at a different aspect ratio.
	hull = lab.hull
	start = berth.position
	shutters.texture = previous
	aperture.set_shader_parameter("origin",start)
	aperture.set_shader_parameter("extent",size)
	aperture.set_shader_parameter("travel",0.)
	shutters.show()
	origin_size = berth.scale.x
	vessel.position = start
	vessel.scale = berth.scale
	vessel.rotation = 0
	vessel.set_preview(0.0,berth.sweep)
	vessel.modulate.a = 0
	vessel.show()
	fading.assign([hull,lab.rings,lab.wake])
	for node in fading: node.modulate.a = 0

func begin() -> void:
	time = 0.0
	show()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	time += delta
	if time>=blend_time and previous:
		previous = null
		shutters.texture = null
		shutters.hide()
	if time>=(0.64 if mode==LAUNCH else blend_time):
		finish()
		return
	if hull:
		var dest := hull.get_global_transform_with_canvas()
		if previous: aperture.set_shader_parameter("travel",time/blend_time)
		# Lift off the rails, clear the left edge of the sight, then lock to
		# the real camera transform before restoring the ship and gauge.
		var u := smoothstep(0.105,0.545,time)
		var handover := smoothstep(0.49,0.605,time)
		vessel.position = start.bezier_interpolate(start+Vector2(-27,-98),dest.origin+Vector2(-100,-152),dest.origin,u)
		vessel.rotation = lerp_angle(0.0,dest.get_rotation(),smoothstep(0.09,0.54,time))
		vessel.scale = Vector2.ONE*lerpf(origin_size,dest.x.length(),smoothstep(0.155,0.54,time))
		vessel.set_preview(0.0,vessel.sweep)
		vessel.modulate.a = smoothstep(0,0.061,time)*(1.0-handover)
		for node in fading: node.modulate.a = handover
	queue_redraw()

func _draw() -> void:
	match mode:
		RELEASE:
			if previous: _lift_panel()
		RETRIEVE:
			if previous: _retrieve()
		PORT:
			art.warning(size,seconds,steady)
			if seconds<=Rules.PORT_LOCK_MS/1000.0:
				art.market(size,1.0-seconds*1000.0/Rules.PORT_LOCK_MS,steady)
		BLEND,LAUNCH:
			if previous and not hull:
				draw_texture_rect(previous,Rect2(Vector2.ZERO,size),false,Color(Color.WHITE,1.0-smoothstep(0,blend_time,time)))
			if mode==LAUNCH:
				if hull: art.undock(start,vessel.transform,time)
				else: art.launch(size,time)

func _lift_panel() -> void:
	var k := smoothstep(0.045,blend_time,time)
	var cut := size.y*k
	var width := size.x
	var shade := 1.0-smoothstep(0.23,0.96,k)
	draw_texture_rect(previous,Rect2(0,cut,width,size.y*(1.0-0.44*k)),false,Color(0.62+shade*0.38,0.79+shade*0.21,1.0,shade))
	var color := Color(CYAN,sin(PI*k))
	var mid := Vector2(width*0.5,cut)
	for side: int in [-1,1]:
		var edge := mid+Vector2(side*width*0.5,-55)
		draw_line(mid,edge,color,2.0,true)
		Chart.glow(self,mid.lerp(edge,1.0-k),Vector2(275,34),Color(CYAN,0.48*color.a))
	draw_line(Vector2(0,cut),Vector2(width,cut),Color(CYAN,0.26*color.a),1.5)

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
