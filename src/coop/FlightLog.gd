extends RefCounted

# Small rolling history of physics input. A spectator can start on any
# anchor, run FlightModel between anchors and recover two missing datagrams.
const Model := preload("res://src/flight/FlightModel.gd")
const PlayerShot := preload("res://src/combat/PlayerShot.gd")
const HISTORY := 12
const MAX_FLYING := 144
const MAX_RETIRED := 64
const STRIDE := 13
const SHOT := 1<<4
const CASING := ["rail","pressure","glass","ember","moon","guide","hot","white_core"]
var controls := PackedByteArray()
var flying: Dictionary[PlayerShot,Array] = {}
var expired := []
var intercepts := {}
var serial := 0

static func angle16(v: Vector2) -> int:
	return roundi(v.angle()*32768.0/PI)&65535

static func angle_at(data: PackedByteArray, offset: int) -> Vector2:
	return Vector2.from_angle(data.decode_s16(offset)*(PI/32768.0))

func command(m: Model, drive: Vector2, look: Vector2, fire: bool, push: Vector2,
		held: bool, rapid: bool, redirect: bool, turn: float, pulse: bool) -> void:
	var flags := int(fire) | (int(held)<<1) | (int(rapid)<<2) | (int(redirect)<<3)
	if m.shot: flags |= SHOT
	flags |= (int(m.boosted)<<5) | (int(m.drift_ready)<<6) | (int(m.locked)<<7)
	flags |= (int(push!=Vector2.ZERO)<<8) | (int(pulse)<<9) | (int(is_finite(turn))<<10)
	flags |= (m.drift_phase()<<11) | (int(m.drift_ready and m.perfect_turn)<<15)
	var at := controls.size()
	controls.resize(at+STRIDE)
	controls.encode_u16(at,flags)
	controls.encode_s8(at+2,roundi(clampf(drive.x,-1,1)*127))
	controls.encode_s8(at+3,roundi(clampf(drive.y,-1,1)*127))
	controls.encode_u16(at+4,angle16(m.aim if look==Vector2.ZERO else look))
	controls.encode_u16(at+6,angle16(push))
	controls.encode_u16(at+8,angle16(m.gun))
	controls.encode_u16(at+10,(roundi(turn*32768.0/PI)&65535) if is_finite(turn) else 0)
	controls[at+12] = roundi(clampf(m.burst,0,1)*255)
	if controls.size()>HISTORY*STRIDE: controls = controls.slice(STRIDE)

static func fired(data: PackedByteArray, ticks_ago: int) -> bool:
	var at := data.size()-(ticks_ago+1)*STRIDE
	return at>=0 and ticks_ago>=0 and bool(data.decode_u16(at)&SHOT)

# Reproduce movement, recoil and thrust only. A command cannot register
# damage, create a real projectile, consume inventory or award a bounty.
static func replay(m: Model, data: PackedByteArray, at: int) -> void:
	var f := data.decode_u16(at)
	var drive := Vector2(data.decode_s8(at+2),data.decode_s8(at+3))/127.0
	var push := angle_at(data,at+6) if f&256 else Vector2.ZERO
	var turn := data.decode_s16(at+10)*(PI/32768.0) if f&1024 else INF
	# Authoritative trigger edge includes heat locks and fractional fire rates.
	m.fire_cd = 0 if f&SHOT else 2
	m.locked = false
	m.energy = m.pacts.heat
	m.interval_error = 0.0
	m.step(drive,angle_at(data,at+4),bool(f&1),push,bool(f&2),bool(f&4),turn,bool(f&8))
	m.gun = angle_at(data,at+8)
	m.shot = bool(f&SHOT)
	m.boosted = bool(f&32)
	m.drift_ready = bool(f&64)
	m.locked = bool(f&128)
	m.burst = data[at+12]/255.0

func clear() -> void:
	flying.clear()
	expired.clear()
	intercepts.clear()
	controls.clear()

# Store the original trajectory in launch order. Pool reuse starts a new
# record, even when the previous shot is still in the replay window.
func launch(projectile: PlayerShot, tick: int) -> void:
	_segment(projectile,tick,projectile.pos)

func wrap(projectile: PlayerShot, tick: int) -> void:
	# The exit and re-entry share a tick. Each wire segment describes the
	# position before its first step, even for a late observer.
	retire(projectile,tick)
	_segment(projectile,tick,projectile.pos-projectile.velocity*Model.DT)

func _segment(projectile: PlayerShot, tick: int, origin: Vector2) -> void:
	serial += 1
	flying[projectile] = [serial,tick,0,origin,projectile.velocity,projectile.kind,0]

static func mask(info: Dictionary) -> int:
	var flags := 0
	for i in CASING.size():
		if info.get(CASING[i],false): flags |= 1<<i
	return flags

func retire(projectile: PlayerShot, tick: int) -> void:
	if not flying.has(projectile): return
	var shot: Array = flying[projectile]
	flying.erase(projectile)
	shot[2] = tick
	shot[6] = mask(projectile.stamp)
	expired.append(shot)
	while expired.size()>MAX_RETIRED or expired[0][2]<tick-HISTORY: expired.pop_front()

func expire(id: int, tick: int) -> void:
	intercepts[id] = tick
	if intercepts.size()>256: intercepts.erase(intercepts.keys()[0])

func impacts(tick: int) -> Dictionary:
	for id: int in intercepts.keys():
		if intercepts[id]>=tick-HISTORY: break
		intercepts.erase(id)
	return intercepts

func projectiles(tick: int) -> Array:
	var result := []
	for projectile: PlayerShot in flying:
		if result.size()>=MAX_FLYING: break
		var shot: Array = flying[projectile]
		shot[6] = mask(projectile.stamp)
		result.append(shot)
	for shot: Array in expired:
		if shot[2]>=tick-HISTORY: result.append(shot)
	return result
