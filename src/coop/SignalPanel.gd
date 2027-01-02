extends Control

const Lex := preload("res://src/ui/locale/Catalog.gd")
const Msg: Dictionary = Lex.ZH.messages

# One selector above all room screens. The same atlas cells are drawn in
# the lobby berths, pilot list and the temporary transmissions in port.
const Party := preload("Party.gd")
const Routes := preload("Routes.gd")
const Deck := preload("CrewDeck.gd")
const Layout := preload("res://src/ui/port/Layout.gd")
const Chart := preload("res://src/ui/StarChart.gd")
const L := Chart.L
const COLS := 6
const CELL := 192
const MINT := Chart.MINT
const WHITE := Chart.WHITE
const DIM := Chart.DIM
const R := Vector2.RIGHT
const D := Vector2.DOWN
const MID := HORIZONTAL_ALIGNMENT_CENTER
const HOLD_MS := 240

# The palette is only used in desktop rooms. Load it once in the lobby so
# a first reaction during combat never has to decode and upload the atlas.
var atlas: Texture2D
var crew: Control
var party: Party
var picking := false
var pointer := Vector2.INF
var frozen_cursor := Vector2.INF
var selected := 0
var hover := -1
var pressed_at := -1
var keyboard := false
var compact := false
var sheet := Rect2()
var pitch := 0
var seat := 0
var position_in_room := -1
var idle_button := Rect2()
var idle_offset := Vector2.INF
var idle_hover := false
var idle_english := false
var deck := Deck.new()

func _ready() -> void:
	deck.c = self
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hide()

func available() -> bool:
	return crew.visible and crew.in_session() and not crew.port_locked() and not crew.flow.gate.departing() and not crew.party.paused and not crew.confirm_leave

func _process(_dt: float) -> void:
	if not available():
		if party and (party!=crew.party or not crew.visible or not crew.in_session()):
			finish()
		elif visible:
			# A reconnect or confirmation only covers this room temporarily.
			# Keep the decoded atlas and the pilot's last selection.
			cancel()
			hide()
		return
	if party!=crew.party:
		finish()
		party = crew.party
		atlas = load("res://assets/mascots_192.png")
		seat = party.self_id
		selected = 0
	var dock: Control = crew.flow.dock
	self_modulate.a = smoothstep(.32,.92,dock.arrival.seat) if dock.visible and dock.arrival.visible else 1.
	if not visible: show()
	if position_in_room!=crew.serial:
		cancel()
		position_in_room = crew.serial
	# The battle button fades near threats. Elsewhere the closed radio is
	# static until its position, language or hover changes.
	if picking or not party.emotes.is_empty() or _battle():
		idle_button = Rect2()
	else:
		var b := button()
		var over := b.has_point(pointer)
		if b==idle_button and idle_offset==crew.offset and over==idle_hover and idle_english==Lex.english: return
		idle_button = b
		idle_offset = crew.offset
		idle_hover = over
		idle_english = Lex.english
	queue_redraw()

func finish() -> void:
	cancel()
	party = null
	atlas = null
	position_in_room = -1
	idle_button = Rect2()
	pointer = Vector2.INF
	hide()

func _manual() -> bool:
	return party and not crew.automatic and party.room.playing(seat) and not crew.local_done and not party.paused and not crew.hands_off()

func _battle() -> bool:
	return party and not crew.hands_off() and not party.paused and ((party.watching>0 and party.room.s.stage!="dock") or (party.room.playing(seat) and not crew.local_done))

func _market() -> bool:
	if party.room.s.stage!="dock" or crew.flow.approach.visible or not crew.flow.dock.visible: return false
	return not crew.flow.bans.visible and not crew.flow.dock.drafting

func button() -> Rect2:
	if _battle(): return Rect2(38,984,104,56)
	if crew.flow.builds.visible: return Rect2(165,900,238,68)
	if party.room.s.stage=="lobby": return Deck.LOBBY_CHAT
	if party.room.s.stage=="strategy": return Rect2(1136.,28.,80.,70.)
	if party.room.s.stage=="share" or party.room.s.stage in Party.Room.PICKS: return Deck.DRAFT_CHAT
	if _market(): return Layout.CREW_CHAT
	return Rect2(52.,963.,83.,76.)

func cell(index: int) -> Rect2:
	var top := sheet.position+Vector2(19.,38. if compact else 53.)
	return Rect2(top+Vector2(index%COLS,index/COLS)*pitch,Vector2.ONE*pitch)

func _open(held: bool) -> void:
	picking = true
	hover = -1
	keyboard = false
	pressed_at = party.now if held else -1
	compact = _battle()
	pitch = 122 if compact else 171
	var span := Vector2(COLS*pitch+38,3*pitch+(76 if compact else 105))
	var origin := Vector2(960,540)-span*0.5
	if compact:
		var ship: Vector2 = crew.lab.hull.get_global_transform_with_canvas().origin-crew.offset
		origin = Vector2(1093 if ship.x<960 else 57,503 if ship.y<540 else 175)
	if _manual(): frozen_cursor = get_viewport().get_mouse_position()
	sheet = Rect2(origin.round(),span)
	var dock: Control = crew.flow.dock
	if dock.visible and dock.pressed!="":
		dock.pressed = ""
		dock.drag_from = -1
		dock.queue_redraw()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	crew.lab.audio.notify("ui_page")
	queue_redraw()

func cancel() -> void:
	if not picking: return
	picking = false
	pressed_at = -1
	hover = -1
	if frozen_cursor.is_finite():
		frozen_cursor = Vector2.INF
		crew.lab.last_cursor = Vector2.INF
		if _manual():
			crew.lab._hold_course(get_viewport().get_mouse_position())
			Input.set_default_cursor_shape(Input.CURSOR_CROSS)
	queue_redraw()

func _send(index: int) -> void:
	if party.emote(index):
		crew.lab.audio.notify("ui_clasp",1.11)
		selected = index
	cancel()

func handle(event: InputEvent) -> bool:
	if not available() or self_modulate.a<.8 or party!=crew.party: return false
	if event is InputEventKey and event.keycode==KEY_T:
		if not picking and _manual() and crew.lab.preferences.flight_binding(event): return false
		if event.echo: return true
		if event.pressed:
			if picking: cancel()
			else: _open(true)
		elif picking and pressed_at>=0:
			# A tap pins the palette. On a hold only an explicit movement
			# selects a sticker, never the original position of the gunsight.
			var held := party.now-pressed_at
			pressed_at = -1
			if keyboard or hover>=0: _send(selected)
			elif held>=HOLD_MS: cancel()
		return true
	if event is InputEventMouse:
		pointer = event.position-crew.offset
		var down: bool = event is InputEventMouseButton and event.pressed
		if not picking:
			if down and event.button_index==MOUSE_BUTTON_LEFT and not _manual() and button().has_point(pointer):
				_open(false)
				return true
			return false
		# Releasing a shot over the newly opened sheet is not a selection.
		if event is InputEventMouseButton and not down: return true
		hover = -1
		for i in Party.EMOTE_COUNT:
			if cell(i).has_point(pointer):
				hover = i
				selected = i
				break
		keyboard = false
		if down:
			if event.button_index==MOUSE_BUTTON_LEFT and hover>=0: _send(hover)
			elif event.button_index in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_LEFT]: cancel()
		return true
	if not picking: return false
	if event is InputEventKey:
		if event.keycode not in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			return not _manual()
		if not event.pressed or event.echo: return true
		hover = -1
		keyboard = true
		match event.keycode:
			KEY_ESCAPE: cancel()
			KEY_ENTER,KEY_KP_ENTER: _send(selected)
			KEY_LEFT,KEY_RIGHT: selected = (selected/COLS)*COLS+posmod(selected%COLS+(1 if event.keycode==KEY_RIGHT else -1),COLS)
			KEY_UP,KEY_DOWN: selected = posmod(selected+(COLS if event.keycode==KEY_DOWN else -COLS),Party.EMOTE_COUNT)
	return true

func image(c: CanvasItem,i: int,center: Vector2,side: float,alpha := 1.0) -> void:
	var region := Rect2(Vector2(i%COLS,i/COLS)*CELL,Vector2.ONE*CELL)
	var b := Rect2(center-Vector2.ONE*side*0.5,Vector2.ONE*side)
	c.draw_texture_rect_region(atlas,b,region,Color(1,1,1,alpha))

func _opacity(id: int) -> float:
	return 1.0-smoothstep(Party.EMOTE_MS-330,Party.EMOTE_MS,party.now-party.emotes[id].at)

func sticker(c: CanvasItem,id: int,pt: Vector2,side: float,alpha := 1.0) -> bool:
	if not party or not party.emotes.has(id): return false
	var msg: Dictionary = party.emotes[id]
	var rise := smoothstep(0,119,party.now-msg.at) if not crew.lab.steady else 1.0
	image(c,msg.frame,pt,side*lerpf(0.78,1.0,rise),alpha*_opacity(id))
	return true

func _call_button() -> void:
	var b := button()
	var small := b.size.x<=110
	var over := b.has_point(pointer) and not _manual()
	var opacity: float = crew.art._visibility(b,party.watching>0) if small and _battle() else 1.0
	var p := b.get_center()
	var hue := Color(Color("f1fcff" if over else "a7cce1"),opacity)
	if over: Chart.glow(self,p,Vector2(105.,86.),Color(hue,.14*opacity))
	if not small:
		p.x = b.position.x+38.
		deck.write(p+Vector2(36.,8.),Msg.crew_deck_crew_comms,22,b.size.x-76.,hue)
	for j in 3: draw_circle(p+R*(j-1)*7.,1.9,hue)
	draw_arc(p,17.,2.52,8.09,41,hue,1.8,true)
	draw_polyline(PackedVector2Array([p+Vector2(-14,10),p+Vector2(-16,19),p+Vector2(-4,16)]),hue,1.8,true)

static func market_cell(index: int) -> Rect2:
	var row := Layout.CREW_SIGNALS
	var width := row.size.x/Routes.CAPACITY
	return Rect2(row.position+R*width*index,Vector2(width-6,row.size.y))

func _market_signal(index: int,id: int,callsign: String) -> void:
	var b := market_cell(index)
	var color: Color = crew.art.COLORS[id-1]
	var alpha := _opacity(id)
	deck.beam(b.position+D*b.size.y*.5,b.end-D*b.size.y*.5,b.size.y,Color(deck.DEEP,alpha),Color(deck.DEEP,alpha*.41))
	deck.beam(b.position,b.position+R*b.size.x,1.6,Color(color,alpha),Color(color,0.))
	var center := b.position+Vector2(30,b.size.y*0.5)
	sticker(self,id,center,48)
	var width := b.size.x-70
	var pt := L.fitted(Chart.FONT,callsign,width,20)
	draw_string(Chart.FONT,center+Vector2(31,pt*0.34),callsign,HORIZONTAL_ALIGNMENT_LEFT,width,pt,Color(color,alpha))

func _inbox() -> void:
	var board: bool = crew.flow.builds.visible
	var intro: bool = crew.flow.approach.visible
	var covered: bool = crew.hands_off() or party.paused or intro
	var row := _market() and not board
	var sharing: bool = party.room.s.stage=="share"
	var draft: bool = (sharing or party.room.s.stage in Party.Room.PICKS) and not board
	var index := 0
	for id: int in party.room.s.order:
		if not party.emotes.has(id) or (not covered and id in crew.art.sticker_seats): continue
		var pilot: Dictionary = party.room.s.pilots[id]
		if intro and pilot.life>0: continue
		if row:
			if crew.flow.dock.wing.seat:
				var p := Vector2(1136.+index*73.,158.)
				sticker(self,id,p,63.)
				deck.arc(p,31.,.42,2.7,Color(crew.art.COLORS[id-1],_opacity(id)),2.)
			else: _market_signal(index,id,pilot.name)
			index += 1
			continue
		var pt := Vector2(48,824-118*index) if board else Vector2(99,854-148*index)
		if draft: pt = Vector2((1040 if sharing else 1018)+128*index,51)
		var a := 0.17 if pointer.distance_squared_to(pt)<105*105 and not picking else 1.0
		var fade := a*_opacity(id)
		var ink := Color(crew.art.COLORS[id-1],fade)
		var side := 83 if board else (92 if draft else 118)
		Chart.glow(self,pt,Vector2.ONE*side,Color(Chart.INK,0.92*fade))
		Chart.glow(self,pt,Vector2.ONE*side*0.68,Color(ink,0.27*fade))
		sticker(self,id,pt,side,a)
		var w := 86 if board else (139 if draft else 156)
		var nameplate := Rect2(pt+Vector2(-w/2,side/2),Vector2(w,30))
		deck.halo(nameplate.get_center(),w*1.74,62.,Color(deck.DEEP,.97*fade))
		var max_w := w-9
		var font_size := L.fitted(Chart.FONT,pilot.name,max_w,19)
		if font_size==12 and Chart.FONT.get_string_size(pilot.name,MID,-1,font_size).x>max_w:
			draw_multiline_string(Chart.FONT,nameplate.position+Vector2(4,12),pilot.name,MID,max_w,font_size,2,ink,TextServer.BREAK_GRAPHEME_BOUND)
		else:
			draw_string(Chart.FONT,nameplate.position+Vector2(4,22),pilot.name,MID,max_w,font_size,ink)
		index += 1

func _picker() -> void:
	if not compact: draw_rect(Rect2(-crew.offset,size),Color("020913d8"))
	var ink: Color = crew.art.COLORS[seat-1]
	var origin := sheet.position
	var mid := sheet.get_center()
	var span := sheet.size.x
	deck.halo(mid,span*1.74,sheet.size.y*1.63,Color(deck.DEEP,.92))
	if compact:
		draw_rect(sheet,Color("041121dc"))
	var a := origin+Vector2(18.,8.)
	var end := a+R*(span-36.)
	deck.beam(a,end,1.67,Color(ink,.69),Color(ink,0.))
	deck.spark(a,ink)
	if party.emotes.has(seat) and party.now-party.emotes[seat].at<Party.EMOTE_GAP: ink = DIM
	for i in Party.EMOTE_COUNT:
		var frame := cell(i)
		var active := i==selected
		var pt := frame.get_center()
		if active:
			var rad := pitch*.47
			deck.halo(pt,rad*3.4,rad*3.3,Color(ink,.2))
			for side in 2:
				var angle := -.37+PI*side
				deck.arc(pt,rad,angle,angle+.74,ink,2.72)
		image(self,i,pt,pitch-(21 if active else 40))

func _draw() -> void:
	if not party or not available() or party!=crew.party: return
	draw_set_transform(crew.offset)
	if not picking: _call_button()
	if party.emotes: _inbox()
	if picking: _picker()
