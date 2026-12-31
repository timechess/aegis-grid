extends RefCounted

# Render-only observations. A pilot reuses a unit, a spectator receives
# different objects for the same sender ID on each new room anchor.
const Sector := preload("res://src/combat/Sector.gd")
const Unit := Sector.Unit
const FADE := 18

class Sample:
	var hull: Unit
	var hp: int
	var tick := -FADE
	var start := 0.0
	var normal := Vector2.ZERO
	var plates: RefCounted

	func remaining(now: int) -> float:
		return maxf(hp,lerpf(start,hp,smoothstep(3,FADE,now-tick)))

var rows: Dictionary[int,Sample] = {}
var current: Dictionary[Unit,Sample] = {}
var wrecks: Dictionary[Vector2,Sample] = {}
var last := -1

func clear() -> void:
	last = -1
	rows.clear()
	current.clear()
	wrecks.clear()

func _record(id: int, u: Unit, d: Sector, tick: int) -> void:
	if u.cap<=0 or u.hp<=0 or u.k in Sector.Light.TYPES: return
	var row: Sample = rows.get(id)
	if not row or row.hull.cap!=u.cap or row.hull.k!=u.k:
		row = Sample.new()
		rows[id] = row
	elif row.hp>u.hp:
		row.start = row.remaining(tick)
		row.tick = tick
		row.normal = _contact(d,u)
	elif row.hp<u.hp:
		row.start = 0.0
	if not u.flash: row.normal = Vector2.ZERO
	row.hull = u
	row.hp = u.hp
	current[u] = row

func _contact(d: Sector, u: Unit) -> Vector2:
	var distance := u.radius*1.35
	var axis := Vector2.ZERO
	for hit in d.impacts:
		if hit.amount<=0: continue
		var span := u.p.distance_to(hit.point)
		if span>0.01 and span<distance:
			axis = u.p.direction_to(hit.point)
			distance = span
	return axis

func sample(d: Sector, tick: int, remote: Variant = null) -> void:
	if tick<last or not d or d.finished:
		clear()
		if not d or d.finished: return
	var elapsed := maxi(1,tick-last)
	last = tick
	current.clear()
	# An empty dictionary still means a remote frame with no ships.
	if remote==null:
		for u in d.units: _record(u.get_instance_id(),u,d,tick)
	else:
		for id: int in remote: _record(id,remote[id],d,tick)
	# Only an actual transmitted blast can start an animation. A missing
	# unit on its own may be a withdrawal. Don't infer a kill from that.
	for p: Vector2 in wrecks.keys():
		var alive := false
		for blast in d.explosions:
			if blast.p==p and not blast.has("axis"):
				alive = true
				break
		if not alive: wrecks.erase(p)
	for id: int in rows.keys():
		var row := rows[id]
		if (remote!=null and remote.has(id) and current.has(remote[id])) or current.has(row.hull): continue
		rows.erase(id)
		var u := row.hull
		if u.k not in ["S","C","V"]: continue
		var nearest := 0.1 if remote==null else minf(144.0,8.0+elapsed*32.0)
		var at := Vector2.INF
		for blast in d.explosions:
			if blast.has("axis") or absf(blast.r-u.radius)>0.01 or wrecks.has(blast.p): continue
			var range_ := u.p.distance_to(blast.p)
			if range_<nearest:
				nearest = range_
				at = blast.p
		if at==Vector2.INF: continue
		var axis := _contact(d,u)
		if not axis.is_zero_approx(): row.normal = axis
		wrecks[at] = row
