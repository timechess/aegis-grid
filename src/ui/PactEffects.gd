extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const L := preload("res://src/ui/FlightText.gd")

const P := preload("res://src/build/Pacts.gd")
# Displayed values are calculated from the current pact definitions.
const TEXT := [
	[Msg.pact_effects_gun_power_rises_with_heat_at, Msg.pact_effects_keep_firing_through_overheat_for_shield],
	[Msg.pact_effects_shielded_rams_deal_max_current_shields, Msg.pact_effects_gain_max_shields_equal_to_of],
	[Msg.pact_effects_gun_hits_build_energy_a_full, Msg.pact_effects_start_overdrive_at_charge_ending_early],
	[Msg.pact_effects_gun_hits_apply_a_mark_up, Msg.pact_effects_trail_hits_also_apply_marks_mark],
	[Msg.pact_effects_drift_to_restore_fuel_and_release, Msg.pact_effects_jets_deal_more_damage_and_also],
	[Msg.pact_effects_gain_max_shields_spend_shield_per, Msg.pact_effects_below_shields_shots_keep_their_bonus],
	[Msg.pact_effects_gun_damage, Msg.pact_effects_direct_hits_have_a_chance_to],
	[Msg.pact_effects_fire_rate, Msg.pact_effects_every_volley_stacks_add_a_side],
	[Msg.pact_effects_max_armor, Msg.pact_effects_repair_armor_per_second_in_combat],
	[Msg.pact_effects_trail_damage_each_trail_gains_durability, Msg.pact_effects_ignition_costs_no_fuel_during_overdrive],
	[Msg.pact_effects_max_heat, Msg.pact_effects_each_shot_has_a_chance_to],
	[Msg.pact_effects_max_fuel, Msg.pact_effects_dash_and_boost_fuel_costs_reduced],
	[Msg.pact_effects_rerolls_have_a_chance_to_grant, ""],
	[Msg.pact_effects_every_stacks_grant_credits_at_stacks, ""],
	[Msg.pact_effects_max_shields_regenerate_an_extra_shields, Msg.pact_effects_while_shielded_gain_a_chance_to],
	[Msg.training_desk_while_fitted_add_to_each_core, ""],
	[Msg.pact_effects_on_launch_each_active_stackable_faction, ""],
	[Msg.pact_effects_with_just_one_solo_model_fitted, ""]
]

static func pct(ratio: float) -> String:
	return String.num(ratio*100,1).trim_suffix(".0")

static func points(value: float) -> String:
	return String.num(value,2).trim_suffix(".0")

# The port shows sustained natural ticks on a neutral target. A hit proc
# (e.g. transcription) and temporary target modifiers are separate events.
static func etch_readout(build: P) -> String:
	if not build.active(P.ETCH): return ""
	var limit := build.etch_limit()
	var tick := roundi(build.tick_damage()*limit*build.mark_multiplier(limit))
	return L.msg("pact_effects_marks_per_tick_dps")%[limit,tick,tick*2]

static func describe(build: P,t: int) -> Array[String]:
	# Evaluate the two tiers separately. Base attacks can still depend on
	# the ship's actual shields or cannon, excluding module hit effects.
	var p := P.new()
	# Keep previews of inactive personal stacks outside the final link.
	p.layers[t] = build.effect_layers(t) if build.team_support.has(t) else build.layers[t]
	p.pieces[t] = P.FIRST[t]
	p.compile_stats()
	var first := []
	var second := []
	match t:
		P.HEAT:
			first = [pct(p.fire_rate(false,1.0)-1),pct(p.shot(false,1.0)/p.base-1),pct(P.heat_threshold(build.fuse_rank))]
			second = [int(P.HEAT_DRAIN)]
		P.RAM:
			p.shield = build.shield
			first = [points(p.ram_base(p.shield)),points(p.ram_base(p.shield,true)),int(P.RAM_CORE_SHIELD),pct(p.ram_resistance()),
				pct(P.RAM_REPAIR),int(P.RAM_REPAIR_LIMIT),pct(P.PRECISE_REPAIR),int(P.PRECISE_REPAIR_LIMIT)]
			second = [points(build.ram_shield_bonus()),pct(P.RAM_SHIELD),int(P.RAM_SHIELD_LIMIT)]
		P.TIME:
			first = [pct(p.time_rate_bonus()),pct(p.shot(true)/p.base-1)]
			second = [int(P.TIME_DRAIN)]
		P.ETCH:
			p.base = build.base
			first = [points(p.tick_damage()),build.etch_limit()]
			p.promoted = t
			second = [points(p.tick_damage())]
		P.FLAME: first = [pct(p.trail/p.base)]
		P.FOLD:
			# Include additional max shield from other active factions in the readout.
			var other := build.shield-P.SHIELD if not build.active(t) else build.shield-p.shield
			first = [points(p.shield-P.SHIELD),points(p.attached+P.FOLD_RATIO*other),points(P.FOLD_COST)]
		P.AIM: first = [pct(p.bonus)]
		P.VOLLEY: first = [pct(p.rate-1)]
		P.REPAIR: first = [pct(p.armor/P.ARMOR-1)]
		P.ASH: first = [pct(p.trail/p.base-1),p.durability-P.TRAIL_HP]
		P.COOL: first = [pct(p.heat/P.HEAT_CAPACITY-1),pct(p.cooling_bonus())]
		P.FUEL: first = [pct(p.fuel/P.TANK-1)]
		P.LUCK: first = [pct(p.refresh_chance())]
		P.WAVE: first = [pct(p.shield/P.SHIELD-1),points(p.shield_regen-P.REGEN)]
		P.SHARE: first = [p.gift_layers(),P.SHARE_STEP]
	if P.SECOND[t]:
		p.promoted = t
		p.compile_stats()
		match t:
			P.AIM: second = [pct(p.crit)]
			P.FOLD: second = [pct(P.FOLD_FREE_BELOW)]
			P.VOLLEY: second = [p.extra,P.VOLLEY_STEP,P.VOLLEY_MAX,pct(P.SIDE_RATIO)]
			P.REPAIR: second = [points(p.armor_regen)]
			P.COOL: second = [pct(p.no_heat)]
			P.FUEL: second = [pct(1-p.cost)]
			P.WAVE: second = [pct(p.immune)]
	return [L.t(TEXT[t][0]).format(first),L.t(TEXT[t][1]).format(second)]
