extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const Stock := preload("res://src/campaign/ShopStock.gd")

# Stable identifiers are shared by saves, the local selection panel and
# the authoritative team draft. Zero is reserved for pre-strategy saves.
enum {
	NONE, TRAIN, TRADE, RELAUNCH, RETEST, SUPPLY, VETERANS,
	CROSS, MATCH, FIREPOWER, FOCUS, REQUISITION, RELIEF,
	REMOTE, LISTENER, GRADUATE, COPY, TURRET, BARRIER,
	FURNACE, SALVAGE, DELIVERY, ANALYSIS, FORECAST, PRISM
}
const CARDS := [
	{},
	{"id": TRAIN, "targets": &"slot", "hook": &"train", "cost": 0,
		"note": Msg.strategies_choose_a_module_with_limited_combat, "name": Msg.strategies_extra_drill, "active": true, "defense": 29, "effect": Msg.strategies_each_wave_raise_one_module_s, "upgrade": ""},
	{"id": TRADE, "targets": &"shelf", "hook": &"trade", "cost": 0,
		"note": Msg.strategies_choose_a_fitted_module_or_one, "name": Msg.strategies_trade_in, "active": true, "defense": 27, "effect": Msg.strategies_once_per_dock_swap_a_module, "upgrade": ""},
	{"id": RELAUNCH, "targets": &"slot", "hook": &"relaunch", "cost": 0,
		"note": Msg.strategies_the_chosen_module_must_grant_stacks, "name": Msg.strategies_relaunch, "active": true, "defense": 27, "effect": Msg.strategies_at_odd_docks_from_onward_repeat, "upgrade": ""},
	{"id": RETEST, "targets": &"owned", "hook": &"retest", "cost": 1,
		"note": Msg.strategies_modules_in_cargo_are_eligible, "name": Msg.strategies_retest, "active": true, "defense": 25, "effect": Msg.strategies_at_even_docks_pay_credit_to, "upgrade": ""},
	{"id": SUPPLY, "targets": &"none", "hook": &"supply", "cost": 0,
		"note": Msg.strategies_this_strategy_s_free_reroll_is, "name": Msg.strategies_tailwind, "active": false, "defense": 26, "effect": Msg.strategies_your_first_paid_refresh_at_each, "upgrade": ""},
	{"id": VETERANS, "targets": &"slot", "hook": &"veterans", "cost": 1,
		"note": Msg.strategies_the_upgrade_is_temporary, "name": Msg.strategies_field_promotion, "active": true, "defense": 24, "effect": Msg.strategies_once_per_dock_spend_credit_to, "upgrade": ""},
	{"id": CROSS, "targets": &"none", "hook": &"cross", "cost": 0,
		"note": Msg.strategies_the_two_fitted_modules_in_a, "name": Msg.strategies_crosswind, "active": false, "defense": 29, "effect": Msg.strategies_each_partner_pair_belonging_to_two, "upgrade": ""},
	{},
	{"id": FIREPOWER, "targets": &"none", "hook": &"firepower", "cost": 0,
		"note": Msg.strategies_research_fortune_dividend_solo_and_honor, "name": Msg.strategies_joint_fire, "active": false, "defense": 26, "effect": Msg.strategies_gain_base_gun_damage_for_every, "upgrade": ""},
	{"id": FOCUS, "targets": &"slot", "hook": &"focus", "cost": 0,
		"note": Msg.strategies_you_can_change_your_pick_until, "name": Msg.strategies_training, "active": true, "defense": 29, "effect": Msg.strategies_at_each_dock_choose_a_fitted, "upgrade": ""},
	{"id": REQUISITION, "targets": &"procure", "hook": &"requisition", "cost": 1,
		"note": Msg.strategies_needs_free_cargo_space_limited_to, "name": Msg.strategies_requisition, "active": true, "defense": 25, "effect": Msg.strategies_every_docks_spend_credit_for_a, "upgrade": ""},
	{"id": RELIEF, "targets": &"none", "hook": &"relief", "cost": 0,
		"note": Msg.strategies_store_it_in_cargo_and_choose, "name": Msg.strategies_transfer_grant, "active": false, "defense": 28, "effect": Msg.strategies_receive_a_random_transfer_certificate_at, "upgrade": ""},
	{"id": REMOTE, "targets": &"partner", "hook": &"remote", "cost": 0,
		"note": Msg.strategies_both_keep_their_original_partners_change, "name": Msg.strategies_crosslink, "active": true, "defense": 23, "effect": Msg.strategies_link_two_fitted_modules_in_different, "upgrade": ""},
	{},
	{"id": GRADUATE, "targets": &"slot", "hook": &"graduate", "cost": 0,
		"note": Msg.strategies_you_cannot_switch_trainees_removing_the, "name": Msg.strategies_graduation, "active": true, "defense": 27, "effect": Msg.strategies_assign_a_fitted_standard_module_it, "upgrade": ""},
	{"id": COPY, "targets": &"none", "hook": &"copy", "cost": 0,
		"note": Msg.strategies_stored_in_cargo_without_taking_shop, "name": Msg.strategies_twin_samples, "active": false, "defense": 25, "effect": Msg.strategies_receive_a_recast_order_at_docks, "upgrade": ""},
	{},
	{"id": BARRIER, "targets": &"none", "hook": &"barrier", "cost": 0,
		"note": Msg.strategies_armor_and_shield_bonuses_add_to, "name": Msg.strategies_veteran_corps, "active": false, "defense": 32, "effect": Msg.strategies_each_fitted_elite_of_tier_or, "upgrade": ""},
	{"id": FURNACE, "targets": &"none", "hook": &"furnace", "cost": 0,
		"note": Msg.strategies_replaces_the_initial_effect_pauses_below, "name": Msg.strategies_furnace, "active": false, "defense": 26, "effect": Msg.strategies_save_credit_on_your_first_redline, "upgrade": Msg.strategies_direct_cannon_hits_deal_more_damage},
	{"id": SALVAGE, "targets": &"none", "hook": &"salvage", "cost": 0,
		"note": Msg.strategies_replaces_the_initial_effect_pauses_below, "name": Msg.strategies_salvage, "active": false, "defense": 27, "effect": Msg.strategies_each_dock_the_first_sale_of, "upgrade": Msg.strategies_precise_rams_deal_an_extra_ram},
	{"id": DELIVERY, "targets": &"none", "hook": &"delivery", "cost": 0,
		"note": Msg.strategies_replaces_the_initial_effect_pauses_below, "name": Msg.strategies_on_time, "active": false, "defense": 25, "effect": Msg.strategies_each_shop_upgrade_stocks_a_chronos, "upgrade": Msg.strategies_overdrive_lasts_extra_seconds},
	{"id": ANALYSIS, "targets": &"none", "hook": &"analysis", "cost": 0,
		"note": Msg.strategies_replaces_the_initial_effect_pauses_below, "name": Msg.strategies_sampling, "active": false, "defense": 26, "effect": Msg.strategies_each_dock_your_first_etch_purchase, "upgrade": Msg.strategies_direct_cannon_hits_at_full_marks},
	{"id": FORECAST, "targets": &"none", "hook": &"forecast", "cost": 0,
		"note": Msg.strategies_replaces_the_initial_effect_pauses_below, "name": Msg.strategies_star_chart, "active": false, "defense": 27, "effect": Msg.strategies_freeze_the_row_to_prioritize_comet, "upgrade": Msg.strategies_flame_streams_from_perfect_drifts_deal},
	{"id": PRISM, "targets": &"owned", "hook": &"prism", "cost": 2,
		"note": Msg.strategies_replaces_the_initial_effect_pauses_below, "name": Msg.strategies_refraction, "active": true, "defense": 24, "effect": Msg.strategies_once_per_dock_spend_credit_to_2, "upgrade": Msg.strategies_while_shielded_every_direct_cannon_hits}
]
const DRAFT_MS := 30000
const MAX_DEFENSE := 32
const CLEAR_GOALS := [1,3,5]
const FRAME_BITS := 2

static func frame(wins: int) -> int:
	var grade := 0
	for n: int in CLEAR_GOALS:
		if wins>=n: grade += 1
	return grade

# Lobby packets carry two bits per design. Raw counts and scores stay local.
static func ribbons(wins: PackedInt32Array) -> int:
	var code := 0
	for id in range(1,mini(wins.size(),CARDS.size())):
		code |= frame(wins[id]) << ((id-1)*FRAME_BITS)
	return code

static func valid_ribbons(code: int) -> bool:
	return code>=0 and code < (1 << ((CARDS.size()-1)*FRAME_BITS))

static func ribbon(code: int,id: int) -> int:
	return (code >> ((id-1)*FRAME_BITS)) & 3 if valid(id) else 0

static func valid(id: int) -> bool:
	return id>NONE and id<CARDS.size() and not CARDS[id].is_empty()

static func selectable(id: int,bans: Array) -> bool:
	return valid(id) and (id!=RETEST or not Stock.replay_targets(bans).is_empty())

static func limit(id: int) -> int:
	return CARDS[id].defense if valid(id) else 30

static func candidates(taken: Array) -> Array:
	return range(1,CARDS.size()).filter(func(n: int) -> bool: return valid(n) and n not in taken)

static func faction(id: int) -> int:
	return id-FURNACE if id>=FURNACE else -1
