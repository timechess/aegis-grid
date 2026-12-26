extends Node

var _report := preload("TestReport.gd").new()

func check(ok: bool, detail: String) -> void:
	_report.check(ok,detail)

func finish_suite() -> void:
	_report.finish(get_tree(),get_script())
