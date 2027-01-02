extends ColorRect
# The briefing inherits the current sky and the actual lens pose at launch.
# The horizon moves independently of the interactive foreground.
const Fields := preload("bridge/StarFields.gd")
const VISOR := preload("bridge/visor.gdshader")
const SCREEN := Vector2(1920,1080)
const POSES := [Vector3(2100,520,830),Vector3(1000,2354,1311),Vector3(2075,1692,1066)]
const LIGHTS := [-2.691,-1.55,-2.26]
const TINTS := [Color("8fcfff"),Color("83c9ec"),Color("73cfff")]
var stage := ColorRect.new()
var lens := ColorRect.new()
var glass := ShaderMaterial.new()
var frame := POSES[0] as Vector3
var angle := float(LIGHTS[0])
var tone: Color = TINTS[0]
var source: Vector3
var azimuth := 0.
var start_angle := 0.
var start_tone := Color.WHITE
var clock := 0.
var gaze := Vector2.ZERO
var field := -1
var page := 0
var duration := 0.
var age := 0.
var shadow_from := 0.
var eclipse := 0.
var focus_from := .21
var depth := .21
var travel_strength := 0.
var sweep := 0.
var carry := 0.
var selection := Vector2.ZERO
var center := Vector2.ZERO
var selected_track := Vector2.ZERO
var terminator := float(LIGHTS[2])
var mode_weight := 0.
var weight_from := 0.

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	color = Color("040b15")
	show_behind_parent = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.material = ShaderMaterial.new()
	glass.shader = VISOR
	lens.material = glass
	for surface: ColorRect in [stage,lens]:
		surface.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(surface)
		surface.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_align)
	_align()
	glass.set_shader_parameter("link",1.)
	glass.set_shader_parameter("cover_amount",1.)
	glass.set_shader_parameter("scan_y",1126.)
	glass.set_shader_parameter("rim",Vector4(-81.,504.,609.,609.))

func _align() -> void:
	# Expand the glass beyond the safe area without stretching its planet.
	glass.set_shader_parameter("field_size",size)
	if stage.material.shader:
		stage.material.set_shader_parameter("field_size",size)
		stage.material.set_shader_parameter("scan_y",size.y+46.)

func inherit_view(bridge: Control,reduced: bool) -> void:
	var index := maxi(0,bridge.sky_index) if bridge else 0
	if index!=field:
		field = index
		if bridge and bridge.sky_index>=0 and bridge.stage.material.shader:
			stage.material = bridge.stage.material.duplicate()
		else:
			Fields.apply(stage.material,field)
		stage.material.set_shader_parameter("polarize",1.)
		_align()
		stage.material.set_shader_parameter("focus",1.)
		stage.material.set_shader_parameter("bank",.036)
	glass.set_shader_parameter("economy",reduced)
	clock = bridge.sky_time if bridge else 5.
	gaze = Vector2.ZERO
	frame = POSES[0]
	angle = LIGHTS[0]
	tone = TINTS[0]
	azimuth = 0.
	mode_weight = 0.
	depth = .21
	eclipse = .87
	sweep = 0.
	if bridge and bridge.visible and bridge.panel.radius>1.:
		var pane: Control = bridge.panel
		eclipse = 0.
		frame = pane.world_frame()
		angle = pane.solar_angle
		tone = pane.spectrum
		gaze = pane.view
		azimuth = pane.longitude

func travel(to: int,snap: bool,first := false) -> void:
	source = frame
	weight_from = mode_weight
	start_angle = angle
	start_tone = tone
	page = to
	focus_from = depth
	shadow_from = eclipse
	carry = sweep
	travel_strength = minf(1.,source.distance_to(POSES[to])/950.)
	age = 0.
	duration = 0. if snap else (.67 if first else .51)
	advance(0.,gaze)

# Sweep the limb around the reader. Linear interpolation between the
# lower horizon and the upper right would drag a sun through the text.
func _orbit(k: float) -> Vector3:
	var to: Vector3 = POSES[page]
	if k>=1.: return to
	var pivot := SCREEN*.5
	var a := Vector2(source.x,source.y)-pivot
	var b := Vector2(to.x,to.y)-pivot
	var direction := Vector2.from_angle(lerp_angle(a.angle(),b.angle(),k))
	var distance := lerpf(a.length(),b.length(),k)
	var clearance := lerpf(105.,336.,absf(direction.x))
	var point := pivot+direction*(distance+clearance*travel_strength*sin(k*PI))
	return Vector3(point.x,point.y,lerpf(source.z,to.z,k))

# The list on the night side appears only after the illuminated limb
# has cleared each line, including on an interrupted return trip.
func night_side() -> Vector4:
	if age>=duration or travel_strength<.01: return Vector4.ZERO
	var settle := smoothstep(.5,.78,age/duration)
	return Vector4(center.x,center.y,frame.z,settle)

func advance(dt: float,target: Vector2) -> void:
	var t := minf(dt,.08)
	clock += t
	age += t
	gaze = gaze.lerp(target,1.-exp(-t*8.))
	var k := smoothstep(0.,duration,age) if duration>0. else 1.
	sweep = minf(1.,carry*(1.-k)+travel_strength*sin(k*PI))
	mode_weight = lerpf(weight_from,float(page==2),k)
	eclipse = lerpf(shadow_from,.87 if page==0 else (.37 if page==2 else 0.),k)
	depth = lerpf(focus_from,.55 if page==1 else .21,k)
	frame = _orbit(k)
	angle = lerp_angle(start_angle,terminator if page==2 else LIGHTS[page],k)
	tone = start_tone.lerp(TINTS[page],k)
	center = Vector2(frame.x,frame.y)+gaze*Vector2(8.,5.)+selection*mode_weight
	stage.material.set_shader_parameter("centre",Vector2(1474,1689)+gaze*13.+Vector2(0.,frame.y*.027))
	stage.material.set_shader_parameter("zoom",1.081+.018*sweep)
	stage.material.set_shader_parameter("time_s",clock)
	glass.set_shader_parameter("time",clock)
	glass.set_shader_parameter("spectrum",tone)
	glass.set_shader_parameter("solar_angle",angle)
	glass.set_shader_parameter("gaze",gaze)
	glass.set_shader_parameter("world",Vector3(center.x,center.y,frame.z))
	glass.set_shader_parameter("azimuth",azimuth+.15*angle+.04*gaze.x)
	glass.set_shader_parameter("eclipse",eclipse)
	glass.set_shader_parameter("intensity",.8-.44*sweep-.096*mode_weight)
	glass.set_shader_parameter("detail",depth)
	glass.set_shader_parameter("contact",.4*gaze.y)
	glass.set_shader_parameter("optical_depth",mode_weight)
	glass.set_shader_parameter("focus_track",selected_track)
