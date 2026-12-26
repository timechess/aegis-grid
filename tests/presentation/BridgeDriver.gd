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
	return path(lab,["launch","solo","m"+str(kind)])

static func confirm(lab: Node) -> void:
	key(lab,KEY_ENTER)
	settle(lab)
