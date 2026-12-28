extends RefCounted

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# The service drum reads the same release data in both languages.
const VERSION := "0.10.2"
const WIDTH := 548.
const RELEASES := [
	[VERSION,Msg.release_notes_ash,Msg.release_notes_ash_body],
	["0.10.1",Msg.release_notes_sky,Msg.release_notes_sky_body],
	["0.10.0",Msg.release_notes_cockpit,Msg.release_notes_cockpit_body],
	["0.9.3",Msg.release_notes_strategy,Msg.release_notes_strategy_body],
	["0.9.2",Msg.release_notes_routes,Msg.release_notes_routes_body],
	["0.9.0",Msg.build_panel_co_op_voyage,Msg.release_notes_coop_body],
	["0.6.0",Msg.release_notes_score,Msg.release_notes_score_body],
	["0.5.0",Msg.release_notes_endless,Msg.release_notes_endless_body]
]
