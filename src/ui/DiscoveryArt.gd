extends "port/Exhibit.gd"

# A single comparison rail for discoveries, exchanges and boss contracts.
# The item opens its archive in an ordeal. Only the lower latch takes it.
const LATCH := 694.
const STRIP := 770.

static func station(i: int,count: int) -> Rect2:
	var stride := minf(540.,1700./maxi(1,count))
	return Rect2(960.+(i-count*.5)*stride+12.,146.,stride-24.,595.)

static func claim(i: int) -> Rect2:
	var b := station(i,3)
	return Rect2(b.position.x,LATCH-45.,b.size.x,90.)

func _display(b: Rect2,n: int,tags: Array,lift: float,age: float,amount: int) -> Color:
	var width := b.size.x
	var x := b.get_center().x
	var ink := Inlay.fleet(tags,ICE).lerp(WHITE,.14)
	var k := smoothstep(0.,.34,age)
	var arc_y := 33.*pow((x-960.)/640.,2.)
	var cy := 315.-arc_y-15.*lift+32.*(1.-k)
	var p := Vector2(x,cy)
	var size := minf(209.,width*.55)*(1.+.08*lift)
	var half := minf(192.,width*.44)
	# The sides remain open. An oblique pair of instrument arcs resolves
	# around the selected model, with the source colour pooled underneath.
	var spread := minf(147.,width*.387)
	halo(p,spread*4.2,461.,Color(ink,.14+.09*lift))
	var tick := .19*lift+.36*(1.-k)
	for side in 2:
		var a := PI*side-.81+tick
		arc(p,spread,a,a+1.51*k,Color(ink,.19+.58*lift),1.47)
		arc(p,spread+7.,a+.36,a+(.69+.42*lift)*k+.36,Color(ink,.41+.57*lift),2.1)
		if lift>.0:
			spark(p+Vector2.from_angle(a)*spread,Color(ink,lift),.93)
	var drift := now if c.lights.is_processing() else .0
	var base := Vector2(x,406.-arc_y*.52)
	_project(p,ink,size,lift,drift*.64+x*.004,base.y-p.y)
	Marks.paint(c,n,p,size*(.93+.07*k))
	rank_at(Vector2(x-half,203.),DATA[n].tier)
	if amount>0:
		coin(Vector2(x+half-69.,189.),GOLD,1.19)
		num(Vector2(x+half-48.,202.),"+%d"%amount,34,57.,GOLD)
	elif DATA[n].cargo:
		write(Vector2(x+half-109.,200.),Msg.dock_run_cargo,23,109.,PALE,RIGHT)
	module_title(Vector2(b.position.x+5.,479.),DATA[n].name,40 if width>420. else 34,width-10.,WHITE if lift>.17 else PALE,MID)
	if r.triple_parts(n).size()>=2:
		seal(base+Y*22.,"up",GOLD)
	return ink

func _latch(b: Rect2,action: String,hot: bool,held: bool) -> void:
	var p := Vector2(b.get_center().x,LATCH+float(held)*3.)
	var w := minf(289.,b.size.x-52.)
	var tone := GOLD if hot else DIM
	if hot:
		halo(p,w*1.7,111.,Color(GOLD,.17))
		var measured := Face.display().get_string_size(L.t(action),LEFT,-1,30).x
		focus_mark(p,minf(w*.5,measured*.5+26.),tone,held)
	title(p+Vector2(-w*.5,11.),action,30,w,tone,MID)

func _heading(task: int) -> void:
	var caption := Msg.port_view_discovery
	if task==4: caption = L.t(Msg.dock_star_chart_pick_the_next_offer).get_slice("  /  ",0)
	elif task==59: caption = Msg.dock_cargo_trade
	elif task<0: caption = L.t(Msg.dock_ordeal).get_slice("    /    ",0)
	heading(r.wave,caption)
	if task<0: button(Layout.BACK,"exit",Msg.ban_panel_bridge,"bridge")
	elif task==59: back("reselect")
	elif task==0 and r.pending.front().left>1:
		write(Vector2(559.,86.),L.msg("dock_picks_remaining")%r.pending.front().left,25,467.,GOLD)
	elif task==4:
		coin(Layout.MONEY-Y*85.,GOLD,1.26)
		num(Layout.MONEY+Vector2(26.,-72.),str(r.p.funds),38,83.,GOLD)

func _risk(b: Rect2,choice: Dictionary) -> void:
	var center := Vector2(b.get_center().x,595.)
	var color := Color("ffab91")
	var text := Flight.ordeal(choice)
	var font := Face.body()
	var w := minf(b.size.x-91.,font.get_string_size(text,LEFT,-1,25).x)
	var p := center-X*(w+46.)*.5
	for i in 3:
		var a := p+X*i*9.
		line(a+Y*9.,a+Vector2(7.,-9.),color if i<=choice.grade else Color(color,.27),3.75)
	write(p+Vector2(46.,9.),text,25,w+3.,color)
	beam(center-X*186.+Y*35.,center+Y*35.,1.3,Color(color,0.),Color(color,.48))
	beam(center+Y*35.,center+X*186.+Y*35.,1.3,Color(color,.48),Color(color,0.))

func draw(ordeal: bool) -> void:
	var task: int = -1 if ordeal else r.pending.front().type
	var items: Array = r.burden.choices if ordeal else r.pending.front().choices
	if items.is_empty(): return
	var count := items.size()
	var active: int = c.active_station() if ordeal else c.keyboard_choice
	if active<0 or active>=count:
		active = 0
		for j in count:
			if station(j,count).has_point(c.pointer): active = j
	_heading(task)
	var focus_n := 0
	var focus_tint := ICE
	for j in count:
		var b := station(j,count)
		var hit := b
		var choice: Dictionary = items[j] if ordeal else {}
		var n: int = choice.id if ordeal else items[j]
		var tags: Array = c.draft_tags(choice) if ordeal else r.available_tags(n)
		var hot := j==active
		var moving: bool = c.lights.is_processing()
		var lift: float = smoothstep(.0,1.,c.hover_lift[j]) if moving and j<c.hover_lift.size() else float(hot)
		var age: float = maxf(.0,(c.draft_age if ordeal else c.sparkle)-j*.045) if moving else 1.
		if ordeal: hit.size.y = 492.
		var key := ("reward %d" if ordeal else "choice %d")%j
		c.zone(hit,key)
		var color := _display(b,n,tags,lift,age,choice.get("funds",0))
		c.reward_badges(n,b.position.x,499.,b.size.x,tags)
		if hot:
			focus_n = n
			focus_tint = color
		if c.read_only: continue
		if ordeal:
			_risk(b,choice)
			c.zone(claim(j),"claim %d"%j)
			var take := Msg.dock_take
			if n!=Run.TRANSFER and not r.can_receive(n): take = Msg.dock_hold_until_launch
			if hot: _latch(b,take,true,c.pressed=="claim %d"%j)
			else:
				var pos := Vector2(b.get_center().x,LATCH)
				trace(pos,[Vector2(-7,0),Vector2(0,-7),Vector2(7,0),Vector2(0,7),Vector2(-7,0)],DIM,1.8)
		elif task==4:
			coin(Vector2(b.get_center().x-29.,601.),GOLD,1.08)
			num(Vector2(b.get_center().x-6.,612.),str(r.quoted(n,1)),31,69.,GOLD)
			if hot: _latch(b,Msg.dock_stock,true,c.pressed==key)
		elif hot: _latch(b,Msg.dock_take if task==0 else Msg.dock_trade,true,c.pressed==key)
	brief(focus_n,focus_tint,889.)
	axis(STRIP,station(active,count).get_center().x,focus_tint)
	if task==0 and c.promotion_slot>=0 and r.slots[c.promotion_slot].get("elite",false):
		var current: int = c.promotion_slot
		var promoted := L.fmt(Msg.dock_promoted_to_elite,[DATA[r.at(current)].name,Dialog.berth(current)])
		write(Vector2(874.,84.),promoted,23,954.,GOLD,RIGHT)
