extends "res://src/ui/bridge/art.gd"

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages
const Eng: Dictionary = Lex.EN.messages
const Pref := preload("res://src/app/Preferences.gd")
const Settings := preload("res://src/ui/Settings.gd")
const Note := preload("res://src/ui/ReleaseNotes.gd")
const Voyage := preload("res://src/campaign/Voyage.gd")
const Modes := preload("res://src/ui/ModePanel.gd")
const Best := preload("res://src/ui/archive/Bestiary.gd")
const Enemy := Best.Stats
const Modules := preload("res://src/build/Modules.gd")
const Marks := preload("res://src/ui/ModuleMarks.gd")
const Pact := preload("res://src/build/Pacts.gd")
const Copy := preload("res://src/ui/FlightText.gd")
const HOME := [
	[Msg.menu_launch,Eng.menu_launch,"launch"],
	[Msg.menu_database,Eng.menu_database,"db"],
	[Msg.menu_settings,Eng.menu_settings,"settings"],
	[Msg.menu_log,Eng.menu_log,"log"],
	[Msg.menu_disconnect,Eng.menu_disconnect,"quit"],
]
const START := [
	[Msg.instrument_solo,Eng.instrument_solo,"solo"],
	[Msg.clear_records_multiplayer,Eng.clear_records_multiplayer,"multi"],
]
const MODES := [
	[Msg.game_name,Eng.game_name,"m0"],
	[Msg.voyage_expedition,Eng.voyage_expedition,"m1"],
	[Msg.voyage_autopilot,Eng.voyage_autopilot,"m2"],
	[Msg.voyage_ace_trial,Eng.voyage_ace_trial,"m3"],
	[Msg.build_panel_training,Eng.build_panel_training,"m4"],
]
const INDEX := [
	[Msg.instrument_modules,Eng.instrument_modules,"plugins"],
	[Msg.instrument_factions,Eng.instrument_factions,"factions"],
	[Msg.instrument_enemies,Eng.instrument_enemies,"enemies"],
]
const NAMES := {
	"home":Msg.instrument_console, "launch":Msg.menu_launch, "solo":Msg.instrument_solo,
	"multi":Msg.clear_records_multiplayer, "db":Msg.menu_database, "plugins":Msg.instrument_modules,
	"factions":Msg.instrument_factions, "enemies":Msg.instrument_enemies, "settings":Msg.menu_settings,
	"log":Msg.instrument_changelog, "mission":Msg.instrument_preflight,
	"profile":Msg.instrument_flight_data, "confirm":Msg.instrument_preflight,
}
const RELEASES := [[Note.VERSION,Msg.instrument_ann_comms,Msg.systems_ann_comms],["0.10.0",Msg.instrument_cockpit_redesign,""],["0.9.3",Msg.instrument_overall_improvements,""],["0.9.2",Msg.instrument_special_routes,""]]+Note.HISTORY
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
# Keep the outgoing confirmation intact until the shutter has closed.
var confirmation := ""
var sector := 0
var item := 0
var detail := 0
var tick := 0.
var anim := 0.
var enter_time := 0.
var dir := 1.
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
const NAV:=["home","launch","solo","multi","db","profile","confirm"]
const DB:=["plugins","factions","enemies"]
var ships:Array[Node2D]=[]
var displayed: Array[CanvasItem] = []
var view:=Vector2.ZERO
var hub:=Vector2(730.,589.)
var radius:=393.
var normal:=1.
var bearing:=-.761
var aim:=bearing
var spin:=0.
var power:=1.
var heat:=0.
var picked_at:=-5.
var armed:=""
var phase:=1.
var gate:=0.
var press_time:=-10.
var latch:=0.
var rise:=1.
var gallery:={"plugins":0,"factions":0,"enemies":0}
var path_pair:=""
var journey:=1.
var entering:=1.
var lens_read:=1.
var boot_wave:=1.
var drive_mode:=0.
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
	for k in 4:
		var ship:=Fighter.new()
		add_child(ship)
		ship.showroom=true
		ship.set_process(false)
		ship.material=shader("hull")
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
	s.material.set_shader_parameter("focus",lens_read if page=="home" else 1.)
	s.material.set_shader_parameter("line_phase",anim)
func area(b:Rect2,id:String) -> bool:
	buttons.append([b,id])
	return hot==id
func active(id:String) -> bool:return hot==id or armed==id
func menu() -> Array:
	match page:
		"home":return HOME.slice(0,-1) if OS.has_feature("web") else HOME
		"launch":return [START[0]] if OS.has_feature("web") else START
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
	return (i-(count-1)*.5)*([0.,0.,.53,.48,.41,.322][count] as float)
static func option_angle(row: int, bindings: bool) -> float:
	# Space A/V hit areas evenly down the outside of the dial.
	return (row-3.5)*.177 if bindings else asin((row-5.)*.11-.031)

func target_angle() -> float:
	if page in NAV:return to_polar(chosen,menu().size())
	if page in DB:return PI-(.183*((0 if page=="plugins" and item==catalog.size()-1 else item%8)-3.5))
	if page=="log":return .356*(item-2)
	if page=="settings":return option_angle(posmod(digit,Settings.BIND),digit>=Settings.BIND)
	if page=="mission" and mode!=3:return (category-(Voyage.LEVELS.size()-1)*.5)*.247
	return .0
func mark(p:Vector2,r:float,c:=Ice) -> void:
	arc(p,r,-1.2,4.07,Color(c,.65),1.6)
	draw_line(p+Vector2(-1.44,.66)*r,p+Vector2(1.44,-.66)*r,c,1.75,true)
	star(p,r*.59,c)
const DialScale := preload("res://src/ui/bridge/DialScale.gd")
func print_scale() -> void:
	DialScale.paint(self,hub,radius,spin,0.0 if prefs.steady else tick,boot_wave)

func rail() -> void:
	DialScale.rail(self,hub,radius,bearing,latch,heat,PI if page in DB else 0.0,1.05 if page in NAV else 0.91)

func header() -> void:
	var h:=area(Rect2(101,214,256,88),"root" if page!="home" else "window")
	logo(Vector2(147,253),36,h)
	tag(201,248,Lex.legend("aegis"),25,Frost,-1,0,heavy)
	tag(202,273,Lex.legend("grid"),15,Lit,-1,0,head)
	if h:rule(118,289,152,Ice)
	if page in DB:
		var selected:=area(Rect2(541,897,144,68),"back")
		var ink:=Frost if selected else Lit
		stroke([566,914,555,926,566,938],ink,1.82)
		line(555,926,586,926,ink,1.7)
		label(596,935,Msg.relay_console_back,22,ink)
		return
	var tab:=NAMES[page] as String
	if page=="home":tab=Msg.instrument_standby
	for i in 5:
		var y:=890-5*i
		line(132+7*i,900,132+7*i,y,Ice if i<4 else Color(Ice,.87+.12*sin(tick)),3.6)
	label(131,842,tab,23,Lit)
	tag(187,900,Lex.legend("link_07"),16,Ice,-1,0,mono)
	if page!="home":
		var on:=area(Rect2(118,911,196,50),"back")
		var c:=Pale if on else Dim
		stroke([138,921,126,932,138,943],c,2.)
		line(127,932,155,932,c,1.6)
		label(172,941,Msg.relay_console_back,23,c)
	else:
		rule(131,936,124,Dim)
	if status!="":label(1060,960,status,20,Lit,671,2)
func blueprints() -> void:
	var c:=hub+view*6.
	var m:=lerpf(4.10,3.71,drive_mode)
	var p:=c+Vector2(0,29.-drive_mode*38.)
	var y:=p.y
	var x:=p.x
	halo(c,297,265,Color(iceblue,.14))
	arc(c,209,0,TAU,Color(Ice,.19))
	for h in 4:
		var b:=PI*.5*h+.22
		arc(c,222,b,b+.34,Color(Ice,.27),1.)
		var d:=Vector2.from_angle(b+.34)
		dot(c+d*222,Ice,1.53)
		var v:=Vector2(1. if (h%2==0) else -1.,1. if h>=2 else -1.)
		var pos:=c+v*Vector2(189,138)
		stroke([pos.x-17.*v.x,pos.y,pos.x,pos.y,pos.x,pos.y-16*v.y],Color(Ice,.55),1.46)
	beam(c+Vector2.UP*255,c+Vector2.DOWN*253,1.,Color(Ice,.31),Color(Ice,.18))
	var l:=Color(Ice,.41)
	line(x-246,y,x+246,y,l)
	# Drawing dimensions are attached to the combat hardpoints.
	for side:int in [-1,1]:
		var port:=p+Fighter.NOZZLE*Vector2(side,1.)*m
		var tip:=p+Vector2(side*38,22)*m
		var nozzle_end:=port+Vector2(0,41)
		beam(port,nozzle_end,11,Color(Ice,.58),Color(Ice,0))
		beam(port,nozzle_end+Vector2(0,19),2,Color(Lit,.92),Color(Ice,0))
		halo(port,19,29,Color(Ice,.61))
		var a:=p+Vector2(-8.,4.)*m if side<0 else p+Vector2(12.,24.)*m
		var o:=c+Vector2(side*153,-78)
		var end:=o+Vector2(side*61,0)
		stroke([a.x,a.y,x+side*110.,p.y-22.,o.x,o.y,end.x,end.y],Color(Lit,.74),1.23)
		diamond(a,3.6,Lit)
		line(tip.x,tip.y,tip.x,tip.y+34,Color(Ice,.65))
		line(tip.x,tip.y+32,x+side*99,tip.y+32,Color(Ice,.65))
		line(tip.x-4,tip.y+36,tip.x+4,tip.y+28,Lit)
		tag(o.x-86 if side<0 else o.x-27,o.y-10,Lex.legend("core") if side<0 else Lex.legend("drive"),14,Dim,113,1,mono)
		tag(o.x-86 if side<0 else o.x-27,o.y+21,Lex.legend("tag_12_6_mw") if side<0 else "240 kN",16,Lit,113,1,mono)
		for j in 7:
			var b:=c+Vector2(side*237,j*9-27)
			draw_line(b,b+Vector2((8 if j%3 else 15)*side,0),Color(Ice,.43),1.,true)
	tag(x-112,y+193,"8.40 M",14,Dim,224,1,mono)
	tag(x-111,y-237,"A-01",27,Lit,222,1,head)
	tag(x-205,y-216,Lex.legend("delta_fighter"),14,Dim,410,1,mono)
	hull(0,p,m,1.)
	if lens_read<.998:
		var a:=p+Vector2(0,(46.-99.*lens_read)*m)
		var f:=sin(lens_read*PI)
		halo(a,207,52,Color(iceblue,.43*f))
		for s:int in [-1,1]:
			var q:=a+Vector2(s*193.,0)
			beam(q,a,1.55,Color(Frost,.48*f),Color(Frost,.83*f))
			shine(q,Color(Ice,f),3.9*f)
	# Each control indexes a different section of the drawing.
	if page=="home" and chosen>0 and lens_read>=.999:
		var f:=smoothstep(.0,.15,tick-picked_at)
		var dt:=tick-picked_at
		if chosen==1:
			var cy:=c.y+143.-277.*fposmod(dt*.56,1.)
			for s:int in [-1,1]:
				var q:=Vector2(c.x+s*189,cy)
				shine(q,Color(Lit,f),3.)
				beam(q,Vector2(c.x,cy),1.6,Color(Ice,f*.83),Color(Ice,.0))
		elif chosen==2:
			for s:int in [-1,1]:
				for j in 13:
					var u:=j/12.
					var q:=c+Vector2(225.*s,103.-u*124.)
					line(q.x,q.y,q.x+20.*s,q.y,Color(Ice,(.22+.63*float(j<9))*f),3.)
		elif chosen==3:
			for j in 24:
				var a:=TAU*j/24.+.41
				var v:=Vector2.from_angle(a)
				if absf(v.y)>.86:continue
				diamond(c+v*212.,3.1,Color(Lit,.53*f),true)
			var p1:=c+Vector2.from_angle(.43*sin(dt*1.6)+PI)*212.
			shine(p1,Color(Lit,f),4.)
		else:
			for s:int in [-1,1]:
				var theta:=0. if s==1 else PI
				for j in 4:
					arc(c,208.-j*9.,theta-.26,theta+.26,Color(Ice,.9*f*(.3+.65*absf(cos(tick*2.35+j*.62)))),2.1)
func grip() -> void:
	var over:=area(Rect2(122,385,139,362),"window")
	var k:=smoothstep(.0,.88,control_z)
	var arm:=1.-smoothstep(0.,.92,control_z)
	var offset:=9.*(1.-k)
	var x:=190.
	var y:=563.
	var c:=Vector2(x,y)
	var col:=Frost if over else Ice
	# Recessed optical servo, travel stops and ribbed sliding thumb.
	draw_set_transform(c)
	var dark:=Color("02060e")
	var metal:=Color("43576b")
	var tint:=Color("162b3f")
	slab([-42,-118,-26,-134,25,-134,42,-118,42,118,25,134,-26,134,-42,118],[metal,Line,Line,metal,tint,Line,metal,tint])
	slab([-40,-117,-25,-132,24,-132,40,-117,40,117,24,132,-25,132,-40,117],[tint,Ink,Ink,tint,Ink,tint,tint,Ink])
	stroke([-38,-115,-23,-130,22,-130,38,-115],Color(Dim,.75),1.7)
	stroke([-38,114,-23,130,22,130,38,114],Color(Dim,.44),1.36)
	for j in 22:
		var b:=-102+j*9.75
		line(54,b,54+(12 if j%7==0 else 6),b,Color(Dim,.77 if j%7==0 else .38),1.12)
	for s:int in [-1,1]:
		line(19*s,-108,19*s,106,metal,4.)
		line(20*s,-108,20*s,106,dark,2.)
		line(22*s,-108,22*s,106,Dim,1.)
		line(12*s,-97,12*s,97,Color("07111c"),6.)
	for j in 3:
		var b:=-89.+17*j+offset
		var power_:=.36+.61*absf(sin(tick*1.65+j*.82))
		stroke([-10,b+7,0,b,10,b+7],Color(col,power_ if over else power_*.54),2.3)
	draw_set_transform(c+Vector2(0,lerpf(71.,-63.,arm)-lift*83.))
	halo(Vector2.ZERO,94,121,Color(iceblue,.12+.22*lift))
	slab([-49,-25,-38,-38,40,-38,50,-25,50,27,38,39,-38,39,-49,26],[metal,Lit,metal,tint,dark,metal,tint,dark])
	slab([-44,-24,-36,-31,35,-31,45,-23,45,22,36,30,-35,30,-44,23],[tint,metal,metal,tint,dark,tint,tint,dark])
	for j in 5:
		var b:=-3.+j*5.
		line(-30,b,30,b,Ink,3.)
		line(-30,b+1.6,30,b+1.6,metal,1.25)
	halo(Vector2(0,-16),43,11,Color(Ice,.62 if over else .32))
	line(-28,-16,28,-16,col,3.)
	draw_set_transform(Vector2.ZERO)
	tag(111,405,Lex.legend("optics"),17,Lit if over else Dim,158,1,small)
	label(132,738,Msg.instrument_window,19,col if over else Dim,116,1)
func chassis() -> void:
	# The side spine mirrors the current angle. Active position is fixed to the slit.
	if page not in NAV:return
	var x:=1730.
	for s:int in [-1,1]:
		var y:=580.+301*s
		for j in 5:
			var a:=x+5*j
			stroke([a-17,y-1*s,a-2,y-s*31],Color("01070d"),4.6)
			stroke([a-16,y-1*s,a-1,y-s*31],Color("304356"),1.)
	if page in NAV:
		var p:=Vector2(x,589.+sin(bearing)*372.)
		line(x,336,x,842,Color("04121c"),6)
		line(x+3,336,x+3,842,Color("28415b"),1.)
		for j in 53:
			var y:=338.+9.65*j
			var w:=15. if j%13==0 else 5.
			line(x+11,y,x+11+w,y,Color(Dim,.66 if j%13==0 else .34),1.)
		beam(Vector2(x,842.),p,3.,Color(iceblue,.01),Color(iceblue,.57))
		halo(p,23,58,Color(iceblue,.61))
		line(x,p.y-18.,x,p.y+18.,Ice,3.)
		shine(p,Ice,2.1)
		stroke([x-14,p.y,x-26,p.y-6,x-26,p.y+6,x-14,p.y],Lit,1.8)
	for corner:Vector2 in [Vector2(103,192),Vector2(1817,192),Vector2(103,911),Vector2(1817,911)]:
		dot(corner,Ink,6.)
		arc(corner,5.,0,TAU,Color(Dim,.4),1.1)
		draw_line(corner+Vector2(-2.4,1.8),corner+Vector2(2.4,-1.8),Line,1.5,true)
