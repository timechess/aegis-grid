extends Control

# The tree lives in a single chart. Contacts and flight paths use the same
# world coordinates, independent of the viewing window and inspection pane.
const Rules := preload("res://src/campaign/TrialRules.gd")
const Marks := preload("TrialMarks.gd")
const Contact := preload("res://src/coop/BossContact.gd")
const Stats := preload("res://src/enemies/EnemyStats.gd")
const UI := preload("../port/OpticalDesk.gd")
const L := UI.L
const Msg: Dictionary = L.Lex.ZH.messages
const COLD := Color("7a9cba")
const AMBER := Color("ffbf73")
const GLOW := Color("a5edff")
const INK := Color("081829")
const BOUNDS := Vector2(4252,1830)
const RADIUS := 42.
const PITCH := 55.
const POS := {
	"plating":Vector2(111,276), "barrage":Vector2(111,610),
	"cold":Vector2(583,112), "barrier":Vector2(544,276), "regrowth":Vector2(531,442),
	"shrapnel":Vector2(544,610), "fragile":Vector2(583,779),
	"cannon_resist":Vector2(982,112), "wake_resist":Vector2(943,276),
	"ram_resist":Vector2(930,442), "etch_resist":Vector2(943,610), "laser_resist":Vector2(982,779),
	"nightmare":Vector2(1442,442), "formation":Vector2(1442,776),
	"escort":Vector2(111,1290), "veterancy":Vector2(930,977),
	"legacy":Vector2(624,1130), "rotation":Vector2(594,1290),
	"remnant":Vector2(930,1450), "cover":Vector2(1341,1594), "reserves":Vector2(1384,1162),
	"kite":Vector2(1863,118), "jelly":Vector2(1819,351), "wyrm":Vector2(1790,584),
	"clock":Vector2(1780,817), "crab":Vector2(1790,1050), "lyre":Vector2(1819,1283),
	"moth":Vector2(1863,1516),
	"brownout":Vector2(2231,612), "disrepair":Vector2(2707,176), "outage":Vector2(2648,374),
	"shortage":Vector2(2627,612), "confusion":Vector2(3045,858),
	"rust":Vector2(3126,156), "blackout":Vector2(3071,306), "drain":Vector2(3051,451),
	"ration":Vector2(3045,591), "drought":Vector2(3039,704),
	"suppression":Vector2(3670,212), "last_shield":Vector2(3631,444), "grounded":Vector2(3618,670),
	"shutdown":Vector2(3646,978), "throttle":Vector2(2659,978), "heat":Vector2(2686,1122),
	"wear":Vector2(2740,1297), "backlash":Vector2(3089,1072), "thrust":Vector2(3109,1310),
	"thermal":Vector2(3624,1222), "embargo":Vector2(3816,1532),
	"pursuit":Vector2(2380,1515),"toll":Vector2(2380,1694),
	"scorch":Vector2(3044,1515),"cordon":Vector2(3044,1694)
}
var glass := UI.new()
var contacts: Array[Contact] = []
var selected := {}
var collected := {}
var focus_id := "plating"
var focus_tier := 1
var zoom := 1.
var origin := Vector2.ZERO
var steady := false
var flash_id := ""
var flash := -1.
var time := 0.

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	glass.c = self
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in Stats.BOSSES.size():
		var boss := Contact.new()
		add_child(boss)
		boss.hide()
		contacts.append(boss)

static func heading(id: String) -> String:
	return L.msg("ace_"+id)

static func title_of(id: String) -> String:
	var key: Variant = Rules.BOSS.find_key(id)
	return L.t(Stats.caption(key))+" / "+heading(id) if key!=null and L.english else heading(id)

static func short_name(id: String) -> String:
	var text := heading(id)
	return text.get_slice("「",1).trim_suffix("」") if "「" in text else text

static func effect(id: String,tier: int) -> String:
	return L.msg("ace_"+id+"_"+str(tier))

static func symbol(c: Control,id: String,point: Vector2,span: float,tint: Color) -> void:
	if not Marks.CUTS.has(id):
		var stamp := preload("res://src/render/bosses/Heraldry.gd").new()
		stamp.c = c
		stamp.crest(Rules.BOSS.find_key(id),point,span*.4,tint)
		stamp.flush()
		return
	c.draw_texture_rect(Marks.texture(id),Rect2(point-Vector2.ONE*span*.5,Vector2.ONE*span),false,tint)

func fit_scale() -> float:
	return minf(size.x/BOUNDS.x,size.y/BOUNDS.y)

func reset() -> void:
	focus_id = "plating"
	focus_tier = selected.get(focus_id,1)
	zoom = clampf(size.x/2116.,.84,1.03)
	origin = Vector2.ZERO
	pan(Vector2.ZERO)

func pan(delta: Vector2) -> void:
	origin += delta
	var space := size-BOUNDS*zoom
	for i in 2:
		origin[i] = space[i]*.5 if space[i]>0 else clampf(origin[i],space[i],0.)
	queue_redraw()

func magnify(factor: float,anchor: Vector2) -> void:
	var world := (anchor-origin)/zoom
	zoom = clampf(factor,fit_scale(),1.62)
	origin = anchor-world*zoom
	pan(Vector2.ZERO)

func locate(id: String,tier := 0) -> void:
	focus_id = id
	focus_tier = tier if tier else selected.get(id,1)
	if zoom<.65: magnify(.86,position_of(id))
	var p := position_of(id)
	var safe := p.clamp(Vector2(90,78)*zoom,size-Vector2(295,88)*zoom)
	pan(safe-p)

func position_of(id: String) -> Vector2:
	return origin+Vector2(POS[id])*zoom

func tier_point(id: String,n: int) -> Vector2:
	var boss := not Marks.CUTS.has(id)
	return position_of(id)+Vector2((94 if boss else 76)+(n-1)*PITCH,33 if boss else 22)*zoom

func at(p: Vector2) -> String:
	if not Rect2(Vector2.ZERO,size).has_point(p): return ""
	var q := (p-origin)/zoom
	for id: String in POS:
		var local: Vector2 = q-POS[id]
		var boss := not Marks.CUTS.has(id)
		if absf(local.y)>64 or local.x>246 or local.x< -68: continue
		if local.length()<(67 if boss else 50): return "label "+id
		for i: int in Rules.COST[id].size():
			if Rect2(tier_point(id,i+1)-Vector2(26,21)*zoom,Vector2(52,45)*zoom).has_point(p):
				return "tier "+id+" "+str(i+1)
		if Rect2(43,-46,201,46).has_point(local): return "label "+id
	return ""

func hover(action: String) -> void:
	focus_id = action.get_slice(" ",1)
	focus_tier = int(action.get_slice(" ",2)) if action.begins_with("tier ") else selected.get(focus_id,1)
	queue_redraw()

func move(direction: Vector2) -> void:
	if direction.x and focus_tier+int(direction.x) in range(1,Rules.COST[focus_id].size()+1):
		focus_tier += int(direction.x)
		locate(focus_id,focus_tier)
		return
	var best := INF
	var target := ""
	for id: String in POS:
		var delta: Vector2 = POS[id]-POS[focus_id]
		var along := direction.dot(delta)
		var across := absf(direction.cross(delta))
		if along<80. or along<across*.42: continue
		var score := along+across*1.64
		if score<best:
			best = score
			target = id
	if target!="": locate(target,Rules.COST[target].size() if direction.x<0 else 1)

func parent() -> String:
	if Rules.ANY_OF.has(focus_id) and not Rules.any_parent(focus_id,selected):
		return Rules.ANY_OF[focus_id][0]
	for id: String in Rules.REQUIRES.get(focus_id,[]):
		if not selected.has(id): return id
	return ""

func missing() -> String:
	var names := PackedStringArray()
	if Rules.ANY_OF.has(focus_id) and not Rules.any_parent(focus_id,selected):
		names.append(L.t(Msg.ace_any_resist))
	for id: String in Rules.REQUIRES.get(focus_id,[]):
		if not selected.has(id): names.append(heading(id))
	return (" + " if L.english else "、").join(names)

func _pin(id: String,out := false) -> Vector2:
	var tail := 228. if Rules.COST[id].size()==3 or id=="barrage" else 190.
	return POS[id]+Vector2(tail if out else -44.,0)

func _edge(at: Vector2) -> float:
	if zoom<.55: return 1.
	var margin := at.min(size-at)
	return smoothstep(-28.,57.,minf(margin.x,margin.y))

func _path(a: Vector2,b: Vector2,live: bool,accent := false,flow := true,bow := 0.,corner := Vector2.INF) -> void:
	var span := (b-a).length()
	if span<1.: return
	var start := origin+a*zoom
	var end := origin+b*zoom
	if not Rect2(start,end-start).abs().grow(24.).intersects(Rect2(Vector2.ZERO,size)): return
	var center := Vector2((b.x-a.x)*.56,0)
	var p := a+center
	var q := b-center
	if corner.is_finite():
		p = a.lerp(corner,2./3.)
		q = b.lerp(corner,2./3.)
	elif not flow:
		p = a.lerp(b,1./3.)-Vector2(bow/3.,0)
		q = a.lerp(b,2./3.)-Vector2(bow/3.,0)
	var count := clampi(ceili(span*.08),4,56)
	var line := PackedVector2Array()
	var inks := PackedColorArray()
	var color := AMBER if live else (GLOW if accent else COLD)
	var weight := .82 if live else (.86 if accent else .53)
	for i in count+1:
		var at := origin+a.bezier_interpolate(p,q,b,i/float(count))*zoom
		line.append(at)
		inks.append(Color(color,weight*_edge(at)))
	draw_polyline_colors(line,inks,maxf(1.2,(2.1 if live else 1.6)*zoom),true)
	if flow and span>138. and accent:
		var ix := floori(count*.58)
		var at := line[ix]
		var dir := (line[ix+1]-line[ix-1]).normalized()
		for side: int in [-1,1]:
			glass.line(at,at-dir*9.*zoom+dir.orthogonal()*side*5.*zoom,Color(color,_edge(at)),1.8)

func _link(a: String,b: String) -> void:
	_path(_pin(a,true),_pin(b),selected.has(a),b==focus_id)

func _joint(p: Vector2,ready: bool,gate := false) -> void:
	var at := origin+p*zoom
	var tint := AMBER if ready else COLD
	glass.alpha = _edge(at)
	if gate:
		var r := maxf(3.5,6.*zoom)
		glass.dot(at,r+1.5,INK)
		glass.arc(at,r,0,TAU,tint,maxf(1.2,1.8*zoom))
		if ready: glass.dot(at,r*.48,tint)
	else:
		glass.dot(at,maxf(1.5,3.3*zoom),tint)
	glass.alpha = 1.

func _junction(a: String,b: String,mid: Vector2,children: Array) -> void:
	var open := selected.has(a) and selected.has(b)
	for id: String in [a,b]:
		_path(_pin(id,true),mid,selected.has(id),focus_id in children)
	for id: String in children:
		_path(mid,_pin(id),open,focus_id==id)
	_joint(mid,open,true)

# Share a single curved spine for siblings. On the return path, illuminate
# just the arc between each selected resistance and the common outlet.
func _bus(ids: Array,start: Vector2,bend: float,live: bool,collect := false) -> void:
	var knots := {start.y:""}
	var lo := start.y
	var hi := start.y
	for id: String in ids:
		var y: float = POS[id].y
		knots[y] = id
		if collect and selected.has(id):
			lo = minf(lo,y)
			hi = maxf(hi,y)
	var ys := knots.keys()
	ys.sort()
	var reach := maxf(ys.back()-start.y,start.y-ys.front())
	var prev := Vector2.ZERO
	for y: float in ys:
		var knot := Vector2(start.x+bend*pow((y-start.y)/reach,2),y)
		var live_arc := live and (not collect or (y>=lo and y<=hi))
		var key: String = knots[y]
		var edge := knot
		var pin := knot
		var cap: bool = y==ys.front() or y==ys.back()
		var lit := selected.has(key) if collect else live
		var accent := focus_id=="nightmare" if collect else focus_id==key
		if cap:
			# Round the ends of the shared arc into the two outer routes.
			pin.x += -21. if collect else 32.
			edge.y += 36. if y==ys.front() else -36.
			edge.x = start.x+bend*pow((edge.y-start.y)/reach,2)
			_path(edge,pin,lit,accent,false,0.,knot)
		if prev!=Vector2.ZERO:
			var on := live and (not collect or (prev.y>=lo and edge.y<=hi))
			_path(prev,edge,on,false,false,bend*pow((edge.y-prev.y)/reach,2))
		if key!="":
			if collect: _path(_pin(key,true),pin,lit,accent)
			else: _path(pin,_pin(key),lit,accent)
		if not cap: _joint(knot,live_arc,collect and y==start.y)
		prev = edge

func _enemy_routes() -> void:
	_link("plating","cold")
	_link("barrage","shrapnel")
	_link("barrage","fragile")
	_junction("plating","barrage",Vector2(422,359),["barrier","regrowth"])
	var active := Rules.available("ram_resist",selected)
	_junction("barrier","regrowth",Vector2(786,359),[])
	_path(Vector2(792,359),Vector2(832,359),active)
	_bus(Rules.RESISTS,Vector2(832,359),57,active)
	var any := Rules.any_parent("nightmare",selected)
	var open := Rules.available("nightmare",selected)
	var join := Vector2(1327,442)
	_bus(Rules.RESISTS,Vector2(1226,442),52,any,true)
	_path(Vector2(1232,442),join,any)
	_path(Vector2(1410,744),join,selected.has("formation"),focus_id=="nightmare",false,92.)
	_path(join,_pin("nightmare"),open,focus_id=="nightmare")
	_joint(join,open,true)

	_link("veterancy","formation")
	_link("veterancy","reserves")
	var lit := selected.has("escort")
	var origin_ := Vector2(411,1290)
	_path(_pin("escort",true),origin_,lit)
	_bus(["veterancy","legacy","rotation","remnant"],origin_,50,lit)
	var fork := Vector2(654,1450)
	_path(fork,Vector2(1004,1594),lit,focus_id=="cover")
	_path(Vector2(1004,1594),_pin("cover"),lit)
	_joint(fork,lit)

func _ship_routes() -> void:
	var powered := selected.has("brownout")
	var feed := Vector2(2490,612)
	_path(_pin("brownout",true),feed,powered)
	_bus(["disrepair","outage","shortage","confusion","throttle","heat","wear"],feed,76,powered)
	for pair: Array in [["disrepair","rust"],["outage","blackout"],["outage","drain"],
			["shortage","ration"],["shortage","drought"],["heat","backlash"]]:
		_link(pair[0],pair[1])
	var joints := {"suppression":247.,"last_shield":522.,"grounded":780.,"shutdown":978.}
	var confused := selected.has("confusion")
	_path(_pin("confusion",true),Vector2(3454,858),confused)
	_joint(Vector2(3454,858),confused)
	var prev := Vector2.ZERO
	for id: String in joints:
		var base: String = Rules.REQUIRES[id][0]
		var joint := Vector2(3454,joints[id])
		var lit := selected.has(base)
		var open := Rules.available(id,selected)
		var bend := Vector2(2986,joint.y)
		_path(_pin(base,true),bend,lit)
		_path(bend,joint,lit,focus_id==id)
		if prev!=Vector2.ZERO: _path(prev+Vector2(0,6),joint,confused,false,false)
		_path(joint,_pin(id),open,id==focus_id)
		_joint(joint,open,true)
		prev = joint
	_path(_pin("heat",true),Vector2(3020,1222),selected.has("heat"))
	_path(Vector2(3020,1222),Vector2(3454,1222),selected.has("heat"))
	_path(_pin("thrust",true),Vector2(3454,1222),selected.has("thrust"))
	_path(Vector2(3454,1222),_pin("thermal"),Rules.available("thermal",selected))
	_joint(Vector2(3454,1222),Rules.available("thermal",selected),true)
	_link("pursuit","scorch")
	_junction("pursuit","toll",Vector2(2800,1694),["cordon"])

func _contact(id: String) -> void:
	var p := position_of(id)
	if not Rect2(-250*zoom,-90*zoom,size.x+339*zoom,size.y+180*zoom).has_point(p): return
	var enabled := Rules.available(id,selected)
	var on := selected.has(id)
	var focus := id==focus_id
	var boss := not Marks.CUTS.has(id)
	var tone := AMBER if on else (GLOW if focus else COLD)
	var r := (63. if boss else RADIUS)*zoom
	var shown := enabled or on or focus
	var alpha := 1. if shown else .78
	glass.alpha = _edge(p)
	if focus or on:
		glass.halo(p,229.*zoom,171.*zoom,Color(tone,.28 if focus else .16))
		glass.beam(p,p+Vector2(227*zoom,0),78*zoom,Color(tone,.12),Color(tone,0))
	glass.dot(p,r,Color(INK,.92))
	glass.arc(p,r,0.,TAU,Color(tone,.71 if shown else .46),1.5)
	if on or focus:
		var close := 0. if steady or flash_id!=id else 1.-smoothstep(0.,.27,time-flash)
		var arc_r := r+(6.+close*10.)*zoom
		for j: float in [0.,PI]:
			glass.arc(p,arc_r,j-.74+close,j+.74+close,tone,maxf(1.6,2.6*zoom))
		glass.arc(p,r+3.,PI+.8,TAU-.8,Color(GLOW,.7))
		glass.spark(p+Vector2.from_angle(-2.18+close)*arc_r,tone,(1.3+close)*zoom)
	if boss:
		var key: String = Rules.BOSS.find_key(id)
		var ship := contacts[Stats.BOSSES.find(key)]
		ship.project(key,p,105.*zoom,time,glass.alpha*(1. if focus or on else .86))
		ship.show()
	else:
		var tint := Color.WHITE if shown else Color("a2bdd9",.86)
		symbol(self,id,p,(76. if focus else 68.)*zoom,glass.fade(tint))
	if not enabled and zoom>=.55:
		var lock := p+Vector2(-.72,.67)*r
		glass.dot(lock,13.*zoom,INK)
		glass.arc(lock-Vector2(0,2)*zoom,5.3*zoom,PI,TAU,COLD,1.8)
		draw_rect(Rect2(lock-Vector2(7,2)*zoom,Vector2(14,10)*zoom),glass.fade(COLD))
	var label := p+Vector2(81. if boss else 56.,-2.)*zoom
	var ink := UI.WHITE if focus else (UI.GOLD if on else (UI.PALE if enabled else Color("92acc2")))
	if boss and zoom>=.56:
		glass.write(label-Vector2(0,29)*zoom,Stats.caption(Rules.BOSS.find_key(id)),roundi(20*zoom),178*zoom,UI.DIM)
	var w := (181. if boss else 161.)*zoom
	var pt := roundi((32 if focus else 28)*zoom)
	if zoom<.55:
		# Fit even on the narrow chart when the log is open.
		var text := short_name(id)
		var face := UI.Face.body()
		var scale_text := minf(1.,(w-2.)/maxf(1.,face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x))
		draw_set_transform(label+Vector2(0,5),0.,Vector2.ONE*scale_text)
		draw_string(face,Vector2.ZERO,text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,glass.fade(ink))
		draw_set_transform(Vector2.ZERO)
		return
	glass.title(label,short_name(id),pt,w,ink)
	for j: int in Rules.COST[id].size():
		var q := tier_point(id,j+1)
		var lit: bool = selected.get(id)==j+1
		var aim := focus and focus_tier==j+1
		var tint := AMBER if lit else (UI.WHITE if aim else Color(COLD,alpha+.08))
		if lit or aim:
			glass.halo(q,71*zoom,46*zoom,Color(tint,.24))
			glass.arc(q,18*zoom,-.89,2.36,tint,1.7)
			glass.arc(q,18*zoom,2.57,5.14,tint,1.7)
		else:
			var dx := Vector2(16*zoom,0)
			glass.line(q-dx+Vector2(2,-6)*zoom,q-dx-Vector2(2,-6)*zoom,Color(tint,.6))
		glass.num(q+Vector2(-18,10)*zoom,str(Rules.COST[id][j]),roundi(29*zoom),36*zoom,tint,UI.MID)
		if collected.has(Rules.stamp(id,j+1)):
			var seal := q+Vector2(0,23)*zoom
			glass.trace(seal,[Vector2(-7,-3)*zoom,Vector2(-2,2)*zoom,Vector2(7,-6)*zoom],UI.GOLD,2.1)
			glass.spark(seal+Vector2(7,-6)*zoom,UI.GOLD,.5*zoom)

func _draw() -> void:
	if not visible: return
	for ship in contacts: ship.hide()
	_enemy_routes()
	_ship_routes()
	for id: String in POS: _contact(id)
	glass.alpha = 1.
