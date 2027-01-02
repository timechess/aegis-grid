extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

signal effect(kind: String, at: Vector2, axis: Vector2)
# A boss can pair an existing visual with a separate positional sound.
signal visual(kind: String, at: Vector2, axis: Vector2)
var now := 0
var counts := {}
var ignition := -100
# The first eight steps still belong to the impact. An early second press
# is remembered, but holding the original press can never queue a launch.
const KICK_STEPS := 8
const RETURN_WINDOW := 36
const RETURN_FLIGHT := 21
const CHAIN_LIMIT := 5
const CHAIN_GAP := 105
const MAX_IMPACT := 3.6
var redirect := -1
var waiting_dir := Vector2.ZERO
var redirect_press := -999
var return_until := -1
var redirected := false
var peak_chain := 0
var last_ram := -300
var last_repair := -300
var last_block := -300
var last_graze := -300
var grazes := 0
var last_drift := -300
var dash_echo := 0
var chain := 0
var targets := {}
var normal := Vector2.ZERO
var speed := 0.0
var perfect := false
var repeat_contact := false
var bank := -1
var speed_fx := 0.0
var guards := 0

# Lessons count actual manoeuvres. Ram chains belong to impact physics.
func record(tag: String) -> void:
	counts[tag] = int(counts.get(tag,0))+1

func returning() -> bool:
	return now<return_until

# A solid deflection can be steered out of even when the hull took no
# damage. Only impact() can put a hit on the chain or refresh a target.
func open_redirect(ship: Variant) -> void:
	waiting_dir = Vector2.ZERO
	return_until = -1
	redirect = now+RETURN_WINDOW
	ship.boost_cd = 0

func cancel_redirect() -> void:
	waiting_dir = Vector2.ZERO
	redirect = -1
	return_until = -1
	redirected = false

func begin(ship: Variant, push: Vector2, shielded := true, rapid := false) -> Vector2:
	now += 1
	redirected = false
	if now-last_ram>CHAIN_GAP: chain = 0
	# Keep the inclusive chain window and the shorter re-hit cooldown.
	# Instance ids from earlier encounters cannot affect either.
	if now%CHAIN_GAP==0 and not targets.is_empty():
		for id: int in targets.keys():
			if now-targets[id]>CHAIN_GAP: targets.erase(id)
	if not shielded:
		cancel_redirect()
		return push
	if now>redirect:
		waiting_dir = Vector2.ZERO
		if push!=Vector2.ZERO: return_until = -1
		return push
	if push!=Vector2.ZERO:
		redirect_press = now
		waiting_dir = push.normalized()
	var kick_at := redirect-RETURN_WINDOW
	if waiting_dir.is_zero_approx() or now-kick_at<KICK_STEPS: return Vector2.ZERO
	if not ship.can_ignite(rapid):
		waiting_dir = Vector2.ZERO
		return Vector2.ZERO
	var direction := waiting_dir
	waiting_dir = Vector2.ZERO
	redirect = -1
	redirected = true
	# Only a launch off a scored hit can bypass the same-hull cooldown.
	return_until = now+RETURN_FLIGHT if last_ram==kick_at else -1
	dash_echo = now+16
	record(Msg.pilot_flow_relaunch)
	return direction

func move(ship: Variant, drift: bool) -> void:
	speed = ship.vel.length()
	speed_fx = lerpf(speed_fx,smoothstep(530,1000,speed),0.09)
	if ship.boosted: ignition = now
	if drift:
		last_drift = now
		if ship.pacts.active(ship.pacts.FLAME): ship.refuel(5)
		var good: bool = ship.perfect_turn
		record(Msg.pilot_flow_perfect_drift if good else Msg.flight_style_drift)
		if good:
			bank = now+90
			ship.refuel(8)
			effect.emit("turn",ship.pos,ship.vel.normalized())

func wrap(at: Vector2, delta: Vector2, half: Vector2) -> void:
	var rim := at
	for axis in 2:
		if delta[axis]!=0: rim[axis] = signf(delta[axis])*half[axis]
	var inward := -delta.sign().normalized()
	visual.emit("depart",rim,inward)
	effect.emit("emerge",rim-delta.sign()*half*2,-inward)

func spend() -> float:
	var mult := 1.0
	if bank>=now:
		bank = -1
		mult += 0.25
	return mult

func can_hit(id: int) -> bool:
	# A new paid, directional ignition can return to the same hull. A
	# sustained burn or overlap still uses the normal per-target cooldown.
	return now-last_ram>=KICK_STEPS if returning() else (now-last_ram>=9 and now-int(targets.get(id,-300))>=24)

static func impact_scale(velocity: float, precise: bool, hits: int, drift: bool) -> float:
	var speed_bonus := 1.0+0.2*smoothstep(300,1000,velocity)
	var chain_bonus := 1.0+0.2*(clampi(hits,1,CHAIN_LIMIT)-1)
	return minf(MAX_IMPACT,speed_bonus*chain_bonus*(1.2 if precise else 1.0)*(1.25 if drift else 1.0))

func impact(d: Variant, ship: Variant, id: int, axis: Vector2) -> bool:
	if not can_hit(id): return false
	normal = axis
	perfect = d.ramming and now-ignition<9
	var fresh := now-int(targets.get(id,-300))>CHAIN_GAP
	var next := mini(CHAIN_LIMIT,chain+1) if d.ramming and (returning() or fresh) else 1
	var damage: float = d.ram_damage(impact_scale(speed,perfect,next,bank>=now))
	var extra: bool = perfect and d.mods!=null and bool(d.mods.terminal.is_salvage)
	if not d.ram_target(damage*(1.5 if extra else 1.0)):
		return_until = -1
		return false
	repeat_contact = not fresh
	last_ram = now
	targets[id] = now
	spend()
	chain = next
	peak_chain = maxi(peak_chain,chain)
	dash_echo = now
	open_redirect(ship)
	if not d.ramming: return true
	record(Msg.pilot_flow_precision_ram if perfect else Msg.pilot_flow_ram)
	if chain>1: record(Msg.flight_style_chain_launch)
	effect.emit("slam" if perfect else "dash_hit",ship.pos,axis)
	if perfect:
		d.shock(ship.pos,id)
		if d.mods: d.mods.flight.shockwave(ship.pos,damage,axis)
	return true
