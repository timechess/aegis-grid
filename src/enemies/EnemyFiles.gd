extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# Keep one short, actionable cue visible while switching phases.
const COUNTER := {
	"K":Msg.enemy_files_cross_the_gold_ring_faster_than,
	"J":Msg.enemy_files_follow_the_gold_eyes_to_find,
	"D":Msg.enemy_files_target_the_gold_joints_first,
	"O":Msg.enemy_files_dash_into_a_glowing_cyan_ring,
	"A":Msg.enemy_files_break_one_claw_to_open_that,
	"R":Msg.enemy_files_break_two_pegs_in_one_attack,
	"Y":Msg.enemy_files_break_the_blue_copy_after_its,
}

# Short flight-deck cues. The index keeps action details for standard and elite ships.
const TACTICS := {
	"S":Msg.enemy_files_wait_for_the_lock_then_strafe,
	"C":Msg.enemy_files_dodge_the_charge_and_fire_on,
	"B":Msg.enemy_files_flank_the_shield_to_avoid_the,
	"H":Msg.enemy_files_break_the_repair_link_then_attack,
	"T":Msg.enemy_files_close_in_on_the_marked_destination,
	"L":Msg.enemy_files_break_the_plasma_orb_before_the,
	"M":Msg.enemy_files_destroy_the_mine_pods_to_disable,
	"V":Msg.enemy_files_cross_the_gold_ring_above_speed,
	"g":Msg.enemy_files_fly_through_the_cyan_gaps_and,
	"E":Msg.enemy_files_destroy_both_nodes_to_interrupt_the,
	"N":Msg.enemy_files_clear_every_magazine_before_the_volley,
	"p":Msg.enemy_files_leave_the_crossing_lanes_then_attack,
	"c":Msg.enemy_files_break_both_mirrors_to_stagger_the,
	"v":Msg.enemy_files_after_each_ring_look_for_the,
	"s":Msg.enemy_files_strafe_after_lock_on_counter_after,
	"r":Msg.enemy_files_destroy_the_resonance_buoy_to_strip,
}

static func cue(key: String) -> String:
	return COUNTER[key] if key in COUNTER else TACTICS[key]

# Indexed by the same case-sensitive keys as EnemyStats.ROWS.
const SKILLS := {
	"S":[[Msg.enemy_files_shifting_fire, Msg.enemy_files_cycles_fast_straight_shots_rows_with], [Msg.enemy_files_counterplay, Msg.enemy_files_moves_sideways_before_firing_switch_lanes]],
	"C":[[Msg.enemy_files_fission_charge, Msg.enemy_files_leads_your_movement_and_fires_two], [Msg.enemy_files_counterplay, Msg.enemy_files_on_death_destroys_other_fission_rams]],
	"B":[[Msg.enemy_files_countershield, Msg.enemy_files_turns_slowly_and_tries_to_screen], [Msg.enemy_files_counterplay, Msg.enemy_files_frontal_hits_usually_deal_just_while]],
	"H":[[Msg.enemy_files_repair_link, Msg.enemy_files_favors_nearby_damaged_allies_and_cruisers], [Msg.enemy_files_counterplay, Msg.enemy_files_heals_about_of_max_hp_every]],
	"T":[[Msg.enemy_files_thermal_warp, Msg.enemy_files_telegraphs_a_jump_to_your_flank], [Msg.enemy_files_counterplay, Msg.enemy_files_stay_within_of_the_beacon_to]],
	"L":[[Msg.enemy_files_plasma_beam, Msg.enemy_files_launches_an_orb_locks_direction_and], [Msg.enemy_files_counterplay, Msg.enemy_files_break_the_orb_during_the_warning]],
	"M":[[Msg.enemy_files_mine_tethers, Msg.enemy_files_two_pods_drop_mines_with_both], [Msg.enemy_files_counterplay, Msg.enemy_files_break_either_end_to_cut_a]],
	"V":[[Msg.enemy_files_flank_pursuit, Msg.enemy_files_leads_by_about_s_swoops_in], [Msg.enemy_files_counterplay, Msg.enemy_files_cross_the_short_lived_gold_ring]],
	"g":[[Msg.enemy_files_gravity_tide, Msg.enemy_files_pods_place_gravity_wells_and_shrinking], [Msg.enemy_files_counterplay, Msg.enemy_files_fly_through_cyan_gaps_break_pods]],
	"E":[[Msg.enemy_files_web, Msg.enemy_files_sets_two_nodes_on_your_course], [Msg.enemy_files_counterplay, Msg.enemy_files_break_one_node_to_remove_its]],
	"N":[[Msg.enemy_files_loaded_salvo, Msg.enemy_files_seeks_dense_fire_and_absorbs_nearby], [Msg.enemy_files_counterplay, Msg.enemy_files_fast_pilots_face_accelerating_crossfire_slow]],
	"p":[[Msg.enemy_files_cross_charge, Msg.enemy_files_leads_by_s_two_tracks_cross], [Msg.enemy_files_counterplay, Msg.enemy_files_leave_the_trap_early_the_hull]],
	"c":[[Msg.enemy_files_mirror_array, Msg.enemy_files_flanks_your_course_with_two_lenses], [Msg.enemy_files_counterplay, Msg.enemy_files_break_a_lens_to_cut_its]],
	"v":[[Msg.enemy_files_twin_tide, Msg.enemy_files_rings_contract_and_expand_in_turn], [Msg.enemy_files_counterplay, Msg.enemy_files_watch_for_curving_bolts_after_each]],
	"s":[[Msg.enemy_files_triple_sight, Msg.enemy_files_aims_three_parallel_beams_at_range], [Msg.enemy_files_counterplay, Msg.enemy_files_the_center_hits_harder_the_hull]],
	"r":[[Msg.enemy_files_resonance_buoy, Msg.enemy_files_sets_a_buoy_near_a_damaged], [Msg.enemy_files_counterplay, Msg.enemy_files_break_the_buoy_to_remove_protection]],
}
