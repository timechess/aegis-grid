extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# Never sample from the campaign roster. The two contacts in each
# formation start offset, with an empty field between the two exercises.
const ROSTER := ["","F","U","W","I","FWUI"]
const NAMES := [Msg.drill_book_pulse_target,Msg.drill_book_sickle_skiff,Msg.drill_book_stamp_battery,Msg.drill_book_gate_cruiser,Msg.drill_book_beacon_scout,Msg.drill_book_tandem_drill]
const THEMES := [Msg.drill_book_damage_test,Msg.drill_book_looping_blade,Msg.drill_book_triple_strike,Msg.drill_book_moving_gate,Msg.drill_book_sensor_sweep,Msg.drill_book_two_flights]
const MOVE := [
	Msg.drill_book_fire_at_the_target_your_first,
	Msg.drill_book_the_blade_flies_out_in_an,
	Msg.drill_book_it_marks_three_of_your_positions,
	Msg.drill_book_two_walls_advance_with_an_opening,
	Msg.drill_book_the_gold_beam_scans_for_you,
	Msg.drill_book_face_the_skiff_and_cruiser_first]
const COUNTER := [
	Msg.drill_book_try_other_factions_and_stack_counts,
	Msg.drill_book_cross_behind_the_blade_fire_on,
	Msg.drill_book_keep_moving_avoid_old_marks_and,
	Msg.drill_book_slip_through_the_gap_or_around,
	Msg.drill_book_leave_the_cone_to_break_tracking,
	Msg.drill_book_watch_the_returning_blade_after_the]
const TONES := ["78dedb","92e0c6","ffb065","c5b1fc","f1d986","99ceff"]
# Hit points, damage, radius and attack period in simulation ticks.
const HULLS := {
	"F":[NAMES[1],520,18.0,52,221],
	"U":[NAMES[2],640,14.0,59,242],
	"W":[NAMES[3],605,17.0,64,258],
	"I":[NAMES[4],505,11.0,50,192]}
const READY := 54
const DISK_DELAY := 63
const STAMP_STEP := 26
const STAMP_RADIUS := 110.0
const RETURN_TIME := 106
const EDGE := 38.0
const SLIDE := 13.0
const GAP := 156.0
const RAIL := 17.0
const RANGE := 1560.0
const FOV := 0.265
const SCAN := 102
const ACQUIRE := 26
const FIXED := 29
const BURST_STEP := 8

static func description(key: String) -> String:
	var id := ROSTER.find(key)
	return COUNTER[id] if id>0 else ""

static func sweep(side: int,t: float) -> float:
	return side*lerpf(-0.65,0.65,smoothstep(0,1,t))
