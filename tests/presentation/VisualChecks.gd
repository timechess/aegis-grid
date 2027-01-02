extends "res://tests/fixtures/TestSuite.gd"
const Trail := preload("res://src/render/TrailView.gd")
const Console := preload("res://tests/presentation/BridgeDriver.gd")
const Flow := preload("res://src/app/PilotFlow.gd")

func menu() -> void:
	var lab := preload("res://src/app/Game.gd").new()
	add_child(lab)
	var panel := lab.flow.bridge.panel
	for page: String in ["home","solo","multi","db","profile"]:
		panel.change(page,true)
		Console.settle(lab)
		var rows := panel.menu()
		for i in rows.size():
			panel.choose(i)
			panel.bearing = panel.target_angle()
			for size: Vector2 in [Vector2(1920,1080),Vector2(2560,1080),Vector2(1920,1440)]:
				var origin := (size-lab.flow.bridge.SCREEN)*0.5
				var box := panel.nav_box(i,rows.size())
				box.position += origin
				check(Rect2(Vector2.ZERO,size).encloses(box),page+" stays inside viewport")
				for j in i:
					var other := panel.nav_box(j,rows.size())
					other.position += origin
					check(not box.intersects(other),page+" hit targets overlap")
			for key: Key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
				panel.choose(i)
				Console.key(lab,key)
				var delta := -1 if key in [KEY_UP,KEY_LEFT] else 1
				check(panel.chosen==posmod(i+delta,rows.size()),"dial rotates one detent on "+page)
	lab.free()

# Shared vertices used to be checked once per adjacent triangle. Inspect each
# vertex once, and only format diagnostics when a winding actually fails.
func mesh_issue(view: Trail) -> String:
	for v: Vector2 in view.vertices:
		if not v.is_finite(): return "nonfinite ribbon vertex "+str(v)
	for i in range(0,view.indices.size(),3):
		var a := view.vertices[view.indices[i]]
		var b := view.vertices[view.indices[i+1]]
		var c := view.vertices[view.indices[i+2]]
		if not (b-a).cross(c-a)>=-0.001: return "inverted ribbon triangle at %s, %s, %s"%[a,b,c]
	return ""

func ribbon(path: PackedVector2Array,radius:=90.0,rounded:=false) -> void:
	var view := Trail.new()
	var segment := Trail.Segment.new()
	segment.jet = true
	segment.perfect = true
	for p in path:
		var c := Trail.Cloud.new()
		c.segment = segment
		c.center = p
		c.radius = radius
		view.clouds.append(c)
	view._trail(0,path.size()-1)
	if rounded: check(view.vertices.size()>view.centers.size()*3,"reversal has a round join")
	check(not view.indices.is_empty() and view.indices.size()%3==0,"spine emitted")
	check(view.vertices.size()==view.colors.size() and view.uv.size()==view.vertices.size(),"vertex attributes")
	for i in path.size():
		check(view.clouds[i].center==path[i] and view.clouds[i].radius==radius,"renderer did not change a cloud")
	for i in view.spans.size():
		var rail: Vector2 = view.spans[i]
		check(rail.is_finite() and rail.x>=0 and rail.y>=0 and maxf(rail.x,rail.y)<=76,"bounded half width")
		if i:
			var run: float = view.centers[i-1].distance_to(view.centers[i])
			var delta: Vector2 = (rail-view.spans[i-1]).abs()
			check(maxf(delta.x,delta.y)<=run+0.001,"pinch stays local and gradual")
	var issue := mesh_issue(view)
	check(issue.is_empty(),issue)
	view.free()

func end_trail() -> void:
	var view := Trail.new()
	var wake := preload("res://src/render/Wake.gd").new()
	var seg := Trail.Segment.new()
	seg.id = 3
	seg.durability = 6
	view.last_drift = seg.id
	view.segments.append(seg)
	view.exhausted.connect(wake.quench)
	wake.samples = 40
	wake.heat.fill(1.0)
	wake.vent_left = 20
	for i in 24:
		var c := Trail.Cloud.new()
		c.segment = seg
		c.center = Vector2(i*17,0)
		view.clouds.append(c)
	view.contact_segment = seg
	view.on_block(Vector2.ZERO,2)
	check(view.fragments.is_empty() and wake.vent_left==20 and seg.durability==4,"live trail still visible")
	view.contact_segment = seg
	view.on_block(Vector2.ZERO,4)
	check(view.clouds.is_empty() and view.segments.is_empty() and seg.durability==0,"spent trail never blocks")
	check(view.blocks==2 and view.flashes.size()==2 and view.fragments.size()>1,"visual fragments never count as blocks")
	check(wake.heat[0]==1 and wake.heat[-25]==0 and wake.vent_left==0,"cut old thermal traces, keep active nozzle")
	var old := view.fragments[0]
	view.rebase(Vector2(10,13))
	check(view.fragments[0]==old-Vector2(10,13),"fracture follows the world")
	view.clear()
	check(view.fragments.is_empty(),"restart clears spent traces")
	wake.free()
	view.free()

func part_feedback() -> void:
	const FX := preload("res://src/render/CombatFeedback.gd")
	var fx := FX.new()
	var tuning := {"kick":true,"hitstop":false}
	var boss := {"core":{"k":"R","p":Vector2(420,-71),"radius":114.0},"orientation":0.34}
	fx.receive("sever",Vector2(173,70),Vector2.UP,50,tuning,false)
	fx.last_pose(boss,false)
	var peg: FX.Flash = fx.events.back()
	check(peg.kind=="sever" and peg.encounter=="R" and peg.axis==Vector2.UP,"peg fragments follow the broken string")
	boss.core.k = "Y"
	fx.receive("sever",Vector2(10,-100),Vector2.RIGHT,51,tuning,false)
	fx.last_pose(boss,true)
	var twin: FX.Flash = fx.events.back()
	check(twin.encounter=="Y" and twin.reduced and twin.life<peg.life,"brief mirror break in reduced mode")
	fx.receive("stagger",Vector2.ZERO,Vector2.LEFT,51,tuning,false)
	fx.last_pose(boss,true)
	check(fx.events.back().origin==boss.core.p and twin.origin==Vector2(10,-100),"opening marks the core while glass breaks at the twin")
	check(fx.events.size()==3 and fx.events.back().kind=="stagger" and peg.encounter=="R","stagger and part effects remain distinct")
	fx.clear()
	fx.receive("shield",Vector2.ZERO,Vector2.RIGHT,80,tuning,false)
	var light := fx.advance_fx(1.0/60,Vector2.ZERO).length()
	for j in 23: fx.advance_fx(1.0/60,Vector2.ZERO)
	fx.receive("break",Vector2.ZERO,Vector2.UP,104,tuning,false,true)
	check(fx.advance_fx(1.0/60,Vector2.ZERO).is_zero_approx() and fx.events.back().tint==FX.ROSE,"repeat damage retains the armor colour without a second kick")
	fx.receive("armor",Vector2.ZERO,Vector2.RIGHT,80+FX.HURT_INTERVAL,tuning,false)
	var heavy := fx.advance_fx(1.0/60,Vector2.ZERO).length()
	check(light>0 and heavy>light*2 and heavy<=5,"separate bounded shield and armor shakes")
	fx.reset_motion()
	tuning.kick = false
	fx.receive("armor",Vector2.ZERO,Vector2.RIGHT,180,tuning,false)
	check(fx.advance_fx(1.0/60,Vector2.ZERO).is_zero_approx(),"reduced motion never displaces the view")
	fx.free()

func zoom_response() -> void:
	var fx := preload("res://src/render/CombatFeedback.gd").new()
	for kind: String in ["pulse","boost"]:
		# Keep the original 60 Hz response for a 100 ms interval.
		var reference := 0.0
		var crest := 0.022 if kind=="pulse" else -0.026
		for i in 6:
			reference = lerpf(reference,crest,1-exp(-42.0/60))
			crest *= exp(-13.0/60)
		for steps: int in [6,1,3,12,24]:
			fx.clear()
			fx.receive(kind,Vector2.ZERO,Vector2.RIGHT,10,{"kick":true,"hitstop":false},false)
			for i in steps: fx.advance_fx(0.1/steps,Vector2.ZERO)
			check(is_equal_approx(fx.bump,reference),"%s zoom after %d frames"%[kind,steps])
		fx.advance_fx(1,Vector2.ZERO)
		check(fx.bump==0 and fx.waves[0]==Vector4.ZERO and fx.contrast==0,kind+" settles completely")
	fx.free()

func wrap_fade() -> void:
	# Render at the edge of the sector just before the seam expires.
	# At this scale a fading triangle's endpoints can round to one point.
	var fx := preload("res://src/render/CombatFeedback.gd").new()
	add_child(fx)
	for kind: String in ["depart","emerge"]:
		fx.receive(kind,Vector2(932,378),Vector2.LEFT,2,{"kick":true,"hitstop":false},false)
		fx.advance_fx(fx.events.back().life-0.000001,Vector2.ZERO)
		await get_tree().process_frame
		await get_tree().process_frame
		check(fx.events.size()==1,kind+" still active for its last frame")
		fx.advance_fx(0.000002,Vector2.ZERO)
		check(fx.events.is_empty(),kind+" expires on time")
	fx.free()

func hud_clearance() -> void:
	var view := preload("res://src/ui/Instruments.gd")
	var band := Rect2(804,926,312,64)
	var last := 0.0
	for i in 165:
		var alpha := view.clearance(Vector2(960,926-i),40,band)
		check(alpha>=last and alpha>=0.20 and alpha<=1.0,"continuous localized HUD opacity")
		if i<41: check(alpha<0.25,"ship takes priority at power meter")
		if i>=112: check(alpha==1.0,"undisturbed HUD outside flight path")
		last = alpha
	check(view.clearance(Vector2(151,965),40,band)==1.0,"left controls do not fade the centre")

const Faction := preload("res://src/render/FactionArt.gd")

func faction_growth() -> void:
	# A slow player has no visible history. The clock must still grow,
	# including in reduced motion and on the other side of the byte codec.
	var counts := []
	var pacts := Faction.P.new()
	pacts.pieces[pacts.TIME] = pacts.FIRST[pacts.TIME]
	for layers in 241:
		var clock := Faction.new()
		pacts.layers[pacts.TIME] = layers
		clock.read(pacts,90,false,100.,0)
		var remote := Faction.new()
		remote.unpack(clock.pack(30),30)
		clock._clock(Vector2.ZERO,null,30.,1.,true)
		remote._clock(Vector2.ZERO,null,30.,1.,true)
		check(clock.verts==remote.verts,"clock teeth match a receiver at %d layers"%layers)
		if layers%120==0: counts.append(clock.verts.size())
	check(counts[0]<counts[1] and counts[1]<counts[2],"rack grows on a stationary hull")
	# At peak travel even a base plate has to clear the shield line. Its
	# reduced-motion counterpart instead turns entirely inside the shield.
	var previous := 0.
	pacts.pieces[pacts.FOLD] = pacts.FIRST[pacts.FOLD]
	pacts.pieces[pacts.TIME] = 0
	for layers: int in [0,120,240]:
		for steady: bool in [false,true]:
			var wing := Faction.new()
			pacts.layers[pacts.FOLD] = layers
			wing.read(pacts,0,false,100.,0)
			wing.payment = 0
			wing._plates(Vector2.ZERO,Vector2.RIGHT,Vector2.RIGHT,2.,steady,1.)
			var reach := 0.
			for point in wing.verts: reach = maxf(reach,point.length())
			if steady:
				check(reach>0 and reach<Flow.Duel.HIT_RADIUS,"reduced crystal vanes stay inside the ring")
			else:
				check(reach>Flow.Duel.HIT_RADIUS+8 and reach>previous,"paid stroke clears the shield and grows")
				previous = reach

func gauges() -> void:
	var hud := preload("res://src/render/DiegeticHUD.gd").new()
	var ship := hud.Model.new()
	ship.boost_cd = 5
	hud.read_ship(ship,ship.pacts.shield,50,false)
	check(not hud.can_dash and not hud.fuel_low and hud.alert==0,"cooldown is not a fuel warning")
	ship.boost_cd = 0
	ship.fuel = hud.Model.IGNITION*ship.pacts.cost-hud.Model.RESERVE
	hud.read_ship(ship,0,51,false)
	check(hud.can_dash and not hud.fuel_low,"inclusive ignition reserve")
	ship.fuel -= 0.1
	hud.read_ship(ship,0,52,false)
	check(hud.fuel_low and hud.alert>0,"warn on fuel exhaustion")
	hud.read_ship(ship,0,53,true)
	check(hud.alert==0 and hud.fuel_low,"steady mode keeps the indicator without flashing")
	hud.read_ship(ship,0,90,false)
	check(hud.alert==0 and hud.fuel_low,"warning is a short pulse")
	check(hud.R_SHIELD==Flow.Duel.HIT_RADIUS,"shield still marks the hit boundary")
	ship.pacts.pieces[ship.Pacts.HEAT] = 6
	ship.energy = 0
	hud.read_ship(ship,0,96,false)
	check(hud.armor_drain>0,"exposed heat consumes armor")
	hud.read_ship(ship,0,97,true)
	check(hud.armor_drain==1.0,"steady heat warning stays solid")
	hud.read_ship(ship,0.01,98,false)
	check(hud.armor_drain==0.0 and hud.shield_ratio>0,"remaining shield takes the next heat cost first")
	ship.locked = true
	hud.read_ship(ship,0,99,false)
	check(hud.locked and hud.armor_drain==0.0,"cooling lock never claims ongoing armor loss")
	var hull := preload("res://src/render/FlightHull.gd").new()
	hull.integrity(0,0.24,true,70,false)
	check(hull.bare and hull.jammed and hull.vents>=0.75,"heat lock remains visible during cooling on exposed hull")
	hull.integrity(0.5,0.77,false,71,true)
	check(not hull.bare and not hull.jammed and hull.vents>0 and hull.vents<1,"shield recovery while approaching overheat")
	hull.integrity(0,1,false,72,true)
	check(hull.bare and not hull.jammed and hull.vents==1,"steady full heat differs from a locked gun")
	hull.integrity(25,0.15,false,73,true,0.30)
	var partial := hull.output
	hull.integrity(25,0.30,false,74,true,0.30)
	var capped := hull.output==1.0 and not hull.overheat
	hull.integrity(25,1.0,false,75,true,0.30)
	var forced := hull.overheat
	hull.integrity(25,0.60,true,76,true,0.30)
	check(is_equal_approx(partial,0.5) and capped and forced and hull.output==0.0 and not hull.overheat and hull.jammed,"fused wing rails distinguish rising power, peak, forced fire and cooling")
	hull.clear_flash()
	check(not hull.bare and hull.vents==0 and not hull.jammed,"clear lamps on restart")
	hull.free()
	var charge := Flow.Duel.HeatLoad.new()
	charge.feed(7)
	charge.feed(97)
	check(Flow.DuelEffects.active_marks(charge,127)==2,"last inclusive heat window")
	check(Flow.DuelEffects.active_marks(charge,128)==1 and charge.times.size()==2,"display does not expire hits")
	hud.free()

func hull_damage() -> void:
	const History := preload("res://src/render/HullHistory.gd")
	const Sector := preload("res://src/combat/Sector.gd")
	var stream := History.new()
	var ships := Sector.new()
	var unit := ships.make("C",Vector2(60,20),500)
	stream.sample(ships,89)
	unit.hp = 290
	stream.sample(ships,90)
	var sample := stream.current[unit]
	check(sample.remaining(90)==500 and unit.hp==290,"health and loss are independent")
	stream.sample(ships,90)
	check(sample.remaining(90)==500,"repeating a frame does not age the mark")
	var middle := sample.remaining(100)
	check(middle<500 and middle>290,"loss recedes")
	unit.hp = 180
	stream.sample(ships,100)
	check(is_equal_approx(sample.remaining(100),middle) and sample.remaining(118)==180,"repeat damage does not erase the first loss")
	unit.hp = 225
	stream.sample(ships,101)
	check(sample.remaining(101)==225,"healing clears the missing segment")
	ships.units.clear()
	stream.sample(ships,102)
	check(stream.wrecks.is_empty() and stream.rows.is_empty(),"a withdrawal is not an explosion")
	stream.clear()
	# Remote receipt creates new Unit objects, even for an existing hull.
	var first := ships.make("V",Vector2.ZERO,300)
	stream.sample(ships,30,{42:first})
	ships.units.clear()
	var later := ships.make("V",Vector2(0,8),300)
	later.hp = 109
	stream.sample(ships,33,{42:later})
	check(stream.current[later].remaining(33)==300 and not stream.current.has(first),"spectator follows sender unit id")
	ships.units.clear()
	var at := later.p+Vector2(0,4)
	ships.explosions.append({"p":at,"r":later.radius,"life":30})
	stream.sample(ships,36,{})
	check(stream.wrecks.has(at) and stream.wrecks[at].hull==later,"last visible joints follow the received blast")
	ships.explosions.clear()
	stream.sample(ships,67,{})
	check(stream.wrecks.is_empty(),"no fragments past the explosion")
	stream.sample(ships,1)
	check(stream.rows.is_empty() and stream.current.is_empty(),"new time origin drops the last pilot")

func inlays() -> void:
	const Art := preload("res://src/ui/ModuleArt.gd")
	const Port := preload("res://src/ui/PortMarks.gd")
	var seen := {}
	var compact := {}
	var frames := {}
	var borders := {}
	const Retired := preload("res://src/ui/archive/ClearRecords.gd").RETIRED
	check(Art.Marks.Glyphs.FIGURES.size()==Art.DATA.size()+Retired.size(),"one glyph per model")
	for n: int in Retired:
		check(Art.Marks.Glyphs.FIGURES.has(n) and Art.Marks.raster(n,56).get_used_rect().has_area(),"archived fittings still render %d"%n)
	for tier in range(1,7):
		var frame := Art.Marks.raster(tier,100,true)
		borders[tier] = frame
		check(frame.get_pixel(50,50).a==0.0 and frame.get_used_rect().has_area(),"transparent frame %d"%tier)
		var key := hash(frame.get_data())
		check(not frames.has(key),"distinct frame %d"%tier)
		frames[key] = true
	for n: int in Art.DATA:
		var d: Dictionary = Art.DATA[n]
		var major: Array = d.tags.filter(func(t: int) -> bool: return t<6)
		check(Art.fleet(d.tags)==(Color.TRANSPARENT if major.is_empty() else Color(Art.TONES[major[0]])),"major-only backing %d"%n)
		if not n in Art.Marks.Glyphs.FIGURES:
			check(false,"missing glyph %d"%n)
			continue
		# The socket, shelf and inspection lens use different levels of the
		# same texture. The two small levels must retain their own stroke weights.
		var mip := Port.pyramid(n)
		check(mip.get_mipmap_count()==7,"complete module texture %d"%n)
		var bytes := mip.get_data()
		for level in 3:
			var side := 128 >> level
			var offset := mip.get_mipmap_offset(level)
			var slice := bytes.slice(offset,offset+side*side*4)
			check(slice==Art.Marks.raster(n,side).get_data(),"port and archive have the same fitting %d at %d"%[n,side])
		# Check the live proportions without faction colours or a tier border.
		for size: int in [32,56,96,288]:
			var stamp := Art.Marks.raster(n,size)
			var box := stamp.get_used_rect()
			check(box.has_area() and Rect2i(1,1,size-2,size-2).encloses(box),"uncropped plate %d at %d"%[n,size])
			if size==32:
				var silhouette := BitMap.new()
				silhouette.create_from_image_alpha(stamp,.5)
				var signature := hash(silhouette.convert_to_image().get_data())
				check(not compact.has(signature),"distinct socket silhouette %d"%n)
				compact[signature] = n
		var glyph := Art.Marks.raster(n,86)
		var bounds := glyph.get_used_rect()
		var frame: Image = borders[d.tier]
		var mask := PackedByteArray()
		var separate := true
		var area := 0
		for y in 86:
			for x in 86:
				var ink := glyph.get_pixel(x,y).a>=0.5
				mask.append(int(ink))
				if ink:
					area += 1
					if frame.get_pixel(x+7,y+7).a>=0.5: separate = false
		var key := hash(mask)
		check(area>900 and area<4000 and Rect2i(1,1,84,84).encloses(bounds),"inset silhouette %d"%n)
		check(separate,"tier trim leaves room for glyph %d"%n)
		check(not seen.has(key),"distinct silhouette %d"%n)
		seen[key] = n
	check(Art.fleet([6,11,3])==Color(Art.TONES[3]),"transferred major overrides minor backing")
	check(Art.fleet([Faction.P.ETCH])==Faction.JADE,"Etch faction accent matches its combat tracer")

func strip_geometry() -> void:
	const Ink := preload("res://src/render/VectorInk.gd")
	var p := Vector2(13,29)
	for prefix in 4:
		var pen := Ink.new()
		for i in prefix:
			pen.tri(Vector2.ZERO,Vector2.UP,Vector2.RIGHT,Color.WHITE,Color.WHITE,Color.WHITE)
		var reference := Ink.new()
		pen.pixel = 0.72+0.19*prefix
		reference.pixel = pen.pixel
		var points := [Vector2.ZERO,Vector2(-9,18),p,Vector2(16,0)]
		for j in 4: reference.edge(points[j],points[(j+1)%4],Color.BISQUE,2.8)
		pen.bevel_outline(points[0],points[1],p,points[3],Color.BISQUE,2.8)
		var offset := prefix*3
		check(reference.verts==pen.verts.slice(offset) and reference.coords==pen.coords.slice(offset) and reference.colors==pen.colors.slice(offset),"batched bevel keeps caps, UVs and colors")
		for j in reference.idx.size(): reference.idx[j] += offset
		check(reference.idx==pen.idx.slice(offset),"bevel indices respect previous triangles")
		for k in 4:
			var start := pen.verts.size()
			var first := pen.idx.size()
			var angle := k*0.5
			var axis := Vector2.from_angle(angle)
			var tip := p+axis*240
			var tint := Color.CYAN if prefix%2==0 else Color.GOLD
			if k%2:
				pen.arc(p,41,tint,3.5,angle,angle-PI*0.5)
				tip = p+Vector2.from_angle(angle-PI*0.5)*41
			else:
				pen.dash(p,tip,tint,3.5,12)
			var end := pen.verts.size()
			check(end>start and pen.coords.size()==end and pen.colors.size()==end,"aligned strip arrays")
			var valid := true
			for j in range(first,pen.idx.size()):
				var index := pen.idx[j]
				if index<start or index>=end or pen.colors[index]!=tint: valid = false
			check(valid and (pen.idx.size()-first)%6==0,"strip never joins a preceding triangle or borrows its tint")
			var a := (pen.verts[start]+pen.verts[start+1])*0.5
			var b := (pen.verts[-1]+pen.verts[-2])*0.5
			check(a.distance_to(p+axis*41 if k%2 else p)<0.001 and b.distance_to(tip)<0.001,"rotated strips keep both end points")
	check(Ink.arcs.size()==256 and Ink.dashes.size()==64,"pattern tables stay bounded")

func rail_forecast() -> void:
	const Signals := preload("res://src/render/bosses/Signals.gd")
	const Zone := preload("res://src/combat/ThreatZone.gd")
	for axis: Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2(3,4).normalized()]:
		var z := Zone.new("crown",null,Zone.Shape.RAIL,axis*-3200,axis*3200,28,105,13)
		z.visible_from = 39
		for tick: int in [39,62,88,103,105,118]:
			z.age = tick
			var pen := Signals.new()
			pen.rail(z,z.active(),Color("ff4666"),z.ramp())
			check(z.a==axis*-3200 and z.b==axis*3200 and z.width==28 and z.age==tick,"forecast never changes contact")
			var marks := 0
			var finite := true
			for v in pen.verts:
				var side := absf(axis.cross(v))
				if not v.is_finite(): finite = false
				if absf(axis.dot(v))<500 and side<21: marks += 1
			check(finite,"rail mesh stays finite")
			if tick<105: check(marks>0,"centre of long rail shows countdown")
			if tick==118: check(pen.verts.size()==4,"no warning after damage window")
		z.age = 107
		z.spent = true
		var quiet := Signals.new()
		quiet.rail(z,true,Color("df4861"),1.0)
		check(quiet.verts.size()==4 and quiet.colors[0].a<=0.21,"spent beam only leaves a fading trace")

func part_advice() -> void:
	var jelly := preload("res://src/enemies/bosses/Lantern.gd").new()
	jelly.action = "thread"
	jelly.advice = "initial"
	check(jelly.hint()==jelly.advice,"initial thread counter")
	jelly.counter = 1
	check("再击碎一颗灯珠" in jelly.hint(),"a severed thread updates the instruction")
	jelly.stun = 62
	var stagger := preload("res://src/ui/CombatHints.gd").boss_hint(jelly)
	check("失衡" in stagger and "%.1f" not in stagger,"interrupt timer wins over the count")
	jelly.stun = 0
	jelly.action = "veil"
	check(jelly.hint()==jelly.advice,"decoys are distinct from pearls")
	var crab := preload("res://src/enemies/bosses/ForgeCrab.gd").new()
	crab.action = "clamp"
	check(crab.hint()==crab.advice,"a retracting arm has not been destroyed")
	crab.fractured = 1
	check("已断一钳" in crab.hint(),"second pincer is still a target")
	var lyre := preload("res://src/enemies/bosses/StarLyre.gd").new()
	lyre.action = "line"
	check(lyre.hint()==lyre.advice,"a quiet string has not been destroyed")
	lyre.broken = 1
	check("已断一弦" in lyre.hint(),"one more peg for an interrupt")
	lyre.stun = 103
	check("失衡" in lyre.hint(),"opening takes priority after a break")

func collect_glyphs(value: Variant,needed: Dictionary) -> void:
	if value is String:
		for ch: String in value: needed[ch] = true
	elif value is Array or value is Dictionary:
		var values: Array = value.values() if value is Dictionary else value
		for item: Variant in values: collect_glyphs(item,needed)

# Bound the actual text runs, including the narrowest six-offer shelf.
func language() -> void:
	const L := preload("res://src/ui/FlightText.gd")
	const Text := preload("res://src/ui/EffectText.gd")
	const Effects := preload("res://src/ui/PactEffects.gd")
	var old := L.english
	# Untranslated captions can be identical in both languages. Wrapping is not.
	var caption := "Average gun power"
	var column := Text.text_width("Average",20)
	L.english = false
	Text.effect_lines(caption,column,20)
	L.english = true
	check(Text.effect_lines(caption,column,20)[0]=="Average","a language switch invalidates cached line breaks")
	check(Text.effect_lines(caption,column+1,20)[0]=="Average","a new width uses the active language's word boundaries")
	var full := Text.text_width(caption,20)
	check(Text.effect_lines(caption,0,20)==PackedStringArray([caption]),"an unmeasured column keeps the original line")
	check(Text.effect_lines(caption,full,20).size()==1 and Text.effect_lines(caption,full-0.01,20).size()>1,
		"subpixel changes at a line boundary never reuse an overflowing line")
	var narrow := Text.text_width("Rounds",20)
	for i in maxi(Text.MAX_LAYOUTS,Text.MAX_TOKENS)+1:
		Text.effect_lines("Rounds "+str(i),narrow,20)
	check(Text.text_cache.size()<=Text.MAX_LAYOUTS and Text.token_cache.size()<=Text.MAX_TOKENS,
		"changing counters cannot grow either layout cache indefinitely")
	check(Text.effect_lines(caption,column,20)[0]=="Average","an evicted paragraph still wraps correctly")
	var cjk := RegEx.create_from_string("[一-龥{}]")
	var format := RegEx.create_from_string(r"%[\d.]*[dfs%]|\{\w+\}")
	var errors := PackedStringArray()
	# Desktop fallback can hide characters missing from the Web export.
	const Voice := preload("res://src/audio/AnnChannel.gd")
	var needed := {}
	for book: Dictionary in [L.Lex.ZH,L.Lex.EN,Voice.Chinese,Voice.English,Voice.AshChinese,Voice.AshEnglish]:
		collect_glyphs(book,needed)
	var bundled := Text.FONT.get_supported_chars()
	var missing := ""
	for ch: String in needed:
		if ch not in bundled and not ch.strip_edges().is_empty(): missing += ch
	for original: String in L.EN:
		var translated: String = L.EN[original]
		if format.search_all(original).map(token)!=format.search_all(translated).map(token) or translated.is_empty():
			errors.append(original)
	check(missing.is_empty(),"missing bundled UI glyphs: "+missing)
	check(errors.is_empty(),"translation parameters: "+", ".join(errors))
	const Files := preload("res://src/enemies/EnemyFiles.gd")
	for key: String in Files.SKILLS:
		var hint := L.t(Files.cue(key))
		check(not cjk.search(hint) and Text.effect_lines(hint,356,22).size()<=2,"English dock tactic fits "+key)
		for entry: Array in Files.SKILLS[key]:
			check(not cjk.search(L.t(entry[0])+L.t(entry[1])),"English enemy details "+key+" "+entry[0])
	check(L.CARDS.size()==L.DATA.size(),"one English entry per design")
	for i: int in L.DATA:
		var d: Dictionary = L.DATA[i]
		var clean := "→" not in L.effect(i,true)
		for phrase: String in [L.t(d.name),L.t(d.kind),L.effect(i),L.effect(i,true),L.module_text(i,"story"),L.module_text(i,"note"),Text.limits(d)]:
			if cjk.search(phrase): clean = false
		if Text.text_width(L.t(d.kind),18)>155 or Text.effect_lines(L.module_text(i,"note"),352,17).size()>4: clean = false
		for effect: String in [L.effect(i),L.effect(i,true)]:
			if Text.effect_lines(effect,354,19).size()>4 or Text.effect_lines(effect,680,23).size()>3: clean = false
		if Text.effect_lines(L.module_text(i,"note"),680,22).size()>3 or Text.effect_lines(L.module_text(i,"story"),675,19).size()>2: clean = false
		check(clean,"English card or rules overflow: "+d.name)
	for t in Effects.P.NAMES.size():
		var description := " ".join(Effects.describe(Effects.P.new(),t))
		check(not cjk.search(description+L.t(Effects.P.NAMES[t])),"English faction %d"%t)
	const Panel := preload("res://src/ui/ModePanel.gd")
	for source: String in Panel.HEADINGS+Panel.COPY+Panel.COMMANDS.values():
		check(not cjk.search(L.t(source)),"route label "+source)
	var voyage := Panel.Run.new()
	Panel.S.new().start(voyage)
	for en: bool in [true,false]:
		L.english = en
		for tag: int in Panel.S.FACTIONS:
			for action: int in [Panel.S.OPEN,Panel.S.PROMOTE,Panel.S.GROW]:
				voyage.p.pieces[tag] = {Panel.S.OPEN:0,Panel.S.PROMOTE:Panel.P.FIRST[tag],Panel.S.GROW:Panel.P.SECOND[tag]}[action]
				voyage.p.layers[tag] = 0 if action==Panel.S.OPEN else 30
				voyage.p.compile_stats()
				var label := Panel.description(voyage,{"kind":action,"id":tag,"amount":50})
				check(not label.is_empty() and (not en or not cjk.search(label)) and Text.effect_lines(label,449,25).size()<=5,"supply text %d/%d"%[tag,action])
		for i: int in L.DATA:
			if L.DATA[i].kind!="战力": continue
			var effect: String = L.effect(i)
			check(Text.effect_lines(effect,449,25).size()<=5 and Text.effect_lines(effect,511,23).size()<=4,"supply card and swap comparison %d"%i)
	L.english = false
	check(L.effect(1)==L.DATA[1].normal,"changing locale restores module rules")
	L.english = old

func token(hit: RegExMatch) -> String:
	return hit.get_string()

func module_lettering() -> void:
	const Faces := preload("res://src/ui/bridge/Type.gd")
	const Cards := preload("res://src/build/Modules.gd").DATA
	var engine := TextServerManager.get_primary_interface()
	# A fallback glyph can be present and legible, yet break the shape of
	# the title. Inspect the shaped run, not just the union of both cmaps.
	for id: int in Cards:
		var caption: String = Cards[id].name
		for face: Font in [Faces.body(),Faces.display(),Faces.legend(caption)]:
			var line := TextLine.new()
			line.add_string(caption,face,54)
			var fonts := {}
			var valid := true
			for glyph: Dictionary in engine.shaped_text_get_glyphs(line.get_rid()):
				fonts[glyph.font_rid] = true
				if not glyph.index: valid = false
			check(valid and fonts.size()==1,"one complete face for "+caption)
	check(Faces.legend("休整港").base_font==Faces.DECK,"keep cut lettering for complete labels")

func navigation() -> void:
	const Marks := preload("res://src/ui/NavigationMarks.gd")
	const Modes := preload("res://src/ui/ModePanel.gd")
	for command: StringName in Modes.COMMANDS:
		check(Marks.SHAPES.has(Modes.COMMAND_MARKS.get(command,"")),"result action has an icon "+command)
	var plates := []
	for id: String in Marks.SHAPES:
		var img := Marks.raster(id)
		var used := img.get_used_rect()
		check(used.size.x>img.get_width()/2 and used.size.y>img.get_height()/2,"visible silhouette "+id)
		check(img.get_pixel(0,0).a==0. and img.get_pixel(img.get_width()-1,img.get_height()-1).a==0.,"transparent outside mark "+id)
		check(img.get_data() not in plates,"distinct icon "+id)
		plates.append(img.get_data())
		if id in ["step","page"]:
			img.flip_x()
			check(img.get_data()==Marks.raster(id,true).get_data(),"selector faces the requested direction "+id)

func _ready() -> void:
	navigation()
	language()
	module_lettering()
	part_advice()
	strip_geometry()
	rail_forecast()
	menu()
	inlays()
	hull_damage()
	faction_growth()
	gauges()
	hud_clearance()
	part_feedback()
	zoom_response()
	await wrap_fade()
	end_trail()
	ribbon(PackedVector2Array([Vector2.ZERO]))
	ribbon(PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]))
	ribbon(PackedVector2Array([Vector2.ZERO,Vector2(36,0),Vector2(40,0),Vector2(2,0)]))
	# A guided, nearly collinear turn which used to fold the inner rail.
	ribbon(PackedVector2Array([
		Vector2(-633.612609863,118.375572205),Vector2(-611.566040039,213.863510132),
		Vector2(-609.991271973,220.684082031),Vector2(-609.991271973,220.684082031),
		Vector2(-612.384033203,210.329574585),Vector2(-630.524475098,131.828308105)
	]),99.480041504,true)
	# Flat, tight, broad and nearly circular arcs.
	for k: int in [0,2,6,11]:
		var path := PackedVector2Array()
		for i in 25:
			var angle := i*0.14
			path.append(Vector2(sin(angle)*145,cos(angle)*(3+k*9)))
		ribbon(path)
	var rng := RandomNumberGenerator.new()
	rng.seed = 121706
	for k in 5:
		var path := PackedVector2Array([Vector2.ZERO])
		for i in 16:
			var step := Vector2.from_angle(rng.randf_range(-PI,PI))*rng.randf_range(0.0,149.0)
			path.append(path[-1]+step)
		ribbon(path)
	finish_suite()
