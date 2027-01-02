extends "res://tests/fixtures/TestTree.gd"

const Dock := preload("res://src/ui/Dock.gd")
const T := Dock.T
const Layout := Dock.Layout
const Optical := preload("res://src/ui/port/Glass.gd")
const Run := Dock.Run
const L := Dock.L
const Bans := preload("res://src/ui/BanPanel.gd")
var plans: Bans
var dock: Dock
var viewport: SubViewport

func _initialize() -> void:
	run_full_audit.call_deferred()

func capture(label: String) -> void:
	dock.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("AEGIS_TEST_CAPTURE_DIR")
	if path.is_empty() or DisplayServer.get_name()=="headless": return
	var image := viewport.get_texture().get_image()
	check(image.get_size()==viewport.size,"native capture resolution")
	check(image.save_png(path.path_join("%s-%dx%d.png"%[label,image.get_width(),image.get_height()]))==OK,label)

func scenario(full: bool) -> void:
	L.english = full
	var r := Run.new()
	r.fleet_rng.seed = 611
	r.stock_rng.seed = 825
	if full: r.set_bans([1,3,5,9,11,12,14])
	r.choose_strategy(5)
	r.wave = 12 if full else 6
	r.enter()
	r.tier = 5 if full else 4
	r.p.funds = 10
	r.p.layers[Run.P.FLAME] = 95
	r.p.layers[Run.P.TIME] = 67
	r.p.layers[Run.P.VOLLEY] = 30
	r.p.layers[Run.P.ASH] = 18
	r.p.layers[Run.P.COOL] = 11
	r.offers.assign([146,19,81,121,57,82] if full else [103,96,134,140,29])
	var ids := [15,52,44,35,93,0,33,48,39,40,14,22,140,5,38,8,57,48]
	for i in (18 if full else 12):
		if ids[i]: r.slots[i] = r.card(ids[i],i==2)
	r.frozen = full
	dock.open(r,true)
	dock.offer = 5 if full else 3
	dock.armed_id = r.offers[dock.offer]

func check_contrast() -> void:
	for tint: Color in [Optical.DEEP,Color("0f2133"),Color("11263b")]:
		for ink: Color in [Optical.WHITE,Optical.PALE,Optical.DIM,Optical.AMBER,Optical.ICE,Optical.MINT]:
			var ratio := (ink.srgb_to_linear().get_luminance()+0.05)/(tint.srgb_to_linear().get_luminance()+0.05)
			check(ratio>=(4.5 if ink==Optical.DIM else 7.0),"readout contrast %s %.2f"%[ink,ratio])

func check_labels() -> void:
	for english: bool in [false,true]:
		L.english = english
		var names := PackedStringArray(["Chrono-Phase Calibrator" if english else "深空导航校准装置"])
		for n: int in Run.DATA: names.append(L.module_text(n,"name"))
		for text in names:
			var lines := Dock.cargo_lines(text)
			for line in lines:
				var w := T.compact().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
				check(w<=90,"cargo label %s %.1f"%[line,w])

func run_full_audit() -> void:
	check_contrast()
	check_labels()
	var frame := Rect2(Vector2.ZERO,Layout.FRAME)
	for count: int in [4,5,6]:
		var last := Rect2()
		for i in count:
			var price := Layout.offer(i,count)
			check(frame.encloses(price) and not price.intersects(last),"independent market row")
			check(price.has_point(Layout.emblem(i,count)) and not price.intersects(Layout.STORE),"merchandise inside its row")
			last = price
	for count in range(1,19):
		for i in count:
			var row := Layout.protocol(i,count)
			check(not row.intersects(Layout.HOLD) and row.end.x<Layout.slot(2).position.x,"factions clear of cargo and engine")
			if i: check(not row.intersects(Layout.protocol(i-1,count)),"independent faction hit targets")
	if DisplayServer.get_name()=="headless":
		finish_suite()
		return
	plans = Bans.new()
	dock = Dock.new()
	viewport = SubViewport.new()
	root.add_child(viewport)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.size_2d_override = Vector2i(1920,1080)
	viewport.size_2d_override_stretch = true
	viewport.add_child(plans)
	plans.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(dock)
	dock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for resolution: Vector2i in [Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1440,1080),Vector2i(1920,1200),Vector2i(2520,1080)]:
		var scale_ := minf(resolution.x/Layout.FRAME.x,resolution.y/Layout.FRAME.y)
		viewport.size_2d_override = Vector2i((Vector2(resolution)/scale_).round())
		viewport.size = resolution
		await check_port()
	viewport.queue_free()
	await process_frame
	finish_suite()

func check_port() -> void:
	dock.hide()
	L.english = false
	var run := Run.new()
	run.set_bans([0,1,4,8,10,12,13])
	plans.open(run,true)
	await capture("strategy")
	plans.hide()
	scenario(false)
	await capture("port")
	check(dock.delivery_slot()==12,"next purchase goes to cargo 05")
	await check_surfaces()
	check(dock.offer==-1 and not dock.armed_id,"switching views released the preview")
	check(dock.r.buy(3) and dock.r.at(12)==140 and dock.r.p.funds==8,"buy Icebox for 2")
	dock.r.rebuild()
	dock.offer = -1
	dock.armed_id = 0
	dock.drag_from = 12
	dock.pointer = dock.slot_rect(5).get_center()
	await capture("refit")
	check(dock.projection!=null and dock.projection.at(5)==140 and dock.r.at(12)==140 and dock.r.at(5)==0,"drag preview is isolated")
	check(dock.projection.p.active(Run.P.COOL) and not dock.r.p.active(Run.P.COOL),"coolant crosses threshold")
	check(dock.projection.p.layers==dock.r.p.layers,"bank unchanged")
	check(dock.lens.sale()==Layout.TRADE and dock.key_at(Layout.TRADE.get_center())=="sell_drop" and dock.ship.visible,"lifting cargo temporarily exchanges the rack for real mounts and a dedicated sale target")
	check(dock.key_at(Layout.ROLL.get_center())=="sell_drop" and dock.key_at(Layout.STORE.get_center())=="sell_drop" and not dock.lens.sale().has_point(Layout.offer(1,5).get_center()),"the former product centre is never a sell target")
	dock.r.slots[12] = dock.r.card(5)
	dock.r.rebuild()
	await capture("dual")
	check(dock.projection.p.active(Run.P.ASH) and not dock.r.p.active(Run.P.ASH),"ember activates")
	check(dock.projection.p.count_for(Run.P.FLAME)==4 and not dock.projection.p.advanced(Run.P.FLAME),"comet gains one without promotion")
	scenario(true)
	await capture("full")
	check(dock.cargo_blocked(0) and not dock.cargo_blocked(5),"instant bypass")
	for i in range(8,18): check(dock.key_at(dock.slot_rect(i).get_center())=="slot %d"%i,"cargo on the open shelf")
	for i in 6: check(dock.key_at(Layout.offer(i,6).get_center())=="offer %d"%i,"offer hit")
	dock.offer = -1
	dock.armed_id = 0
	await capture("protocols")
	check(dock.key_at(Layout.PROTOCOLS.get_center())=="bans" and not dock.zones.any(func(z: Array) -> bool: return z[1]=="all"),"run restrictions have a dedicated bridge control")
	check(not dock.lens.sale().has_area() and dock.key_at(Layout.STORE.get_center())=="shop","the store is a sale target only while dragging cargo")
	for i in dock.zones.size():
		var rect: Rect2 = dock.zones[i][0]
		check(Rect2(0,0,1920,1080).encloses(rect),"offscreen zone "+dock.zones[i][1])
		for j in i:
			check(not rect.intersects(dock.zones[j][0]),"overlapping zones "+dock.zones[i][1]+" and "+dock.zones[j][1])

	dock.lens.toggle()
	dock.drag_from = 17
	dock.pointer = Layout.STORE.get_center()
	await capture("compact-sale")
	check(dock.lens.sale()==Layout.TRADE_TAB and dock.key_at(dock.pointer)=="sell_drop","compact sale reuses the store tab")
	check(dock.key_at(Layout.offer(2,6).get_center())!="sell_drop","a folded shop does not sell over a hidden offer")
	check(dock.lens.sale().end.y<dock.slot_rect(17).position.y,"compact sale clears the last cargo slot")
	dock.cancel_pointer()
	await capture("compact-neutral")
	check(dock.key_at(Layout.STORE.get_center())=="shop" and dock.r.at(17)==48,"cancelling restores the shop and cargo")

# Check the actual optical pass in the same SubViewport used by the manual.
func check_surfaces() -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := viewport.get_texture().get_image()
	var scale_factor := float(viewport.size.x)/viewport.size_2d_override.x
	check(dock.offset==((Vector2(viewport.size_2d_override)-Layout.FRAME)*.5).round(),"letterbox origin follows the resized viewport")
	check(not dock.ship.visible and dock.shop_open and not dock.zones.any(func(z: Array) -> bool: return z[1].begins_with("part ")),"no hidden mount targets in the market")
	dock.lens.toggle()
	dock.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	frame = viewport.get_texture().get_image()
	var core := Vector2i(dock.ship.anchor(3)*scale_factor)
	var maximum := 0.
	for i in range(-26,27,2):
		for j in range(-26,27,2):
			var sample := frame.get_pixelv(core+Vector2i(i,j))
			maximum = maxf(maximum,sample.b)
	check(maximum>.83,"the projected reactor is visible in a nested viewport")
	check(frame.get_pixelv(Vector2i((Vector2(30,86)+dock.offset)*scale_factor)).get_luminance()<.3,"the navigation rail lies over deep space")
	for i in 4:
		var mark := "part %d"%i
		check(dock.key_at(dock.lens.mount(i).get_center())==mark and dock.key_at(dock.ship.anchor(i)-dock.offset)==mark,"the callout and its physical target open the same lens")
	check(dock.key_at(Layout.STORE.get_center())=="shop" and dock.key_at(Layout.LAUNCH.get_center())=="launch","market and departure have dedicated surfaces")
	dock.lens.toggle()
