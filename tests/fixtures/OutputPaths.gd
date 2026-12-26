extends RefCounted

# A relative report is opened from the project root. Resolve existing
# aliases before writing either file, including links to a parent folder.
static func absolute(path: String) -> String:
	var full := ProjectSettings.globalize_path(path).replace("\\","/")
	if not full.is_absolute_path():
		full = ProjectSettings.globalize_path("res://").path_join(full)
	return full.simplify_path()

static func same_file(first: String, second: String) -> bool:
	var a := absolute(first)
	var b := absolute(second)
	var dir := DirAccess.open("res://")
	if a==b or dir.is_equivalent(a,b): return true
	var parent := a.get_base_dir()
	if parent!=b.get_base_dir() and not dir.is_equivalent(parent,b.get_base_dir()): return false
	if a.get_file()==b.get_file(): return true
	return a.get_file().nocasecmp_to(b.get_file())==0 and not dir.is_case_sensitive(parent)
