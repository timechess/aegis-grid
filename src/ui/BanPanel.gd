extends "res://src/ui/bridge/art.gd"

# One optical surface for the protocol draw, its manifest and the strategy
# draft. The run/room owns every decision. Nothing on this panel rerolls it.
const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const L := Language
const Type := Faces
const FONT := Type.MEDIUM
const Run := preload("res://src/campaign/DockRun.gd")
const Strategy := preload("StrategyPanel.gd")
const Defense := preload("DefenseDial.gd")
const P := Run.P
const ICON := preload("res://src/render/FactionBadges.gd").BADGES
const METHODS := [Msg.ban_panel_heat_gun_power,Msg.ban_panel_ram_relaunch,Msg.ban_panel_charge_overdrive,Msg.ban_panel_marks_damage_over_time,Msg.ban_panel_flames_burst,Msg.ban_panel_shield_extra_damage]
const AMBER := Color("ffb462")
const SILVER := Color("a9c1d3")
const CTA := Rect2(1402,909,442,120)
const BACK := Strategy.BACK
const TOGGLE := Strategy.POOL
const RETIRE := .085
enum { MAP, EXCLUSIONS, DRAFT }
var flow: Control
var run: Run
var plans := Strategy.new()
var chart := preload("ProtocolChart.gd").new()
var sky := preload("BriefingField.gd").new()
var sight := preload("bridge/sight.gd").new()
var captured := false
var ink := ShaderMaterial.new()
var marks := preload("PortConsole.gd").new()
var figures := Faces.caption(0,true)
var english := Faces.caption(1)
var team := false
var details := false
var selecting := false
var remaining := PackedInt32Array()
var counts := PackedInt32Array()
var pointer := Vector2.INF
var offset := Vector2.ZERO
var held := ""
var elapsed := 1.
var previous := -1
var retired_at := 1.
var first := true
var steady: bool:
	get: return not flow or flow.lab.steady
var page: int:
	get: return DRAFT if selecting else (EXCLUSIONS if details else MAP)

func _ready() -> void:
	add_child(sky)
	plans.mount(sky.glass)
	chart.mount(self)
	add_child(sight)
	ink.shader = preload("briefing_ink.gdshader")
	material = ink
	mouse_filter = MOUSE_FILTER_IGNORE
	get_window().focus_exited.connect(release)
	get_window().mouse_exited.connect(release)
	visibility_changed.connect(_visibility)
	hide()
	set_process(false)

func release() -> void:
	pointer = Vector2.INF
	sight.leave()
	held = ""
	plans.clear_hover()
	chart.focus = -1
	chart.item = 0
	if visible: queue_redraw()

# Once the bridge has handed off, keep its optical pointer for solo input.
# The crew overlay and its text entry controls own the system pointer.
func _claim_cursor() -> void:
	if visible and flow and run and not run.cooperative and get_tree().current_scene==flow.lab:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		captured = true

func _visibility() -> void:
	if visible: return
	set_process(false)
	release()
	if captured:
		captured = false
		if not flow.bridge.visible: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _cursor() -> void:
	if run.cooperative or not pointer.is_finite():
		sight.hide()
		return
	var target := BACK.has_point(pointer) or TOGGLE.has_point(pointer)
	if selecting:
		target = target or plans.hovered>0 or plans.context_at(self)>=0 or Strategy.OK.has_point(pointer)
	else:
		target = target or CTA.has_point(pointer) or chart.focus>=0
	sight.kind = "select" if target else "arrow"
	if selecting and plans.comparing: sight.kind = "dial"
	sight.follow(sky.clock,steady,true)

func _exposure() -> float:
	if steady: return 1.
	return clampf((elapsed-(.135 if first else RETIRE))/(.41 if first else .32),0.,1.)

func _arrive(old := -1) -> void:
	# Interruptions can retarget the camera at any time. Keep fading the
	# last visible imprint at its actual exposure, never flash the skipped one.
	if old<0 or steady:
		previous = -1
		elapsed = 1. if steady else 0.
	elif previous<0:
		retired_at = _exposure()
		previous = old if retired_at>0. else -1
		elapsed = 0. if previous>=0 else RETIRE
	first = old<0
	held = ""
	plans.clear_hover()
	chart.clear_focus()
	if selecting: plans.aim_glass(sky,0.,true)
	sky.travel(page,steady,first)
	set_process(not steady)
	queue_redraw()

func _process(dt: float) -> void:
	if not visible:
		set_process(false)
		return
	elapsed += minf(dt,.1)
	if elapsed>=RETIRE: previous = -1
	var gaze := Vector2.ZERO
	if pointer.is_finite(): gaze = ((pointer-Vector2(960,540))/Vector2(960,540)).clamp(-Vector2.ONE,Vector2.ONE)
	if selecting:
		plans.advance(dt)
		plans.aim_glass(sky,dt,false)
	else: chart.advance(dt)
	sky.advance(dt,gaze)
	_cursor()
	queue_redraw()

func open(current: Run,in_draft := false) -> void:
	run = current
	team = in_draft and current.cooperative
	details = false
	selecting = in_draft
	plans.reset(flow.session.strategy_clears() if flow else PackedInt32Array())
	# Count designs, not copies. A limited secondary protocol can still
	# be present on equipment that survives through another protocol.
	remaining.resize(P.NAMES.size())
	remaining.fill(0)
	counts.resize(7)
	counts.fill(0)
	chart.arrange(run)
	for t in P.NAMES.size(): remaining[t] = chart.stock[t].size()
	for n: int in Run.DATA:
		if n not in run.blocked: counts[Run.DATA[n].tier] += 1
	offset = ((size-Vector2(1920,1080))*.5).round()
	sky.selection = Vector2.ZERO
	sky.inherit_view(flow.bridge if flow else null,flow.lab.preferences.economy if flow else true)
	release()
	show()
	_claim_cursor.call_deferred()
	_arrive()

func open_team(state: Dictionary) -> void:
	if not visible or not team or not run:
		var preview := Run.new()
		preview.cooperative = true
		preview.set_bans(state.bans)
		preview.schedule = state.bosses.duplicate()
		open(preview,true)
	elif not selecting and flow.coop.party.room.strategy_turn()==flow.coop.me:
		var old := page
		selecting = true
		details = false
		_arrive(old)
	queue_redraw()

func view_pool(protocol := -1) -> void:
	var old := page
	selecting = false
	details = false
	flow.lab.audio.notify("ui_page")
	_arrive(old)
	if protocol>=0: chart.pinned = protocol

func close(confirm: bool) -> void:
	if run.wave==0 and (team or (confirm and not run.strategy)):
		var old := page
		selecting = true
		details = false
		flow.lab.audio.notify("ui_page")
		_arrive(old)
		return
	if run.wave and not run.cooperative: flow.dissolve(.14)
	hide()
	if run.wave==0:
		if confirm:
			flow.rest()
			flow.lab.audio.notify("ui_ratchet",.88)
		else: flow.title()
	run = null

func toggle() -> void:
	var old := page
	details = not details
	flow.lab.audio.notify("ui_page",1.09 if details else .96)
	_arrive(old)

func handle(event: InputEvent) -> void:
	if not visible or not run: return
	if event is InputEventMouseButton and event.is_canceled():
		release()
		return
	sight.handle(event)
	_route(event)
	if visible and run: _cursor()

func _route(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_canceled() or event.alt_pressed or event.ctrl_pressed or event.meta_pressed: return
		held = ""
		pointer = Vector2.INF
	if event is InputEventMouse:
		pointer = event.position-offset
		queue_redraw()
	if selecting:
		plans.handle(self,event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: close(true)
			KEY_ESCAPE: close(false)
			KEY_TAB: toggle()
			_: chart.navigate(self,event.keycode)
	elif event is InputEventMouseMotion:
		chart.aim(self,pointer)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				held = ""
				if event.double_click and not first: return
				if CTA.has_point(pointer): held = "next"
				elif BACK.has_point(pointer): close(false)
				elif TOGGLE.has_point(pointer): toggle()
				else: chart.inspect(self,pointer)
			else:
				var next := held=="next" and CTA.has_point(pointer)
				held = ""
				if next: close(true)
		elif event.pressed:
			held = ""
			match event.button_index:
				MOUSE_BUTTON_RIGHT:
					if details: toggle()
					else: close(false)
				MOUSE_BUTTON_WHEEL_UP: chart.navigate(self,KEY_LEFT,true)
				MOUSE_BUTTON_WHEEL_DOWN: chart.navigate(self,KEY_RIGHT,true)

func _reserve() -> void:
	if team:
		var room: Variant = flow.coop.party.room
		plans.timer.c = self
		plans.timer.face(Vector2(520.,73.),room.remaining(),steady,true,Run.Strategy.DRAFT_MS,10000)
	elif run.uses_defense():
		if not run.wave: return
		var ink := Color("ff9581") if run.defense<=10 else Lit
		Defense.beacon(self,Vector2(502.,76.),ink,1.32)
		number(Vector2(538.,89.),str(run.defense),38,136.,Frost)
	else:
		label(500.,80.,L.msg("ban_panel_rescues_left_shared_by_retries_and")%run.rescues,22,Lit,503.)

func badge(t: int,p: Vector2,side: float,c: Color) -> void:
	draw_texture_rect(ICON[t],Rect2((p-Vector2.ONE*side*.5).round(),Vector2.ONE*side),false,c)

func legend(pos: Vector2,msg: String,pt: int,width: float,c := Frost,alignment := 0) -> void:
	var text := L.t(msg)
	var face: Font = english if L.english else Faces.legend(text)
	if L.english: text = text.to_upper()
	tag(pos.x,pos.y,text,L.fitted(face,text,width,pt),c,width,alignment,face)

func number(pos: Vector2,value: String,pt: int,width: float,c := Frost,alignment := 0) -> void:
	tag(pos.x,pos.y,value,L.fitted(figures,value,width,pt),c,width,alignment,figures)

func _header(view: int) -> void:
	var draft := view==DRAFT
	var target := Msg.dock_strategy if draft else Msg.factions_this_run
	var plate := Vector2(86.,85.)
	number(plate,"%02d"%(2 if draft else 1),28,45.,AMBER)
	line(139.,59.,126.,95.,Color(SILVER,.78),1.7)
	legend(plate+Vector2(72.,7.),target,50,310.)
	if not draft: _reserve()
	var left := L.msg("ban_panel_excluded")%run.blocked.size()
	if draft: left = L.t(Msg.factions_this_run)
	elif view==EXCLUSIONS: left = L.t(Msg.ban_panel_overview)
	var right := Msg.ban_panel_bridge if not run.wave else Msg.ban_panel_close
	if team: right = Msg.relay_console_leave_room if draft else Msg.ban_panel_back_to_strategies
	for slot: Rect2 in [TOGGLE,BACK]:
		var back := slot==BACK
		var hover := slot.has_point(pointer)
		var tint := Frost if hover else Pale
		var at := slot.position+Vector2(34.,slot.size.y*.5)
		if back:
			var tip := at-Vector2(15.+4.*float(hover),0.)
			draw_polyline(PackedVector2Array([tip+Vector2(12,-11),tip,tip+Vector2(12,11)]),tint,2.,true)
			draw_line(tip,at+Vector2(17,0),tint,2.,true)
		else:
			for j in 3:
				var a := at+Vector2(0,8*j-8)
				draw_polyline(PackedVector2Array([a+Vector2(-16,-5),a+Vector2(0,2),a+Vector2(16,-5)]),tint,1.8,true)
		label(at.x+34.,at.y+9.,right if back else left,24,tint,marks.caption_width(slot.size.x,false))
		if hover: rule(at.x-10.,at.y+24.,slot.size.x-63.,AMBER)

func command(b: Rect2,text: String,available: bool,down: bool) -> void:
	var over := available and b.has_point(pointer)
	var lit := Frost if available else SILVER
	var tint := AMBER if available else Color(Dim,.7)
	var pivot := b.end-Vector2(57.,b.size.y*.5)
	var axis := pivot-Vector2(56.,0.)
	down = down and over
	var shift := -5. if down else 0.
	if available:
		halo(pivot,259.,182.,Color(tint,.16 if over else .075))
		if over: halo(axis-Vector2(103.,0.),428.,137.,Color(Ice,.169))
	legend(Vector2(b.position.x,pivot.y+14.+float(down)*2.),text,43 if available else 32,b.size.x-146.,lit,2)
	var tail := axis+Vector2(-9.,35.)
	beam(tail-Vector2(b.size.x-136.,0.),tail,1.55,Color(tint,0.),Color(tint,.94))
	var bend := pivot+Vector2(-34.,15.)
	draw_line(tail,bend,tint,1.5,true)
	var span := .76 if over else .52
	for edge: float in [0.,PI]:
		arc(pivot,42.+shift,edge-span,edge+span,tint,2.)
		arc(pivot,37.+shift,edge+span+.11,edge+PI-span-.11,Color(lit,.69),1.3)
	var x := pivot.x+float(over)*4.+float(down)*3.
	var y := pivot.y
	slab([x-8.,y-16.,x+16.,y,x-8.,y+16.,x-1.,y],[lit,lit,lit,lit])

func _draw() -> void:
	if not visible or not run: return
	if team and (not flow.coop.party or flow.coop.state.get("stage")!="strategy"): return
	offset = ((size-Vector2(1920,1080))*.5).round()
	draw_set_transform(offset)
	var retiring := previous>=0 and elapsed<RETIRE
	var current := previous if retiring else page
	var phase := retired_at if retiring else _exposure()
	var retirement := smoothstep(0.,RETIRE,elapsed) if retiring else 0.
	ink.set_shader_parameter("origin",offset)
	ink.set_shader_parameter("retirement",retirement)
	ink.set_shader_parameter("reveal",phase)
	if not retiring: ink.set_shader_parameter("night_side",sky.night_side() if current==MAP else Vector4.ZERO)
	chart.project(self,current==MAP,phase,retirement)
	_header(current)
	if current==DRAFT:
		if steady:
			plans.aim_glass(sky,0.,true)
			sky.advance(0.,Vector2.ZERO)
		plans.draw(self)
	else:
		chart.draw(self,current==EXCLUSIONS)
		var next := Msg.pilot_flow_returning_to_port if run.wave else (Msg.ban_panel_back_to_strategies if team else Msg.ban_panel_pick_a_strategy)
		command(CTA,next,true,held=="next")
