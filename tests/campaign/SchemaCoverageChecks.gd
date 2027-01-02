extends "res://tests/fixtures/TestSuite.gd"

const Save := preload("res://src/persistence/Checkpoint.gd")
const Fields := Save.Fields
const Schema := Save.Schema
const Run := Save.Run
const SPECIAL := ["difficulty","survival","rush","transition","pilot_ticks","pilot_since","defense",
	"fleet_rng","stock_rng","p","voyage","burden","ledger","before","berth","last_stacks"]
const TRANSIENT := ["port","actions","lane","unpacking","last_loss","final_reserve","clock_origin",
	"timed_out","excluded","owners","yard_target","yard_layers","last_discovery"]
const DERIVED := ["armor","shield","armor_regen","shield_regen","immune","heat","fuel","cost",
	"no_heat","base","bonus","crit","rate","extra","attached","base_trail","trail","durability","life","duration"]
var rng := RandomNumberGenerator.new()

func verify(source: Object, target: Object, keys: Array, exceptions: Array) -> void:
	var remaining := keys + exceptions
	for prop: Dictionary in source.get_property_list():
		if prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var key := String(prop.name)
			check(key in remaining,"Unclassified field " + key)
			remaining.erase(key)
	check(remaining.is_empty(),"Stale fields " + str(remaining))
	for key: String in keys:
		var value: Variant = source.get(key)
		var n := rng.randi_range(2,99)
		match typeof(value):
			TYPE_BOOL: source.set(key,not value)
			TYPE_INT: source.set(key,n)
			TYPE_FLOAT: source.set(key,rng.randf())
			TYPE_STRING: source.set(key,str(n))
			TYPE_DICTIONARY: value.test = n
			TYPE_ARRAY:
				if value.get_typed_builtin()==TYPE_DICTIONARY: value.append({"test":n})
				else: value.append(n)
			TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_STRING_ARRAY:
				value.append(str(n) if value is PackedStringArray else n)
				source.set(key,value)
			_: check(false,"Missing generator " + key)
	var data := Fields.capture(source,keys)
	Fields.restore(target,bytes_to_var(var_to_bytes(data)),keys)
	for key: String in keys:
		check(source.get(key)==target.get(key),"Round trip " + key)

func verify_types(saved: Dictionary, fields: Dictionary, keys: Array, group: String) -> void:
	for key: String in keys:
		var original: Variant = fields[key]
		fields[key] = null
		check(not Save.valid(saved),"Reject invalid " + group + "." + key)
		fields[key] = original

func _ready() -> void:
	rng.seed = 20261222
	var r := Run.new()
	r.set_bans([0,1,2]+Run.Stock.DRAWABLE_MINORS.slice(0,4))
	r.choose_strategy(1)
	r.wave = 1
	r.schedule = Save.Plan.draw_bosses(rng)
	r.voyage = Save.Plan.new(1,rng)
	r.spent = rng.randi_range(1,100)
	r.p.funds = rng.randi_range(1,100)
	r.ledger.dealt = rng.randi_range(1,100)
	r.burden.hull = rng.randf_range(1,2)
	var saved := Save.capture(r,"dock")
	verify_types(saved,saved,Schema.PORT,"port")
	verify_types(saved,saved.p,Schema.FACTIONS+["cannon_bonus","hull_bonus"],"pacts")
	verify_types(saved,saved.burden,Schema.CONTRACT,"contracts")
	verify_types(saved,saved.ledger,Schema.LOGBOOK,"logbook")
	verify_types(saved,saved.plan,Schema.FORMATION,"formation")
	saved.plan.hit_scale = NAN
	check(not Save.valid(saved),"Reject non-finite combat scaling")
	saved.plan.hit_scale = r.voyage.hit_scale
	var restored := Save.restore(bytes_to_var(var_to_bytes(saved)))
	check(restored!=null and Save.capture(restored,"dock")==saved,"Checkpoint round trip")
	check(not saved.has("last_stacks") and restored.last_stacks.is_empty(),"old saves need no receipt")
	r.last_stacks = {"wave":1,"launch":4,"discarded":true,"equipped":true,"factions":[[3,7,54]],"modules":[[5,7,3]]}
	var charged := Save.capture(r,"dock")
	r.last_stacks.clear()
	var returned := Save.restore(charged)
	check(returned and returned.last_stacks==charged.last_stacks and Save.capture(returned,"dock")==charged,
		"store a detached receipt without adding it to the economy forecast")
	charged.last_stacks.factions[0][1] = -1
	check(returned.last_stacks.factions[0][1]==7,"a live receipt is detached from its save")
	var damaged := Save.restore(charged)
	check(damaged and damaged.last_stacks.is_empty() and Save.capture(damaged,"dock")==saved,
		"corrupt optional display data cannot invalidate a healthy dock")
	r.p.team_support = {Run.P.REPAIR:[3,125]}
	r.voyage.boss_hit = 4.5
	check(Save.capture(r,"dock")==saved,"cooperative benefits and boss scaling never enter a solo checkpoint")
	check(Run.FORECAST_STATE==Schema.PORT+["mode","cooperative","strategy","events","tactics","bounty","waiting","bans","blocked"],"Forecast scope")
	var other := Run.new()
	verify(r.port,other.port,[],["_host","r"])
	verify(r.p,other.p,Schema.FACTIONS,DERIVED+["rng","cannon_bonus","hull_bonus","team_support"])
	verify(r.burden,other.burden,Schema.CONTRACT,[])
	verify(r.ledger,other.ledger,Schema.LOGBOOK,["audit"])
	verify(r.voyage,Save.Plan.new(1,rng),Schema.FORMATION,
		["mode","difficulty","cooperative","seat","core_hp","boss_hit","part_basis","bounty","extra"])
	verify(r,other,Run.FORECAST_STATE,SPECIAL+TRANSIENT)
	finish_suite()
