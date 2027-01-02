extends "res://src/ui/bridge/art.gd"

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const Eng: Dictionary = Lex.EN.messages
const Pref := preload("res://src/app/Preferences.gd")
const Settings := preload("res://src/ui/Settings.gd")
const Voyage := preload("res://src/campaign/Voyage.gd")
const Modes := preload("res://src/ui/ModePanel.gd")
const Best := preload("res://src/ui/archive/Bestiary.gd")
const Enemy := Best.Stats
const Modules := preload("res://src/build/Modules.gd")
const Marks := preload("res://src/ui/ModuleMarks.gd")
const Pact := preload("res://src/build/Pacts.gd")
const Copy := preload("res://src/ui/FlightText.gd")
const HOME := [
	[Msg.bridge_solo,Eng.bridge_solo,"solo"],
	[Msg.bridge_multi,Eng.bridge_multi,"multi"],
	[Msg.bridge_library,Eng.bridge_library,"db"],
	[Msg.bridge_settings,Eng.bridge_settings,"settings"],
	[Msg.instrument_window,Eng.instrument_window,"window"],
	[Msg.bridge_exit,Eng.bridge_exit,"quit"],
]
const WEB_HOME := [HOME[0],HOME[2],HOME[3],HOME[4]]
const MODES := [
	[Msg.game_name,Eng.game_name,"m0"],
	[Msg.voyage_expedition,Eng.voyage_expedition,"m1"],
	[Msg.voyage_autopilot,Eng.voyage_autopilot,"m2"],
	[Msg.voyage_ace_trial,Eng.voyage_ace_trial,"m3"],
	[Msg.bridge_range,Eng.bridge_range,"m4"],
]
const INDEX := [
	[Msg.instrument_modules,Eng.instrument_modules,"plugins"],
	[Msg.instrument_factions,Eng.instrument_factions,"factions"],
	[Msg.bridge_targets,Eng.bridge_targets,"enemies"],
]
const NAMES := {
	"home":Msg.instrument_console, "solo":Msg.bridge_solo,
	"multi":Msg.bridge_multi, "db":Msg.bridge_library, "plugins":Msg.instrument_modules,
	"factions":Msg.instrument_factions, "enemies":Msg.bridge_targets, "settings":Msg.bridge_settings,
	"mission":Msg.instrument_preflight,
	"profile":Msg.bridge_checkpoint, "confirm":Msg.instrument_preflight,
}
signal exit_requested
signal route_selected(action: String)
var flow: Control
var rotate_target:=0.
var angular_speed:=0.
var locked:=false
var page := "home"
var history := []
var buttons := []
var chosen := 0
var mode := 0
var multi := false
# Keep the outgoing confirmation intact while its labels fade.
var confirmation := ""
var sector := 0
var item := 0
var detail := 0
var tick := 0.
var anim := 0.
var enter_time := 0.
var hot := ""
var capture := Settings.KeyCapture.new()
var prefs := Pref.new()
var draft := Pref.new()
var warning := ""
var category := 0
var catalog := Modules.DATA.keys()
var fleet := Best.Art.new()
var trace := -100.
var status := ""
var pressed_volume := -1
var hovered := Vector2.INF
const Fighter:=preload("res://src/render/Starfighter.gd")
const NAV:=["home","solo","multi","db","profile","confirm"]
const DB:=["plugins","factions","enemies"]
var ships:Array[Node2D]=[]
var displayed: Array[CanvasItem] = []
var view:=Vector2.ZERO
var hub:=Vector2(730.,589.)
var radius:=393.
var bearing:=-.761
var aim:=bearing
var spin:=0.
var heat:=0.
var armed:=""
var phase:=1.
var gate:=0.
var press_time:=-10.
var latch:=0.
var gallery:={"plugins":0,"factions":0,"enemies":0}
var path_pair:=""
var taken:=Vector2.ZERO
var lift_sample:=0.
var boot_wave:=1.
var requested:=""
var backwards:=false
var control_z:=1.
var lift:=0.
var rotate_view:=0.
var sfx:=preload("res://src/ui/bridge/sound.gd").new()
var digit:=-1
# A pending language change previews only this panel, including the back
# and apply controls. Cancelling must leave the flight locale untouched.
func localize(s:String) -> String:
	return Copy.translate(s,draft.english if page=="settings" else Copy.english)

func shader(file:String) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=load(DIR+file+".gdshader") as Shader
	return mat
func _ready() -> void:
	size=Vector2(1920,1080)
	mouse_filter=MOUSE_FILTER_IGNORE
	if flow:prefs=flow.lab.preferences
	add_child(sfx)
	draft=prefs.draft()
	# Only the mode and control previews require the flight model.
	var ship:=Fighter.new()
	add_child(ship)
	ship.showroom=true
	ship.set_process(false)
	ship.material=shader("hull")
	ship.material.set_shader_parameter("schematic",1.)
	ship.hide()
	ships.append(ship)
	add_child(fleet)
	fleet.hide()
	fleet.material=shader("hull")
func hull(slot:int,p:Vector2,magnification:float,opacity:=1.,turn:=0.,fold:=0.) -> void:
	var s:Fighter=ships[slot]
	displayed.append(s)
	s.position=p
	s.scale=Vector2.ONE*magnification
	s.rotation=turn
	s.set_preview(anim,fold)
	s.material.set_shader_parameter("opacity",opacity)
	s.material.set_shader_parameter("line_phase",anim)
func transfer_center() -> Vector2:
	return taken

func area(b:Rect2,id:String) -> bool:
	buttons.append([b,id])
	return hot==id
func active(id:String) -> bool:return hot==id or armed==id
func menu() -> Array:
	match page:
		"home":return WEB_HOME if OS.has_feature("web") else HOME
		"solo":return MODES
		"multi":return [MODES[0],MODES[2]]
		"db":return INDEX
		"confirm":
			match confirmation:
				"lesson":return [[Msg.instrument_tutorial,Eng.instrument_tutorial,"first"],[Msg.instrument_continue_to_lan if multi else Msg.instrument_resume,Lex.legend("proceed"),"second"]]
				"new":return [[Msg.instrument_keep_progress,Eng.instrument_keep_progress,"first"],[Msg.instrument_overwrite,Eng.instrument_overwrite,"second"]]
				"rescue":return [[Msg.pilot_flow_retry_3,Eng.pilot_flow_retry_3,"first"],[Msg.pilot_flow_return,Eng.pilot_flow_return,"second"]]
			return []
		"profile":return [[Msg.instrument_resume,Eng.instrument_resume,"resume"],[Msg.instrument_new_flight,Eng.instrument_new_flight,"new"]]
	return []
func to_polar(i:int,count:int) -> float:
	return (i-(count-1)*.5)*([0.,0.,.53,.48,.41,.322,.26,.218][count] as float)
static func option_angle(row: int, bindings: bool) -> float:
	# Space A/V hit areas evenly down the outside of the dial.
	return (row-3.5)*.177 if bindings else asin((row-5.)*.11-.031)

func target_angle() -> float:
	if page in NAV:return to_polar(chosen,menu().size())
	if page in DB:return PI-(.183*((0 if page=="plugins" and item==catalog.size()-1 else item%8)-3.5))
	if page=="settings":return option_angle(posmod(digit,Settings.BIND),digit>=Settings.BIND)
	if page=="mission" and mode!=3:return (category-(Voyage.LEVELS.size()-1)*.5)*.247
	return .0
func mark(p:Vector2,r:float,c:=Ice) -> void:
	arc(p,r,-1.2,4.07,Color(c,.65),1.6)
	draw_line(p+Vector2(-1.44,.66)*r,p+Vector2(1.44,-.66)*r,c,1.75,true)
	star(p,r*.59,c)
const CyanStar:=Color("75ecff")
const DialScale := preload("res://src/ui/bridge/DialScale.gd")

func print_scale() -> void:
	DialScale.paint(self,hub,radius,spin,anim,boot_wave)
	DialScale.rail(self,hub,radius,bearing,latch,heat,PI if page in DB else 0.0,.91)

func surround() -> void:
	var height:=835. if page in DB else 780.
	var origin:=Vector2(1492.,573.)
	halo(origin,567,height*.76,Color("051629bc"))
	for s:int in [-1,1]:
		var q:=origin+Vector2(0,s*height/2)
		beam(q-Vector2(311,0),q+Vector2(241,0),1.35,Color(Ice,.42),Color(Ice,0))
