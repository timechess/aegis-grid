extends RefCounted

# Both CLI runners expect exactly one summary per completed scene.
# Keep counting after the diagnostic limit so large matrices stay readable.
const DIAGNOSTIC_LIMIT := 12
var count := 0
var failures := 0

func check(ok: bool, detail: String) -> void:
	count += 1
	if ok: return
	failures += 1
	if failures<=DIAGNOSTIC_LIMIT: push_error(detail)

func finish(tree: SceneTree, script: Script) -> void:
	var name := script.resource_path.get_file().get_basename()
	var suite := name.trim_suffix("Checks").trim_suffix("Check")
	print(suite," checks: ",count," failures: ",failures)
	tree.quit(int(failures>0 or count==0))
