extends Control

# The port guide renders the real dock on a separate, read-only inventory.
# The bridge owns the faction, module and glossary indexes.
const L := preload("res://src/ui/FlightText.gd")
const EffectText := preload("EffectText.gd")
const Type := preload("bridge/Type.gd")
const Frame := preload("PortConsole.gd")
const TEXT := Color("e7f7ff")
const DIM := Color("9ab9d2")
const MINT := Frame.ACTIVE
const COLORS := [MINT,Color("ffd08c"),Color("83e8d8")]
const Run := preload("res://src/campaign/DockRun.gd")
const Dock := preload("Dock.gd")
enum { OPEN, BUY, FIT, FULL, FROZEN, ORDERS }
var preview: SubViewport
var sample: Dock
var last_view := -1
const LESSONS := [
	["战前情报",OPEN,[
		[Rect2(355,10,810,72),"波次与策略","查看敌舰批数。点策略旗帜查看效果、指定目标或发动策略。"],
		[Rect2(1073,622,111,62),"可用资金","用资金买插件、刷新或升阶。离港时，部分插件能利用余款。"],
		[Rect2(1496,536,374,275),"敌舰编队","右侧按出场顺序列出敌舰，重试时编队相同。"]]],
	["购买插件",BUY,[
		[Rect2(360,687,269,304),"选择商品","移到商品上查看效果，点选后再点购买。金光表示已持有，三枚金菱表示买下就能三连。"],
		[Rect2(1490,115,392,484),"阅读效果","右栏显示效果、冷却和可用次数。"],
		[Rect2(1501,782,365,64),"查看档案","右键打开档案，对照精锐效果或查术语。"]]],
	["管理市场",FROZEN,[
		[Rect2(580,619,188,68),"商店升阶","每港可升 1 阶，解锁更高阶插件。3 阶和 5 阶各多一个货位。"],
		[Rect2(1182,619,118,68),"冻结货架   {freeze}","冻结后把整排商品留到下一港。再按 {freeze} 或刷新即可解冻。"],
		[Rect2(1300,619,164,68),"刷新商品   {roll}","每次 1 点，优先使用免费次数。"]]],
	["舰体装配",FIT,[
		[Rect2(358,446,1105,156),"货舱","拖到装配位即可安装。\n左上角有箱形标记的插件在货舱内生效。\n幸运签、分红、共研在舱内也计件。"],
		[Rect2(1064,149,140,35),"部位与搭档","八个槽位均可安装插件。\n同一部位的不同型号互为搭档。\n金框表示精锐。"],
		[Rect2(1500,778,366,71),"出售与回收","点选插件查看售价。\n拖回货舱即可留作备用。"]]],
	["阵营羁绊",FULL,[
		[Rect2(31,105,300,314),"激活与进阶","集齐不同型号激活羁绊。点徽章查看本局货池，金星标出已持有的型号。"],
		[Rect2(35,424,294,344),"未激活阵营","提前存下的层数会在阵营激活时生效。"],
		[Rect2(354,160,407,276),"构筑与成长","换下插件仍保留层数。按 Esc 查看星舰配置。"]]],
	["调度与出击",ORDERS,[
		[Rect2(354,478,121,135),"货舱调度","转职凭证和复铸令可存放在货舱，跨港保留。"],
		[Rect2(1688,784,180,62),"指定目标","在货舱中选中凭证或复铸令，点「使用」，再选目标插件。"],
		[Rect2(1480,866,413,116),"出击","每波限时 2 分钟，首领战 3 分钟。守住防线，打完 15 波可进入无尽。"]]]
]

var flow: Control
var page := 0
var zones: Array[Array] = []
var pointer := Vector2.ZERO
var offset := Vector2.ZERO
var frame := Frame.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	frame.c = self
	hide()

func open() -> void:
	flow._start(-1,false)
	page = 0
	show_example(OPEN)
	pointer = Vector2.ZERO
	zones.clear()
	show()
	queue_redraw()

func flip(step: int) -> void:
	if page+step>=LESSONS.size():
		flow.title()
		return
	page = maxi(0,page+step)
	show_example(LESSONS[page][1])
	flow.lab.audio.notify("ui_page",1.04 if step>0 else 0.92)
	queue_redraw()

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: flow.title()
			KEY_LEFT,KEY_PAGEUP: flip(-1)
			KEY_RIGHT,KEY_PAGEDOWN,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: flip(1)
		return
	if not event is InputEventMouse: return
	pointer = event.position-offset
	queue_redraw()
	if not event is InputEventMouseButton or not event.pressed: return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: flip(-1)
		MOUSE_BUTTON_WHEEL_DOWN: flip(1)
		MOUSE_BUTTON_LEFT:
			for zone: Array in zones:
				if not zone[0].has_point(pointer): continue
				var key: String = zone[1]
				match key:
					"exit":
						flow.lab.audio.notify("ui_page",0.9)
						flow.title()
					"prev": flip(-1)
					"next": flip(1)
					_: flip(int(key.get_slice(" ",1))-page)
				return

func label(x: float,y: float,s: String,sz := 24,c := TEXT,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face := Type.display() if sz>=28 else Type.body()
	L.draw(self,face,Vector2(x,y),s,align,w,sz,c)

func button(rect: Rect2,title: String,key: String) -> void:
	zones.append([rect,key])
	var hot := rect.has_point(pointer)
	var pad := 94.0 if key=="next" else 16.0
	if key=="next": frame.release_key(rect,hot)
	else: frame.key(rect,MINT,false,hot)
	label(rect.position.x+pad,rect.get_center().y+8,title,25 if key=="next" else 22,MINT if hot else TEXT,rect.size.x-2*pad,HORIZONTAL_ALIGNMENT_CENTER)

func number(at: Vector2,n: int,c: Color) -> void:
	draw_circle(at,23,Frame.BLACK,true,-1,true)
	draw_circle(at,19,c,true,-1,true)
	frame.stamp_id(at+Vector2(-19,9),str(n+1),27,Frame.BLACK,38,HORIZONTAL_ALIGNMENT_CENTER)

func show_example(state: int) -> void:
	if state==last_view: return
	last_view = state
	if not preview:
		preview = SubViewport.new()
		preview.size = Vector2i(1920,1080)
		preview.disable_3d = true
		preview.gui_disable_input = true
		add_child(preview)
		sample = Dock.new()
		preview.add_child(sample)
		sample.size = Vector2(1920,1080)
		sample.flow = flow
	var r := Run.new()
	r.fleet_rng.seed = 118
	r.set_bans([2,3,5,9,10,12,14] if state in [FULL,ORDERS] else [1,2,5,9,10,12,14])
	r.choose_strategy(Run.Strategy.TRAIN)
	r.wave = [1,3,3,9,1,12][state]
	r.tier = [1,1,2,4,1,6][state]
	r.cost = maxi(0,Run.COST[r.tier]-(r.wave-1 if state==BUY else 0))
	r.voyage = Run.Voyage.new(r.wave,r.fleet_rng)
	r.p.funds = [4,4,2,7,4,8][state]
	r.income["拨款"] = r.base_pay()
	r.spent = r.base_pay()-r.p.funds
	r.frozen = state==FROZEN
	if state==FIT: r.offers.assign([0,0,104,122])
	elif state==FULL: r.offers.assign([46,40,37,50,44])
	elif state==ORDERS: r.offers.assign([11,40,37,50,44,114])
	else: r.offers.assign([5,1,8,105])
	if state==BUY:
		r.slots[2] = r.card(5)
		r.slots[8] = r.card(5)
	elif state==FIT:
		r.slots[2] = r.card(5,true)
		r.slots[3] = r.card(105)
		r.slots[8] = r.card(1)
	elif state in [FULL,ORDERS]:
		var ids := [1,85,5,105,32,86,19,92,28 if state==ORDERS else 26,22]
		for j in ids.size(): r.slots[j] = r.card(ids[j],j==0)
		r.p.layers[0] = 68
		r.p.layers[10] = 31
	sample.open(r,true)
	if state==BUY:
		sample.offer = 0
		sample.armed_id = r.offers[0]
	if state==FIT: sample.selected = 2
	if state==ORDERS: sample.selected = 8
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not RenderingServer.frame_post_draw.is_connected(park_example):
		RenderingServer.frame_post_draw.connect(park_example,CONNECT_ONE_SHOT)

func park_example() -> void:
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _draw() -> void:
	if not visible: return
	offset = (size-Vector2(1920,1080))*0.5
	draw_set_transform(offset)
	zones.clear()
	var view := Rect2(-offset,size)
	var data: Array = LESSONS[page]
	frame.bed(view)
	frame.header(view,-1,1.0)
	label(114,75,"休整港教程",37,TEXT,322)
	frame.stamp_id(Vector2(474,69),"PORT    /    %02d"%[page+1],21,MINT)
	label(684,74,data[0],31,TEXT,703)
	button(Rect2(1640,32,213,60),"返回标题","exit")
	_guide(data[2])
	_controls()

func _guide(notes: Array) -> void:
	var base := Vector2(65,186)
	var scale_factor := 0.68
	var image := Rect2(base,Vector2(1920,1080)*scale_factor)
	label(66,160,"操作示意",22,DIM,360)
	frame.frame_light(Vector2(65,173),Vector2(1371,173),Frame.EDGE)
	frame.frame_light(Vector2(65,934),Vector2(1371,934),Frame.EDGE)
	frame.flush()
	if preview: draw_texture_rect(preview.get_texture(),image,false)
	draw_rect(image,Frame.EDGE,false,2)
	for i in notes.size():
		var note: Array = notes[i]
		var rect: Rect2 = note[0]
		rect = Rect2(base+rect.position*scale_factor,rect.size*scale_factor)
		var ink: Color = COLORS[i]
		_callout(rect,i,ink)
		var y := 222+i*244
		frame.rule(1415,y-51,432,Color(ink,0.59))
		frame.flush()
		number(Vector2(1435,y-8),i,ink)
		label(1476,y,note[1],28,ink,371)
		var lines := EffectText.effect_lines(note[2],432,23)
		var pitch := mini(34,128/maxi(1,lines.size()-1))
		for j in lines.size():
			label(1415,y+55+j*pitch,lines[j],23,TEXT,432)

func _callout(rect: Rect2,i: int,ink: Color) -> void:
	draw_rect(rect,Color(ink,0.06))
	draw_rect(rect,ink,false,3)
	var direction := Vector2.DOWN if rect.get_center().y<550 else Vector2.UP
	if rect.size.x<320: direction = Vector2.RIGHT if rect.get_center().x<760 else Vector2.LEFT
	if page==2 and i>0 or page==4 and i==1: direction = Vector2.DOWN
	var tip := rect.get_center()+direction*(rect.size*0.5+Vector2.ONE*5)
	var dot := tip+direction*68
	draw_line(dot,tip,Frame.BLACK,5,true)
	draw_line(dot,tip,ink,2.5,true)
	draw_colored_polygon(PackedVector2Array([tip,tip+direction*16+direction.orthogonal()*8,tip+direction*16-direction.orthogonal()*8]),ink)
	number(dot,i,ink)

func _controls() -> void:
	for i in LESSONS.size():
		var box := Rect2(66+57*i,970,48,50)
		zones.append([box,"slide "+str(i)])
		var ink := TEXT if page==i else (MINT if box.has_point(pointer) else DIM)
		frame.stamp_id(box.position+Vector2(0,24),"%02d"%(i+1),20,ink,48,HORIZONTAL_ALIGNMENT_CENTER)
		var p := box.position+Vector2(0,36)
		frame.edge(p,p+Vector2(46,0),MINT if i==page else Frame.EDGE,4)
		if i==page: frame.halo(p+Vector2(23,0),26,Color(MINT,0.39),2.3)
	frame.flush()
	frame.stamp_id(Vector2(473,1003),"%02d  /  %02d"%[page+1,LESSONS.size()],22,DIM)
	if page>0: button(Rect2(1235,959,206,70),"上一页","prev")
	button(Rect2(1465,955,388,78),"完成教程" if page==LESSONS.size()-1 else "下一页","next")
