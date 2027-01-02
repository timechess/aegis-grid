extends "res://tests/fixtures/TestTree.gd"

# Run with --script res://tests/presentation/BridgeArchiveChecks.gd.
# The rendering build also drives the actual hit areas and drags the scope.
const Game := preload("res://src/app/Game.gd")
const Console := preload("BridgeDriver.gd")
const Terminal := preload("res://src/ui/bridge/terminal.gd")
const Index := preload("res://src/ui/bridge/archive_index.gd")
const View := Terminal.FileView
const L := Terminal.Copy
const Run := Game.Run

var lab := Game.new()
var panel: Terminal
var rendered := DisplayServer.get_name()!="headless"
var units := RegEx.create_from_string(r"[+×]? *[0-9]+(?:\.[0-9]+)?(?:%| *(?:点/秒|[秒层点发段次枚件种倍]))?|Shift")
var han := RegEx.create_from_string("[一-鿿]")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	# A child instance uses in-memory profiles and never opens the player's saves.
	lab.preferences.muted = true
	lab.audio.muted = true
	root.add_child(lab)
	lab.set_physics_process(false)
	panel = lab.flow.bridge.panel
	check(Console.path(lab,["db","plugins"]) and panel.page=="plugins","database navigation")
	check(panel.item==0 and panel.filter_id==-1 and selected()==1,"start at module 001")
	check_catalog()
	check_text()
	await check_filters()
	await check_references()
	await check_encounters()
	lab.queue_free()
	await process_frame
	await process_frame
	finish_suite()

func selected() -> Variant:
	return panel.current_list()[panel.item]

func check_catalog() -> void:
	check(panel.catalog.size()==Terminal.Modules.DATA.size(),"all modules indexed")
	check(panel.catalog.back()==Run.TRANSFER,"transfer certificate comes last")
	var last := -1
	for id: int in panel.catalog:
		check(Terminal.Marks.Glyphs.FIGURES.has(id),"missing glyph %d"%id)
		if id==Run.TRANSFER: continue
		var tier: int = Terminal.Modules.DATA[id].tier
		if last!=-1:
			var before: int = Terminal.Modules.DATA[last].tier
			check(tier>before or (tier==before and id>last),"tier and number order before %d"%id)
		last = id
	check(Terminal.Badges.size()==Run.P.NAMES.size(),"faction art count")
	for faction in Run.P.NAMES.size():
		check(Terminal.Badges[faction] is Texture2D,"faction badge %d"%faction)
		var cards := []
		for id: int in panel.catalog:
			if faction in Terminal.Modules.DATA[id].tags: cards.append(id)
		check(not cards.is_empty() and cards==panel.files.by_faction[faction],"faction %d contents"%faction)
	var lists := [panel.catalog,panel.files.targets,range(Run.P.NAMES.size()),Index.topics()]
	for list: Array in lists+panel.files.by_faction:
		var covered := 0
		for page in Index.pages(list):
			var start := Index.first(list,page)
			var size := Index.count(list,start)
			check(start==covered and size>0 and size<=Index.SIZE,"pagination gap")
			check(Index.block(list,start+size-1)==page,"wrong end of page")
			covered += size
		check(covered==list.size(),"catalog range")
	check(panel.files.targets.size()==Terminal.Enemy.ROWS.size(),"enemy roster")

func check_text() -> void:
	for english: bool in [false,true]:
		L.english = english
		lab.preferences.english = english
		lab.preferences.apply_controls()
		for id: int in panel.catalog:
			var file := Index.module_file(id,false)
			check(file.back()[1]==L.module_text(id,"story"),"module log %d"%id)
			check_layout(file,"module %d"%id)
			var terms := Index.module_file(id,true)
			check(terms.size()==Terminal.CardText.terms(Terminal.Modules.DATA[id]).size(),"module glossary %d"%id)
			if not terms.is_empty(): check_layout(terms,"terms %d"%id)
		for faction in Run.P.NAMES.size():
			for stacks: int in [0,25,250,Run.P.LAYER_CAP]:
				check_layout(Index.faction_file(faction,stacks),"faction %d at %d"%[faction,stacks])
		for key: String in panel.files.targets:
			if key in Terminal.Enemy.BOSSES:
				check(Index.enemy_file(key).is_empty(),"stats only for "+key)
			else: check_layout(Index.enemy_file(key),"contact "+key)
		for topic in Index.topics().size(): check_layout(Index.topic_file(topic),"topic %d"%topic)
	L.english = false
	lab.preferences.english = false
	lab.preferences.apply_controls()

func check_layout(sections: Array, source: String) -> void:
	var count := 0
	for sheet: Array in Index.paginate(sections,panel.F):
		check(not sheet.is_empty(),source+" empty page")
		for row: Dictionary in sheet:
			check(not row.body.is_empty() and row.y+42+row.height<=Index.HEIGHT,source+" overflow "+row.label)
			var text: String = sections[count][1]
			count += 1
			var plain: String = row.body.replace("\n","").replace(" ","")
			check(plain==text.replace("\n","").replace(" ",""),source+" missing text "+row.label)
			if L.english:
				check(not han.search(row.label+row.body+row.limit),source+" missing English "+row.label)
			elif source.begins_with("faction"):
				check_units(text,row)
	check(count==sections.size(),source+" missing paragraph")

func check_units(body: String,row: Dictionary) -> void:
	var cursor := 0
	var valid := true
	var tokens := units.search_all(body)
	for line: String in row.body.split("\n"):
		if panel.F.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,row.size).x>Index.WIDTH or line[0] in "，。；：）%": valid = false
		cursor = body.find(line,cursor)+line.length()
		for token in tokens:
			if token.get_start()<cursor and cursor<token.get_end(): valid = false
	check(valid,"faction amounts must not split: "+row.body)

func frame() -> void:
	Console.settle(lab)
	if rendered: await RenderingServer.frame_post_draw

func zone(id: String) -> Rect2:
	for rect: Array in panel.buttons:
		if rect[1]==id: return rect[0]
	return Rect2()

func mouse(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at+lab.flow.bridge.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	lab._input(event)

func press(id: String) -> void:
	if rendered:
		var target := zone(id)
		check(target.has_area() and panel.point(target.get_center())==id,"hit region "+id)
		mouse(target.get_center(),true)
		mouse(target.get_center(),false)
	else:
		panel.act(id)
	await frame()

func check_filters() -> void:
	await frame()
	if rendered:
		check(not zone("back").intersects(zone("filter")),"archive filter stays clear of the back button")
		await press("more")
		check(panel.detail==1,"read the module log")
	var saved := lab.preferences.keys.duplicate()
	var music := lab.audio.music_enabled
	lab.preferences.keys[Game.Preferences.ACTIONS.find("freeze")] = KEY_X
	lab.preferences.keys[Game.Preferences.ACTIONS.find("music")] = KEY_F
	Console.key(lab,KEY_F)
	check(panel.filtering and lab.audio.music_enabled==music,"the archive filter owns F when music is rebound")
	lab.preferences.keys = saved
	Console.key(lab,KEY_DOWN)
	Console.key(lab,KEY_ENTER)
	check(panel.detail==0,"filter resets detail page")
	await frame()
	await press("clear_filter")
	Console.key(lab,KEY_PAGEDOWN)
	check(panel.item==Index.SIZE,"keyboard page forward")
	Console.key(lab,KEY_F)
	Console.key(lab,KEY_DOWN)
	Console.key(lab,KEY_ENTER)
	check(panel.filter_id==2 and panel.item==0 and not panel.filtering,"filter by keyboard")
	Console.key(lab,KEY_F)
	Console.key(lab,KEY_UP)
	Console.key(lab,KEY_UP)
	await frame()
	Console.key(lab,KEY_ENTER)
	check(panel.filter_id==-1 and not panel.filtering and panel.current_list()==panel.catalog and selected()==1,"up from the first row reaches all modules")
	Console.key(lab,KEY_F)
	Console.key(lab,KEY_LEFT)
	Console.key(lab,KEY_LEFT)
	Console.key(lab,KEY_ENTER)
	check(panel.filter_id==Run.P.NAMES.size()-1,"left from all modules reaches the last faction")
	Console.key(lab,KEY_F)
	Console.key(lab,KEY_DOWN)
	Console.key(lab,KEY_SPACE)
	check(panel.filter_id==-1 and not panel.filtering,"down from the last faction reaches all modules")
	Console.key(lab,KEY_F)
	await frame()
	# Supply a hit area in headless runs so the real pointer path is exercised.
	if not rendered: panel.area(Rect2(1172,903,568,61),"clear_filter")
	var all := zone("clear_filter").get_center()
	var over := InputEventMouseMotion.new()
	over.position = lab.flow.bridge.position+all
	lab._input(over)
	Console.key(lab,KEY_RIGHT)
	Console.key(lab,KEY_ENTER)
	check(panel.filter_id==0,"keyboard takes over from the hovered all-modules button")
	Console.key(lab,KEY_F)
	await frame()
	mouse(all,true)
	mouse(all,false)
	check(panel.filter_id==-1 and not panel.filtering,"a direct click overrides keyboard focus")
	await frame()
	if rendered:
		var pt := panel.hub+Vector2(85,0)
		mouse(pt,true)
		var move := InputEventMouseMotion.new()
		move.position = lab.flow.bridge.position+panel.hub+Vector2(0,85)
		lab._input(move)
		mouse(panel.hub+Vector2(0,85),false)
		check(absf(panel.rotate_target)>1.0 and panel.armed.is_empty(),"drag and release specimen")
	for faction in Run.P.NAMES.size():
		await press("filter")
		check(panel.filtering,"expand selector")
		if rendered:
			var area := zone("filter:"+str(faction))
			var hover := InputEventMouseMotion.new()
			hover.position = lab.flow.bridge.position+area.get_center()
			lab._input(hover)
			await frame()
			check(panel.projecting=="factions" and panel.archive_key==faction,"badge preview "+Run.P.NAMES[faction])
		await press("filter:"+str(faction))
		check(panel.item==0 and panel.detail==0 and panel.filter_id==faction and not panel.filtering,"apply faction %d"%faction)
		check(panel.current_list()==panel.files.by_faction[faction],"result of filter %d"%faction)
		if panel.current_list().size()<=Index.SIZE:
			var last := panel.current_list().size()-1
			await press("pick"+str(last))
			Console.key(lab,KEY_PAGEDOWN)
			check(panel.item==last,"single-page scroll keeps its final module")
			if rendered: check(not zone("next").has_area() and not zone("prev").has_area(),"no single-page controls")
	await press("clear_filter")
	check(panel.filter_id==-1 and selected()==1 and panel.detail==0,"clear filter")
	await press("terms")
	check(panel.file_view==View.TERMS,"module terms")
	Console.key(lab,KEY_ESCAPE)
	await frame()
	await press("glossary")
	for i in Index.topics().size():
		check(panel.file_view==View.GLOSSARY and panel.topic==i,"glossary entry %d"%i)
		if rendered: check(zone("topic:"+str(i)).has_area(),"glossary entry on current page")
		Console.key(lab,KEY_RIGHT)
		await frame()
	check(panel.topic==0,"glossary wrap")
	Console.key(lab,KEY_DOWN)
	check(panel.topic==1,"topic scroll")
	Console.key(lab,KEY_F)
	check(panel.filtering and panel.file_view==View.DATA,"filter from glossary")
	Console.key(lab,KEY_ESCAPE)
	check(panel.page=="plugins" and not panel.filtering,"cancel selector")
	await frame()

func check_references() -> void:
	var pages := ceili((Terminal.Modules.DATA.size()-1)/float(Index.SIZE))
	check(Index.pages(panel.catalog)==pages+1,"certificate has its own page")
	for grid in range(1,pages):
		Console.key(lab,KEY_RIGHT)
		check(panel.item==grid*Index.SIZE,"first module on page %d"%grid)
	await frame()
	var last := panel.catalog.size()-2
	check(Index.block(panel.catalog,last)==pages-1,"last ordinary entry is on the last grid")
	await press("pick"+str(last))
	check(selected()==panel.catalog[-2] and selected()!=Run.TRANSFER,"last model opens independently")
	Console.key(lab,KEY_RIGHT)
	await frame()
	check(selected()==Run.TRANSFER,"separate certificate page")
	var pool := Run.new().transfer_pool()
	check(panel.files.transfer_pool==pool,"only transferable factions")
	if rendered:
		var badges := []
		for region: Array in panel.buttons:
			if region[1].begins_with("badge:"): badges.append(int(region[1].get_slice(":",1)))
		check(badges==pool,"certificate has exactly the shop's eligible badges")
		var targets := []
		for t: int in pool:
			var area := zone("badge:"+str(t))
			check(area.has_area(),"certificate tag %d"%t)
			for other: Rect2 in targets: check(not area.intersects(other),"overlapping certificate tags")
			targets.append(area)
	await press("badge:"+str(Run.P.FLAME))
	check(panel.page=="factions" and panel.item==Run.P.FLAME,"certificate opens faction")
	Console.key(lab,KEY_LEFT)
	check(panel.item==Run.P.FLAME-1,"previous faction")
	Console.key(lab,KEY_RIGHT)
	await frame()
	await press("stacks+")
	check(panel.stacks==25,"preview layer")
	await press("related")
	check(panel.page=="plugins" and panel.filter_id==Run.P.FLAME and panel.item==0,"related modules")
	Console.key(lab,KEY_ESCAPE)
	await frame()
	check(panel.page=="factions" and panel.stacks==25,"return to faction")
	Console.key(lab,KEY_ESCAPE)
	await frame()
	check(panel.page=="plugins" and selected()==Run.TRANSFER and panel.filter_id==-1,"return to exact source")
	await press("next")
	check(selected()==1,"page wrap")
	Console.key(lab,KEY_ESCAPE)
	await frame()
	check(panel.page=="db","return to index")

func check_encounters() -> void:
	check(Console.choose(lab,"enemies"),"open targets")
	await frame()
	check(not panel.identified(selected()) and panel.entry_name(selected())==L.t("未遭遇"),"unseen")
	Console.key(lab,KEY_SPACE)
	check(panel.file_view==View.DATA and lab.flow.bridge.visible,"unseen cannot inspect")
	if rendered:
		check(panel.fleet.visible and not panel.projection.visible and not panel.map_light.visible,
			"only the enemy projection remains after leaving the catalog")
		check(panel.fleet.material==panel.contact_mask and not zone("tactics").has_area(),"unseen silhouette")
		var changes := [0]
		panel.fleet.visibility_changed.connect(func() -> void: changes[0]+=1,CONNECT_ONE_SHOT)
		await frame()
		check(changes[0]==0,"reading a dossier keeps its model on screen")
	lab.flow.session.profile(Run.Mode.AUTO).seen["V"] = true
	lab.flow.session.archive.seen["C"] = true
	lab.flow.session.archive.seen["K"] = true
	Console.key(lab,KEY_3)
	Console.key(lab,KEY_SPACE)
	await frame()
	check(selected()=="K" and panel.file_view==View.DATA,"boss stays on stats")
	if rendered: check(not zone("tactics").has_area() and not zone("more").has_area(),"boss has no move page")
	Console.key(lab,KEY_1)
	await frame()
	await press("pick"+str(panel.files.targets.find("V")))
	check(selected()=="V" and panel.identified("V"),"shared encounters across modes")
	check(not panel.archive_act("tactics") and not panel.archive_act("compare:0"),"retired tactical shortcuts")
	check(not zone("inspect").has_area() and lab.flow.bridge.visible,"single console view")
	await press("pick"+str(panel.files.targets.find("C")))
	check(selected()=="C" and panel.file_view==View.DATA,"select another contact by name")
