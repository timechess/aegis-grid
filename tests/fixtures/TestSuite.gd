extends Node

var _report := preload("TestReport.gd").new()
var capture_dir := OS.get_environment("AEGIS_TEST_CAPTURE_DIR")

func check(ok: bool, detail: String) -> void:
	_report.check(ok,detail)

func finish_suite() -> void:
	_report.finish(get_tree(),get_script())

# Graphical assertions run independently of optional PNG output. Suites
# share one opt-in folder, so give each capture a distinct name.
func capture_frame(name_: String,present := Callable()) -> void:
	if capture_dir.is_empty() or DisplayServer.get_name()=="headless": return
	if present.is_valid(): present.call()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	save_frame(name_)

func save_frame(name_: String,thumbnail := Vector2i.ZERO) -> void:
	if capture_dir.is_empty() or name_.is_empty(): return
	var image := get_viewport().get_texture().get_image()
	if get_viewport().use_hdr_2d:
		image.convert(Image.FORMAT_RGBA8)
		image.linear_to_srgb()
	if thumbnail!=Vector2i.ZERO: image.resize(thumbnail.x,thumbnail.y,Image.INTERPOLATE_LANCZOS)
	var path := capture_dir.path_join(name_+".png")
	check(image.save_png(path)==OK,"write "+path)
