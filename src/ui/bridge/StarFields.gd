extends RefCounted

# Each shader specializes in ten fields. The common optics and planet use
# the same projection as flight.gd throughout the launch transition.
const PER_SHADER := 10
const SHADERS := [
	preload("orbit.gdshader"),
	preload("islands.gdshader"),
	preload("nebulae.gdshader"),
	preload("horizon.gdshader"),
]

# Longitude, light depth, solar azimuth and strength of the limb flare.
# Only the direction and lighting change. The planet keeps its geography.
const PHASES := [
	# Wide fields
	Vector4(0, -3.9, -25, 0.92),
	Vector4(72, -0.7, 18, 0),
	Vector4(136, -0.32, -84, 0),
	Vector4(258, -0.54, 87, 0),
	Vector4(103, -0.22, -54, 0),
	Vector4(225, -0.81, -39, 0),
	Vector4(49, -5.4, -58, 0),
	Vector4(155, -1.67, 43, 0),
	Vector4(291, -1.52, -65, 0),
	Vector4(180, -0.09, 60, 0),
	# Galaxies and clusters
	Vector4(87, -4.25, -53, 0.63),
	Vector4(321, -0.55, 27, 0),
	Vector4(61, -2.88, -83, 0),
	Vector4(269, -2.17, 20, 0),
	Vector4(44, -1.08, -26, 0),
	Vector4(207, -0.62, -53, 0),
	Vector4(118, -1.84, 48, 0),
	Vector4(304, -0.71, -71, 0),
	Vector4(143, -0.12, 35, 0),
	Vector4(282, -3.1, -21, 0),
	# Nebulae and remnants
	Vector4(22, -0.4, 34, 0),
	Vector4(53, -4.73, -43, 0),
	Vector4(228, -0.75, -47, 0),
	Vector4(249, -2.96, -65, 0),
	Vector4(96, -1.27, -32, 0),
	Vector4(342, -3.6, -22, 0.48),
	Vector4(172, -0.85, 51, 0),
	Vector4(13, -1.31, -61, 0),
	Vector4(189, 0.15, -57, 0),
	Vector4(319, -0.4, 68, 0),
	# Transient events and the horizon
	Vector4(110, -0.6, -81, 0),
	Vector4(239, -2.7, -4, 0),
	Vector4(31, -3.6, 40, 0),
	Vector4(142, -0.62, -89, 0),
	Vector4(203, -5.5, 26, 0),
	Vector4(245, -2.59, -68, 0),
	Vector4(278, -0.76, -6, 0),
	Vector4(124, -2.27, 28, 0),
	Vector4(167, -3.74, -31, 0.66),
	Vector4(352, -0.29, -14, 0),
]

# Draw from exactly the allowed indices without disturbing gameplay RNG.
static func choose(previous: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var count := PHASES.size()
	if previous<0 or previous>=count: return rng.randi_range(0,count-1)
	var index := rng.randi_range(0,count-2)
	return index+1 if index>=previous else index

static func apply(material: ShaderMaterial,index: int) -> void:
	var phase: Vector4 = PHASES[index]
	phase.x = deg_to_rad(phase.x)
	phase.z = deg_to_rad(phase.z)
	# Shader includes use absolute resource paths so a new instance can be
	# specialized without mutating any of the four preloaded resources.
	var program := Shader.new()
	var template: Shader = SHADERS[floori(float(index)/PER_SHADER)]
	program.resource_name = "Sky%02d"%index
	program.code = "#define PLATE %d\n"%(index%PER_SHADER)+template.code
	material.shader = program
	material.set_shader_parameter("world_phase",phase)
	material.set_shader_parameter("sky_id",Vector2(index%PER_SHADER,2.45+index*1.372))

static func sunlight(index: int,centre: Vector2,zoom: float) -> float:
	var phase: Vector4 = PHASES[index]
	if phase.w==0.: return -5000.
	return centre.x+sin(deg_to_rad(phase.z))*1048.*zoom
