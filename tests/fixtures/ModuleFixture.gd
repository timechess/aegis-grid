extends Node

# Shared game state for module checks. Each suite drives its own test order.
const Lab := preload("res://src/app/Game.gd")
const Run := Lab.Run
const Sector := Lab.Sector
const P := Run.P
const Z := Vector2.ZERO
const R := Vector2.RIGHT
const U := Vector2.UP

var count := 0
var failures := 0
var lab := Lab.new()
var d: Sector
var run: Run
var fx: Variant
var flight: Variant
var p: P
var s: Sector.Model
var a: Sector.Unit
var b: Sector.Unit

func start_lab() -> void:
	add_child(lab)
	lab.audio.muted = true
	lab.manual = false
	lab.set_physics_process(false)

func finish_checks(suite: String) -> void:
	lab.queue_free()
	await get_tree().process_frame
	print(suite," checks: ",count," failures: ",failures)
	get_tree().quit(int(failures>0))

func check(ok: bool, label: String) -> void:
	count += 1
	if ok: return
	failures += 1
	push_error(label)

func equip(cards: Array, elite := false, plan := 0, group := "SS") -> void:
	run = Run.new()
	if plan: check(run.choose_strategy(plan),"strategy selected before first wave")
	run.wave = 3
	run.voyage = Run.Voyage.new(3,run.fleet_rng)
	run.voyage.groups = PackedStringArray([group])
	run.voyage.total = run.voyage.strength(group)
	for i in cards.size():
		if cards[i]: run.slots[i] = run.card(cards[i],elite)
	run.rebuild()
	run.leave()
	lab.campaign = run
	lab.flow.launch(lab.campaign.voyage)
	lab.waiting = false
	d = lab.sector
	# Fixed targets for hit tests must both be present on the first tick.
	d.setup(run.voyage)
	d.intro = 0
	fx = lab.fx
	flight = fx.flight
	fx.now = 1
	lab.tick = 1
	flight.begin()
	s = lab.ship
	s.pos = Z
	p = d.pacts
	a = d.units[0]
	b = d.units[1]
	a.p = R*400
	b.p = R*650
	a.prev = a.p
	b.prev = b.p
	a.hp = 3000
	b.hp = 3000

func jump(n: int) -> void:
	lab.tick += n
	fx.now = lab.tick
	d.style.now = lab.tick
	flight.begin()

func hit(u: Sector.Unit, start := Z) -> void:
	var info := {"main":p.base,"start":start,"dir":R,"shield":true}
	fx.hit(u,u.etch.stacks,u.p,info)

func port_with(cards: Dictionary, tier: int, elite: bool) -> Run:
	var r := Run.new()
	r.wave = 10
	r.tier = tier
	r.p.funds = 30
	for i: int in cards:
		r.slots[i] = r.card(cards[i],elite)
		r.pool[cards[i]] -= 3 if elite else 1
	r.rebuild()
	r.refill(false)
	return r

func list_offer(r: Run, slot: int, n: int) -> void:
	if r.offers[slot]!=n: r.replace_offer(slot,n)

func inventory(r: Run) -> bool:
	var used := {}
	for n in r.offers:
		if n: used[n] = int(used.get(n,0))+1
	for i in r.slots.size():
		var n := r.at(i)
		if n: used[n] = int(used.get(n,0))+r.stock_count(i)
	for prize in r.waiting:
		if prize.stock: used[prize.id] = int(used.get(prize.id,0))+1
	for n: int in r.DATA:
		var want := 0 if n in r.blocked else Run.Stock.supply(n)
		if r.pool[n]<0 or want!=r.pool[n]+int(used.get(n,0)): return false
	return true
