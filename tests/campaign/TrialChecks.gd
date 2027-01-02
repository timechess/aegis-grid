extends "res://tests/fixtures/TestSuite.gd"

const Lab := preload("res://src/app/Game.gd")
const Build := preload("res://tests/fixtures/BuildFixture.gd")
const Selector := preload("res://src/ui/trial/TrialPanel.gd")
const Rules := Lab.Run.BossRush.Rules
var lab := Lab.new()

func catalogue() -> void:
	var all := {}
	var reachable := {}
	for id: String in Selector.Graph.POS:
		check(Rules.COST.has(id),"mapped contract "+id)
		all[id] = Rules.COST[id].size()
		if id not in Rules.BOSS.values():
			check(Selector.Graph.Marks.texture(id).get_width()>0,"renderable plate "+id)
	for step in all.size():
		for id: String in all:
			if Rules.available(id,reachable): reachable[id] = all[id]
	check(reachable==all and Rules.valid(all) and all.size()==53 and Rules.COST.size()==all.size(),"every node reachable")
	check(Rules.tier_count()==102 and Rules.risk(all)==134,"catalogue totals")
	for id: String in Rules.BOSS.values():
		check(Rules.available(id,{}) and Rules.COST[id]==[3],"independent boss "+id)
	for english: bool in [true,false]:
		Selector.L.english = english
		for id: String in all:
			check(Selector.Graph.title_of(id)!="","caption "+id)
			for i: int in all[id]:
				check(not Selector.Graph.effect(id,i+1).is_empty(),"effect "+Rules.stamp(id,i+1))
	var chosen := {"plating":1,"barrage":1,"barrier":1,"regrowth":2,"escort":1,"veterancy":2,"formation":1}
	check(not Rules.available("nightmare",chosen),"requires both sides of the tree")
	check(Rules.toggle(chosen,"wake_resist",2) and Rules.toggle(chosen,"nightmare",1),"one resistance satisfies the OR")
	check(Rules.toggle(chosen,"wake_resist",3) and chosen.has("nightmare"),"atomic tier switch retains children")
	Rules.toggle(chosen,"laser_resist",1)
	Rules.toggle(chosen,"wake_resist",3)
	check(chosen.has("nightmare"),"spare parent keeps the path open")
	Rules.toggle(chosen,"barrage",1)
	check(not chosen.has("nightmare") and not chosen.has("barrier") and not chosen.has("laser_resist") and chosen.has("formation"),"cascading loss only prunes dependents")
	check(not Rules.valid({"unknown":1}) and not Rules.valid({"barrier":1}) and not Rules.valid({"escort":4}) and not Rules.valid({"escort":1.0}),"invalid tiers and orphan nodes refused")

func _click(panel: Selector,point: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.position = point+panel.offset
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	panel.handle(press)
	press.pressed = false
	panel.handle(press)

func _capture(name_: String) -> void:
	await capture_frame(name_)
	if not capture_dir.is_empty() and DisplayServer.get_name()!="headless":
		save_frame(name_+"-sm",Vector2i(1120,630))

func _navigation(panel: Selector) -> void:
	var chart := panel.chart
	var reached := {"plating":true}
	var pending: Array[String] = ["plating"]
	while not pending.is_empty():
		var here: String = pending.pop_back()
		for direction: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			chart.locate(here,Rules.COST[here].size() if direction.x>0 else 1)
			chart.move(direction)
			if reached.has(chart.focus_id): continue
			pending.append(chart.focus_id)
			reached[chart.focus_id] = true
	for key: String in Rules.COST: check(reached.has(key),"controller can reach "+key)
	panel.choose("reset")
	var from := chart.position_of("plating")+chart.position
	var press := InputEventMouseButton.new()
	press.position = from
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	panel.handle(press)
	var move := InputEventMouseMotion.new()
	move.position = from-Vector2(73,172)
	panel.handle(move)
	move.position = from-Vector2(3,3)
	panel.handle(move)
	press.position = move.position
	press.pressed = false
	panel.handle(press)
	check(panel.selected.is_empty() and not panel.dragging and chart.origin.is_equal_approx(Vector2(-3,-3)),"drag does not select even on release over the same icon")
	var point := chart.position_of("regrowth")
	press.position = chart.position+point
	press.button_index = MOUSE_BUTTON_WHEEL_UP
	press.pressed = true
	var before := chart.zoom
	panel.handle(press)
	check(chart.zoom>before and point.is_equal_approx(chart.position_of("regrowth")),"anchored wheel zoom")
	_click(panel,chart.position+point-panel.offset)
	check(not panel.expanded and panel.selected.is_empty() and "、" in chart.missing(),"locked node gives both missing parents and keeps the map wide")
	panel.key_pressed(KEY_TAB)
	check(panel.expanded and chart.size.x<panel.size.x,"sidebar opens")
	panel.key_pressed(KEY_TAB)
	check(not panel.expanded and chart.size.x==panel.size.x,"retracting panel frees chart width")
	panel.key_pressed(KEY_F)
	for id: String in Rules.COST:
		check(Rect2(Vector2.ZERO,chart.size).has_point(chart.position_of(id)),"overview shows "+id)
	_click(panel,chart.position+chart.position_of("wear")-panel.offset)
	check(chart.zoom>.55 and chart.focus_id=="wear" and panel.selected.is_empty(),"overview click zooms without choosing a tier")
	panel.choose("reset")
	panel.inspecting = false

func presentation() -> void:
	var panel := lab.flow.contracts
	lab.flow.title()
	panel.present(Build.trial_fit())
	await _capture("ace-first")
	_navigation(panel)
	panel.key_pressed(KEY_ENTER)
	check(panel.selected=={"plating":1},"first key activates the first root")
	panel.key_pressed(KEY_RIGHT)
	panel.key_pressed(KEY_ENTER)
	check(panel.selected=={"plating":2},"right key switches the active tier")
	panel.choose("tier barrage 2")
	panel.choose("tier barrier 2")
	panel.choose("tier regrowth 1")
	panel.choose("tier wake_resist 1")
	panel.choose("tier escort 2")
	panel.choose("tier veterancy 1")
	panel.choose("tier formation 1")
	panel.choose("tier nightmare 1")
	panel.choose("tier brownout 1")
	panel.choose("tier shortage 3")
	panel.choose("tier heat 1")
	panel.choose("tier toll 2")
	panel.choose("tier pursuit 1")
	panel.choose("tier clock 1")
	panel.choose("tier lyre 1")
	check(panel.selected.size()==16 and Rules.valid(panel.selected),"common selection across the chart")
	var chart := panel.chart
	chart.locate("nightmare")
	await _capture("ace-chart")
	panel.choose("info")
	await _capture("ace-detail")
	panel.choose("info")
	chart.locate("clock")
	await _capture("ace-boss")
	_click(panel,chart.position+chart.position_of("wyrm")-panel.offset)
	check(panel.selected.has("wyrm"),"pointer toggles a boss contract")
	_click(panel,chart.position+chart.position_of("wyrm")-panel.offset)
	chart.pan(Vector2(0,-718))
	await _capture("ace-escort")
	chart.pan(Vector2(-2200,900))
	chart.locate("shortage")
	await _capture("ace-restrictions")
	chart.pan(Vector2(0,-900))
	chart.locate("pursuit")
	await _capture("ace-flight")
	panel.choose("fit")
	panel.inspecting = false
	await _capture("ace-overview")
	panel.choose("fit")
	panel.choose("reset")
	chart.locate("lyre")
	panel.choose("info")
	await _capture("ace-score")
	panel.choose("info")
	panel.choose("reset")
	chart.collected = {"plating/2":true,"clock/1":true,"barrage/1":true}
	panel.collected = chart.collected
	panel.best = 6
	panel.inspecting = true
	await _capture("ace-marks")
	Selector.L.english = true
	panel.choose("info")
	chart.locate("nightmare")
	await _capture("ace-en")
	panel.choose("info")
	Selector.L.english = false
	for id: String in chart.POS:
		chart.locate(id)
		for tier: int in Rules.COST[id].size():
			var hit := chart.at(chart.tier_point(id,tier+1))
			check(hit=="tier "+id+" "+str(tier+1),"one target per tier "+Rules.stamp(id,tier+1))
	panel.key_pressed(KEY_SPACE)
	panel.queue_redraw()
	await _capture("ace-review")
	panel.key_pressed(KEY_RIGHT)
	check(panel.sheet==1,"review can show every effect")
	panel.queue_redraw()
	await _capture("ace-review-2")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		_click(panel,panel.hits["prev"].get_center())
		check(panel.sheet==0 and panel.preview,"previous icon opens the first sheet")
		_click(panel,panel.hits["next"].get_center())
		check(panel.sheet==1 and panel.preview,"next icon opens the second sheet")
	panel.close()
	check(not panel.preview and panel.selected.size()==16,"back from confirmation retains choices")
	panel.choose("clear")
	check(panel.clear_armed and panel.selected.size()==16,"clear is confirmed")
	panel.choose("clear")
	check(panel.selected.is_empty() and panel.collected.size()==3,"clear leaves stamps alone")
	panel.choose("tier clock 1")
	panel.inspect_run(panel.selected)
	panel.key_pressed(KEY_ENTER)
	check(not lab.campaign and panel.visible,"history has no launch action")
	panel.close()
	check(not panel.visible,"close readonly view")

func _ready() -> void:
	catalogue()
	add_child(lab)
	lab.set_process(false)
	lab.set_physics_process(false)
	lab.preferences.muted = true
	lab.preferences.music_off = true
	lab.preview_mix(lab.preferences)
	await presentation()
	await lab.audio.shutdown()
	lab.queue_free()
	await get_tree().process_frame
	finish_suite()
