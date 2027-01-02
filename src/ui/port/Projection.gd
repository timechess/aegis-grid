extends Node2D

# Capture the showroom model in hull coordinates. The port, the arrival
# and the departure all sample this same exposure at the screen scale.
const Fighter := preload("res://src/render/Starfighter.gd")
const DENSITY := 16.
const MOUNTS := [Vector2(-14.5,-16.),Vector2(-8.5,29.),Vector2(5.,-11.5),Vector2(0.,6.)]
const ANGLES := [.27,1.07,.45,.93]
var model := Fighter.new()
var plate := SubViewport.new()
var plane := Sprite2D.new()
var light := ShaderMaterial.new()
var sweep := 0.
var shade := 0.

func _ready() -> void:
	show_behind_parent = true
	plate.size = Vector2i.ONE*int(104.*DENSITY)
	plate.disable_3d = true
	plate.transparent_bg = true
	plate.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(plate)
	model.showroom = true
	model.scale = Vector2.ONE*DENSITY
	model.position = Vector2(plate.size)*.5
	plate.add_child(model)
	model.set_process(false)
	model.set_preview(.3,0.)
	light.shader = preload("projection.gdshader")
	plane.texture = plate.get_texture()
	plane.texture_filter = TEXTURE_FILTER_LINEAR
	plane.scale = Vector2.ONE/DENSITY
	plane.material = light
	add_child(plane)

func anchor(part: int) -> Vector2:
	return transform*MOUNTS[part]

func bank(fold: float,t: float,shadow: float) -> void:
	if is_equal_approx(sweep,fold) and is_equal_approx(shade,shadow): return
	sweep = fold
	shade = shadow
	plane.modulate = Color.WHITE.lerp(Color(.18,.34,.51),shadow)
	model.set_preview(t,sweep)
	plate.render_target_update_mode = SubViewport.UPDATE_ONCE

func expose(clock: float,coating: float,part: int,zoom: float,gaze: Vector2) -> void:
	light.set_shader_parameter("clock",clock)
	light.set_shader_parameter("coating",coating)
	light.set_shader_parameter("optics",scale.x)
	light.set_shader_parameter("orientation",rotation)
	light.set_shader_parameter("gaze",gaze)
	light.set_shader_parameter("part",part)
	light.set_shader_parameter("focus",MOUNTS[part] if part>=0 else Vector2.ZERO)
	light.set_shader_parameter("magnification",zoom)
