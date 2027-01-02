extends Control

const L := preload("../FlightText.gd")
const Msg: Dictionary = L.Lex.ZH.messages
const EffectText := preload("../EffectText.gd")
const UI := preload("../port/OpticalDesk.gd")
const MINT := UI.MINT
const GOLD := UI.GOLD
const WHITE := UI.WHITE
const DIM := UI.DIM
const COOL := UI.ICE
const BACK := Rect2(1664,35,190,75)
var glass := UI.new()
var flow: Control
var offset: Vector2:
	get: return (size-UI.SIZE)*.5
var pointer := Vector2.INF
var hits := {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.mount(self)
	hide()

func open() -> void:
	flow.bridge.cover()
	glass.begin(flow.bridge,flow.lab.steady,flow.lab.economy)
	pointer = Vector2.INF
	hits.clear()
	show()
	queue_redraw()

func _process(delta: float) -> void:
	if visible: glass.advance(delta)

func close() -> void:
	hide()
	flow.bridge.activate()
	flow.dissolve(0.18)
	flow.last_mouse = flow.get_local_mouse_position()
	flow.queue_redraw()

func hot(box: Rect2, key: String) -> bool:
	hits[key] = box
	return box.has_point(pointer)

func background(title: String) -> void:
	hits.clear()
	glass.screen()
	glass.title(Vector2(97,89),title,49,531.)
	glass.return_link(BACK,hot(BACK,"back"))

func page_arrow(at: Vector2,action: String,side: int) -> void:
	var over := hot(Rect2(at-Vector2(47,35),Vector2(94,70)),action)
	if over: glass.halo(at,60,45,Color(COOL,.18))
	glass.nav_mark(at+Vector2(side*2. if over else 0.,0.),"page",WHITE if over else COOL,38.,over,side<0)

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE: close()
		else: key_pressed(event.keycode)
	elif event is InputEventMouse:
		pointer = event.position-offset
		if event is InputEventMouseButton and event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				key_pressed(KEY_UP if event.button_index==MOUSE_BUTTON_WHEEL_UP else KEY_DOWN)
			elif event.button_index==MOUSE_BUTTON_LEFT:
				for action: String in hits:
					if not hits[action].has_point(pointer): continue
					if action=="back": close()
					else: choose(action)
					break
	queue_redraw()

func key_pressed(_key: Key) -> void:
	pass

func choose(_action: String) -> void:
	pass
