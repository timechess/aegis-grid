extends "res://src/ui/BriefingField.gd"

# The same projected planet as the strategy table, seen as the vessel
# overtakes the horizon. The shop is read on its dark hemisphere.
const MERIDIAN := Vector3(2540.,480.,1100.)
const SUN := -2.81
var horizon := Vector3.ZERO
var heading := SUN
var tint := Color("72c8ff")

const Ascent := preload("bridge/Ascent.gd")
var far := ColorRect.new()
var departure: ShaderMaterial
var flight_extent := Vector2.ZERO
var flight_age := 0.
var flight_roll := 0.

func _ready() -> void:
	super._ready()
	far.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(far)
	move_child(far,lens.get_index())
	far.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	far.hide()

func take_field(material_: ShaderMaterial) -> void:
	# The port recedes from the same live star field as the final strike.
	# Only shader parameters survive the fight, never the encounter nodes.
	if DisplayServer.get_name()=="headless" or material_.get_shader_parameter("extent")==null: return
	departure = material_.duplicate()
	far.material = departure
	flight_extent = departure.get_shader_parameter("extent")
	flight_age = departure.get_shader_parameter("travel_time")
	flight_roll = departure.get_shader_parameter("roll")
	departure.set_shader_parameter("local_count",0)
	departure.set_shader_parameter("impact",0.)
	departure.set_shader_parameter("status",Vector3.ZERO)
	departure.set_shader_parameter("reactor",0.)

func clear_flight() -> void:
	far.hide()
	far.material = null
	departure = null
	stage.show()
	lens.show()
	stage.material.set_shader_parameter("polarize",1.)
	glass.set_shader_parameter("link",1.)
	glass.set_shader_parameter("cover_amount",1.)

func passage(dt: float,shot: Control) -> void:
	var t: float = shot.approach
	var reveal := smoothstep(.698,.911,t) if shot.first else smoothstep(.568,.895,t)
	project(dt,Vector2.ZERO,reveal,1.,0.,0.)
	lens.visible = reveal>0.
	glass.set_shader_parameter("link",reveal)
	glass.set_shader_parameter("cover_amount",reveal)
	if shot.first:
		var time_: float = shot.age
		var push := 1.-smoothstep(.03,.89,time_)
		var origin := Vector2(1530.,1570.)+Vector2(25.,8.)*push
		var camera := Ascent.window(time_,origin,1.+.043*push)
		var window := Vector2(camera.x,camera.y)
		# The entire sunlit limb has passed below the camera by the time
		# the coating reaches the bow. Retain the new stellar registration.
		stage.material.set_shader_parameter("transit",shot.COURSE*(shot.distance*.533))
		var aperture := Vector2(1474.,1689.+frame.y*.027)
		stage.material.set_shader_parameter("centre",window.lerp(aperture,reveal))
		stage.material.set_shader_parameter("zoom",lerpf(camera.z,1.081,reveal))
		stage.material.set_shader_parameter("bank",.036*(push+reveal))
		stage.material.set_shader_parameter("polarize",smoothstep(.674,.764,t))
	else:
		var home := Vector2(1474.,1689.+frame.y*.027)
		stage.material.set_shader_parameter("centre",home+shot.COURSE*((shot.PATH_LENGTH-shot.distance)*.232))
		stage.material.set_shader_parameter("zoom",1.081)
		if not departure: return
		var out := smoothstep(.397,.704,t)
		stage.visible = out>0.
		far.visible = out<1.
		if not far.visible: return
		far.modulate.a = 1.-out
		# Follow the actual world position through the turn. Even at the very
		# top of the screen the stars recede faster than the ship reframes.
		var scale_ := flight_extent/size
		var zoom := 1.-.31*smoothstep(.0,.671,t)
		var roll := flight_roll*(1.-smoothstep(.0,.22,t))
		var start: Vector2 = (shot.origin-shot.FRAME*.5)*scale_
		var ahead: Vector2 = (shot.location-shot.FRAME*.5)*scale_*zoom
		var travel: Vector2 = shot.COURSE*(shot.distance*.68+159.*shot.elapsed)
		var pan := start.rotated(flight_roll)-ahead.rotated(roll)+travel*scale_
		departure.set_shader_parameter("camera_pan",pan)
		departure.set_shader_parameter("roll",roll)
		departure.set_shader_parameter("travel_time",flight_age+shot.elapsed)
		departure.set_shader_parameter("extent",flight_extent*zoom)

func configure(bridge: Control,reduced: bool,briefing: Control=null) -> void:
	inherit_view(bridge,reduced)
	horizon = Vector3(2226.,1915.,1160.)
	heading = -2.09
	tint = Color("72c8ff")
	stage.material.set_shader_parameter("transit",Vector2.ZERO)
	if briefing and briefing.field==field:
		horizon = briefing.frame
		heading = briefing.angle
		tint = briefing.tone
		clock = briefing.clock
		azimuth = briefing.azimuth
		gaze = briefing.gaze

func project(dt: float,target: Vector2,arrival: float,extension: float,detail: float,reading: float) -> void:
	if field<0: configure(null,true)
	clock += dt
	gaze = gaze.lerp(target,1.-exp(-minf(.07,dt)*6.))
	var zoom := maxf(detail,reading)
	var k := smoothstep(.0,.76,arrival)
	var slide := 1.-extension
	var cruise := sin(k*PI)
	var bearing := Vector3(300.,-192.,0.)*slide+Vector3(760.,450.,0.)*zoom
	frame = horizon.lerp(MERIDIAN+bearing,k)+Vector3(203.,130.,0.)*cruise
	angle = lerp_angle(heading,SUN-.31*slide-.06*zoom,k)
	center = Vector2(frame.x,frame.y)+gaze*Vector2(6.,4.)
	tone = tint.lerp(Color("82caff"),k)
	stage.material.set_shader_parameter("centre",Vector2(1474.,1689.)+gaze*14.+Vector2(160.*cruise+80.*zoom,frame.y*.027-113.*cruise))
	stage.material.set_shader_parameter("zoom",1.081+.06*cruise+.048*zoom+.03*slide)
	stage.material.set_shader_parameter("bank",.036+.11*cruise+.052*zoom)
	stage.material.set_shader_parameter("time_s",clock)
	glass.set_shader_parameter("time",clock)
	glass.set_shader_parameter("spectrum",tone)
	glass.set_shader_parameter("solar_angle",angle)
	glass.set_shader_parameter("gaze",gaze)
	glass.set_shader_parameter("world",Vector3(center.x,center.y,frame.z))
	glass.set_shader_parameter("azimuth",azimuth+.15*angle+.04*gaze.x+.12*cruise)
	glass.set_shader_parameter("eclipse",lerpf(.37,.83,k))
	glass.set_shader_parameter("intensity",.704+.15*k-.31*cruise-.52*zoom)
	glass.set_shader_parameter("detail",.21+.32*zoom-.14*cruise)
	glass.set_shader_parameter("contact",.4*gaze.y)
