extends "ArchiveScreen.gd"
const CampaignText := preload("res://src/ui/CampaignText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const P := preload("res://src/build/Pacts.gd")
var art := preload("res://src/ui/ModuleArt.gd").new()
const D := preload("res://src/build/Modules.gd").DATA
const Ordeals := preload("res://src/campaign/Ordeals.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const Emblem := preload("../bridge/TrialFormation.gd").Emblem
const Lens := preload("../port/Projection.gd")
const Defense := preload("../DefenseDial.gd")
const Contact := preload("res://src/coop/BossContact.gd")
const HUB := Vector2(1170,485)
const Portrait := preload("Bestiary.gd")
const Art := preload("res://src/render/FleetArt.gd")
const Pennant := preload("res://src/ui/StrategyMarks.gd")
const TEAM_TABS := [Msg.clear_records_loadout,Msg.clear_records_stacks,Msg.clear_records_crew]
const TABS := [Msg.clear_records_loadout,Msg.clear_records_stacks,Msg.clear_records_ordeals]
const TRIAL_TABS := [Msg.ace_battle,Msg.clear_records_loadout,Msg.clear_records_stacks,Msg.ace_list]
const PER_PAGE := 6

# Only for reading clear reports. Resuming a voyage uses the live loadout rules.
const RETIRED := {9:{"name":Msg.clear_records_next_manifest,"tier":1,"tags":[12, 16]},
	12:{"name":Msg.clear_records_bulkhead_sight,"tier":3,"tags":[5, 6]},
	21:{"name":Msg.clear_records_berth_trace,"tier":1,"tags":[15]},
	102:{"name":Msg.clear_records_close_call,"tier":1,"tags":[11]},
	152:{"name":Msg.clear_records_draw_radar,"tier":4,"tags":[12]},
	13:{"name":Msg.clear_records_cold_vault,"tier":1,"tags":[13,16]},
	17:{"name":Msg.clear_records_fire_net,"tier":2,"tags":[9]},
	25:{"name":Msg.clear_records_mimic_plate,"tier":2,"tags":[8,10]},
	27:{"name":Msg.clear_records_time_petal,"tier":2,"tags":[2,11]},
	49:{"name":Msg.clear_records_star_lock,"tier":4,"tags":[6,12]},
	94:{"name":Msg.clear_records_deep_sea,"tier":4,"tags":[14,10]},
	111:{"name":Msg.clear_records_silver_sail,"tier":3,"tags":[9,11]}}
const PRIOR_TAGS := {3:[2,7], 5:[4,11], 6:[5,14], 7:[12,7], 10:[3,9,11], 18:[8,10], 20:[1,11], 21:[12,15], 22:[13,16], 23:[11,10], 24:[5,17,6], 26:[13,15], 29:[14,11], 30:[5,6], 31:[10,11], 34:[3,7], 35:[4,11], 37:[7,13], 38:[2,7], 39:[4,11], 40:[12,13], 41:[17,10,7], 45:[5,10], 47:[1,16], 48:[2,11], 50:[11,13], 51:[5,6], 52:[2,7,10], 53:[1,11], 55:[3,6], 56:[10,11], 57:[8,15], 59:[12,6], 60:[4,11], 62:[0,10,12], 63:[1,11], 64:[2,7], 67:[5,6], 68:[0,10], 69:[1,11], 70:[13,16], 71:[3,9,13], 72:[0,10,13], 73:[15,16], 74:[17,7], 77:[3,6], 78:[4,9], 79:[5,10], 80:[0,11], 81:[8,13], 82:[16,14], 83:[7,16], 86:[8,11], 87:[11,10], 88:[2,7], 89:[5,6], 91:[1,11], 92:[0,10], 93:[4,9], 95:[2,10], 96:[0,6], 97:[4,9], 100:[8,11], 102:[8,11], 103:[2,7,10], 104:[3,6,9], 105:[4,9,11], 106:[5,10], 107:[0,10], 109:[2,10,6], 110:[8,10], 112:[14,16], 114:[1,11], 115:[14,16], 116:[3,9], 117:[9,11], 118:[14,16], 119:[14,10], 120:[4,9,6], 123:[13], 126:[6,7], 128:[0,11], 129:[4,9]}
const LEGACY_TAGS := {
	15:[7,6], 17:[9,17], 36:[12,6], 38:[2,7,6], 41:[17,10],
	58:[12,13], 84:[11,17], 101:[0,10], 114:[1,11,15],
}

class LegacyPacts extends P:
	func count_for(i: int) -> int:
		return pieces[i]

	func required(i: int, promotion := false) -> int:
		if i==SEAT and not promotion: return 2
		return super.required(i,promotion)-int(i<6 and pieces[SEAT]>=2)

var selected := 0
var page := 0
var section := 0
var mode: int = Run.Mode.STANDARD
var route: Array[Art] = []
var _portraits := 0
var vessel: Lens
var accents: Dictionary = {}
var settling := 0.

func _ready() -> void:
	super()
	for i in Stats.BOSSES.size():
		var ship := Contact.new()
		ship.hide()
		add_child(ship)
		route.append(ship)

func open(kind: int = Run.Mode.STANDARD) -> void:
	mode = kind
	accents.clear()
	super()
	select(0)
	if not vessel and not list().is_empty():
		vessel = Lens.new()
		add_child(vessel)
		vessel.hide()

func list() -> Array:
	return flow.session.profile(mode).reports()

func select(i: int) -> void:
	settling = 1. if glass.steady else 0.
	selected = clampi(i,0,maxi(0,list().size()-1))
	page = 0
	section = 0
	queue_redraw()

func current() -> Dictionary:
	return list()[selected]

static func legacy_build(record: Dictionary, build: Dictionary) -> bool:
	return record.get("version","") in ["0.7.1","0.8.0"] and not build.has("honor_mask")

static func prior_catalog(kind: int, record: Dictionary) -> bool:
	# Expeditions never choose a strategy, even with the current catalogue.
	if kind==Run.Mode.SURVIVAL: return record.get("version")=="0.9.2"
	return not record.has("strategy")

static func report_pacts(build: Dictionary, legacy: bool) -> P:
	var p := LegacyPacts.new() if legacy else P.new()
	p.pieces = build.pieces
	p.honor_mask = build.get("honor_mask",0x3f)
	return p

static func report_badges(printed: Array, added: Array) -> Array:
	# A later card revision may already include a badge that was added
	# manually in the recorded voyage. Keep the printed order and one icon.
	var badges := printed.duplicate()
	for tag: int in added:
		if tag not in badges: badges.append(tag)
	return badges

static func report_card(n: int, legacy: bool,prior := false) -> Dictionary:
	var source: Dictionary = RETIRED[n] if RETIRED.has(n) else D[n]
	if not legacy and not prior: return source
	var card := source.duplicate()
	card.tags = PRIOR_TAGS.get(n,card.tags)
	if n==82: card.tier = 6
	if legacy:
		card.tags = LEGACY_TAGS.get(n,card.tags)
		if n==28: card.tier = 2
	return card

func pages() -> int:
	if mode==Run.Mode.RUSH and not list().is_empty(): return 1+current().get("previous",[]).size()
	return 1

func choose(action: String) -> void:
	if list().is_empty(): return
	var j := action.get_slice(" ",1).to_int()
	match action.get_slice(" ",0):
		"select":
			if j!=selected: select(j)
		"panel":
			if j==section or j<0 or j>=_tabs(): return
			if mode==Run.Mode.RUSH and j==3:
				flow.contracts.inspect_run(current().contracts,current().risk)
				return
			section = j
			page = 0
		"page":
			page = clampi(page+j,0,pages()-1)
	settling = 1. if glass.steady else 0.
	if flow: flow.lab.audio.notify("ui_page")
	queue_redraw()

func _tabs() -> int:
	if mode==Run.Mode.RUSH:
		if not current().has("build"): return 0
		return TRIAL_TABS.size()
	if mode==Run.Mode.SURVIVAL: return 2 if list()[selected].has("build") else 0
	return TEAM_TABS.size() if list()[selected].has("team") else TABS.size()

func key_pressed(key: Key) -> void:
	if list().is_empty(): return
	match key:
		KEY_UP,KEY_DOWN:
			if list().size()>1: select(posmod(selected+(1 if key==KEY_DOWN else -1),list().size()))
		KEY_LEFT,KEY_RIGHT:
			if mode==Run.Mode.RUSH and pages()>1 and section==0: choose("page 1" if key==KEY_RIGHT else "page -1")
			elif mode==Run.Mode.RUSH and _tabs()>1: choose("panel %d"%posmod(section+(1 if key==KEY_RIGHT else -1),3))
			elif _tabs()>1: choose("panel %d"%posmod(section+(1 if key==KEY_RIGHT else -1),_tabs()))
		KEY_TAB:
			if mode==Run.Mode.RUSH and _tabs()>1: choose("panel %d"%((section+1)%3))
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
			if mode==Run.Mode.RUSH: choose("panel 3")
		KEY_PAGEUP,KEY_PAGEDOWN: choose("page 1" if key==KEY_PAGEDOWN else "page -1")

# Keep the original label on completed runs, including retired levels.
static func _level(item: Dictionary) -> String:
	var level: int = item.get("difficulty",Run.Voyage.HARD)
	if level==3: return Msg.voyage_extreme
	if level==4: return Msg.voyage_ace
	return Run.Voyage.LEVELS[clampi(level,Run.Voyage.EASY,Run.Voyage.HARD)]

static func _round(item: Dictionary) -> int:
	# The last boss may have ended the streak. A round contains at most one loss.
	return maxi(0,item.cleared-item.order.size()+1)/Stats.BOSSES.size()+1

# Added emblems stay with their name when a heavily modified module wraps.
static func tag_layout(words: PackedStringArray,span := 489) -> Dictionary:
	var points := PackedVector2Array()
	for font_size: int in [20,17,16,15,14,13,12]:
		points.clear()
		var x := 0.0
		var row := 0
		for word in words:
			var width := EffectText.text_width(word,font_size)
			if x+width>span:
				x = 0.0
				row += 1
			points.append(Vector2(x,row*21))
			x += width+font_size*0.8
		if row==0 or (row==1 and font_size<=17):
			return {"points":points,"size":font_size,"double":row>0}
	return {"points":points,"size":12,"double":true}


func _process(delta: float) -> void:
	if not visible: return
	super(delta)
	settling = 1. if glass.steady else minf(1.,settling+delta*4.6)

func _draw() -> void:
	if not visible: return
	_portraits = 0
	var history := list()
	var show_fit := section==(1 if mode==Run.Mode.RUSH else 0)
	if vessel and (not show_fit or history.is_empty() or not history[selected].has("build")): vessel.hide()
	background(Msg.clear_records_records if mode==Run.Mode.STANDARD else Run.Voyage.ROUTES[mode])
	if history.is_empty(): _empty()
	else:
		_history(history)
		_record(history[selected],history[0])
	for i in range(_portraits,route.size()): route[i].hide()
	draw_set_transform(Vector2.ZERO)

func _empty() -> void:
	var mid := Vector2(960,445)
	glass.sight(mid,146.,COOL,-.74+glass.time*.12)
	glass.arc(mid,103.,0.,TAU,Color(COOL,.28))
	for n in 3:
		var a := .76+n*TAU/3.
		var p := mid+Vector2.from_angle(a)*103.
		glass.dot(p,4.3,COOL)
		glass.line(mid+(p-mid)*.21,p,Color(COOL,.33))
	glass.seal(mid,"bans",COOL)
	var caption := Msg.clear_records_no_runs_yet if mode in [Run.Mode.SURVIVAL,Run.Mode.RUSH] else Msg.clear_records_no_clears_yet
	glass.title(Vector2(402,705),caption,39,1116.,WHITE,UI.MID)

func _sigil(i: int,item: Dictionary) -> Emblem:
	if not accents.has(i):
		var fit: Dictionary = item.build
		accents[i] = Emblem.new(fit,report_pacts(fit,legacy_build(item,fit)))
	return accents[i]

func _plan(item: Dictionary) -> String:
	var plan: int = item.get("strategy",0)
	return Run.Strategy.CARDS[plan].name if Run.Strategy.valid(plan) else Msg.clear_records_main_run

func _solo_sigil(saved: Dictionary) -> void:
	var badge := _sigil(0,saved)
	var center := Vector2(265.,429.)
	var tone := COOL
	if badge.lead>=0: tone = Color(EffectText.ACCENT[badge.lead]).lerp(WHITE,.3)
	glass.sight(center,128.,tone,-.75+glass.time*.086)
	if badge.lead>=0:
		glass.badge(badge.lead,center,156.)
	else: glass.seal(center,"strategy",tone)
	var name: String = P.NAMES[badge.lead] if badge.lead>=0 else _plan(saved)
	glass.title(Vector2(70,630),name,37,390.,WHITE,UI.MID)
	glass.write(Vector2(70,691),L.msg("build_panel_stacks")%badge.total,28,390.,tone,UI.MID)
	var span := minf(51.,337./maxi(1,badge.protocols.size()))
	for j in badge.protocols.size():
		var p := Vector2(265.+(j-(badge.protocols.size()-1)*.5)*span,770.)
		glass.badge(badge.protocols[j],p,minf(40.,span*.91))
	if saved.has("team"):
		glass.write(Vector2(70,844),Msg.clear_records_co_op_clear,24,390.,MINT,UI.MID)

func _constellation(build: Dictionary,pacts: P,order: Array[int]) -> void:
	var cols := order.size() if order.size()<4 else ceili(order.size()*.5)
	var rows := 1 if order.size()<4 else 2
	for i in order.size():
		var id := order[i]
		var row := floori(i/float(cols))
		var k := i%cols
		var count := mini(cols,order.size()-row*cols)
		var span := 404. if rows==1 else 373.
		var x := 1174.+span*(k-(count-1)*.5)
		var y := 460.-49.*sin(k*PI/maxi(1,count-1)) if rows==1 else 341.+309.*row
		var p := Vector2(x,y)
		var r := 117. if rows==1 else 86.
		var tone := Color(EffectText.ACCENT[id]).lerp(WHITE,.27)
		glass.sight(p,r,tone,-.68+glass.time*.09+.3*i)
		glass.badge(id,p,r*1.19)
		if pacts.advanced(id): glass.seal(p+Vector2(.76,-.68)*r,"up",GOLD)
		glass.module_title(p+Vector2(-164.,r+50.),P.NAMES[id],31,328.,WHITE,UI.MID)
		var label := L.msg("build_panel_stacks")%build.layers[id] if id not in [P.SOLO,P.SEAT] else Msg.training_desk_fixed
		glass.write(p+Vector2(-164.,r+98.),label,27,328.,tone,UI.MID)

func _history(history: Array) -> void:
	var first := selected-selected%PER_PAGE
	var count := mini(history.size()-first,PER_PAGE)
	var classic := mode not in [Run.Mode.RUSH,Run.Mode.SURVIVAL]
	var pitch := minf(141.,683./count)
	if classic:
		glass.write(Vector2(99,154),L.msg("clear_records_total_clears")%history.size(),22,356.,DIM)
		if history.size()==1:
			_solo_sigil(history[0])
			return
	elif mode==Run.Mode.RUSH:
		var archive: Variant = flow.session.profile(mode)
		glass.write(Vector2(99,154),Msg.ace_best,22,254.,UI.GOLD)
		glass.num(Vector2(364,154),str(archive.best_risk) if archive.best_risk>=0 else "–",28,86.,GOLD,UI.RIGHT)
		glass.write(Vector2(99,195),Msg.ace_collection,21,226.,DIM)
		glass.num(Vector2(321,195),"%d / %d"%[archive.trial_collection.size(),Run.BossRush.Rules.tier_count()],23,129.,WHITE,UI.RIGHT)
	for j in count:
		var i := first+j
		var item: Dictionary = history[i]
		var on := selected==i
		var spread := j/float(maxi(1,count-1))
		var x := 123.-49.*sin(spread*PI)
		var y := 255.+j*pitch+minf(123.,(6.-count)*27.)
		if not classic: y += 25.
		var b := Rect2(x-31.,y-53.,408.,106.)
		var over := i!=selected and hot(b,"select %d"%i)
		var pin := Vector2(x+31.,y)
		var badge := -1
		var short := ""
		var caption := ""
		if classic:
			var sigil := _sigil(i,item)
			badge = sigil.lead
			short = L.msg("build_panel_stacks")%sigil.total
			caption = _plan(item)
		elif mode==Run.Mode.RUSH:
			caption = L.msg("mode_panel_streak")%item.cleared
			short = Stats.caption(item.boss)
			if item.has("risk"):
				short = caption
				caption = L.fmt(Msg.ace_grade,[item.risk])
				if item.has("build"): badge = _sigil(i,item).lead
		else:
			caption = L.msg("clear_records_waves_cleared")%item.cleared
			short = L.t(_level(item))
			if item.has("build"): badge = _sigil(i,item).lead
		var tone := COOL if badge<0 else Color(EffectText.ACCENT[badge]).lerp(WHITE,.22)
		var radius := 45. if on else (40. if over else 36.)
		if on or over:
			glass.halo(pin,106.,98.,Color(tone,.19))
			glass.beam(pin,pin+Vector2(338,0),75,Color(tone,.127),Color(tone,0.))
			glass.arc(pin,radius+6.,2.07,3.58,tone,2.)
			glass.spark(pin+Vector2.from_angle(3.58)*(radius+6.),tone,.82)
		glass.arc(pin,radius,0.,TAU,Color(tone,.93 if on else .38),1.5)
		if badge>=0: glass.badge(badge,pin,radius*1.34,1. if on else .83)
		elif classic and Run.Strategy.valid(item.get("strategy",0)):
			_strategy(item.strategy,pin,radius*1.45,item.get("frame",0))
		else: glass.num(pin-Vector2(42,-11),"%02d"%(i+1),31,84.,tone,UI.MID)
		glass.module_title(pin+Vector2(78,-3),caption,29 if on else 26,268.,WHITE if on or over else UI.PALE)
		glass.write(pin+Vector2(78,32),short,22,169.,tone if on else DIM)
		if item.get("trial_clear",false): glass.write(pin+Vector2(242.,32.),Msg.ace_cleared,20,106.,GOLD)
		if item.has("team"): glass.write(pin+Vector2(244.,32.),Msg.clear_records_multiplayer,20,105.,MINT)
	if history.size()>PER_PAGE:
		if first>0: page_arrow(Vector2(113,943),"select %d"%(first-PER_PAGE),-1)
		var groups := ceili(history.size()/float(PER_PAGE))
		glass.num(Vector2(177,954),"%02d   /   %02d"%[floori(first/float(PER_PAGE))+1,groups],30,175.,WHITE,UI.MID)
		if first+PER_PAGE<history.size(): page_arrow(Vector2(412,943),"select %d"%(first+PER_PAGE),1)

func _record(saved: Dictionary,latest: Dictionary) -> void:
	var tabs: Array = TEAM_TABS if saved.has("team") else TABS
	if mode==Run.Mode.RUSH: tabs = TRIAL_TABS
	var count := _tabs()
	var pitch := 254. if mode==Run.Mode.RUSH else 284.
	var start := 1131.-pitch*count*.5 if mode==Run.Mode.RUSH else 1163.-pitch*count*.5
	for i in count:
		var b := Rect2(start+pitch*i,29.,pitch-5.,86.)
		glass.tab(b,tabs[i],section==i,hot(b,"panel %d"%i),31)
	if mode==Run.Mode.RUSH:
		if section==0: _trial(saved,latest.best)
		else:
			glass.title(Vector2(578.,195.),L.fmt(Msg.ace_risk_line,[saved.risk,saved.contracts.size()]),32,1200.,WHITE,UI.MID)
			if section==1 and _modules(saved.build,false,prior_catalog(mode,saved)): return
			if section==2: _factions(saved.build,false)
			glass.write(Vector2(614,957),_plan(saved),24,500.,COOL)
			glass.write(Vector2(1134,957),saved.get("cleared_at",saved.date),23,625.,GOLD,UI.RIGHT)
		return
	if mode==Run.Mode.SURVIVAL:
		_expedition(saved,latest.best)
		if not saved.has("build"): return
	else: _route(saved)
	var legacy := legacy_build(saved,saved.build)
	var prior := prior_catalog(mode,saved)
	match section:
		0:
			if _modules(saved.build,legacy,prior): return
		1: _factions(saved.build,legacy)
		2:
			if saved.has("team"): _crew(saved)
			else: _contracts(saved,legacy,prior)
	if mode!=Run.Mode.SURVIVAL: _summary(saved)
	else: _totals(saved)

func _strategy(id: int,p: Vector2,span: float,frame: int) -> void:
	if not Run.Strategy.valid(id): return
	var tint := Pennant.color(id).lerp(WHITE,.39)
	var edge := GOLD if frame else tint
	glass.arc(p,span*.67,-.76,4.81,Color(edge,.46),1.7)
	draw_texture_rect(Pennant.seal(id),Rect2(p-Vector2.ONE*span*.5,Vector2.ONE*span),false,tint)

func _summary(saved: Dictionary) -> void:
	var tone := COOL
	var plan: int = saved.get("strategy",0)
	_strategy(plan,Vector2(604,182),61.,saved.get("frame",0))
	if Run.Strategy.valid(plan): tone = Pennant.color(plan).lerp(WHITE,.39)
	glass.title(Vector2(672,199),_plan(saved),38,304.,tone)
	var captions := [Msg.instruments_damage_dealt,Msg.clear_records_taken,Msg.clear_records_rescues]
	var values := [str(saved.dealt),"%.1f"%saved.taken,str(saved.get("rescues",0))]
	if saved.has("team"):
		captions[0] = Msg.clear_records_final_boss_damage
		captions[1] = Msg.clear_records_crew_size
		values[1] = str(saved.team.size())
		for member: Dictionary in saved.team:
			if member.self: values[0] = str(member.damage)
	for j in 3:
		var x := 1095.+j*273.
		if j==2 and saved.has("defense"):
			Defense.beacon(self,Vector2(x+34.,182),MINT,1.78)
			glass.num(Vector2(x+78.,199),str(saved.defense),48,110.,WHITE)
		else:
			glass.write(Vector2(x,165),captions[j],21,254.,DIM)
			glass.num(Vector2(x,211),values[j],39,244.,WHITE)

func _portrait(key: String,p: Vector2,radius: float,hue: Color) -> void:
	var ship := route[_portraits]
	_portraits += 1
	var box: Rect2 = Portrait.FOOTPRINT[key]
	glass.halo(p,radius*2.1,radius*2.06,Color(hue,.15))
	glass.arc(p,radius,-.56,5.4,Color(hue,.46),1.35)
	glass.arc(p,radius+4.,2.17,3.41,Color(hue,.8),1.7)
	ship.rotation = Portrait.ROTATE[key]
	ship.scale = Vector2.ONE*radius*1.68/maxf(box.size.x,box.size.y)
	ship.position = offset+p-box.get_center()*ship.scale
	ship.material.set_shader_parameter("line_phase",glass.time)
	ship.material.set_shader_parameter("scan_center",get_global_transform()*(offset+p))
	ship.set_preview(key)
	ship.show()

func _route(saved: Dictionary) -> void:
	var prev := Vector2.ZERO
	for i in mini(Run.Voyage.BOSS.size(),saved.bosses.size()):
		var key: String = saved.bosses[i]
		var p := Vector2(611.+i*334.,941.+sin(i*PI/3.)*32.)
		var tone := GOLD if i==3 else COOL
		if i: glass.beam(prev+Vector2(241,0),p-Vector2(61,0),1.35,Color(tone,.08),Color(tone,.51))
		_portrait(key,p,51.,tone)
		glass.write(p+Vector2(75,-9),L.msg("build_panel_wave")%Run.Voyage.BOSS[i],21,195.,DIM)
		glass.module_title(p+Vector2(75,29),Stats.ROWS[key][0],27,183.,tone if i==3 else UI.PALE)
		prev = p

func _modules(build: Dictionary,legacy: bool,prior: bool) -> bool:
	if not vessel: return false
	var phase := smoothstep(0.,1.,settling)
	var hover := -1
	var places := [Vector2(757,289),Vector2(707,532),Vector2(1636,315),Vector2(1587,549)]
	# The archived build is read-only. Its attachment points and optics
	# are those of the port model, with no live inventory or drag state.
	var picked := -1
	for i in 8:
		var pin: Vector2 = places[i>>1]+Vector2((i%2-.5)*174.,86.)
		if Rect2(pin-Vector2(83.,58.),Vector2(166.,149.)).has_point(pointer) and not build.slots[i].is_empty():
			hover = i
			picked = i>>1
	var center := HUB+glass.sky.gaze*7.
	vessel.position = offset+center
	vessel.rotation = .69+.12*(1.-phase)+glass.sky.gaze.x*.029
	vessel.scale = Vector2.ONE*(4.83-.27*(1.-phase))
	vessel.modulate.a = .43+.57*phase
	vessel.expose(glass.time,1.,picked,.73 if picked>=0 else 0.,glass.sky.gaze)
	vessel.show()
	for part in 4:
		var p: Vector2 = places[part]
		var point := vessel.anchor(part)-offset
		var side := 1. if part<2 else -1.
		var elbow := p+Vector2(side*160.,0.)
		var tone := GOLD if picked==part else COOL
		var shaft := Color(tone,.87 if picked==part else .53)
		var arm := point.direction_to(elbow)
		glass.line(p+Vector2(64.*side,0),elbow,shaft)
		glass.line(elbow,point+arm*12.,Color(UI.DEEP,.88),4.1)
		glass.line(elbow,point+arm*12.,shaft)
		glass.dot(point,11.,Color(UI.DEEP,.78))
		glass.arc(point,10.,0.,TAU,tone,1.7)
		glass.dot(point,3.4,tone)
		glass.title(p+Vector2(-62.,10),Run.PART[part],30,124.,WHITE,UI.MID)
		for j in 2:
			var slot := part*2+j
			var at := p+Vector2((j-.5)*174.,86.)
			_module(at,build.slots[slot],legacy,prior,hover==slot,false)
	if mode!=Run.Mode.SURVIVAL:
		var cargo_hover := _cargo(build.cargo,legacy,prior)
		if cargo_hover>=0: hover = cargo_hover+8
	if hover>=0:
		var socket: Dictionary = build.slots[hover] if hover<8 else build.cargo[hover-8]
		_module_info(socket,legacy,prior,report_pacts(build,legacy))
	return hover>=0

func _module(at: Vector2,slot: Dictionary,legacy: bool,prior: bool,over: bool,compact: bool) -> void:
	if slot.is_empty():
		glass.line(at-Vector2(15,0),at+Vector2(15,0),Color(DIM,.45),2.)
		return
	var card := report_card(slot.id,legacy,prior)
	var tags := report_badges(card.tags,slot.get("added",[]))
	var tone := art.fleet(tags,art.NEUTRAL)
	var side := 71. if compact else 97.
	if over: side += 6.
	glass.halo(at,side*1.09,side*1.02,Color(tone,.3 if over else .12))
	art.paint(self,offset,slot.id,at,side,tags,card.tier)
	if over: glass.arc(at,side*.6,-.64,4.75,COOL,1.8)
	if slot.elite: glass.seal(at+Vector2(-.46,.39)*side,"up",GOLD)
	if compact: return
	art.Marks.rank(self,card.tier,at+Vector2(67,-32),19.)
	glass.module_title(at+Vector2(-84.,80.),card.name,23,168.,GOLD if slot.elite else WHITE,UI.MID)
	if tags.is_empty(): return
	var span := minf(30.,139./tags.size())
	for j in tags.size():
		var q := at+Vector2((j-(tags.size()-1)*.5)*span,105.)
		glass.badge(tags[j],q,minf(26.,span),.89)
		if j>=card.tags.size(): glass.dot(q+Vector2(10,-8),2.7,MINT)

func _cargo(cargo: Array,legacy: bool,prior: bool) -> int:
	var count := cargo.size()-cargo.count({})
	glass.write(Vector2(579,815),Msg.dock_run_cargo,25,124.,UI.PALE)
	glass.num(Vector2(708,817),"%d / %d"%[count,cargo.size()],27,99.,DIM)
	var hover := -1
	for i in cargo.size():
		var p := Vector2(870.+i*102.,806.-sin(i*PI/9.)*13.)
		var over := Rect2(p-Vector2(47,46),Vector2(94,92)).has_point(pointer)
		if over and not cargo[i].is_empty(): hover = i
		_module(p,cargo[i],legacy,prior,over,true)
	return hover

func _module_info(slot: Dictionary,legacy: bool,prior: bool,pacts: P) -> void:
	var card := report_card(slot.id,legacy,prior)
	var badges := report_badges(card.tags,slot.get("added",[]))
	var words := PackedStringArray()
	for j in badges.size():
		words.append(("+" if j>=card.tags.size() else "")+L.t(P.NAMES[badges[j]]))
	var at := Vector2(562.,186.)
	art.paint(self,offset,slot.id,at+Vector2(57,0),85.,badges,card.tier)
	glass.module_title(at+Vector2(135.,-3),card.name,32,409.,GOLD if slot.elite else WHITE)
	var tag := L.msg("clear_records_tier_module")%L.ROMAN[card.tier]
	if slot.elite: tag += "    "+L.t(Msg.build_panel_elite)
	glass.write(at+Vector2(135.,33.),tag,21,370.,DIM)
	var layout := tag_layout(words,689)
	for j in badges.size():
		var t: int = badges[j]
		var pos: Vector2 = at+Vector2(549.,3. if layout.double else 8.)+layout.points[j]
		glass.write(pos,words[j],layout.size,684.-layout.points[j].x,Color(EffectText.ACCENT[t]) if pacts.active(t) else DIM)

func _factions(build: Dictionary,legacy: bool) -> void:
	var pacts := report_pacts(build,legacy)
	var order: Array[int] = []
	for i in P.NAMES.size():
		if mode!=Run.Mode.SURVIVAL or pacts.active(i): order.append(i)
	if order.is_empty():
		glass.title(HUB-Vector2(448,0),Msg.build_panel_no_active_factions,31,896.,DIM,UI.MID)
		return
	if mode==Run.Mode.SURVIVAL and order.size()<=6:
		_constellation(build,pacts,order)
		return
	var rows := ceili(order.size()/3.)
	for index in order.size():
		var i := order[index]
		var j := floori(index/3.0)
		var column := index%3
		var pivot := Vector2(591.+column*434.,318.+(6-rows)*46.+93.*j-24.*(column%2))
		pivot.x += 24.*sin(j*PI/5.)+17.*(1.-settling)
		var enabled := pacts.active(i)
		var lit := Rect2(pivot-Vector2(46,41),Vector2(397,83)).has_point(pointer)
		var tone := Color(EffectText.ACCENT[i]).lerp(WHITE,.23)
		var level: int = build.layers[i]
		var count := pacts.count_for(i)
		var show_data := enabled or lit or level>0 or count>0
		var ink := tone if enabled else (DIM if show_data else UI.SOFT)
		var radius := 36. if enabled or lit else 29.
		if enabled or lit:
			glass.halo(pivot,radius*2.46,radius*2.24,Color(ink,.21))
			glass.beam(pivot,pivot+Vector2(354,0),55.,Color(ink,.093),Color(ink,0.))
		glass.arc(pivot,radius,0.,TAU,Color(ink,.86 if enabled else .28))
		glass.badge(i,pivot,radius*1.34,1. if show_data else .49)
		if pacts.advanced(i): glass.seal(pivot+Vector2(30,-23),"up",GOLD)
		glass.module_title(pivot+Vector2(63.,-1. if show_data else 8.),P.NAMES[i],25,165.,WHITE if enabled or lit else ink)
		if not show_data: continue
		var label := Msg.training_desk_upgraded if pacts.advanced(i) else (Msg.training_desk_active if enabled else Msg.training_desk_inactive)
		var detail := L.t(label) if mode==Run.Mode.SURVIVAL else L.fmt(Msg.clear_records_count,[count,label])
		glass.write(pivot+Vector2(63.,29.),detail,19,196.,ink)
		if i in [P.SEAT,P.SOLO]: glass.write(pivot+Vector2(238.,8.),Msg.training_desk_fixed,20,97.,DIM,UI.RIGHT)
		else: glass.num(pivot+Vector2(245.,13.),str(level),36,87.,ink,UI.RIGHT)

func _contracts(view: Dictionary,legacy: bool,prior: bool) -> void:
	var entries: Array = view.history
	if entries.is_empty():
		glass.title(HUB+Vector2(-422,51),Msg.clear_records_no_ordeals_yet,33,844.,DIM,UI.MID)
		return
	for j in entries.size():
		var c: Dictionary = entries[j]
		var n: int = c.get("recipient",c.id) if c.id==Run.TRANSFER else c.id
		var card := report_card(n,legacy,prior)
		var tone := art.fleet(card.tags,art.NEUTRAL).lerp(WHITE,.33)
		var reward: String = L.t(card.name)
		if c.id==Run.TRANSFER: reward += " + "+L.t(P.NAMES[c.tag])
		var x := 1188.+(j-(entries.size()-1)*.5)*418.
		var y := 450.-(52. if j==1 else 0.)
		var p := Vector2(x,y)
		glass.sight(p,103.,tone,-.69+j*.41+glass.time*.09)
		art.paint(self,offset,n,p,146.,card.tags,card.tier)
		glass.write(p-Vector2(154.,135.),L.msg("build_panel_wave")%c.wave,23,308.,DIM,UI.MID)
		glass.module_title(p+Vector2(-196,158),reward,29,392.,WHITE,UI.MID)
		art.Marks.rank(self,card.tier,p+Vector2(-56.,199.),25.)
		glass.coin(p+Vector2(2.,198.),GOLD)
		glass.num(p+Vector2(26.,207.),"+%d"%c.funds,29,107.,GOLD)
		var name := L.fmt("%s  %s",[Ordeals.KINDS[c.kind],["I","II","III"][c.grade]])
		glass.title(p+Vector2(-199.,288.),name,30,398.,UI.RED,UI.MID)
		var text := EffectText.effect_lines(CampaignText.ordeal(c),381.,22)
		for line in text.size():
			glass.write(p+Vector2(-194.,331.+line*32.),text[line],22,388.,UI.PALE,UI.MID)
		if c.id==Run.TRANSFER:
			glass.write(p+Vector2(-154.,243.),Msg.clear_records_added_badge,20,308.,MINT,UI.MID)

func _crew(view: Dictionary) -> void:
	var count: int = view.team.size()
	glass.write(Vector2(1352.,284.),Msg.clear_records_final_boss_damage,22,400.,DIM,UI.RIGHT)
	for i in count:
		var entry: Dictionary = view.team[i]
		var tone := GOLD if entry.self else COOL
		var y := 375.+(4-count)*61.+i*139.
		var x := 647.+40.*cos(i*PI/1.5)
		var p := Vector2(x,y)
		_strategy(entry.strategy,p,73.,entry.frame)
		glass.module_title(p+Vector2(90.,-2.),entry.name,31,375.,WHITE)
		var name: String = Run.Strategy.CARDS[entry.strategy].name if Run.Strategy.valid(entry.strategy) else Msg.clear_records_retired_strategy
		glass.write(p+Vector2(90.,36.),name,23,372.,tone)
		Defense.beacon(self,Vector2(1281.,y),MINT,1.39)
		glass.num(Vector2(1321.,y+14.),str(entry.life),38,120.,MINT)
		glass.num(Vector2(1452.,y+15.),str(entry.damage),40,301.,WHITE,UI.RIGHT)
		glass.beam(p+Vector2(84.,59.),Vector2(1791.,y+59.),1.4,Color(tone,.41),Color(tone,0.))

func _trial(item: Dictionary,best: Dictionary) -> void:
	var fights: Dictionary = item if page==0 else item.previous[-page]
	var circuit := _round(item)-page
	var start := (circuit-1)*Stats.BOSSES.size()
	var n: int = fights.order.size()
	glass.title(Vector2(607.,207.),L.msg("instruments_round")%circuit,44,515.,WHITE)
	glass.write(Vector2(1154.,197.),L.msg("mode_panel_bosses_defeated")%item.cleared,27,635.,GOLD,UI.RIGHT)
	if item.has("risk"):
		glass.write(Vector2(598.,984.),L.fmt(Msg.ace_risk_line,[item.risk,item.contracts.size()]),23,361.,COOL)
		glass.write(Vector2(1425.,984.),item.get("cleared_at",item.date),22,364.,DIM,UI.RIGHT)
	else:
		glass.write(Vector2(612.,984.),L.t(Msg.clear_records_personal_best)+"   "+L.msg("mode_panel_streak")%best.get(Run.Voyage.NORMAL,0),24,354.,WHITE)
	for i in n:
		var top := n>4 and i<3
		var index := i if n<=4 or top else i-3
		var k := n if n<=4 else (3 if top else n-3)
		var x := 1180.+316.*(index-.5*(k-1))
		var y := 472. if n<=4 else (368. if top else 680.)
		var p := Vector2(x,y-19.*sin(PI*index/maxi(1,k-1)))
		var failed: bool = start+i>=item.cleared
		var tone := UI.RED if failed else COOL
		var span := 90. if n>4 else 121.
		_portrait(fights.order[i],p,span,tone)
		glass.num(p+Vector2(-span-31.,-span*.72),"%02d"%(start+i+1),23,57.,tone,UI.MID)
		if i+1<n and k!=index+1:
			glass.beam(p+Vector2(span+12.,0.),p+Vector2(306.-span,0.),1.4,Color(tone,.47),Color(tone,0.))
		var row := p+Vector2(-148.,span+42.)
		glass.module_title(row,Stats.caption(fights.order[i]),28,296.,WHITE,UI.MID)
		glass.write(row+Vector2(0.,40.),L.msg("clear_records_armor_lost")%fights.losses[i],21,296.,tone,UI.MID)
		if failed: glass.write(p+Vector2(64.,-span*.73),Msg.clear_records_lost,21,94.,UI.RED,UI.MID)
	if pages()>1:
		if page>0: page_arrow(Vector2(1019,976),"page -1",-1)
		glass.num(Vector2(1082,985),"%02d    /    %02d"%[page+1,pages()],30,200.,WHITE,UI.MID)
		if page+1<pages(): page_arrow(Vector2(1341,976),"page 1",1)

func _totals(item: Dictionary) -> void:
	glass.title(Vector2(573.,203.),L.msg("mode_panel_waves_bosses")%[item.cleared,item.bosses],38,1218.,WHITE,UI.MID)

func _expedition(item: Dictionary,best: Dictionary) -> void:
	if not item.has("build"):
		glass.sight(HUB,206.,COOL,-.65+.08*glass.time)
		glass.num(HUB-Vector2(134,-7),str(item.cleared),97,268.,WHITE,UI.MID)
		glass.write(HUB+Vector2(-139,75),L.msg("dock_bosses")%item.bosses,26,278.,COOL,UI.MID)
	glass.title(Vector2(560.,969.),Msg.clear_records_personal_best,28,257.,UI.PALE)
	for i in 3:
		var x := 838.+i*342.
		var ink := GOLD if i==item.get("difficulty",-1) else WHITE
		glass.write(Vector2(x,932.),Run.Voyage.LEVELS[i],22,295.,DIM,UI.MID)
		var value := L.msg("clear_records_waves_cleared")%best[i] if best.has(i) else "—"
		glass.write(Vector2(x,985.),value,29,295.,ink,UI.MID)
