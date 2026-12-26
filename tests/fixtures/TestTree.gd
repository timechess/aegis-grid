extends SceneTree

var _report := preload("TestReport.gd").new()

func check(ok: bool, detail: String) -> void:
	_report.check(ok,detail)

func finish_suite() -> void:
	_report.finish(self,get_script())
