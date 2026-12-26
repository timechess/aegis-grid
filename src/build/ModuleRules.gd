extends RefCounted

const F := preload("res://src/factions/FactionStats.gd")
const Catalog := preload("Modules.gd")
const LANCE_INTERVAL := 5
const PISTON_INTERVAL := 10
const OPENING_HITS := 4

static func well_bonus(p: F, rank: int) -> float:
	var aim := p.active_layers(F.AIM)
	return 0.60+0.009*aim if rank==2 else 0.38+0.006*aim

static func sparks(layers: int, cost: int) -> int:
	return mini(8 if cost==45 else 6,1+floori(float(layers)/cost))

static func lance(p: F, rank: int) -> float:
	return Catalog.magnitude(126,rank,p)

# Focus already increases the shot. Keep it and the Bridge bonus and inherit
# half of the excess from burst windows, before the per-stack multiplier.
static func lance_damage(p: F, rank: int, shot: float, bridge := 0.0) -> float:
	var baseline := p.base*(1.0+p.bonus+bridge)
	return (shot-0.5*maxf(0.0,shot-baseline))*lance(p,rank)

static func impact_ratio(rank: int) -> float:
	return 0.75 if rank==2 else 0.50

static func thunder_ratio(rank: int) -> float:
	return 0.70 if rank==2 else 0.45

static func opening_charge(rank: int) -> int:
	return 14 if rank==2 else 7

static func piston_ratio(rank: int) -> float:
	return 9.0 if rank==2 else 4.5

static func anchor_ratio(rank: int) -> float:
	return 6.0 if rank==2 else 3.0

static func ram_fuel(rank: int) -> int:
	return 16 if rank==2 else 10

static func etch_repeats(rank: int) -> int:
	return 6 if rank==2 else 3
