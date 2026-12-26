extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# The service drum reads the same release data in both languages.
const VERSION := "0.10.0"
const HISTORY := [
	["0.9.0",Msg.build_panel_co_op_voyage,Msg.release_notes_two_to_four_pilots_take_over],
	["0.6.0",Msg.release_notes_scoring,Msg.release_notes_each_wave_earns_points_take_on],
	["0.5.0",Msg.release_notes_ordeals_and_endless,Msg.release_notes_boss_loot_makes_later_enemies_stronger]
]
