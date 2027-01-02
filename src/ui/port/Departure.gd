extends "Passage.gd"

# Follow one hull all the way out of the projection. Both skies use the
# live camera materials, so neither end of the pass needs a stock backdrop.
const Body := preload("Projection.gd")
const PortSky := preload("../PortSky.gd")
var dome := ColorRect.new()
var visor := ColorRect.new()
var field := ColorRect.new()
var berth: Body
var mooring := Vector2.ZERO
var axis := Vector2.UP
var planet := Vector3.ZERO
var origin_pan := Vector2.ZERO
var extent := Vector2.ZERO
var optical_clock := 0.
var heading := 0.
var magnification := 1.
var fold := 0.

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for plane: ColorRect in [dome,visor,field]:
		plane.mouse_filter = MOUSE_FILTER_IGNORE
		plane.show_behind_parent = true
		add_child(plane)
		plane.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	setup_wake()
	hide()

func embark(fighter: Body,port: PortSky,battle: ShaderMaterial) -> void:
	berth = fighter
	mooring = fighter.position-(size-FRAME)*.5
	heading = fighter.rotation
	axis = Vector2.UP.rotated(heading)
	magnification = fighter.scale.x
	optical_clock = port.clock
	fold = fighter.sweep
	dome.material = port.stage.material.duplicate()
	visor.material = port.glass.duplicate()
	field.material = battle.duplicate()
	planet = port.glass.get_shader_parameter("world")
	origin_pan = dome.material.get_shader_parameter("transit")
	extent = field.material.get_shader_parameter("extent")
	show()

func release() -> void:
	hide()
	berth = null
	for plane: ColorRect in [dome,visor,field]: plane.material = null

func trace_flight(p: float,dest: Transform2D) -> Transform2D:
	var offset := (size-FRAME)*.5
	var push := smoothstep(.134,.622,p)
	var follow_on := smoothstep(.562,.953,p)
	var turn := smoothstep(.621,.949,p)
	var last := dest.origin-offset
	var lead := mooring+axis*(343.*push)
	location = lead.lerp(last,follow_on)
	rotation_flight = lerp_angle(heading,dest.get_rotation(),turn)
	direction = Vector2.UP.rotated(rotation_flight)
	var approach := lerpf(magnification,4.44,smoothstep(.165,.605,p))
	size_factor = lerpf(approach,dest.x.length(),smoothstep(.562,.942,p))
	coat = 1.-smoothstep(.162,.492,p)
	age = RETURN*p
	_advance_field((p-.142)/.759)
	drive = smoothstep(.078,.245,p)*(1.-smoothstep(.7,.92,p))
	var sweep := .84*smoothstep(.178,.424,p)*(1.-smoothstep(.682,.93,p))
	berth.bank(lerpf(fold,sweep,smoothstep(.0,.17,p)),optical_clock+age,0.)
	var reach := (414.+1275.*speed)*smoothstep(.08,.3,p)
	engines(location+offset,reach,age)
	_track(p,last)
	queue_redraw()
	return Transform2D(rotation_flight,Vector2.ONE*size_factor,0.,location+offset)

func _track(p: float,last: Vector2) -> void:
	var acquire := smoothstep(.432,.753,p)
	var clear := 1.-smoothstep(.169,.407,p)
	dome.visible = acquire<1.
	visor.visible = clear>0.
	field.visible = acquire>0.
	if dome.visible:
		dome.material.set_shader_parameter("field_size",size)
		dome.material.set_shader_parameter("time_s",optical_clock+age)
		dome.material.set_shader_parameter("transit",origin_pan+axis*(distance*.96))
	if visor.visible:
		var orbit := planet-Vector3(axis.x,axis.y,0.)*(distance*.83)
		visor.material.set_shader_parameter("world",orbit)
		visor.material.set_shader_parameter("time",optical_clock+age)
		visor.material.set_shader_parameter("field_size",size)
		visor.material.set_shader_parameter("link",clear)
		visor.material.set_shader_parameter("cover_amount",clear)
	if field.visible:
		# The contact point is pinned to the actual launch pose. Bring the
		# tactical camera to its native scale before fading in instruments.
		var k := .56+.44*smoothstep(.44,.947,p)
		var ahead := axis*((PATH_LENGTH-distance)*.66)
		var pan := last-FRAME*.5-(location-FRAME*.5)*k-ahead
		field.material.set_shader_parameter("extent",extent*k)
		field.material.set_shader_parameter("camera_pan",pan*extent/size)
		field.modulate.a = acquire*(1.-smoothstep(.872,.969,p))

func _draw() -> void:
	if not berth or drive<=.001: return
	draw_set_transform((size-FRAME)*.5)
	streaks(axis,drive*smoothstep(.1,.26,age/RETURN))
