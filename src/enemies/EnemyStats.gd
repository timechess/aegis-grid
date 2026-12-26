extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# Single source for a hull's intrinsic stats. Team composition, chapter and
# difficulty contracts never edit these rows. The attack value is inherited by
# its summons, then scaled by the individual attack's coefficient.
enum { NAME, HP, DAMAGE, RADIUS, INTERVAL }
const NORMAL := "SCBHTLMV"
const ELITE := "gENpcvsr"
const BOSSES := ["K","J","D","O","A","R","Y"]
# The host and all local boss controllers use the same shell boundaries.
const PHASES := {"K":[0.54],"J":[0.55],"D":[0.67,0.32],"O":[0.68,0.34],
	"A":[0.66,0.31],"R":[0.59,0.26],"Y":[0.64,0.33]}
# At 60 ticks/s. Four beats before the second shell, six before the third.
# The next downbeat belongs to the field even with music disabled. The first
# beat of the loop covers contact (seven ticks) and a harmless release.
const PICKUPS := {
	"K":[0,0,134], "J":[0,0,144], "D":[0,0,129,193], "O":[0,0,128,192],
	"A":[0,0,148,222], "R":[0,0,131,196], "Y":[0,0,126,190],
}

static func pickup(key: String, phase: int) -> int:
	return PICKUPS[key][phase]

static func recovery(key: String) -> int:
	return roundi(pickup(key,2)/4.0)

const ROWS := {
	"S":[Msg.enemy_stats_strafe_boat,216,11.0,44,214],
	"C":[Msg.enemy_stats_fission_ram,188,11.0,48,205],
	"B":[Msg.enemy_stats_prism_cruiser,255,12.5,65,258],
	"H":[Msg.enemy_stats_mender,165,9.0,41,255],
	"T":[Msg.enemy_stats_heat_jammer,198,10.5,45,242],
	"L":[Msg.enemy_stats_plasma_lancer,226,12.0,45,270],
	"M":[Msg.enemy_stats_minelayer,360,11.0,49,222],
	"V":[Msg.enemy_stats_shuttle_hunter,207,10.5,39,192],
	"g":[Msg.enemy_stats_tide_miner_elite,492,13.0,61,244],
	"E":[Msg.enemy_stats_net_weaver_elite,477,12.0,78,268],
	"N":[Msg.enemy_stats_nautilus_elite,488,11.5,79,274],
	"p":[Msg.enemy_stats_pincer_elite,510,13.0,66,246],
	"c":[Msg.enemy_stats_mirror_warden_elite,418,11.5,57,239],
	"v":[Msg.enemy_stats_tide_sail_elite,434,12.0,63,255],
	"s":[Msg.enemy_stats_star_sniper_elite,402,14.0,54,226],
	"r":[Msg.enemy_stats_echo_keeper_elite,455,11.0,60,248],
	"K":[Msg.enemy_stats_sunray,2580,10.0,105,0],
	"J":[Msg.enemy_stats_lantern_jelly,2490,9.0,122,0],
	"D":[Msg.enemy_stats_ouroboros,2600,10.0,105,0],
	"O":[Msg.enemy_stats_midnight_clock,2430,8.5,163,0],
	"A":[Msg.enemy_stats_forge_crab,2680,10.5,143,0],
	"R":[Msg.enemy_stats_star_lyre,2550,9.0,123,0],
	"Y":[Msg.enemy_stats_mirror_moth,2420,9.5,108,0]}
# Parts do not count towards wave completion. Detached mines, anchors and
# decoys inherit their caster's attack. Boss parts use the caller's HP share.
const PARTS := {"rank":15,"swarm":14,"orbit":16,"mote":29,"mine":21,"well":25,"orb":23,"pod":32,
	"shade":78,"pearl":39,"scale":62,"bell":56,"pendulum":47,"knot":35,
	"vise":46,"peg":33,"twin":72,"mirror":31,"buoy":31}

# Fixed hulls always use the same two contract multipliers as their
# carrier. A wired mine has more plating than a free-floating charge.
const ATTACHMENTS := {"mote":25,"mine":18,"linked_mine":30,"well":18,
	"orb":25,"knot":34,"mirror":52,"buoy":72}
const POD_SHARE := {"M":0.25,"g":0.18}
# Proportions of a boss at the current bracket.
const PART_SHARE := {"pearl":0.026,"shade":0.055,"scale":0.075,"bell":0.020,
	"pendulum":0.025,"vise":0.054,"peg":0.033,"twin":0.052}
const LIGHT_SHARE := {"scale":0.052}

# Practice hulls share dimensions and damage resolution. Keep them out of
# ROWS, the manifest for the campaign, encounter archive and spectator wire.
const DRILLS := preload("res://src/training/DrillBook.gd").HULLS

static func row(k: String) -> Array:
	return ROWS[k] if k in ROWS else DRILLS[k]

static func main_hull(k: String) -> bool:
	return k in ROWS or k in DRILLS

static func caption(k: String) -> String:
	return row(k)[NAME]

static func radius(k: String) -> float:
	return PARTS[k] if k in PARTS else row(k)[RADIUS]

static func has_cycle(k: String) -> bool:
	return k in ROWS and ROWS[k][INTERVAL]>0
