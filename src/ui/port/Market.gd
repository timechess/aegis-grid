extends "Exhibit.gd"
const Mooring := preload("Mooring.gd")
var lens: Mooring

func mount(host: Control,screen: Mooring) -> void:
	c = host
	lens = screen

func _quote(i: int) -> void:
	var b := Layout.offer(i,r.offers.size())
	var id := r.offers[i]
	var icon := Layout.icon_at(b)
	if not id:
		var p := icon+Y*91.
		beam(p-X*87.,p,1.5,Color(SOFT,0.),SOFT)
		beam(p,p+X*87.,1.5,SOFT,Color(SOFT,0.))
		arc(p-Y*102.,21.,.21,TAU-.21,Color(SOFT,.55))
		line(p-Vector2(8.,102.),p+Vector2(8.,-102.),SOFT)
		return
	var d: Dictionary = DATA[id]
	var hot: bool = c.zone(b,"offer %d"%i)
	var armed: bool = c.offer==i and c.armed_id==id
	var focus: float = 1. if armed or (hot and lens.low_motion) else lens.trade_focus[i]
	var age := 0. if lens.low_motion else now
	var frost: float = c.lights.market.frost(i,r.offers.size()) if c.lights.is_processing() else float(r.frozen)
	var elite := r.offer_elite(i)
	var instant: bool = d.get("instant",false)
	var cost := r.price(i)
	var poor := r.p.funds<cost
	var tight: bool = c.cargo_blocked(i)
	var shown := r.offer_tags(i)
	var base := Inlay.fleet(shown)
	var ink := base if base.a>0. else Color("8fb3cb")
	var tone := ink.lerp(GOLD,.23) if armed or elite else ink
	var lift := 0. if lens.low_motion else roundf(11.*focus)
	b.position.y -= lift
	icon.y -= lift
	var top := b.position
	var w := b.size.x
	var wide := w>255.
	var side := (176. if wide else 161.)+focus*10.
	_field(b,tone,base.a>0.,focus,frost)
	_project(icon,tone,side,focus,age*.64+i*2.1)
	var bob := 0. if lens.low_motion else 2.75*sin(age*1.6+i*1.36)
	Marks.paint(c,id,icon+Y*(bob-6.*focus),side)
	var price := DIM if poor else (MINT if cost<r.base_price(id) else GOLD)
	rank_at(top+Vector2(16.,41.),d.tier)
	coin(top+Vector2(w-58.,30.),price,.99)
	num(top+Vector2(w-39.,42.),str(cost),34,34.,price)
	var count := 0 if elite else mini(2,r.triple_parts(id).size())
	if count:
		for j in 2:
			var a := icon+Vector2((j-.5)*26.,92.)
			line(a-X*9.,a+X*9.,Color(DEEP,.95),9.)
			line(a-X*9.,a+X*9.,GOLD if j<count else SOFT,4.3)
	var name_pos := top+Vector2(10.,278.)
	write(name_pos,d.name,32 if wide else 29,w-20.,GOLD if elite else WHITE,MID,Face.display())
	var extra := ""
	if elite: extra = L.msg("build_panel_elite")
	elif instant: extra = L.msg("dock_instant")
	elif d.get("consume",false): extra = L.msg("dock_single_use")
	elif d.cargo: extra = L.msg("dock_run_cargo")
	elif r.receipts.has(i): extra = L.t({4:Msg.dock_chart,82:Msg.dock_target}.get(r.receipts[i],""))
	elif r.has(36) and r.echoes.has(id): extra = "%03d"%id
	var foot := top+Vector2(w*.5,310.)
	if armed or (hot and (tight or poor)):
		var action := Msg.port_select if id==82 else Msg.dock_buy
		if tight: action = Msg.port_full
		elif poor: action = Msg.port_short
		var accent := RED if tight or poor else GOLD
		write(foot+Vector2(-76.,9.),action,24,152.,accent,MID,Face.display())
		var width := Face.display().get_string_size(L.t(action),LEFT,-1,24).x
		focus_mark(foot,minf(w*.5-13.,width*.5+23.),accent)
	else:
		_badges(foot,w-26.,shown,r.badges.get(i,-1) if id==Run.TRANSFER else -1,extra,GOLD if elite else (MINT if instant else PALE))
	if r.has(58) and r.frequency.has(d.tier):
		beam(top+Vector2(18.,49.),top+Vector2(75.,49.),2.,AMBER,Color(AMBER,0.))

func _badges(p: Vector2,w: float,tags: Array,grant: int,extra: String,tone: Color) -> void:
	var size := 32.
	var label := minf(98.,Face.body().get_string_size(extra,LEFT,-1,20).x+4.) if extra else 0.
	var inset := 24. if grant>=0 else 0.
	var ids := [grant] if grant>=0 else tags
	var span := minf(41.,(w-label-inset)/maxi(1,ids.size()))
	var x := p.x-(ids.size()*span+label+inset)*.5
	if grant>=0:
		write(Vector2(x,p.y+7.),"+",24,23.,MINT)
		x += inset
	for t: int in ids:
		badge(t,Vector2(x+span*.5,p.y),minf(span-3.,size))
		x += span
	if extra: write(Vector2(x,p.y+7.),extra,20,label,tone,MID)

# The counter borrows the existing store footprint only for a live cargo
# drag. Its layout and the release test both consult the same rectangle.
func receive_cargo() -> void:
	var area := lens.sale()
	if not area.has_area(): return
	var hot: bool = c.zone(area,"sell_drop")
	var at := lens.receiver()
	var value := "+%d"%r.sell_value(c.drag_from)
	var caption := L.msg("port_sell_release" if hot else "port_sell")
	var ink := WHITE if hot else GOLD
	var phase := 0. if lens.low_motion else now
	var closing := lens.deposit
	var strength := .62+.33*closing+.05*cos(phase*3.)
	var warm := Color(GOLD,.6*strength)
	var shade := Color(DEEP,.87)
	if area.size.y<100.:
		var centre := area.get_center()
		beam(centre-X*214.,centre-X*133.,71.,Color(DEEP,0.),shade)
		beam(centre-X*133.,centre+X*181.,71.,shade,Color(DEEP,.35))
		halo(centre,442.,97.,Color(AMBER,.13*strength))
		for sign_: int in [-1,1]:
			var line_ := centre+Y*sign_*(33.-closing*4.)
			beam(line_-X*175.,line_+X*166.,1.6,Color(GOLD,.0),warm)
		arc(at,23.-closing*2.,phase*.56+.31,phase*.56+5.67,ink,1.8)
		if hot: Marks.paint(c,r.at(c.drag_from),at,41.)
		else: seal(at,"shop",ink)
		var label := at+Vector2(34.,9.)
		var price := centre+Vector2(96.,-1.)
		write(label,caption,25,price.x-label.x-23.,ink,MID)
		coin(price,GOLD,1.)
		num(price+Vector2(21.,12.),value,33,66.,GOLD)
		return
	title(Vector2(1534.,166.),Msg.dock_market,33,184.)
	coin(Layout.MONEY,GOLD,1.11)
	num(Layout.MONEY+Vector2(24.,13.),"%02d"%r.p.funds,40,75.,GOLD)
	beam(Vector2(1500.,203.),Vector2(1867.,203.),1.6,Color(ICE,.49),Color(ICE,.0))
	halo(at,450.,423.,Color(AMBER,.18*strength))
	halo(at,246.,212.,Color(DEEP,.93))
	var radius := 95.-14.*closing
	for j in 3:
		var angle := TAU*j/3.+phase*.26
		arc(at,radius,angle+.069,angle+1.99,warm,1.55)
		arc(at,radius+6.,angle+.062,angle+.47,ink,2.3)
		var d := Vector2.from_angle(angle+.016)
		spark(at+d*radius,ink,1.)
	for sign_: int in [-1,1]:
		var nose := at+X*sign_*(radius+24.-closing*8.)
		nav_mark(nose,"step",ink,25.,hot,sign_>0)
		beam(nose+X*sign_*19.,nose+X*sign_*70.,1.4,warm,Color(AMBER,0.))
	if hot:
		Marks.paint(c,r.at(c.drag_from),at,113.+closing*18.)
	else:
		coin(at,ink,2.41)
		arc(at,41.,phase*.36+.49,phase*.36+4.48,Color(GOLD,.46),1.57)
	var text_at := Vector2(area.position.x,at.y+166.)
	title(text_at,caption,33,area.size.x,ink,MID)
	coin(at+Vector2(-42.,214.),GOLD,1.35)
	num(at+Vector2(-11.,231.),value,49,111.,GOLD)
	beam(Vector2(1494.,788.),Vector2(1858.,788.),1.5,Color(GOLD,.51),Color(GOLD,.0))

func panel() -> void:
	if lens.sale().has_area(): return
	var opened := lens.market_visible()
	var b := Layout.STORE
	var hover: bool = c.zone(b,"shop")
	var at := b.position+Y*40.
	var ink := WHITE if hover else ICE
	halo(at+X*154.,777.,165.,Color(DEEP,.93))
	halo(at+X*334.,336.,151.,Color(DEEP,.87))
	if hover: halo(b.get_center(),263.,85.,Color(ICE,.13))
	if opened:
		nav_mark(at+X*33.,"loadout",ink,43.,hover)
		title(at+Vector2(71.,11.),Msg.dock_loadout,29,158.,ink)
	else:
		seal(at+X*67.,"shop",ink)
		title(at+Vector2(98.,11.),Msg.port_shop,31,112.,ink)
		if r.frozen: seal(at+X*205.,"lock",ICE)
	beam(at+Vector2(18.,28.),at+Vector2(224.,28.),1.6,Color(ink,.8 if hover else .39),Color(ink,0.))
	_balance(Layout.MONEY)
	if not opened: return
	c.lights.market.reset(r.frozen)
	# Attenuate the bright planetary limb only where it crosses the bench.
	var middle := Vector2(1116.,411.)
	halo(middle,2256.,937.,Color(DEEP,.51))
	title(Vector2(384.,174.),Msg.dock_market,39,180.)
	rank_at(Vector2(592.,172.),r.tier)
	if r.tier<6 and not c.read_only:
		var rect := Layout.UPGRADE
		if r.upgraded:
			write(rect.position+Vector2(14.,49.),Msg.dock_upgraded,23,195.,DIM)
		else:
			_command(rect,"up",Msg.dock_upgrade,r.cost)
	for i in r.offers.size(): _quote(i)
	if c.read_only:
		if r.frozen: seal(Vector2(728.,160.),"lock",ICE)
		return
	var controls := Layout.ICE.merge(Layout.ROLL)
	var bench := controls.get_center()
	halo(bench-X*113.,997.,295.,Color(DEEP,.97))
	halo(bench-X*124.,620.,138.,Color(DEEP,.95))
	_command(Layout.ICE,"lock",Msg.port_unfreeze if r.frozen else Msg.port_freeze)
	_command(Layout.ROLL,"roll",Msg.effect_text_reroll,1)
	var hint := ""
	if Layout.ICE.has_point(c.pointer) and not c.lights.thawing():
		if not r.frozen: hint = L.msg("dock_frozen_until_next_dock")
	elif Layout.ROLL.has_point(c.pointer):
		hint = Forecast.roll_hint(r,false)
	if hint: write(Vector2(1364.,788.),hint,19,494.,ICE,RIGHT)

func _command(b: Rect2,key: String,caption: String,cost := -1) -> void:
	var hot: bool = not c.read_only and c.zone(b,key)
	var frozen := key=="lock" and r.frozen
	var free := key=="roll" and r.p.free>0
	var hue := MINT if free else (ICE if frozen or key=="lock" else GOLD)
	var price := hue if r.p.funds>=cost or free else DIM
	var p := b.position+Y*(b.size.y*.5)
	var size := 24 if key=="up" else 28
	var k := 1. if hot else (.72 if frozen else .35)
	var cold := WHITE if hot else (ICE if frozen else PALE)
	if key!="up":
		var a := p+X*10.
		var z := p+X*(b.size.x-9.)
		var accent := hue if frozen or hot else ICE
		var strength := .23 if frozen or hot else .093
		beam(a,z,65.,Color(accent,strength),Color(accent,.01))
		trace(a,[Vector2(0.,-12.),Vector2(0.,-22.),Vector2(10.,-32.),Vector2(57.,-32.)],Color(accent,.36+k*.54),1.65)
		if frozen or hot: beam(a+Y*32.,z+Y*32.,1.7,Color(accent,0.),accent)
	var icon := p+X*(46. if key!="up" else 32.)
	var end := p+X*b.size.x
	if hot or frozen:
		halo(b.get_center(),b.size.x*1.23,b.size.y,Color(hue,.18))
		arc(icon,24.,-.56,4.24,Color(hue,.72))
	if key=="lock": seal(icon,key,hue if frozen or hot else cold)
	else: nav_mark(icon,"refresh" if key=="roll" else "upgrade",hue if hot else cold,37.,hot)
	var left := icon+X*36.
	var label_w := 101. if key=="lock" else (96. if key=="roll" else 86.)
	write(left+Y*size*.36,caption,size,label_w,cold,LEFT,Face.display())
	if cost>=0:
		var at := left+X*(label_w+12.)
		if free:
			write(at+Vector2(-7.,8.),L.msg("dock_free")+" ×"+str(r.p.free),21,end.x-at.x-2.,MINT,MID)
		else:
			coin(at,price,.9)
			num(at+Vector2(20.,11.),str(cost),31,53.,price)
	var line_y := 29. if key=="up" else 32.
	var start := p+Vector2(13.,line_y)
	beam(start,end+Vector2(-11.,line_y),1.6,Color(hue,k),Color(hue,.05))
	if hot: spark(start+X*7.,hue,.8)

func _balance(at: Vector2) -> void:
	var over: bool = not c.read_only and c.zone(Rect2(at+Layout.LEDGER.position-Layout.MONEY,Layout.LEDGER.size),"ledger")
	coin(at,GOLD,1.11)
	num(at+Vector2(24.,13.),"%02d"%r.p.funds,40,75.,WHITE if over else GOLD)
	if over:
		beam(at+Vector2(-9,21),at+Vector2(94,21),1.4,AMBER,Color(AMBER,0.))
		halo(at+X*31,171.,61.,Color(AMBER,.12))
