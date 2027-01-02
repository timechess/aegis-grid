extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

const Chart := preload("StarChart.gd")
const L := Chart.L
const Crew := preload("res://src/coop/SquadArt.gd")
const Room := Crew.Room
const Rules := Room.Rules
const DURATION := Rules.APPROACH_MS*0.001
const Type := preload("bridge/Type.gd")
const SUN := Vector2(1440,420)
const MID := HORIZONTAL_ALIGNMENT_CENTER
const GOLD := Chart.GOLD
const WHITE := Chart.WHITE
const ICE := Chart.MINT
var flow: Variant
var sky := preload("PortSky.gd").new()
var deck := preload("../coop/CrewDeck.gd").new()
var opponent := preload("../coop/BossContact.gd").new()
const Dial := preload("DefenseDial.gd")
var pilots: Array[Dictionary] = []
var total := 0
var elapsed := 0.0
var linked := false
var steady := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	deck.c = self
	add_child(sky)
	add_child(opponent)
	resized.connect(_pose)
	finish()

# Use the room deadline even after a lost packet or captain transfer. Only
# active ships contribute. Spectators see exactly the same chart.
func follow(room: Room) -> void:
	var ms := room.approach_left()
	if not ms:
		if linked: finish()
		return
	var active := room.active()
	if not linked or active.size()!=pilots.size():
		pilots.clear()
		total = 0
		for id: int in active:
			var pilot: Dictionary = room.s.pilots[id]
			pilots.append({"id":id,"name":pilot.name,"life":pilot.life,"strategy":pilot.strategy,"frame":pilot.get("frame",0)})
			total += pilot.life
	if not linked: _begin(room.head())
	_seek(DURATION-ms*0.001)

func _begin(head: String) -> void:
	linked = true
	elapsed = 0.0
	steady = flow.lab.steady
	sky.configure(flow.bridge,flow.lab.economy)
	opponent.set_preview(head)
	flow.lab.audio.notify("ui_chart")
	show()
	_pose()

func _seek(seconds: float) -> void:
	if elapsed<1.74 and seconds>=1.74: flow.lab.audio.notify("ui_clasp")
	elapsed = seconds
	if elapsed>=DURATION: finish()
	else: _pose()

func finish() -> void:
	hide()
	set_process(false)
	linked = false

func _pose() -> void:
	if not visible or opponent.preview=="": return
	var t := _time()
	var reveal := smoothstep(1.28,2.12,t)
	sky.clock = flow.bridge.sky_time
	sky.project(.0,Vector2.ZERO,1.,.0,.0,.29)
	var center := (size-Vector2(1920.,1080.))*.5+SUN+Vector2(.0,7.*sin(t*1.5))
	opponent.project(opponent.preview,center,385.+125.*reveal,t,.12+.88*reveal)
	modulate.a = 1.0-smoothstep(DURATION-0.25,DURATION,elapsed)
	self_modulate.a = 1.0-smoothstep(DURATION-0.54,DURATION-0.22,elapsed)
	opponent.modulate.a = self_modulate.a
	queue_redraw()

func _time() -> float:
	return 2.9 if steady else elapsed

func _draw() -> void:
	var t := _time()
	draw_rect(Rect2(Vector2.ZERO,size),Color("030a17",0.19))
	draw_set_transform(size/2-Vector2(960,540))
	deck.heading(15,Msg.voyage_terminus,GOLD,896.)
	var hub := Vector2(780.,509.)
	var radius := 202.0
	var ignite := smoothstep(1.42,1.78,t)
	var flash := ignite*(1.0-smoothstep(1.78,2.5,t))
	Chart.glow(self,hub,Vector2.ONE*560,Color(ICE,0.09+0.12*flash))
	for i in pilots.size(): _pilot(i,hub,radius,t)
	_dial(hub,radius,t,flash)
	_target(t,ignite,flash)

func _pilot(i: int, hub: Vector2, radius: float, t: float) -> void:
	var pilot := pilots[i]
	var ink: Color = Crew.COLORS[pilot.id-1]
	var row := i-(pilots.size()-1)*0.5
	var alpha := smoothstep(0.02+i*0.09,0.32+i*0.09,t)
	var pos := Vector2(128,hub.y+row*132.0)
	var join := smoothstep(0.46+0.155*i,1.03+0.155*i,t)
	var a := pos+Vector2(310,0)
	var b := hub+Vector2.LEFT.rotated(-0.31*row)*(radius+16)
	var lane := PackedVector2Array()
	var control := a+Vector2(100,0)
	var end := b+(b-hub).normalized()*88
	var head := a.bezier_interpolate(control,end,b,join)
	for j in 33: lane.append(a.bezier_interpolate(control,end,b,j/32.0))
	draw_polyline(lane,Color(ink,alpha*(0.35+0.25*join)),1.7,true)
	if not flow.comms.sticker(self,pilot.id,pos,103,alpha): Crew.portrait(self,pos,pilot.id,pilot.strategy,36,ink,alpha,pilot.frame)
	var pt := L.fitted(Type.body(),pilot.name,166,25)
	draw_string(Type.body(),pos+Vector2(55,9),pilot.name,HORIZONTAL_ALIGNMENT_LEFT,176,pt,Color(WHITE,alpha))
	Dial.beacon(self,pos+Vector2(228.,0.),Color(ink,alpha))
	deck.num(pos+Vector2(248.,11.),str(pilot.life),34,55.,Color(WHITE,alpha))
	Chart.glow(self,head,Vector2(37,28),Color(ink,0.51*alpha))
	Chart.flare(self,head,10+6*sin(PI*join),Color(ink,alpha))

func _dial(hub: Vector2, r: float, t: float, flash: float) -> void:
	var blend := smoothstep(0.10,0.7,t)
	Chart.glow(self,hub,Vector2(733.,715.),Color(ICE,.09*blend))
	deck.arc(hub,r+15.,.0,TAU,Color(ICE,.24*blend),1.52)
	deck.arc(hub,r-16.,.0,TAU,Color(ICE,.15*blend),1.32)
	var angle := -PI*0.5
	var score := 0.0
	for i in pilots.size():
		var life: int = pilots[i].life
		var ink: Color = Crew.COLORS[pilots[i].id-1]
		var share := TAU*life/total
		var add := smoothstep(0.94+i*0.155,1.34+i*0.13,t)
		score += life*add
		if add>0: draw_arc(hub,r,angle+0.012,angle+0.012+(share-0.024)*add,130,ink,6.4,true)
		angle += share
	var k := r/207.0
	var words := Color(ICE,blend)
	Dial.beacon(self,hub-Vector2(0.,83.*k),words,1.94)
	deck.num(hub+Vector2(-r*.72,42.*k),str(roundi(score)),roundi((119+flash*8)*k),r*1.44,Color(WHITE,blend),MID)
	var base := hub+Vector2(0.,111.*k)
	deck.num(base-Vector2(112.*k,0.),"03:00",roundi(34*k),104.*k,Color(Chart.DIM,blend),HORIZONTAL_ALIGNMENT_RIGHT)
	deck.num(base+Vector2(10.*k,0.),"+ %d s"%total,roundi(34*k),125.*k,Color(GOLD,smoothstep(1.6,1.9,t)))
	Chart.glow(self,hub,Vector2(r*1.75,34),Color(ICE,0.44*flash))

func _target(t: float, ignite: float, flash: float) -> void:
	var reveal := smoothstep(1.28,1.94,t)
	deck.halo(SUN,1024.,932.,Color(deck.ICE,.08+.12*flash))
	for j in 3:
		var start := TAU*j/3.+t*.043
		var end := start+1.91
		deck.arc(SUN,354.,start,end,Color(ICE,.21+.29*ignite),1.61)
		deck.arc(SUN,361.,start+.19,start+.82,Color(GOLD,.71*ignite),1.91)
		if reveal>.0: deck.spark(SUN+Vector2.from_angle(end)*354.,Color(ICE,reveal))
	deck.title(Vector2(SUN.x-382.,894.+19.*(1.-reveal)),Rules.Stats.caption(opponent.preview),53,764.,Color(WHITE,reveal),MID)
