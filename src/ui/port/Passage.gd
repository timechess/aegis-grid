extends "res://src/ui/bridge/Ascent.gd"

const FRAME := Vector2(1920,1080)
const RETURN := preload("res://src/coop/Routes.gd").DEPARTURE_MS*.001
const PATH_LENGTH := 6780.
var coat := 1.
var wake := ColorRect.new()
var drive := 0.
var distance := 0.
var speed := 0.

func setup_wake() -> void:
	wake.mouse_filter = MOUSE_FILTER_IGNORE
	wake.material = ShaderMaterial.new()
	wake.material.shader = preload("../bridge/plume.gdshader")
	add_child(wake)

func engines(centre: Vector2,reach: float,t: float) -> void:
	wake.size = size
	wake.material.set_shader_parameter("extent",size)
	wake.material.set_shader_parameter("power",drive)
	wake.material.set_shader_parameter("time",t)
	wake.material.set_shader_parameter("course",direction)
	wake.material.set_shader_parameter("nozzle",centre-direction*Ship.NOZZLE.y*size_factor)
	wake.material.set_shader_parameter("aperture",size_factor*4.)
	wake.material.set_shader_parameter("length_",maxf(16.,reach))

# The integral of a linear velocity ramp. Use one distance for the planet,
# stellar parallax and the near traces, including through the hand-off.
func _advance_field(t: float) -> void:
	const UP := .59
	const DOWN := .29
	var q := clampf(t,0.,1.)
	var rise := minf(1.,q/UP)
	var brake := maxf(0.,(q-(1.-DOWN))/DOWN)
	speed = rise*(1.-brake)
	var path := .5*UP*rise*rise+maxf(0.,q-UP)-.5*DOWN*brake*brake
	distance = path*PATH_LENGTH/(1.-.5*(UP+DOWN))

func streaks(course: Vector2,passing: float) -> void:
	halo(location,1080.,891.,Color(iceblue,.21*passing))
	if passing>.001:
		# Two depths, continuous movement. No reset of the star field at the scan.
		for j in 160:
			var depth := .34+.073*(j%11)
			var dx := fposmod(377.65*j,2027.)-1013.
			var along := fposmod(753.32*j-depth*distance+1519.,3038.)-1519.
			var point := FRAME*.5+course*along+course.orthogonal()*dx
			var edge := 1.-smoothstep(915.,1365.,absf(along))
			var tint := Color(Lit,.86*depth*passing*edge)
			var span := (7.+132.*speed*speed)*depth
			beam(point,point+course*span,.84+.66*depth,tint,Color(Ice,.0))
	if coat>.02 and coat<.975:
		var y := lerpf(-58.,55.,coat)
		var mid := location-direction*(y*size_factor)
		halo(mid,389.,93.,Color(Ice,.21*sin(PI*coat)))
