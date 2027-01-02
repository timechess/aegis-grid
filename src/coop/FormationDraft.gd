extends "../ui/port/Exhibit.gd"
const Room := preload("Room.gd")
const Archive := preload("../ui/archive/Bestiary.gd")
const Fleet := preload("../render/FleetArt.gd")
const Clock := preload("../ui/port/CrewClock.gd")
const BOUNTY_INK := [ICE,ICE,MINT,GOLD]
const COUNT := 6
const AXIS_Y := 759.
var dial := Clock.new()
var lift := PackedFloat32Array([0.,0.,0.,0.,0.,0.])
var touched := 0.
var mounted := ""

static func bay(i: int) -> Rect2:
	var u := (i-2.5)/2.5
	return Rect2(97.+i*291.,roundf(294.-35.*u*u),270.,402.)

# Reuse mounted FleetArt canvases. The same transforms that lift the
# projection also locate each ship, including asymmetric two-ship contracts.
func prepare(host: Control,cards: Array) -> void:
	c = host
	var layer: Node2D = c.previews
	var needed := 0
	for card: Dictionary in cards:
		var keys: String = card.ships
		needed += keys.length()
	while layer.get_child_count()<needed: layer.add_child(Fleet.new())
	for j in layer.get_child_count(): layer.get_child(j).visible = j<needed

func _ships(keys: String,first: int,pos: Vector2,strength: float,taken: bool,time: float) -> void:
	for j in keys.length():
		var model: Fleet = c.previews.get_child(first+j)
		var id := keys[j]
		var outline: Rect2 = Archive.FOOTPRINT[id]
		var pair := keys.length()>1
		var span := Vector2(109.,141.) if pair else Vector2(209.,176.)
		var factor := minf(span.x/outline.size.x,span.y/outline.size.y)*(.97+.05*strength)
		var anchor := pos+Vector2(j*115.-57.5,16.-32.*j) if pair else pos
		model.position = anchor-outline.get_center()*factor
		model.scale = Vector2.ONE*factor
		model.rotation = Archive.ROTATE.get(id,-.36)
		model.modulate = Color(.63,.75,.86,.57) if taken else WHITE
		model.set_preview(id,time)

func _order(turns: Array,current: int) -> void:
	var pitch := minf(359.,1264./turns.size())
	for i in turns.size():
		var id: int = turns[i]
		var active := current==id
		var p := Vector2(960.+(i-turns.size()*.5)*pitch+54.,180.)
		var tone: Color = c.art.COLORS[id-1]
		var dim := .98 if active else .67
		if active: halo(p+X*65.,428.,138.,Color(tone,.17))
		var radius := 30. if active else 24.
		c.art.sticker_seats.append(id)
		if not c.flow.comms.sticker(c,id,p,62.): c.art._portrait(id,p,radius,tone,dim)
		var label: String = c.art._name(id)
		var w := pitch-148.
		var face := Face.display()
		var sz := L.fitted(face,label,w,30 if active else 24)
		c.draw_string(face,p+Vector2(48.,sz*.35),label,LEFT,w,sz,WHITE if active else PALE)
		var start := p+Vector2(44.,26.)
		if i<c.state.draft.cursor: Chart.check_mark(c,p+X*(pitch-90.),MINT)
		if active:
			var travel := 1. if c.lab.steady else smoothstep(.0,.31,c.clock-c.since)
			var q := start+X*(w+12.)*travel
			beam(start,q,2.1,tone,Color(tone,.18))
			if travel<1.: spark(q,WHITE)
		if i+1<turns.size(): nav_mark(p+X*(pitch-57.),"step",Color(DIM,.60),22.)

func _target(active: int,rows: Array) -> int:
	# A click pins the subject of the detailed readout. Hover on a different
	# model can highlight it, but never moves the second-click target.
	if c.preview>=0 and c.preview<rows.size(): return c.preview
	if c.focus.begins_with("pick ") or c.focus.begins_with("inspect "):
		var i: int = c.focus.get_slice(" ",1).to_int()
		if i>=0 and i<rows.size(): return i
	for j in rows.size():
		var taken: int = rows[j].taken
		if (active and not taken) or (not active and taken==c.me): return j
	return 0

func _top(modules: bool,active: int) -> void:
	var wave: int = c.state.wave
	var mine: bool = active==c.me
	heading(wave,Msg.squad_art_module_draft if modules else Msg.squad_art_bounty_draft,ICE if modules else GOLD)
	if active:
		var caption := L.msg("squad_art_your_turn") if mine else L.msg("squad_art_waiting_for")%c.art._name(active)
		write(Vector2(527.,87.),caption,31,474.,MINT if mine else PALE,LEFT,Face.display())
		dial.c = c
		dial.face(Vector2(1564.,73.),c.party.room.remaining(),c.lab.steady,false,Room.Rules.TURN_MS[c.state.stage],3000)
	else:
		var caption := Msg.squad_art_picks_locked_bounties_next if modules and wave<14 else Msg.squad_art_picks_locked_returning_to_port
		write(Vector2(527.,87.),caption,28,747.,MINT)
	_order(c.state.draft.turns,active)

func _cargo(n: int,b: Rect2,p: Vector2,hot: float,taken: bool) -> void:
	var item: Dictionary = DATA[n]
	rank_at(b.position+Vector2(21.,47.),item.tier)
	if item.cargo: write(b.position+Vector2(130.,44.),Msg.dock_run_cargo,20,118.,DIM,RIGHT)
	Marks.paint(c,n,p,177.+hot*11.)
	module_title(b.position+Vector2(10.,291.),item.name,33,250.,DIM if taken else WHITE,MID)
	var tags: Array = item.tags
	var w := 43.
	for j in tags.size():
		var pt := b.position+Vector2(135.+(j-(tags.size()-1)*.5)*w,328.)
		badge(tags[j],pt,35.,.58 if taken else 1.)

func _bounty(card: Dictionary,b: Rect2,ink: Color) -> void:
	coin(b.position+Vector2(37.,37.),GOLD,1.22)
	num(b.position+Vector2(61.,50.),"+%d"%card.amount,38,93.,GOLD)
	var keys: String = card.ships
	for j in keys.length():
		var at := b.position+Vector2(10.,306.+(j-(keys.length()-1)*.5)*40.)
		var name_: String = Room.Rules.Stats.caption(keys[j])
		module_title(at,name_,27 if keys.length()>1 else 30,250.,ink,MID)

func _claim(b: Rect2,who: int,armed: bool,modules: bool) -> void:
	var p := b.position+Vector2(135.,367.)
	if who:
		var ink: Color = c.art.COLORS[who-1]
		Chart.check_mark(c,p-X*105.,ink)
		var caption: String = c.art._name(who)
		c.draw_string(Face.body(),p+Vector2(-80.,9.),caption,LEFT,192.,L.fitted(Face.body(),caption,192.,23),ink)
	elif armed:
		var action := Msg.dock_take if modules else Msg.squad_art_accept_bounty
		focus_mark(p,73.,GOLD,c.pick_sent)
		title(p+Vector2(-65.,9.),action,26,130.,GOLD,MID)

# The draft belongs to the defeated boss. Each contract actually spawns
# in the next lane, with that lane's difficulty and co-op multipliers.
static func attributes(id: String,cleared: int,level: int) -> Vector2:
	var wave := cleared+1
	var hp := Room.Rules.ordinary_hp(id,wave,level)
	var power: float = Room.Rules.Stats.row(id)[Room.Rules.Stats.DAMAGE]
	return Vector2(hp,power*Room.Rules.lane_damage(wave,level))

func _hull(p: Vector2) -> void:
	var rim := PackedVector2Array([Vector2(0,19),Vector2(-20,-1),Vector2(-20,-10),Vector2(-13,-17),Vector2(-6,-17),Vector2(0,-11),Vector2(6,-17),Vector2(13,-17),Vector2(20,-10),Vector2(20,-1),Vector2(0,19)])
	c.draw_colored_polygon(Transform2D(0.,p)*rim.slice(0,-1),Color(MINT,.11))
	trace(p,rim,MINT,2.6)
	trace(p,[Vector2(-14,-2),Vector2(-6,-2),Vector2(-2,-8),Vector2(2,5),Vector2(6,-2),Vector2(14,-2)],MINT,2.4)

func _strike(p: Vector2) -> void:
	var slug := PackedVector2Array([Vector2(-10,1),Vector2(6,-15),Vector2(19,-19),Vector2(15,-6),Vector2(-1,10),Vector2(-10,1)])
	c.draw_colored_polygon(Transform2D(0.,p)*slug.slice(0,-1),Color(RED,.16))
	trace(p,slug,RED,2.7)
	line(p+Vector2(1,-10),p+Vector2(10,-1),RED,2.35)
	line(p+Vector2(-14,5),p+Vector2(-5,14),RED,2.8)
	line(p+Vector2(-16,13),p+Vector2(-22,19),RED,2.4)
	line(p+Vector2(-10,17),p+Vector2(-14,21),RED,2.4)

func _attributes(keys: String) -> void:
	# The two readings follow the left-to-right order of the ships above.
	halo(Vector2(960.,887.),2330.,424.,Color(DEEP,.86))
	if keys.length()==2:
		line(Vector2(960.,843.),Vector2(960.,921.),Color(SOFT,.49))
	for j in keys.length():
		var values := attributes(keys[j],c.state.wave,c.state.difficulty)
		var p := Vector2(960.+(j-(keys.length()-1)*.5)*512.,882.)
		_hull(p-X*175.)
		num(p+Vector2(-134.,17.),str(int(values.x)),49,133.,WHITE)
		_strike(p+X*39.)
		num(p+Vector2(80.,17.),String.num(values.y,2),49,153.,WHITE)

func draw(host: Control) -> void:
	c = host
	var active: int = c.party.room.current_pick()
	var rows: Array = c.state.draft.cards
	var modules: bool = c.state.stage=="module"
	var time: float = .0 if c.lab.steady else c.clock
	var same: bool = mounted==c.state.stage
	mounted = c.state.stage
	var dt := clampf(time-touched,.0,.1)
	touched = time
	var detail := _target(active,rows)
	var rail := .0
	var selected := ICE
	var ship := 0
	c.previews.position = c.offset
	halo(Vector2(960.,508.),2988.,1432.,Color(DEEP,.76))
	_top(modules,active)
	for i in rows.size():
		var card: Dictionary = rows[i]
		var taken: int = card.taken
		var hot := i==detail
		var available: bool = not taken and active==c.me
		var armed: bool = available and c.preview==i
		var key := ("pick %d" if available else "inspect %d")%i
		var b := bay(i)
		c.zones[key] = b
		var dest := 1. if hot else (.34 if c.focus==key else 0.)
		lift[i] = move_toward(lift[i],dest,1. if not same or c.lab.steady else dt*7.8)
		var k := smoothstep(.0,1.,lift[i])
		var settle := 1. if c.lab.steady or c.state.draft.cursor>0 else smoothstep(.0,.24,c.clock-c.since-i*.035)
		b.position.y += 28.*(1.-settle)-13.*k
		var ink: Color = Inlay.fleet(DATA[card.module].tags,Color("83b2d2")) if modules else BOUNTY_INK[card.amount]
		if armed: ink = ink.lerp(AMBER,.62)
		if taken: ink = SOFT.darkened(.26)
		var p := b.position+Vector2(135.,151.-4.*k)
		_field(b,ink,not taken,k,.0,246.)
		_project(p,ink,184.,k,time*.69+i*1.11,95.+4.*k)
		if modules:
			_cargo(card.module,b,p,k,taken!=0)
		else:
			_ships(card.ships,ship,p,k,taken!=0,time)
			ship += card.ships.length()
			_bounty(card,b,DIM if taken else WHITE)
		if taken: c.draw_rect(Rect2(b.position+Vector2(0.,54.),Vector2(270.,195.)),Color(DEEP,.34))
		_claim(b,taken,armed,modules)
		if hot:
			rail = p.x
			selected = GOLD if armed else ink.lerp(WHITE,.22)
	axis(AXIS_Y,rail,selected)
	if modules: brief(rows[detail].module,selected)
	else: _attributes(rows[detail].ships)
