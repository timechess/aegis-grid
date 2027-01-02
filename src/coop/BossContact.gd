extends "res://src/render/FleetArt.gd"

const Archive := preload("../ui/archive/Bestiary.gd")

# The arrival and the final damage diagram read the same sensor image.
func _ready() -> void:
	super._ready()
	var surface := ShaderMaterial.new()
	surface.shader = preload("../ui/bridge/hull.gdshader")
	surface.set_shader_parameter("scanner",true)
	material = surface

func project(key: String,center: Vector2,span: float,t: float,alpha: float) -> void:
	var region: Rect2 = Archive.FOOTPRINT[key]
	var drift := sin(t)*.026
	rotation = Archive.ROTATE[key]+drift
	scale = Vector2.ONE*span/maxf(region.size.x,region.size.y)
	position = center-region.get_center().rotated(drift)*scale
	material.set_shader_parameter("opacity",alpha)
	material.set_shader_parameter("line_phase",t)
	material.set_shader_parameter("scan_center",get_parent().get_global_transform()*center)
	set_preview(key,.65+t*.53)
