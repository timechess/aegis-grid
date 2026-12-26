extends "res://src/ui/bridge/hardware.gd"
func keycap(x:float,y:float,w:float,title:String,id:String,on:=false,fs:=23) -> void:
	var hot_:=(area(Rect2(x,y-36,w,61),id) or armed==id) and id!=""
	var hi:=on or hot_
	var press:=id==armed and id!=""
	var upper:=Color("284965") if hi else Color("1c2c3e")
	var low:=Color("0e2439") if hi else Color("080e17")
	var a:=x
	var b:=x+w
	var u:=y-32.
	var v:=y+21.
	var metal:=Color("31495e")
	var deep:=Color("02060d")
	# Separate dark key well, side wall, travel stop, cap edge and light pipe.
	var well:=points([a-2,u+8,a+8,u-2,b-8,u-2,b+2,u+8,b+2,v-6,b-7,v+4,a+7,v+4,a-2,v-6])
	draw_colored_polygon(well,deep)
	stroke([a-2,u+11,a-2,v-5,a+7,v+5,b-7,v+5,b+2,v-5,b+2,u+9],Color(metal,.82),1.33)
	a+=3.
	b-=3.
	u+=2.+(4. if press else .0)
	v+=.0 if press else -4.
	if press:upper=Seal
	slab([a,u+8,a+8,u,b-8,u,b,u+8,b,v-8,b-8,v,a+8,v,a,v-8],[upper,upper,upper,upper,low,low,low,low])
	stroke([a,v-10,a,u+8,a+8,u,b-8,u,b,u+8,b,v-10],Color(Lit if hi else Dim,.71 if hi else .41),1.38)
	stroke([a,v-9,a+9,v,b-9,v,b,v-9],Color(Dim,.36 if hi else .19),1.22)
	line(a+15,u+3.,b-15,u+3.,Color(Dim,.17))
	var ink:=Frost if hot_ else (Lit if hi else Color("acc3d3"))
	if w>91.:
		for j in 3:
			var h:=(v+u)*.5+j*6.-6.
			line(b-21,h,b-8,h,deep,2.7)
			line(b-21,h+1.,b-8,h+1.,Color(Dim,.52),1.14)
		var lamp_x:=a+10.
		line(lamp_x,u+12.,lamp_x,v-12.,deep,6.)
		line(lamp_x,u+12.,lamp_x,v-12.,Ice if hi else Line,2.3)
		if hi:halo(Vector2(lamp_x,y-6),18.,34.,Color(Ice,.53))
	if hi:
		beam(Vector2(a+10,u),Vector2(b-18.,u),1.41,Lit,Color(Ice,.15))
	var center:=(v+u)*.5
	if title in ["‹","›"]:
		var cx:=(a+b)*.5
		var dir_:=1. if title=="›" else -1.
		stroke([cx-dir_*5.,center-8.,cx+dir_*4.,center,cx-dir_*5.,center+8.],ink,2.8)
	else:
		label(a,center+fs*.34,title,fs,ink,b-a-(4. if w>91. else .0),1)
func main_key(x:float,y:float,w:float,title:String,id:String,legend:String) -> void:
	if id=="engage":
		ignition(x,y,w,title,legend)
		return
	var hilite:=area(Rect2(x,y-61,w,118),id)
	var focus:=id==armed or hilite
	var thrust:=.62 if focus else .0
	# Two spring loaded jaws run into the keyway when the main relay closes.
	var h:=y-45
	var b:=y+45
	var l:=x+4
	var r:=x+w-4
	var bright:=Frost if focus else Lit
	var panel:=Color("224c6d") if focus else Color("17324c")
	var cold:=Color("050e1c")
	var tip:=Color("496477")
	slab([l,h+21,l+22,h,r,h,r,b-22,r-21,b,l,b],[panel,panel,Seal,Ink,cold,Ink])
	stroke([l,b,l,h+21,l+22,h,r,h,r,b-22,r-21,b,l,b],tip,2.)
	var inset:=23.+thrust*8.
	beam(Vector2(l+24,h+3),Vector2(r-2,h+3),1.87,Ice,Color(iceblue,.04))
	for side:int in [-1,1]:
		var ref_:=l+inset if side<0 else r-inset
		var n:=-side
		line(ref_,y-15,ref_,y+15,bright,4.)
		halo(Vector2(ref_,y),16+thrust*8,52,Color(Ice,.47))
		for j in 3:
			var xx:=ref_+n*(14.+j*8.+sin(tick*2.15-j*.31)*2.)
			line(xx,y-13.,xx-6*n,y+13,Color(Ice,.61-.13*j),2.)
	label(l,y+1,title,31,bright,w-8,1)
	tag(l,y+29,legend,14,Ice,w-8,1,small)
func side_title(title:String,code:String,x:=1161.,y:=283.) -> void:
	tag(x,y-39,code,17,Ice,-1,0,head)
	label(x,y+14,title,40,Pale)
	rule(x,y+35,575,Color(Dim,.71))
	shine(Vector2(x,y+35),Ice,1.74)
func tape_marks(x:float,y:float,w:float,seed:int) -> void:
	for j in 54:
		var h:=5.+posmod((j+8)*137+(j/3)*seed*2+seed,19)
		line(x+j*w/54.,y,x+j*w/54.,y-h,Color(Dim,.33+absf(cos(seed+j*.87))*.29),1.2+posmod(j*473,4))

signal archive_link(dest: String)
signal inspect_enemy(key: String)
const CardText := preload("res://src/ui/EffectText.gd")
const CardArt := preload("res://src/ui/ModuleArt.gd")
const Tactics := preload("res://src/ui/archive/Tactics.gd")
enum FileView { DATA, TERMS, GLOSSARY, MANEUVER, COMPARE, PHASES }

var file_view := FileView.DATA
var filtering := false
var filter_cursor := 0
var topic := 0
var stacks := 0
var tactic := Tactics.new()
var linked_tag := -1
var archive_trail: Array[Dictionary] = []
var layout_stamp := []
var sheets := []

func archive_enter() -> void:
	filtering = false
	file_view = FileView.DATA
	if backwards and not archive_trail.is_empty() and archive_trail.back().page==page:
		var prior: Dictionary = archive_trail.pop_back()
		item = prior.item
		filter_id = prior.filter_id
		stacks = prior.stacks
		detail = prior.detail
		file_view = prior.view
	elif linked_tag>=0:
		if page=="plugins":
			filter_id = linked_tag
			item = 0
		else: item = linked_tag
		linked_tag = -1
	else:
		archive_trail.clear()
		item = clampi(gallery[page],0,current_list().size()-1)
		if page=="enemies" and not identified(files.targets[item]):
			for i in files.targets.size():
				if identified(files.targets[i]):
					item = i
					break
	layout_stamp.clear()

func _cross_reference(tag_id: int) -> void:
	archive_trail.append({"page":page,"item":item,"filter_id":filter_id,"stacks":stacks,"detail":detail,"view":file_view})
	linked_tag = tag_id
	archive_link.emit("plugins" if page=="factions" else "factions")

func _switch_view(next: int) -> void:
	file_view = next
	filtering = false
	detail = 0
	sector = 1
	trace = tick
	sfx.play("scan",-2.8)
	queue_redraw()

func _entry(index: int, next := FileView.DATA) -> void:
	item = posmod(index,current_list().size())
	rotate_target = 0.0
	angular_speed = 0.0
	_switch_view(next)

func _filter(tag_id: int) -> void:
	filter_id = tag_id
	gallery.plugins = 0
	_entry(0)

func _active_filter() -> int:
	return int(hot.get_slice(":",1)) if hot.begins_with("filter:") else filter_cursor

func _select_filter(step: int) -> void:
	filter_cursor = posmod(_active_filter()+step,Pact.NAMES.size())
	hot = ""
	sfx.play("step",-3.0)
	queue_redraw()

func archive_back() -> bool:
	if filtering: return archive_act("filter")
	if file_view==FileView.DATA: return false
	_switch_view(FileView.DATA)
	return true

func archive_step(step: int) -> void:
	if filtering:
		_select_filter(step)
	elif file_view==FileView.GLOSSARY:
		topic = posmod(topic+step,ArchiveIndex.Topics.size())
		_switch_view(FileView.GLOSSARY)
	else: _entry(item+step)

func archive_press(key: Key) -> bool:
	if key==KEY_F and page=="plugins": return archive_act("filter")
	if filtering:
		match key:
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: _filter(_active_filter())
			KEY_UP: _select_filter(-2)
			KEY_DOWN: _select_filter(2)
			KEY_LEFT: _select_filter(-1)
			KEY_RIGHT: _select_filter(1)
			_: return false
		return true
	if key in [KEY_LEFT,KEY_RIGHT] and (file_view==FileView.GLOSSARY or page=="factions"):
		archive_step(-1 if key==KEY_LEFT else 1)
		return true
	if key in [KEY_PAGEUP,KEY_PAGEDOWN]: return archive_act("prev" if key==KEY_PAGEUP else "next")
	if key==KEY_TAB:
		if page=="enemies": return archive_act("next")
		return archive_act("glossary")
	if page=="enemies":
		if key>=KEY_1 and key<=KEY_3: return archive_act("chapter"+str(key-KEY_1))
		if key==KEY_SPACE: return archive_act("tactics")
	if key in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
		if sector>1: return archive_act("more")
		if file_view==FileView.GLOSSARY:
			archive_step(1)
			return true
		if page=="enemies": return archive_act("tactics")
	return false

func archive_act(id: String) -> bool:
	if id=="filter":
		if file_view==FileView.GLOSSARY: _switch_view(FileView.DATA)
		hot = ""
		filter_cursor = maxi(filter_id,0)
		filtering = not filtering
		sfx.play("iris",-3.0)
		trace = tick
	elif id=="clear_filter": _filter(-1)
	elif id.begins_with("filter:"): _filter(int(id.get_slice(":",1)))
	elif id.begins_with("badge:"): _cross_reference(int(id.get_slice(":",1)))
	elif id=="related": _cross_reference(item)
	elif id=="glossary": _switch_view(FileView.DATA if file_view==FileView.GLOSSARY else FileView.GLOSSARY)
	elif id=="terms": _switch_view(FileView.DATA if file_view==FileView.TERMS else FileView.TERMS)
	elif id in ["stacks-","stacks+","zero"]:
		stacks = 0 if id=="zero" else clampi(stacks+(25 if id=="stacks+" else -25),0,Pact.LAYER_CAP)
		sfx.play("tune",-2.0)
	elif id.begins_with("topic:"):
		topic = int(id.get_slice(":",1))
		_switch_view(FileView.GLOSSARY)
	elif id.begins_with("pick"): _entry(int(id.substr(4)))
	elif id.begins_with("chapter"): _entry(files.targets.find(Best.SECTIONS[int(id.right(1))][0]))
	elif id.begins_with("compare:"): _entry(int(id.get_slice(":",1)),FileView.COMPARE)
	elif id in ["prev","next"]:
		var step := 1 if id=="next" else -1
		if file_view==FileView.GLOSSARY:
			topic = ArchiveIndex.SIZE*posmod(topic/ArchiveIndex.SIZE+step,ArchiveIndex.pages(ArchiveIndex.Topics))
			_switch_view(FileView.GLOSSARY)
		else:
			var list := current_list()
			var total := ArchiveIndex.pages(list)
			if total>1:
				var block := posmod(ArchiveIndex.block(list,item)+step,total)
				_entry(ArchiveIndex.first(list,block))
	elif id in ["more","less"]:
		detail = posmod(detail+(1 if id=="more" else -1),sector)
		sfx.play("scan",-2.8)
	elif id in ["tactics","inspect"]:
		var key: String = files.targets[item]
		if not identified(key): return true
		if id=="inspect": inspect_enemy.emit(key)
		elif key in Enemy.BOSSES: _switch_view(FileView.DATA if file_view==FileView.PHASES else FileView.PHASES)
		elif file_view==FileView.MANEUVER: _switch_view(FileView.COMPARE)
		elif file_view==FileView.COMPARE: _switch_view(FileView.DATA)
		else: _switch_view(FileView.MANEUVER)
	else: return false
	queue_redraw()
	return true

func target_angle() -> float:
	if page in DB and file_view==FileView.GLOSSARY: return PI-(.183*(topic%ArchiveIndex.SIZE-3.5))
	return super()

func dossier() -> void:
	var glossary := file_view==FileView.GLOSSARY
	var all := ArchiveIndex.Topics if glossary else current_list()
	var key: Variant = current_list()[item]
	var selected := topic if glossary else item
	var block := ArchiveIndex.block(all,selected)
	var pages := ArchiveIndex.pages(all)
	var first := ArchiveIndex.first(all,block)
	var c:=hub+view*5.
	var count := ArchiveIndex.count(all,first)
	var memo:=int(key) if page=="plugins" else item+1
	var prefix:String={"plugins":"MOD","factions":"FAC","enemies":"TGT"}[page]
	var id:=prefix+"  /  %03d"%memo
	# Index slots follow the base of the optical drum.
	var caption: String = NAMES[page]
	if glossary: caption = "Glossary" if Copy.english else "飞行术语"
	label(335,267,caption,26,Lit,181.)
	for i in count:
		var j := first+i
		var idx:Variant=all[j]
		var a:=PI-.183*(i-3.5)
		var anchor:=hub+Vector2.from_angle(a)*(radius+85.)
		var y:=anchor.y
		var b:=anchor.x-32.
		var x:=139.
		var on:=selected==j
		var over:=area(Rect2(x-23,y-30,b-x+75,58),("topic:" if glossary else "pick")+str(j))
		var mix_:=.29 if on else (.107 if over else .025)
		var color:=Pale if on else (Lit if over else Color("99b5c8"))
		var g:=Color(iceblue,mix_)
		var u:=Color(Ice,.06 if on else .01)
		slab([x-10,y-24,b,y-24,b+19,y,b,y+24,x-10,y+24],[u,g,g,g,u])
		line(x-9,y+24,b,y+24,Color(Dim,.37 if on else .12))
		if on or over:
			dot(anchor,Ice,3.2)
			diamond(anchor,9,Ice,false)
			halo(anchor,41,35,Color(Ice,.41))
			line(x-11,y-20,x-11,y+20,Ice,3.)
			stroke([b,y-24,b+19,y,b,y+24],Color(Ice,.72),1.45)
		else:diamond(anchor,4.,Dim,false)
		var card := page=="plugins" and not glossary
		tag(x+4,y+6,"%03d"%(idx if card else j+1),18,Ice if on else Dim,-1,0,mono)
		var word: String = idx[int(Copy.english)][0] if glossary else entry_name(idx)
		var finish := b-2.0
		if card:
			finish = _card_marks(Modules.DATA[idx],b,y,on)
		elif page=="factions" and not glossary:
			var thresholds := str(Pact.FIRST[idx])
			if Pact.SECOND[idx]: thresholds += " / "+str(Pact.SECOND[idx])
			finish = b-69.
			tag(finish,y+6,thresholds,17,Lit if on else Dim,68.,2,mono)
		label(x+69,y+9,word,25,color,finish-x-69.)
	if pages>1:
		keycap(133,869,76,"‹","prev",false,31)
		keycap(381,869,76,"›","next",false,31)
	tag(213,872,"%02d   /   %02d"%[block+1,pages],20,Lit,162,1,mono)

	_archive_controls(key)
	tape_marks(696,934,243,memo)
	if filtering:
		_filter_panel(c)
		return
	if file_view==FileView.GLOSSARY:
		_glossary(c)
		return
	if page=="plugins" and key==ArchiveIndex.Run.TRANSFER:
		_transfer_chart(c)
	else: _scope(c,page,key,id,rotate_view)
	_readout(key,prefix,memo,all.size())

# Read the cargo and one-use markings without opening every module. Stored
# orders stay in cargo until use, unlike goods that trigger upon purchase.
func _card_marks(card: Dictionary, right: float, y: float, on: bool) -> float:
	var tone := Lit if on else Dim
	tag(right-37,y+6,Copy.ROMAN[card.tier],16,tone,39.,2,heavy)
	if card.get("instant",false) or card.get("stored",false):
		var usage := ("Stored" if Copy.english else "存放") if card.get("stored",false) else Copy.t("即时")
		label(right-101,y+6,usage,17,tone,65.,2)
		return right-108.
	if card.cargo:
		CardArt.cargo_mark(self,Vector2(right-48,y))
		return right-66.
	return right-39.

func _scope(c: Vector2, group: String, key: Variant, code: String, turn: float) -> void:
	reticle(c,121.)
	tag(c.x-140,c.y-165,code,16,Lit,280,1,mono)
	tag(c.x-140,c.y+180,"%03d°"%posmod(roundi(rad_to_deg(turn)),360),17,Ice,280,1,mono)
	specimen(group,key,c,.86,turn)
	for j in 7:
		var a:=PI*.5+turn+.043*(j-3.)
		draw_line(c+Vector2.from_angle(a)*186,c+Vector2.from_angle(a)*(197 if j==3 else 191),Ice if j==3 else Dim,1.22,true)

func _archive_controls(key: Variant) -> void:
	if file_view==FileView.GLOSSARY:
		keycap(133,938,324,"Return to files" if Copy.english else "返回档案","glossary",true,22)
		return
	if page=="plugins":
		var active_filter := filter_id>=0 and not filtering
		var caption := Copy.t("按阵营筛选") if not active_filter else Copy.t(Pact.NAMES[filter_id])
		if filtering: caption = Copy.t("收起筛选")
		keycap(133,938,210 if active_filter else 324,caption,"filter",filtering or active_filter,22)
		if active_filter: keycap(357,938,100,"All" if Copy.english else "全部","clear_filter",false,20)
		else:
			for i in 3:
				var span := 11.0-i*4.0
				line(182.-span,924.+i*6.,182.+span,924.+i*6.,Ice,2.3)
	elif page=="factions" and key not in [Pact.SEAT,Pact.SOLO]:
		keycap(133,938,68,"−","stacks-",false,25)
		keycap(212,938,166,("%d stacks" if Copy.english else "%d 层")%stacks,"zero",stacks>0,21)
		keycap(389,938,68,"+","stacks+",false,25)
	elif page=="enemies":
		for i in Best.SECTIONS.size():
			var title_: String = ["Base","Elite","Boss"][i] if Copy.english else Best.LABELS[i]
			keycap(133+i*111,938,102,title_,"chapter"+str(i),key in Best.SECTIONS[i],20)
	if page!="enemies":
		keycap(965,931,174,"Glossary" if Copy.english else "飞行术语","glossary",file_view==FileView.GLOSSARY,21)
	elif identified(key):
		keycap(965,931,174,"Full view" if Copy.english else "战术全屏","inspect",false,21)

func _filter_panel(c: Vector2) -> void:
	var selected := _active_filter()
	_scope(c,"factions",selected,"FAC   /   %03d"%(selected+1),rotate_view)
	tag(1172,253,"INDEX   /   FAC",18,Ice,312,0,mono)
	label(1172,306,Copy.t("按阵营筛选"),33,Frost,400.)
	tag(1544,302,"%02d   /   %02d"%[selected+1,Pact.NAMES.size()],18,Lit,193,2,mono)
	var k := 1.0 if prefs.steady else smoothstep(0.0,0.16,tick-trace)
	for t in Pact.NAMES.size():
		var x := 1172.0+(t%2)*292.0
		var y := 356.0+(t/2)*61.0
		var on := t==selected
		var enabled := t==filter_id
		var key_ := "filter:"+str(t)
		area(Rect2(x-4,y-30,278,57),key_)
		var col := Lit if enabled or on else Dim
		beam(Vector2(x,y),Vector2(x+273,y),51.0,Color(iceblue,(.31 if on else .08)*k),Color(iceblue,.01))
		rule(x,y+26,271,Color(Ice,.64 if on else .23))
		if on or enabled:
			line(x,y-23,x,y+23,col,3.0)
			if enabled: diamond(Vector2(x+256,y),4.5,PUNCH)
		draw_texture_rect(Badges[t],Rect2(x+12,y-19,38,38),false,Color(col,k))
		var title_ := Copy.t(Pact.NAMES[t])
		label(x+61,y+8,title_,Copy.fitted(F,title_,154,22),Color(Pale if on else Lit,k),154.)
		tag(x+214,y+6,"%02d"%files.by_faction[t].size(),18,col,35,2,mono)
	keycap(1172,939,568,Copy.t("全部插件"),"clear_filter",filter_id<0,22)

func _transfer_chart(c: Vector2) -> void:
	var pool := files.transfer_pool
	var name_ := Copy.t("可追加阵营")
	# Keep even the diagonal neighbours' square input areas disjoint.
	var reach := 190.0
	var hit := minf(64.0,floorf(sqrt(2.0)*reach*sin(PI/pool.size())))
	arc(c,reach,0,TAU,Color(Ice,.45))
	for i in pool.size():
		var t: int = pool[i]
		var a := TAU*i/pool.size()-PI*.5
		var p := c+Vector2.from_angle(a)*reach
		var lit := area(Rect2(p-Vector2.ONE*hit*.5,Vector2.ONE*hit),"badge:"+str(t))
		if lit: name_ = Copy.t(Pact.NAMES[t])
		dot(p,Ink,31.0)
		arc(p,31.0,0,TAU,Lit if lit else Line,2.0 if lit else 1.0)
		if lit: halo(p,67.,67.,Color(Ice,.41))
		draw_texture_rect(Badges[t],Rect2(p-Vector2.ONE*24,Vector2.ONE*48),false,Frost if lit else Lit)
	specimen("plugins",ArchiveIndex.Run.TRANSFER,c-Vector2(0,21),.42,rotate_view)
	label(c.x-106,c.y+72,name_,Copy.fitted(F,name_,212,23),Lit,212.,1)

const DATA_X := 1172.0

func _readout(key: Variant, prefix: String, memo: int, total: int) -> void:
	var x := DATA_X
	tag(x,260,"ARCHIVE   "+prefix+"   /   %03d"%memo,18,Ice,-1,0,mono)
	tag(x+367,260,"%03d  ·  %03d"%[item+1,total],17,Dim,201,2,mono)
	if page=="enemies" and not identified(key):
		label(x,333,"未识别目标",42,Pale,568.)
		label(x,383,Copy.t("已遭遇    %02d / %02d")%[flow.session.encounters().size() if flow else 0,total],23,Ice,568.)
		rule(x,408,568,Dim)
		label(x,497,"在航程中遇见这艘敌舰后解锁档案。",25,Lit,568.)
		label(x,607,"基础属性     /     待确认",23,Dim,568.)
		label(x,665,"作战技能     /     待确认",23,Dim,568.)
		return
	var action := ""
	var command := ""
	if page=="plugins":
		var card: Dictionary = Modules.DATA[key]
		label(x,331,entry_name(key),41,Pale,370.)
		var rank := ("Tier %s" if Copy.english else "%s 阶")%Copy.ROMAN[card.tier]
		label(x+377,324,rank+"   /   "+Copy.t(card.kind),22,Ice,191.,2)
		if card.tags.is_empty():
			var roll := "Roll 1 available faction" if Copy.english else "上架时随机获得一个未受限阵营"
			label(x,383,roll,22,Lit,339.)
		for j: int in card.tags.size():
			var t: int = card.tags[j]
			var b := x+168*j
			var lit := area(Rect2(b,347,162,52),"badge:"+str(t))
			if lit: beam(Vector2(b,373),Vector2(b+162,373),48.,Color(Ice,.19),Color(Ice,.01))
			draw_texture_rect(Badges[t],Rect2(b,355,35,35),false,Frost if lit else Lit)
			label(b+43,381,Pact.NAMES[t],21,Frost if lit else Lit,118.)
			if lit: rule(b,397,148,Ice)
		var use := CardText.usage(card)
		if use!="": label(x+345,381,use,20,Dim,223.,2)
		if files.has_terms(key):
			action = ("Module terms" if Copy.english else "插件术语") if file_view!=FileView.TERMS else "插件档案"
			command = "terms"
	elif page=="factions":
		label(x,331,entry_name(key),42,Pale,561.)
		var group := Copy.t("小阵营")
		if key<ArchiveIndex.FactionMethods.size():
			group = Copy.t("大阵营")+"    /    "+Copy.t(ArchiveIndex.FactionMethods[key])
		label(x,382,group,22,Lit,381.)
		if key not in [Pact.SEAT,Pact.SOLO]:
			var line_ := ("Preview   ×%d" if Copy.english else "预览    %d 层")%stacks
			label(x+389,382,line_,22,Dim,179.,2)
		action = ("Modules  %02d" if Copy.english else "关联插件   %02d")%files.by_faction[key].size()
		command = "related"
	else:
		_enemy_title(key)
		if key in Enemy.BOSSES:
			action = "招式与破招" if file_view==FileView.PHASES else "换相与强化"
		elif file_view==FileView.MANEUVER: action = "同类对照"
		elif file_view==FileView.COMPARE: action = "作战技能" if not Copy.english else "Attacks"
		else: action = "战术示意"
		command = "tactics"
	rule(x,413,568,Dim)
	if file_view==FileView.MANEUVER: _diagram(key)
	elif file_view==FileView.COMPARE: _compare(key)
	else: _details(key)
	_footer(action,command)

func _enemy_title(key: String) -> void:
	var data: Array = Enemy.ROWS[key]
	var x := DATA_X
	label(x,321,entry_name(key),39,Pale,380.)
	if key in Enemy.BOSSES:
		var changes := PackedStringArray()
		for v: float in Enemy.PHASES[key]: changes.append("%d%%"%roundi(v*100))
		label(x+361,313,Copy.t("换相耐久")+"   "+"  /  ".join(changes),20,Ice,207.,2)
	else:
		label(x+381,313,"Base stats" if Copy.english else "未计波次和苦难",19,Dim,187.,2)
	var cycle := Copy.t("分阶段") if key in Enemy.BOSSES else Copy.t("%.2f 秒")%(data[Enemy.INTERVAL]/60.0)
	var values := [str(data[Enemy.HP]),str(data[Enemy.DAMAGE]).trim_suffix(".0"),str(data[Enemy.RADIUS]),cycle]
	for i in 4:
		var px := x+146*i
		label(px,360,["耐久","基础伤害","半径","行动周期"][i],18,Dim,128.)
		label(px,394,values[i],25,Lit,128.)
		if i: line(px-21,350,px-21,390,Line)

func _details(key: Variant) -> void:
	var stamp := [page,key,file_view,stacks,topic,Copy.english]
	if stamp!=layout_stamp:
		layout_stamp = stamp
		var sections: Array
		if file_view==FileView.GLOSSARY: sections = ArchiveIndex.topic_file(topic)
		elif page=="plugins": sections = ArchiveIndex.module_file(key,file_view==FileView.TERMS)
		elif page=="factions": sections = ArchiveIndex.faction_file(key,stacks)
		else: sections = ArchiveIndex.enemy_file(key,file_view==FileView.PHASES)
		sheets = ArchiveIndex.paginate(sections,F)
	sector = sheets.size()
	detail = clampi(detail,0,sector-1)
	var fade := 1.0 if prefs.steady else smoothstep(0.0,.2,tick-trace)
	draw_set_transform(Vector2((1.-fade)*14,0))
	for row: Dictionary in sheets[detail]:
		var y: float = 459.0+row.y
		diamond(Vector2(DATA_X+6,y-9),5.1,Ice)
		label(DATA_X+25,y,row.label,23,Ice,530. if row.limit.is_empty() else 156.)
		if not row.limit.is_empty(): label(DATA_X+193,y,row.limit,19,Dim,375.,2)
		draw_multiline_string(F,Vector2(DATA_X,y+40),row.body,HORIZONTAL_ALIGNMENT_LEFT,ArchiveIndex.WIDTH,row.size,-1,Pale)
	draw_set_transform(Vector2.ZERO)

func _footer(action: String, command: String) -> void:
	if sector>1:
		keycap(1172,891,88,"‹","less")
		keycap(1653,891,88,"›","more")
		tag(1320,943,"%02d   /   %02d"%[detail+1,sector],17,Ice,280,1,mono)
	if not command.is_empty():
		keycap(1302,891,310,action,command,file_view!=FileView.DATA,22)
	elif sector<2:
		rule(DATA_X,880,568.,Color(Dim,.52))
		tag(DATA_X,906,"END    /    FILE",15,Dim,-1,0,mono)

func _glossary(c: Vector2) -> void:
	var total := ArchiveIndex.Topics.size()
	reticle(c,121.)
	tag(c.x-142,c.y-82,"LEXICON    /    AG",16,Lit,284.,1,mono)
	tag(c.x-145,c.y+31,"%02d"%(topic+1),88,Pale,290.,1,heavy)
	tag(c.x-140,c.y+99,"OF    %02d"%total,17,Ice,280.,1,mono)
	tag(DATA_X,262,"FLIGHT   /   GLOSSARY",18,Ice,-1,0,mono)
	label(DATA_X,341,ArchiveIndex.Topics[topic][int(Copy.english)][0],42,Pale,568.)
	rule(DATA_X,413,568,Dim)
	_details(topic)
	_footer("Next topic" if Copy.english else "下一术语","topic:"+str(posmod(topic+1,total)))

func _diagram(key: String) -> void:
	label(DATA_X,467,"战术示意",26,Ice,568.)
	draw_set_transform(Vector2(DATA_X,503),0,Vector2.ONE*(568.0/Tactics.FIELD.size.x))
	tactic.diagram(self,key,0.0 if prefs.steady else tick)
	draw_set_transform(Vector2.ZERO)
	for i in 3:
		var x := DATA_X+179*i
		dot(Vector2(x+4,731),[Tactics.COOL,Tactics.HOT,Tactics.BRIGHT][i],4.5)
		label(x+21,738,["我舰","威胁","目标"][i],19,Lit,142.)
	label(DATA_X,814,Best.Files.cue(key),24,Pale,568.)

func _compare(key: String) -> void:
	var same: String = Enemy.NORMAL if key in Enemy.NORMAL else Enemy.ELITE
	var known := []
	var hp := 1.0
	var power_ := 1.0
	for k in same:
		if not identified(k): continue
		known.append(k)
		var row: Array = Enemy.ROWS[k]
		hp = maxf(hp,row[Enemy.HP])
		power_ = maxf(power_,row[Enemy.DAMAGE])
	label(DATA_X,466,"仅比较已遭遇的敌舰" if known.size()>1 else "尚无其他同类记录",20,Dim,548.)
	label(DATA_X+240,509,"耐久",19,Ice,135.)
	label(DATA_X+431,509,"基础伤害",19,Pale,135.)
	for i in known.size():
		var k: String = known[i]
		var y := 542.0+i*40.0
		var idx := files.targets.find(k)
		var over := area(Rect2(DATA_X,y-21,568.,39.),"compare:"+str(idx))
		if k==key or over:
			beam(Vector2(DATA_X,y),Vector2(DATA_X+568,y),37.,Color(Ice,.22),Color(Ice,.02))
		var row: Array = Enemy.ROWS[k]
		label(DATA_X+8,y+7,entry_name(k),21,Pale if k==key else Lit,195.)
		line(DATA_X+240,y,DATA_X+240+95*row[Enemy.HP]/hp,y,Ice,5.)
		line(DATA_X+431,y,DATA_X+431+79*row[Enemy.DAMAGE]/power_,y,Pale,5.)
		tag(DATA_X+339,y+6,str(row[Enemy.HP]),18,Lit,46.,2,mono)
		tag(DATA_X+514,y+6,str(row[Enemy.DAMAGE]).trim_suffix(".0"),18,Pale,51.,2,mono)
