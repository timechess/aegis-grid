extends RefCounted
# Only works via PilotBrain output, before the normal mouse travel, turn and
# key edge constraints. It sees values, never the combat object or RNGs.
const Brain := preload("PilotBrain.gd")
const Sight := Brain.Sight
const P := Brain.P
const Model := Brain.Model
const Style := preload("FlightStyle.gd")
var pause_until := -999
var dash_at := -999
var last_hit := -999
var attacked_hit := -999
var focus := 0
var flare := -999
var side := 1.0

func decide(b: Brain,view: Sight,g: Sight,frame: int,history: Array[Dictionary]) -> void:
	if view.intro or b.route.shelter: return
	if b.choice in ["jet","line_jet","retrieve","counter"]: return
	var ram := b.pact.active(P.RAM)
	var comet := b.pact.active(P.FLAME)
	if ram and (not comet or b.pact.advanced(P.RAM)):
		_charge(b,view,g,frame,history)
	elif comet: _jet(b,view,g,frame,history)
	if b.ignite:
		b.last_dash = frame
		dash_at = frame

func _victim(b: Brain,ram: bool) -> Sight.Contact:
	var result: Sight.Contact
	var min_cost := INF
	for u in b.route.view.ships:
		if u.guarded or u.kind in Sight.Sector.Light.TYPES: continue
		if not u.main and u.kind not in ["pod","scale","bell","pendulum","vise","mirror","pearl","twin","peg"]: continue
		if ram and not u.solid and u.kind not in ["scale","bell","pendulum","vise","pearl","peg"]: continue
		var offset := u.at(b.route.delay)-b.route.origin
		var score := offset.length()-u.radius
		if not u.main: score += 110.
		if u.kind=="H": score -= 100.
		if u.key==focus: score -= 92.
		if u.weak: score -= 155.
		if u.kind=="scale" and not u.weak: score += 75.
		if u.kind=="B" and not u.weak and u.face.dot(-offset.normalized())>0.28: score += 155.
		if ram: score += 100*absf(b.hand.angle_to(offset))
		else: score -= 68*(1-u.hull)
		if score<min_cost:
			result = u
			min_cost = score
	if result: focus = result.key
	return result

func _drive(b: Brain,what: String,axis: Vector2,move: bool,dash: bool) -> void:
	if axis.is_zero_approx(): return
	b.course_until = -1
	b.choice = what
	b.direction = axis.normalized()
	b.throttle = move and absf(b.route.heading.angle_to(axis))<1.12
	b.ignite = dash

func _charge(b: Brain,v: Sight,g: Sight,now: int,history: Array[Dictionary]) -> void:
	var r := b.route
	if g.shield<0.25*g.shield_max and now>=pause_until+60: pause_until = now+120
	if g.shield<=1 or now<pause_until: return
	var c := _victim(b,true)
	if not c: return
	var delta := c.at(r.delay)-r.origin
	var reach := c.radius+Model.Tuning.RAM_RADIUS
	var distance := maxf(0.0,delta.length()-reach)
	var line := delta.normalized()
	var closing := (r.velocity-c.speed).dot(line)
	var fuel := g.fuel>=ceilf(Model.IGNITION*b.pact.cost-Model.RESERVE+1)
	var released := history.is_empty() or not bool(history.back().dash)
	var hit := v.last_impact
	if hit>last_hit: last_hit = hit
	var age := now-last_hit
	var rebound := age<=Style.RETURN_WINDOW and last_hit>attacked_hit
	var travel := clampf(distance/maxf(closing+220,540),0.04,0.54)
	if rebound: travel = clampf(distance/r.tune.boost_speed,0.02,0.30)
	var q := c.at(r.delay+travel)-r.origin
	var drift := Vector2.ZERO if rebound else r.velocity*travel
	var aim := (q-drift).normalized()
	if aim.dot(line)<0.25: aim = line
	if distance>200 and not rebound and (r.passage or (r.nearby>=3 and g.shield<0.55*g.shield_max)): return
	var turn := absf(b.hand.angle_to(aim))
	var prepared := released and fuel
	var dash := false
	if rebound:
		# The first eight ticks belong to knockback. The game buffers a
		# single new press; it resets velocity once the echo is payable.
		dash = prepared and age>=5 and distance<330 and turn<0.40
		if dash: attacked_hit = last_hit
	elif prepared and now-dash_at>=Model.COOLDOWN:
		var horizon := maxf(0,closing+float(r.tune.impulse))*0.117+16
		var lift := r.velocity+aim*float(r.tune.impulse)-c.speed
		# delta points to the target. Our approach shortens this offset.
		var near := Brain.Route.nearest(delta,-lift*0.14)
		dash = distance<=horizon and near<pow(reach+18,2) and turn<0.55
	var pulling := not rebound or (not fuel and age>10)
	if rebound and not fuel and age>10: aim = (q-r.velocity*minf(0.2,travel)).normalized()
	_drive(b,"contact",aim,pulling,dash)
	if absf(r.gun.angle_to(line))<0.42 and distance<245 and not g.full_heat: b.trigger = true

var track_id := 0
var swing := -999
var flare_dir := Vector2.ZERO

func _jet(b: Brain,v: Sight,g: Sight,now: int,history: Array[Dictionary]) -> void:
	var r := b.route
	if r.shelter or r.passage: return
	var c := _victim(b,false)
	if not c: return
	var delta := c.at(r.delay)-r.origin
	var d := delta.length()
	var line := delta.normalized()
	var speed := r.velocity.length()
	var closing := (r.velocity-c.speed).dot(line)
	var advanced := b.pact.advanced(P.FLAME)
	var age := now-flare
	var moving := r.velocity.normalized()
	var lead := clampf((d-26)/980.,0.04,0.86)
	var away := (r.origin+r.velocity*0.094-c.at(r.delay+lead+0.11)).normalized()
	var fuel := g.fuel>=ceilf(Model.IGNITION*b.pact.cost+1)
	var gap := d-c.radius-Model.Tuning.HIT_RADIUS
	var safe := g.shield>0.37*g.shield_max and (r.nearby<4 or g.shield>0.83*g.shield_max)
	if not safe and age>10: return
	if g.fuel<0.3*g.fuel_max and age>14 and not v.mirror and speed>325 and closing<0:
		_drive(b,"cross",moving,true,false)
		return
	if not fuel and age>16: return
	# A jet's travel starts at emission, not at sighting. Carry its initial
	# direction through the coast, then face the target to apply a guide.
	if age<=13:
		if age<=3 and speed>630 and closing>225 and gap<180:
			_drive(b,"plume",flare_dir,false,true)
		else:
			_drive(b,"sweep",line,false,false)
		return
	if age<=27 and d<610:
		_drive(b,"guide",line,closing<200 and gap>145,false)
		if absf(r.gun.angle_to(line))<0.32 and not g.full_heat: b.trigger = true
		return
	if c.key!=track_id:
		track_id = c.key
		swing = -999
		side = -1.0 if line.cross(moving)<0.0 else 1.0
	var turn := absf(moving.angle_to(away))
	var release := history.is_empty() or not bool(history.back().dash)
	# The turn must straddle a powered entry in the rolling 12-frame
	# input window. Build transverse velocity first, rotate, then ignite.
	if age>=30 and fuel and now-swing>=30 and gap<365+maxf(0,closing)*0.21:
		if (speed>=424 and turn>=0.94) or (advanced and gap<220 and age>=55):
			swing = now
	if now-swing<=16:
		var aim := away
		if turn>2.72: aim = away.rotated(side*0.23)
		var aligned := absf(b.hand.angle_to(aim))<=0.47
		if age>=36 and aligned and release and now-dash_at>=9 and (speed>=335 or advanced):
			flare = now
			flare_dir = aim
			swing = -999
			_drive(b,"plume",aim,false,true)
			return
		_drive(b,"swing",aim,false,false)
		return
	if gap<55 and closing>0: return
	var ahead := clampf(gap/660.,0.10,0.65)
	var point := c.at(r.delay+ahead)-r.origin-r.velocity*minf(ahead*0.44,0.30)
	var tangent := line.orthogonal()*side
	var lane := minf(c.radius+177.,0.66*d)
	var steer := (point+tangent*lane).normalized()
	if gap<180 and closing>0: steer = tangent
	if absf(r.gun.angle_to(line))<0.20 and not g.full_heat: b.trigger = true
	if speed>555 and closing>240 and gap<500:
		_drive(b,"glide",steer,false,false)
	else:
		_drive(b,"orbit",steer,true,false)
