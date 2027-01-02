extends TextureRect
# One retained exposure, two synchronized passes. No readback per frame.
const COUNT := 20736
var sheet := ShaderMaterial.new()
var scatter := ShaderMaterial.new()
var fragments := MultiMeshInstance2D.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet.shader = preload("scatter.gdshader")
	scatter.shader = preload("particles.gdshader")
	material = sheet
	fragments.material = scatter
	add_child(fragments)
	resized.connect(_fit)
	_fit()
	hide()

func _fit() -> void:
	sheet.set_shader_parameter("extent",size)
	scatter.set_shader_parameter("extent",size)
	RenderingServer.canvas_item_set_custom_rect(fragments.get_canvas_item(),true,Rect2(Vector2.ZERO,size))

func expose(panel: Texture2D, settling := false) -> void:
	if not fragments.multimesh:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_2D
		batch.mesh = QuadMesh.new()
		batch.instance_count = COUNT
		# Every seed is derived from the instance index in the shader.
		for i in COUNT: batch.set_instance_transform_2d(i,Transform2D.IDENTITY)
		fragments.multimesh = batch
	texture = panel
	sheet.set_shader_parameter("settling",settling)
	scatter.set_shader_parameter("settling",settling)
	scatter.set_shader_parameter("panel",panel)
	advance(0.)
	show()

func advance(t: float) -> void:
	sheet.set_shader_parameter("progress",t)
	scatter.set_shader_parameter("progress",t)

func close() -> void:
	if not texture: return
	hide()
	texture = null
	scatter.set_shader_parameter("panel",null)
