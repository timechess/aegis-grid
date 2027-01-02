extends "Glass.gd"

# A read-only projection over the existing berth. It never installs a
# teammate's run in the player's dock, even for a single frame.
const ANCHORS := [Vector2(574.,227.),Vector2(523.,615.),Vector2(1547.,268.),Vector2(1518.,574.)]
const SCAN := Rect2(365.,820.,998.,194.)
var seat := 0
var pinned := -1

func set_seat(id: int) -> void:
	seat = id
	pinned = -1
	c.cancel_pointer()
	c.zones.clear()
	c.destination = -1
	c.projection = null
	c.panel_age = 0.

func _protocols(rows: Array) -> void:
	if rows.is_empty():
		write(Vector2(78.,218.),Msg.build_panel_no_active_factions,23,240.,DIM)
		return
	var pitch := minf(90.,816./rows.size())
	for index in rows.size():
		var row: Array = rows[index]
		var t: int = row[0]
		var hue := Color(Effects.ACCENT[t])
		var y := 154.+pitch*(index+.5)
		var p := Vector2(84.+.00018*(y-511.)*(y-511.),y)
		badge(t,p,minf(60.,pitch*.81))
		write(p+X*45.,P.NAMES[t],23,127.,WHITE)
		var limit: int = P.SECOND[t] if P.SECOND[t] else P.FIRST[t]
		var step := minf(23.,109./limit)
		for j in limit:
			var base := p+Vector2(46.+step*j,15.)
			var tone := hue if j<row[2] else (GOLD if row[3] else Color(DIM,.26))
			line(base,base+X*(step-4.),tone,3.5)
		if t not in [P.SEAT,P.SOLO]: num(p+Vector2(177.,11.),str(row[1]),32,73.,hue.lerp(WHITE,.26),RIGHT)

func _socket(i: int,mount: Array,at: Vector2) -> bool:
	var box := Rect2(at-Vector2(76,51),Vector2(152,133))
	if mount.is_empty():
		arc(at,33.,.15,PI-.15,Color(SOFT,.48))
		arc(at,33.,PI+.15,TAU-.15,Color(SOFT,.48))
		line(at-X*8.,at+X*8.,SOFT,1.65)
		return false
	var id: int = mount[0]
	var hot: bool = c.zone(box,"wing_slot %d"%i)
	var active: bool = hot or pinned==i
	var ink := GOLD if mount[1] else Inlay.fleet(mount[2],ICE).lerp(WHITE,.19)
	if active: halo(at,189.,142.,Color(ink,.24))
	dot(at,45.,Color(DEEP,.71))
	for q in 2:
		var a := q*PI+.42
		arc(at,44.,a,a+2.93,Color(ink,.87 if active else .37),1.5)
		arc(at,46.,a+.34,a+(.99 if active else .72),ink,2.5)
	Marks.paint(c,id,at,88. if active else 80.)
	if mount[1]: seal(at+Y*38.,"up",GOLD)
	if not mount[3]: line(at+Vector2(22,34),at+Vector2(37,19),RED,3.4)
	module_title(at+Vector2(-74.,77.),DATA[id].name,23,148.,GOLD if mount[1] else (WHITE if active else PALE),MID)
	return hot

func draw(crew: Control) -> void:
	var pilot: Dictionary = crew.state.pilots[seat]
	var color: Color = crew.art.COLORS[seat-1]
	var data: Array = crew.party.fitting_of(seat)
	var p := Vector2(108.,75.)
	crew.art.portrait(c,p,seat,pilot.strategy,36.,color,1.,pilot.get("frame",0))
	c.draw_string(Face.display(),Vector2(173.,94.),pilot.name,LEFT,405.,L.fitted(Face.display(),pilot.name,405.,47),WHITE)
	if Run.Strategy.valid(pilot.strategy):
		title(Vector2(616.,92.),Run.Strategy.CARDS[pilot.strategy].name,34,259.,color)
	c.lens.defense(Vector2(936.,78.),pilot.life)
	back("wing_back")
	if data.is_empty():
		write(Vector2(510.,896.),Msg.squad_art_syncing_dock,26,920.,PALE,MID)
		return
	_protocols(data[1])
	var preview := pinned
	for i in 4:
		var at: Vector2 = ANCHORS[i]
		var hot := false
		for j in 2:
			var n := 2*i+j
			if _socket(n,data[0][n],at+Vector2(154.*j-77.,72.)):
				preview = n
				hot = true
		var ink := WHITE if hot else color.lerp(ICE,.52)
		c.lens._path(i,at,c.ship.anchor(i)-c.offset,float(hot),ink)
		c.part_mark(i,at+Vector2(-62.,-29.),ink)
		title(at+Vector2(-33.,-16.),Run.PART[i],36,126.,WHITE)
	if preview>=0:
		var item: Array = data[0][preview]
		if item.is_empty(): pinned = -1
		else: c.readout._module(item[0],item[1],item[2],-1,SCAN)
