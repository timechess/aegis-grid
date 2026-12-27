extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const CampaignText := preload("res://src/ui/CampaignText.gd")

const L := preload("res://src/ui/FlightText.gd")

const Chart := preload("StarChart.gd")
var art := preload("ModuleArt.gd").new()
const Type := preload("bridge/Type.gd")
var marks := preload("PortConsole.gd").new()
const EffectText := preload("res://src/ui/EffectText.gd")

const Run := preload("res://src/campaign/DockRun.gd")
const Strategy := preload("StrategyPanel.gd")
const P := Run.P
const FONT := Type.MEDIUM
const ICON := preload("res://src/render/FactionBadges.gd").BADGES
const BG := Color("081423")
const EDGE := Color("365573")
const TEXT := Color("e7f7ff")
const DIM := Color("94b2ca")
const MINT := Color("81d4ff")
const RED := Color("ff9383")
const CTA := Rect2(1488,946,366,82)
const BACK := Strategy.BACK
const TOGGLE := Strategy.POOL
const METHODS := [Msg.ban_panel_heat_gun_power,Msg.ban_panel_ram_relaunch,Msg.ban_panel_charge_overdrive,Msg.ban_panel_marks_damage_over_time,Msg.ban_panel_flames_burst,Msg.ban_panel_shield_extra_damage]
var details := false
var selecting := false
var team := false
var plans := Strategy.new()
var remaining := PackedInt32Array()
var counts := PackedInt32Array()
var elapsed := 1.0
var run: Run
var flow: Control
var offset := Vector2.ZERO
var pointer := Vector2.ZERO

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	set_process(false)

func index_tray() -> void:
	elapsed = 1.0 if not flow or flow.lab.steady else 0.0
	set_process(elapsed<1.0)
	queue_redraw()

func _process(dt: float) -> void:
	elapsed += dt
	var signaling: bool = team and selecting and flow.coop.clock-flow.coop.since<Chart.TURN_SIGNAL_TIME
	if not visible or (elapsed>=0.62 and not signaling): set_process(false)
	queue_redraw()

func open(current: Run) -> void:
	run = current
	details = false
	team = false
	selecting = false
	plans.reset(flow.session.strategy_clears() if flow else PackedInt32Array())
	# Count designs in the pool, irrespective of how many copies remain.
	remaining.resize(P.NAMES.size())
	remaining.fill(0)
	counts.resize(7)
	counts.fill(0)
	for n: int in Run.DATA:
		if n not in run.blocked: counts[Run.DATA[n].tier] += 1
		for t: int in run.available_tags(n): remaining[t] += 1
	offset = (size-Vector2(1920,1080))/2
	pointer = Vector2.ZERO
	show()
	index_tray()

func open_team(state: Dictionary) -> void:
	if not visible or not team or not run:
		var preview := Run.new()
		preview.cooperative = true
		preview.set_bans(state.bans)
		preview.schedule = state.bosses.duplicate()
		open(preview)
		team = true
		selecting = true
	if state.draft.turns.front()==flow.coop.me: selecting = true
	if not flow.lab.steady: set_process(true)
	queue_redraw()

func view_pool() -> void:
	flow.dissolve(0.18)
	selecting = false
	details = false
	plans.hovered = 0
	flow.lab.audio.notify("ui_page")
	index_tray()

func close(confirm: bool) -> void:
	if run.wave==0 and (team or (confirm and not run.strategy)):
		flow.dissolve(0.18)
		selecting = true
		details = false
		plans.hovered = 0
		flow.lab.audio.notify("ui_page")
		index_tray()
		return
	if run.wave and not run.cooperative: flow.dissolve(0.14)
	hide()
	if run.wave==0:
		if confirm:
			flow.rest()
			flow.lab.audio.notify("ui_ratchet",0.88)
		else: flow.title()
	run = null

func toggle() -> void:
	if not run.cooperative: flow.dissolve(0.12)
	details = not details
	flow.lab.audio.notify("ui_page",1.09 if details else 0.96)
	queue_redraw()

func handle(event: InputEvent) -> void:
	if selecting:
		plans.handle(self,event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]: close(true)
		elif event.keycode==KEY_ESCAPE: close(false)
		elif event.keycode==KEY_TAB: toggle()
	elif event is InputEventMouse:
		pointer = event.position-offset
		queue_redraw()
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			if CTA.has_point(pointer): close(true)
			elif BACK.has_point(pointer): close(false)
			elif TOGGLE.has_point(pointer): toggle()

func label(x: float,y: float,msg: String,sz := 22,c := TEXT,w := -1.0,align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face := Type.display() if sz>=27 else Type.body()
	L.draw(self,face,Vector2(x,y),msg,align,w,sz,c)

func badge(t: int,x: float,y: float,side: float,c: Color) -> void:
	draw_texture_rect(ICON[t],Rect2(x,y,side,side),false,c)

func banner(disabled: bool,y: float) -> void:
	var ink := RED if disabled else MINT
	draw_rect(Rect2(66,y,1788,82),Color(ink,0.052))
	draw_rect(Rect2(66,y,4,82),ink)
	label(92,y+50,Msg.ban_panel_limited if disabled else Msg.ban_panel_open,24,ink)
	var idx := 0
	var count := run.bans.size() if disabled else P.NAMES.size()-run.bans.size()
	if count==0: return
	var pitch := 1640.0/count
	for t in 18:
		if (t in run.bans)!=disabled: continue
		var x := 200.0+idx*pitch
		badge(t,x,y+21,40,Color(EffectText.ACCENT[t]).lerp(DIM,0.49 if disabled else 0.0))
		label(x+46,y+49,Run.P.NAMES[t],21 if disabled else 17,TEXT,pitch-51)
		idx += 1

func supply() -> void:
	# In the team shop, the low left corner belongs to the live radio.
	var start := 284 if run.cooperative and run.wave>0 else 66
	draw_rect(Rect2(start,946,1464-start,82),Color(MINT,0.058))
	draw_rect(Rect2(start,946,4,82),MINT)
	label(start+26,996,Msg.ban_panel_run_pool,23,MINT)
	var pitch := (1464-start-197)/6.0
	for rank in range(1,7):
		var x := start+197+pitch*(rank-1)
		art.Marks.rank(self,rank,Vector2(x+16,986),24)
		label(x+52,995,"× %d"%counts[rank],21,TEXT)

func column(t: int,x: float,w: float) -> void:
	var entries: Array = run.excluded[t]
	var tint := RED if t<6 else Color("ffca93")
	marks.film(Rect2(x,406,w,510),Color("11263ae6"),Color("071524cd"))
	marks.flush()
	draw_rect(Rect2(x+16,406,w-16,2),Color(tint,0.72))
	badge(t,x+15,423,46,tint)
	label(x+72,455,Run.P.NAMES[t],23)
	draw_line(Vector2(x+14,482),Vector2(x+w-14,482),EDGE)
	if t>=6:
		draw_line(Vector2(x+14,858),Vector2(x+w-14,858),EDGE)
		label(x+21,894,L.msg("ban_panel_available")%remaining[t],19,MINT)
		if entries.is_empty(): label(x+20,520,Msg.ban_panel_none_removed,18,DIM)
	var pitch := minf(37,(411.0 if t<6 else 360.0)/maxi(1,entries.size()))
	for i in entries.size():
		var n: int = entries[i]
		var d: Dictionary = Run.DATA[n]
		var left := x+15
		var top := 490+i*pitch
		var side := minf(pitch-4,27)
		art.paint(self,offset,n,Vector2(left+side/2,top+side/2),side+3,d.tags)
		label(left+34,top+minf(21,side-1),d.name,18,TEXT,w-110)
		art.Marks.rank(self,d.tier,Vector2(left+w-49,top+side/2),minf(17,side-2))

func reserve() -> String:
	if team:
		var room: Variant = flow.coop.party.room
		return L.msg("ban_panel_time_left_s")%ceili(room.remaining()/1000.0)
	if run.uses_defense():
		return CampaignText.reserve(run) if run.wave>0 else ""
	return L.msg("ban_panel_rescues_left_shared_by_retries_and")%run.rescues

func _stock(t: int,at: Vector2,card: Rect2) -> void:
	var restricted := t in run.bans
	var ink := RED if restricted else DIM
	var span := card.end.x-at.x-8
	if card.has_point(pointer):
		var info := L.msg("ban_panel_modules_available")%remaining[t]
		if restricted:
			info = L.msg("ban_panel_out_available")%[run.excluded[t].size(),remaining[t]]
		label(at.x-13,at.y+8,info,19,ink,span+9)
		return
	Chart.stack_mark(self,at,ink)
	label(at.x+26,at.y+8,str(remaining[t]),22,ink,52)
	if restricted:
		var p := at+Vector2(75,0)
		draw_circle(p,10,RED,false,2,true)
		draw_line(p+Vector2(-6,0),p+Vector2(6,0),RED,2.5,true)
		label(p.x+19,p.y+7,Msg.ban_panel_limited,18,RED,span-95)

func _major(t: int,index: int) -> void:
	var x := 66+602*index
	var rect := Rect2(x,208,584,247)
	var tone := Color(EffectText.ACCENT[t])
	var hot := rect.has_point(pointer)
	var light := tone.lerp(MINT,0.54)
	var p := Vector2(x+129,331)
	var k := smoothstep(0.0,0.48,elapsed-0.06*index)
	# A fixed optic in each of three wells, indexed to the major still on
	# supply. Accents belong to the actual faction; the hardware is common.
	marks.film(Rect2(x,208,575,247),Color(marks.FACE,0.4),Color(marks.DEEP,0),true)
	marks.rule(x,208,574,Color(light,0.65),0.23)
	marks.rule(x,455,574,Color(light,0.41),0.23)
	marks.edge(p+Vector2(91,0),Vector2(x+257,331),marks.EDGE,1.4)
	marks.collar(p,105,light if not hot else marks.FROST,-0.63*(1-k),70)
	marks.halo(p,130,Color(tone,0.14+0.14*float(hot)))
	marks.tick(p+Vector2(0,-110),5,6,marks.FROST)
	marks.flush()
	var side := 116+12*k
	badge(t,p.x-side/2,p.y-side/2,side,tone.lerp(TEXT,0.13))
	marks.stamp_id(Vector2(x+277,251),Lex.legend("m_02d_linked")%(t+1),17,MINT if hot else DIM)
	label(x+275,306,P.NAMES[t],35,TEXT,292)
	label(x+277,348,METHODS[t],23,tone.lerp(TEXT,0.43),291)
	draw_line(Vector2(x+278,371),Vector2(x+544,371),Color(light,0.39),1.5)
	_stock(t,Vector2(x+292,408),rect)

func _restricted(t: int,index: int) -> void:
	var x := 66+602*index
	var rect := Rect2(x,473,584,83)
	var hot := rect.has_point(pointer)
	marks.film(rect,Color("311e2a") if hot else Color("201b28"),marks.BLACK,true)
	marks.edge(rect.position,rect.position+Vector2(0,83),RED,2.7)
	marks.slashes(Vector2(x+544,544),3,Color(RED,0.39),8,12)
	marks.flush()
	badge(t,x+23,485,58,Color(EffectText.ACCENT[t]).lerp(DIM,0.53))
	label(x+100,523,P.NAMES[t],25,DIM,235)
	_stock(t,Vector2(x+336,515),rect)

func overview() -> void:
	label(66,178,Msg.faction_core,29,TEXT,222)
	label(1191,176,reserve(),22,MINT,663,HORIZONTAL_ALIGNMENT_RIGHT)
	var open_idx := 0
	var locked_idx := 0
	for t in 6:
		if t in run.bans:
			_restricted(t,locked_idx)
			locked_idx += 1
		else:
			_major(t,open_idx)
			open_idx += 1
	label(66,628,Msg.faction_allied,29,TEXT,218)
	for t in range(6,18):
		var x := 66+(t-6)%6*300
		var y := 660+((t-6)/6)*130
		var limited := t in run.bans
		var color := Color(EffectText.ACCENT[t])
		var card := Rect2(x,y,288,116)
		var hot := card.has_point(pointer)
		var hue := RED if limited else MINT
		marks.film(card,Color(hue,0.11 if hot else 0.052),Color(marks.DEEP,0.0),true)
		marks.rule(x,y+115,285,Color(hue,0.83 if hot else 0.28))
		marks.edge(Vector2(x,y+12),Vector2(x,y+104),Color(hue,0.64 if limited or hot else 0.24),2)
		marks.tick(Vector2(x,y+58),4.0,8.0,hue)
		marks.flush()
		badge(t,x+17,y+26,64,color)
		label(x+96,y+49,P.NAMES[t],24,TEXT,181)
		_stock(t,Vector2(x+106,y+81),card)

func excluded_list() -> void:
	banner(false,127)
	banner(true,219)
	label(66,374,Msg.ban_panel_removed,29,TEXT,146)
	label(226,372,str(run.blocked.size()) if L.english else L.msg("ban_panel_count")%run.blocked.size(),23,DIM)
	label(1296,372,reserve(),21,TEXT,554,HORIZONTAL_ALIGNMENT_RIGHT)
	var x := 66
	for t: int in run.bans:
		var w := 248 if t<6 else 240
		column(t,x,w)
		x += w+14

func _draw() -> void:
	if not visible or not run: return
	if team and (not flow.coop.party or flow.coop.state.get("stage")!="strategy"): return
	offset = (size-Vector2(1920,1080))/2
	draw_set_transform(offset)
	marks.c = self
	var view := Rect2(-offset,size)
	marks.bed(view)
	marks.header(view,-1 if details or team or run.wave else int(selecting),smoothstep(0.,0.4,elapsed))
	if selecting:
		plans.draw(self)
		return
	label(114,76,Msg.factions_this_run,39,TEXT,290)
	if details:
		var width := 571 if team else 819
		var lines := EffectText.effect_lines(Msg.ban_panel_a_restricted_core_faction_removes_its,width,19)
		for i in lines.size():
			label(421,70+(i-(lines.size()-1)*0.5)*26,lines[i],19,DIM,width)
	var back := Msg.ban_panel_back_to_strategies if team else (Msg.pilot_flow_return if run.wave==0 else Msg.ban_panel_close)
	marks.command(BACK,L.t(back),false,BACK.has_point(pointer),TEXT,22)
	marks.key(TOGGLE,MINT,details,TOGGLE.has_point(pointer))
	var tab := L.msg("ban_panel_overview") if details else L.msg("ban_panel_excluded")%run.blocked.size()
	var tab_width := marks.caption_width(TOGGLE.size.x,false)
	label(TOGGLE.get_center().x-tab_width*0.5,70,tab,22,MINT,tab_width,HORIZONTAL_ALIGNMENT_CENTER)
	if details: excluded_list()
	else: overview()
	supply()
	marks.release_key(CTA,CTA.has_point(pointer))
	var next := Msg.pilot_flow_returning_to_port if run.wave else (Msg.ban_panel_back_to_strategies if team else Msg.ban_panel_pick_a_strategy)
	var caption := marks.caption_width(CTA.size.x,true)
	label(CTA.get_center().x-caption*0.5,985,next,26,TEXT,caption,HORIZONTAL_ALIGNMENT_CENTER)
	marks.stamp_id(Vector2(1568,1010),Lex.legend("berth") if run.wave else (Lex.legend("draft") if team else Lex.legend("strategy")),16,MINT,206,HORIZONTAL_ALIGNMENT_CENTER)
