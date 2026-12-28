extends SceneTree

const Marks := preload("res://src/ui/ModuleMarks.gd")
const Modules := preload("res://src/build/Modules.gd")

func _initialize() -> void:
	if DirAccess.make_dir_recursive_absolute(Marks.ARCHIVE_DIR)!=OK:
		push_error("Cannot create "+Marks.ARCHIVE_DIR)
		quit(1)
		return
	for size: int in Marks.ARCHIVE_SIZES:
		for n: int in Modules.DATA:
			var path := Marks.archive_path(n,size)
			var original := Marks.raster(n,size)
			var file := FileAccess.open(path,FileAccess.WRITE)
			if not file or not file.store_buffer(original.save_webp_to_buffer(false)):
				push_error("Cannot write "+path)
				quit(1)
				return
			file.close()
			var decoded := Marks.load_archive_icon(n,size)
			if decoded==null or decoded.get_data()!=original.get_data():
				push_error("Module pixels changed in "+path)
				quit(1)
				return
		print("Verified %d module icons at %d px"%[Modules.DATA.size(),size])
	quit()
