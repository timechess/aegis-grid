extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# Painted inside BanPanel so the roster, restriction sheet and selection
# share a single coordinate space in solo, autovoyage and the team lobby.
const Field := preload("BriefingField.gd")
const L := preload("FlightText.gd")
const Forecast := preload("DockForecast.gd")
const Run := preload("res://src/campaign/DockRun.gd")
const S := Run.Strategy
const Crest := preload("StrategyMarks.gd")
const Chart := preload("StarChart.gd")
const E := preload("EffectText.gd")
const Room := preload("res://src/coop/Room.gd")
const WHITE := Color("f2f9ff")
const DIM := Color("a8bfd1")
const MINT := Color("97eeff")
const GOLD := Color("ffbb72")
const RED := Color("ff917c")
const CENTER := HORIZONTAL_ALIGNMENT_CENTER
const POOL := Rect2(1266,27,290,54)
const BACK := Rect2(1579,27,275,54)
const OK := Rect2(1374,901,463,122)
const PASS := Rect2(810,27,185,71)
const ORIGIN := Vector2(108.,622.)
const PITCH := 299.
const REACH := Vector3(368.,305.,253.)
const BEND := Vector3(.00076,.00107,.00168)
const HEIGHT := Vector3(90.,118.,98.)
const DETAIL_X := 1104.
const LANE := Rect2(47,185,1025,865)
const START := -2.399
const SWEEP := .61
const DEFENSE := Rect2(1490,772,374,118)
const MAJOR_X := 446.
const MINOR_X := 1044.
const CORE_DX := 153.
const LIMIT_DX := 48.

# Display order follows the three tracks. Network and save IDs never change.
static var groups := split_tracks()
static var ids: Array = groups[0]+groups[1]+groups[2]
static var positions := layout()
var focus: int = S.TRAIN
var hovered := 0
var preview := 0
var shown: int:
	get: return preview if preview else focus
var hover_origin := Vector2.INF
var dwell := 0.
var comparing := false
var comparison := 0.
var wins := PackedInt32Array()
var lift := PackedFloat32Array()
var reading := 0
var age := 0.
var clasp := 0.
var bearing := Vector2.ZERO
var arcs: Array[PackedVector2Array] = []
var rails: Array[PackedVector2Array] = []

static func split_tracks() -> Array:
	var tracks: Array = [[],[],[]]
	for id: int in S.candidates([]):
		tracks[Crest.family(id)].append(id)
	return tracks

static func trace(group: int,step: float) -> Vector2:
	var dy := step*REACH[group]
	return ORIGIN+Vector2(group*PITCH+BEND[group]*dy*dy,dy)

static func layout() -> Dictionary:
	var points := {}
	for g in groups.size():
		var track: Array = groups[g]
		for i in track.size():
			points[track[i]] = trace(g,2.*i/(track.size()-1.)-1.).round()
	return points

static func cell(id: int) -> Rect2:
	var height := HEIGHT[Crest.family(id)]
	return Rect2(positions[id]-Vector2(45,height*.5),Vector2(275,height))

static func serial(id: int) -> String:
	return "%02d"%(ids.find(id)+1)

func mount(glass: ShaderMaterial) -> void:
	# Hit areas, vector traces and the lens all use the same curvatures.
	glass.set_shader_parameter("track_origins",Vector3(ORIGIN.x,ORIGIN.y,PITCH))
	glass.set_shader_parameter("track_bends",BEND)
	glass.set_shader_parameter("track_spans",REACH)
	for col in groups.size():
		var arc := PackedVector2Array()
		var rail := PackedVector2Array()
		for i in 96:
			var p := trace(col,lerpf(-1.123,1.13,i/95.))
			arc.append(p)
			rail.append(p-Vector2(8,0))
		arcs.append(arc)
		rails.append(rail)

func reset(counts := PackedInt32Array()) -> void:
	wins = counts.duplicate()
	wins.resize(S.CARDS.size())
	lift.resize(S.CARDS.size())
	lift.fill(0.)
	focus = ids[0]
	clear_hover()
	reading = 0
	comparison = 0.
	clasp = 0.
	age = 0.
	bearing = Vector2.ZERO

func clear_hover() -> void:
	hovered = 0
	preview = 0
	comparing = false
	dwell = 0.
	hover_origin = Vector2.INF

# Ignore brief crossings on the way to a control. Keep the last whole
# reading across the narrow gaps between contacts, never two at once.
func _aim(p: Vector2) -> void:
	var candidate := _point(p)
	if not candidate and not LANE.has_point(p):
		clear_hover()
		return
	if candidate!=hovered or p.distance_squared_to(hover_origin)>324.:
		hover_origin = p
		dwell = 0.
	hovered = candidate
	if candidate==focus: preview = candidate

func advance(dt: float) -> void:
	age += dt
	clasp += dt
	comparison = move_toward(comparison,float(comparing),dt*8.5)
	if hovered and preview!=hovered:
		dwell += dt
		if dwell>=.085: preview = hovered
	var k := 1.-exp(-dt*20.)
	var at: Vector2 = positions[shown]
	bearing = bearing.lerp((at-Vector2(464,609))/Vector2(394,384),1.-exp(-dt*7.))
	for id: int in ids:
		lift[id] = lerpf(lift[id],float(id==shown),k)

func aim_glass(sky: Field,dt: float,snap: bool) -> void:
	var at: Vector2 = positions[shown]
	var point := Vector2(Crest.family(shown),at.y)
	var pin := START+SWEEP*S.limit(shown)/S.MAX_DEFENSE
	var t := 1. if snap else 1.-exp(-dt*22.)
	sky.selection = bearing*Vector2(9.,7.)
	sky.selected_track = sky.selected_track.lerp(point,t)
	sky.terminator = lerpf(sky.terminator,pin,t)

# Adjacent tracks contain different numbers of contacts. Keep the vertical
# bearing when moving sideways and wrap within a track when moving along it.
static func adjacent(id: int,key: Key) -> int:
	var g := Crest.family(id)
	var col: Array = groups[g]
	var delta := 1 if key in [KEY_DOWN,KEY_RIGHT] else -1
	if key in [KEY_UP,KEY_DOWN]:
		return col[posmod(col.find(id)+delta,col.size())]
	var next := posmod(g+delta,groups.size())
	var dy: float = positions[id].y-ORIGIN.y
	var row := roundi(clampf(.5+.5*dy/REACH[next],0.,1.)*(groups[next].size()-1))
	return groups[next][row]

static func note(id: int) -> String:
	return S.CARDS[id].note

static func paragraph(c: Control,pos: Vector2,w: float,body: String,pt: int,ink: Color,accent: Color,rows: int) -> void:
	var lines := E.effect_lines(body,w,pt)
	while lines.size()>rows and pt>16:
		pt -= 1
		lines = E.effect_lines(body,w,pt)
	for j in lines.size():
		E.amounts(c,pos+Vector2(0,j*(pt+10)),lines[j],pt,ink,accent)

func _point(point: Vector2) -> int:
	for id: int in ids:
		if cell(id).has_point(point): return id
	return 0

func _available(c: Variant) -> bool:
	if not S.selectable(focus,c.run.bans): return false
	if not c.team: return true
	var room: Room = c.flow.coop.party.room
	return room.strategy_turn()==c.flow.coop.me and not room.strategy_owner(focus)

func _commit(c: Variant) -> void:
	if c.team:
		var coop: Variant = c.flow.coop
		if not _available(c): return
		coop.party.action("strategy",[focus])
	elif c.run.choose_strategy(focus):
		c.run.tactics.frame = S.frame(wins[focus])
		c.close(true)

func _pass(c: Variant) -> void:
	if c.team and c.flow.coop.party.room.can_pass(c.flow.coop.me):
		c.flow.coop.party.action("pass")

func _back(c: Variant) -> void:
	if c.team: c.flow.coop.execute("confirm")
	else: c.view_pool()

func _lock(c: Variant,id: int) -> void:
	focus = id
	clasp = 0.
	c.flow.lab.audio.notify("ui_detent")

func handle(c: Variant,event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var pick := hovered if hovered else preview
		clear_hover()
		match event.keycode:
			KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN: _lock(c,adjacent(focus,event.keycode))
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if pick and pick!=focus: _lock(c,pick)
				else: _commit(c)
			KEY_P: _pass(c)
			KEY_TAB: c.view_pool()
			KEY_ESCAPE: _back(c)
	elif event is InputEventMouse:
		_aim(c.pointer)
		comparing = c.run.uses_defense() and DEFENSE.has_point(c.pointer)
		if c.steady: preview = hovered
		if not event is InputEventMouseButton: return
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				c.held = ""
				var protocol := context_at(c)
				if hovered:
					_lock(c,hovered)
					preview = focus
				elif protocol>=0: c.view_pool(protocol)
				elif POOL.has_point(c.pointer): c.view_pool()
				elif BACK.has_point(c.pointer):
					if c.team: c.flow.coop.execute("confirm")
					else: c.close(false)
				elif event.double_click: return
				elif c.team and PASS.has_point(c.pointer) and c.flow.coop.party.room.can_pass(c.flow.coop.me): c.held = "pass"
				elif OK.has_point(c.pointer) and _available(c): c.held = "pick"
			else:
				var action: String = c.held
				c.held = ""
				if action=="pass" and PASS.has_point(c.pointer): _pass(c)
				elif action=="pick" and OK.has_point(c.pointer): _commit(c)
		elif event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			c.held = ""
			_back(c)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			c.held = ""
			var step := 1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			var source := shown
			clear_hover()
			_lock(c,ids[posmod(ids.find(source)+step,ids.size())])
	c.queue_redraw()
var timer := preload("port/CrewClock.gd").new()
const Crew := preload("../coop/SquadArt.gd")

func _crew(c: Variant,room: Room,me: int) -> void:
	var my_turn := room.strategy_turn()==me
	timer.c = c
	timer.face(Vector2(488.,73.),room.remaining(),c.steady,true,S.DRAFT_MS,10000)
	var caption := Msg.bounty_cue_your_turn if my_turn else L.fmt(Msg.strategy_panel_is_picking,[room.s.pilots[room.strategy_turn()].name])
	c.label(656.,82.,caption,25,MINT if my_turn else DIM,161. if my_turn else 448.)
	var seats: Array = room.s.draft.turns.duplicate()
	for id: int in room.s.order:
		if id not in seats: seats.append(id)
	var dx := 957./seats.size()
	for k in seats.size():
		var id: int = seats[k]
		var p: Dictionary = room.s.pilots[id]
		var turn := id==room.strategy_turn()
		var tone: Color = Crew.COLORS[id-1] if p.strategy else (MINT if turn else DIM)
		var x := 80.+dx*k
		var at := Vector2(x+26.,151.)
		if p.strategy:
			Crew.portrait(c,at,id,p.strategy,27.,Crew.COLORS[id-1],1.,p.frame)
		else: c.number(at+Vector2(-27.,10.),"%02d"%(k+1),29,54.,tone,CENTER)
		var selected: bool = p.strategy!=0
		var passed: bool = not selected and id in room.s.draft.passed
		c.label(x+67.,146. if selected or passed else 161.,p.name,24,WHITE if turn or selected else DIM,dx-86.)
		if selected or passed:
			c.label(x+67.,178.,S.CARDS[p.strategy].name if selected else Msg.strategy_panel_passed,19,tone,dx-86.)
		if turn: c.rule(x+58.,186.,dx-62.,MINT)
	if room.can_pass(me):
		var lit: bool = PASS.has_point(c.pointer)
		var at := PASS.position
		var tint := GOLD if lit else DIM
		c.Navigation.paint(c,at+Vector2(36.,44.),"skip",32.,tint,lit)
		c.legend(at+Vector2(64.,54.),Msg.strategy_panel_pass,27,112.,WHITE if lit else DIM)
		c.rule(at.x+11.,at.y+70.,155.,GOLD if lit else DIM)

func context_at(c: Variant) -> int:
	var p: Vector2 = c.pointer
	if c.team or p.y<40. or p.y>102.: return -1
	var core := floori((p.x-MAJOR_X)/CORE_DX)
	if core>=0 and core<c.chart.major.size(): return c.chart.major[core]
	var minor := floori((p.x-MINOR_X+.5*LIMIT_DX)/LIMIT_DX)
	if minor>=0 and minor<c.chart.limited.size(): return c.chart.limited[minor]
	return -1

func _context(c: Variant) -> void:
	var contact := context_at(c)
	var x := MAJOR_X
	for t: int in c.chart.major:
		var active := contact==t
		c.badge(t,Vector2(x+20,71),46. if active else 40.,Color(E.ACCENT[t]))
		c.label(x+49.,80.,Run.P.NAMES[t],21,WHITE,CORE_DX-52.)
		if active: c.rule(x,103.,143.,Color(E.ACCENT[t]))
		x += CORE_DX
	c.label(929.,80.,Msg.ban_panel_limited,20,RED,83.)
	x = MINOR_X
	for t: int in c.chart.limited:
		var active := contact==t
		var hue := Color(E.ACCENT[t])
		c.badge(t,Vector2(x,71.),44. if active else 36.,hue)
		if active:
			c.line(x,97.,x,109.,hue,1.3)
			c.label(x-90.,136.,Run.P.NAMES[t],22,hue,180.,CENTER)
		x += LIMIT_DX

func _suspension(c: Variant) -> void:
	for col in groups.size():
		var hue := MINT.lerp(Color(Crest.INK[col]),.44)
		c.draw_polyline(arcs[col],Color(hue,.405),1.3,true)
		c.draw_polyline(rails[col],Color(hue,.126),1.1,true)
		if not c.team:
			var title := [Msg.strategy_panel_active,Msg.strategy_panel_passive,Msg.faction_core]
			var left := arcs[col][0]
			c.label(left.x+11.,left.y-20.,title[col],24,hue,190.)
			c.dot(left,hue,3.)

func _contact(c: Variant,id: int,room: Room) -> void:
	var selected := focus==id
	var owned := room.strategy_owner(id) if room else 0
	var grade: int = room.s.pilots[owned].frame if owned else S.frame(wins[id])
	var card: Dictionary = S.CARDS[id]
	var tag: int = c.run.actions.faction(id)
	var unavailable := not S.selectable(id,c.run.bans)
	var blocked: bool = unavailable or c.run.actions.blocked(id)
	var glow := float(id==shown) if c.steady else lift[id]
	var hue := Color(E.ACCENT[tag]) if tag>=0 else Crest.color(id)
	var at: Vector2 = positions[id]
	var size := 68.+glow*22.
	var bright := id==shown
	c.draw_circle(at,35.,Color("091829"),true,-1.,true)
	c.arc(at,35.,.0,TAU,Color(hue,.88 if bright else .32),1.6)
	if selected or glow>.018:
		var seat := 1. if c.steady else smoothstep(0.,.24,clasp)
		var close := (1.-seat) if selected else 1.-glow
		c.halo(at,201.,148.,Color(hue,.115*float(selected)+.197*glow))
		for j: float in [0.,PI]:
			c.arc(at,42.+close*10.,j-.75+close*.9,j+.75+close*.9,GOLD if selected else Color(MINT,glow),2.)
		c.arc(at,38.,PI+.84,TAU-.84,Color(MINT,.87*glow),1.35)
		if selected and bright: c.shine(at+Vector2.from_angle(-2.167+close*1.26)*(42.+close*10.),GOLD,2.65+1.42*close)
	var tint := Color("92b6cc").lerp(Color.WHITE,1. if bright else glow)
	tint.a = .36 if owned or unavailable else (.75 if blocked and not bright else 1.)
	# Pass the pointer over the large rating to compare every unowned
	# strategy in place. The contact names and their hit areas stay fixed.
	var compare := float(comparing) if c.steady else comparison
	if owned: compare = 0.
	if compare<.5:
		tint.a *= 1.-smoothstep(0.,.5,compare)
		c.draw_texture_rect(Crest.seal(id),Rect2(at-Vector2.ONE*size*.5,Vector2.ONE*size),false,tint)
	else:
		var digit := hue.lerp(WHITE,.67 if bright else .23)
		var n := smoothstep(.5,1.,compare)
		c.number(at+Vector2(-30,12-4.*(1.-n)),str(card.defense),36,60.,Color(digit,n),CENTER)
		c.arc(at,31.,-PI*.5,TAU*card.defense/S.MAX_DEFENSE-PI*.5,Color(hue,n*.86),2.)
	if grade:
		for j in grade: c.diamond(at+Vector2((j-(grade-1)*.5)*9.,36.),5.5,Color(Crest.EDGES[grade]))
	var ink := DIM if unavailable else (WHITE if bright else (DIM if owned else Color("a9bfd1")))
	var x := at.x+52.+5.*glow
	var y := at.y+(0. if tag>=0 or owned or unavailable else 11.)
	c.legend(Vector2(x,y),card.name,36 if bright else 29,174.,ink)
	if owned:
		Chart.check_mark(c,Vector2(x+11.,at.y+23.),DIM)
		c.label(x+35.,at.y+30.,room.s.pilots[owned].name,19,DIM,124.)
		return
	if unavailable:
		c.label(x,at.y+32.,Msg.replay_absent_short,19,RED,169.)
	elif tag>=0:
		var p := Vector2(x+13.,at.y+25.)
		c.badge(tag,p,28.,Color(E.ACCENT[tag]))
		c.label(p.x+20.,p.y+8.,Run.P.NAMES[tag],20,RED if blocked else hue,92.)
		if blocked: c.label(p.x+118.,p.y+8.,Msg.ban_panel_offline,19,RED,60.)
		else: c.number(p+Vector2(118,7),"×6",21,44.,hue)

func _defenses(c: Variant,id: int,hue: Color) -> void:
	if not c.run.uses_defense(): return
	var value: int = S.CARDS[id].defense
	var width := SWEEP/S.MAX_DEFENSE
	var center: Vector2 = c.sky.center
	var radius: float = c.sky.frame.z+39.
	var bright := hue.lerp(WHITE,.27)
	c.arc(center,radius+14.,START,START+SWEEP,Color(MINT,.33),1.3)
	var pin := START+value*width
	for j in S.MAX_DEFENSE:
		var a := START+j*width
		var live := j<value
		var ink := Color(bright,.87 if live else .21)
		var start := a+(.004 if j%8==0 else .0017)
		var end := a+width-(.004 if j%8==7 else .0017)
		c.arc(center,radius,start,end,ink,6.5 if live else 3.)
	c.shine(center+Vector2.from_angle(pin)*radius,WHITE,3.55)
	if comparing: c.rule(1542.,889.,297.,bright)
	c.number(Vector2(1538.,864.),"%02d"%value,92,104.,WHITE,CENTER)
	c.label(1656.,848.,Msg.strategy_panel_defense_title,27,bright,184.)

func _detail(c: Variant,id: int,room: Room) -> void:
	if reading!=id:
		reading = id
		age = 0.
	var card: Dictionary = c.run.actions.preview(id)
	var tag: int = c.run.actions.faction(id)
	var hue := Color(E.ACCENT[tag]) if tag>=0 else Crest.color(id)
	var blocked: bool = c.run.actions.blocked(id)
	var owner := room.strategy_owner(id) if room else 0
	var x := DETAIL_X+(0. if c.steady else 10.*(1.-smoothstep(0.,.145,age)))
	var tint := hue.lerp(WHITE,.2)
	_defenses(c,id,hue)
	c.number(Vector2(x+554.,270.),serial(id),67,91.,tint)
	c.line(x+646.,232.,x+628.,282.,Color(DIM,.76),2.)
	c.number(Vector2(x+660.,270.),"%02d"%ids.size(),32,54.,DIM)
	var mode: String = Msg.dock_strategy_active if card.active else Msg.strategy_orders_passive
	if L.english: c.label(x,184.,mode,24,tint,235.)
	else:
		for j in mode.length():
			c.label(x,206.+25.*j,mode[j],21,tint,30.,CENTER)
	if owner:
		c.label(x+240.,183.,L.msg("strategy_panel_taken")+"    "+room.s.pilots[owner].name,22,WHITE,330.)
	elif wins[id]>0:
		Chart.trophy(c,Vector2(x+231.,172.),GOLD)
		c.number(Vector2(x+252.,181.),str(wins[id]),26,74.,GOLD)
	c.legend(Vector2(x-6. if L.english else x+38.,277.),card.name,88,500.,WHITE)
	var trigger := Msg.dock_strategy_initial_effect if tag>=0 else (Msg.strategy_panel_activate_at_the_dock if card.active else Msg.strategy_panel_automatic)
	c.label(x,348.,trigger,24,tint,360.)
	paragraph(c,Vector2(x,396.),706.,card.effect,28,WHITE,tint,2)
	if tag>=0:
		c.badge(tag,Vector2(x+19.,487.),40.,Color(E.ACCENT[tag]))
		c.label(x+52.,495.,L.fmt(Msg.dock_strategy_after_launching_with,[Run.P.NAMES[tag]]),24,RED if blocked else tint,594.)
		paragraph(c,Vector2(x,543.),708.,card.upgrade,26,WHITE,tint,2)
	elif id==S.RETEST:
		var color := tint if S.selectable(id,c.run.bans) else RED
		paragraph(c,Vector2(x,504.),706.,Forecast.replay_list(c.run),23,color,color,4)
	if blocked: paragraph(c,Vector2(x,626.),620.,Msg.strategy_panel_this_core_faction_is_restricted_you,22,RED,RED,2)

func draw(c: Variant) -> void:
	var room: Room = c.flow.coop.party.room if c.team else null
	var me: int = c.flow.coop.me if room else 0
	if room and room.s.stage!="strategy": return
	var my_turn := not room or room.strategy_turn()==me
	var taken := room and room.strategy_owner(shown)>0
	c.halo(Vector2(1320,405),1586.,797.,Color("010717",.58))
	if room: _crew(c,room,me)
	else: _context(c)
	_suspension(c)
	for id: int in ids: _contact(c,id,room)
	_detail(c,shown,room)
	var eligible := my_turn and not taken and shown==focus and S.selectable(shown,c.run.bans)
	if eligible:
		var action := L.fmt(Msg.strategy_panel_select,[S.CARDS[focus].name])
		c.command(OK,action,true,c.held=="pick")
