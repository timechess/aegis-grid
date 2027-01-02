extends RefCounted

# Drive the same key path as a player. Headless runs don't receive draw()
# callbacks, so use the real command IDs to look up their rotary positions.
static func key(lab: Node, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	for down: bool in [true,false]:
		event.pressed = down
		lab._input(event)

static func settle(lab: Node, count := 6) -> void:
	for i in count: lab.flow.bridge.advance(0.1)

# Advance the actual clocks when a test needs the destination. Never
# depend on a shortcut, and bound the wait if a passage gets stuck.
static func passage(lab: Node) -> void:
	var flow: Control = lab.flow
	for i in 75:
		if not (flow.flight_locked() or flow.gate.mode==flow.gate.RETRIEVE or flow.dock.arrival.visible): return
		if flow.bridge.departing: flow.bridge.advance(.1)
		if flow.gate.visible: flow.gate._process(.1)
		if flow.dock.arrival.visible: flow.dock.arrival._process(.1)

static func interrupt(lab: Node, at := Vector2(316,384)) -> void:
	for code: Key in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_SPACE,KEY_1,KEY_TAB,KEY_R,KEY_SHIFT,KEY_W,KEY_P]:
		key(lab,code)
	for index: MouseButton in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_WHEEL_UP]:
		var click := InputEventMouseButton.new()
		click.position = at
		click.button_index = index
		for down: bool in [true,false]:
			click.pressed = down
			lab._input(click)
	for button: JoyButton in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_START]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = button
		for down: bool in [true,false]:
			pad.pressed = down
			lab._input(pad)

static func wake(lab: Node) -> void:
	var bridge: Control = lab.flow.bridge
	if not bridge.cold: return
	if bridge.elapsed<bridge.WAKE:
		if bridge.prompt.answer<0:
			settle(lab,72)
			key(lab,KEY_1)
		settle(lab,50)
	if bridge.cold: key(lab,KEY_ENTER)
	settle(lab,20)

static func choose(lab: Node, id: String) -> bool:
	var panel: Control = lab.flow.bridge.panel
	var menu: Array = panel.menu()
	for index in menu.size():
		if menu[index][2]!=id: continue
		for step in posmod(index-panel.chosen,menu.size()): key(lab,KEY_DOWN)
		if panel.chosen!=index: return false
		key(lab,KEY_ENTER)
		settle(lab)
		return true
	return false

static func path(lab: Node, ids: Array) -> bool:
	wake(lab)
	for id: String in ids:
		if not choose(lab,id): return false
	return true

static func solo(lab: Node, kind: int = 0) -> bool:
	return path(lab,["solo","m"+str(kind)])

static func confirm(lab: Node) -> void:
	key(lab,KEY_ENTER)
	settle(lab)
