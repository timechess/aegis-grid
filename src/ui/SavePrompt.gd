extends ConfirmationDialog

# Keep native modal focus, Escape, accessibility labels and close handling.
# Only the window theme and button faces belong to the cockpit.
const Port := preload("PortConsole.gd")
const L := preload("FlightText.gd")
var keys := Port.new()

func _init(warning: String) -> void:
	title = L.msg("campaign_session_unsaved_progress")
	dialog_text = L.t(warning)+"\n"+L.msg("campaign_session_quitting_now_will_lose_unsaved_progress")
	ok_button_text = L.msg("campaign_session_retry_save_and_quit")
	cancel_button_text = L.msg("campaign_session_cancel")
	dialog_hide_on_ok = false
	theme = _cockpit_theme()
	get_label().horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	get_label().draw.connect(_warning_lights)
	_key(get_ok_button(),446,Port.FROST)
	_key(get_cancel_button(),204,Port.FROST)
	_key(add_button(L.msg("campaign_session_quit_without_saving"),true,&"discard"),302,Port.CAUTION)

func _warning_lights() -> void:
	var label := get_label()
	keys.c = label
	var mid := label.size.y*0.5
	keys.slashes(Vector2(19,mid+9),4,Port.CAUTION,14,18)
	keys.slashes(Vector2(label.size.x-19,mid-9),4,Port.CAUTION,-14,-18)
	keys.flush()

func _cockpit_theme() -> Theme:
	var ui := Theme.new()
	ui.default_font = Port.Type.body()
	ui.default_font_size = 25
	var border := StyleBoxFlat.new()
	border.bg_color = Port.FACE
	border.border_color = Port.ACTIVE
	border.set_border_width_all(2)
	border.set_expand_margin_all(4)
	border.expand_margin_top = 76
	border.shadow_color = Color("02060ebe")
	border.shadow_size = 16
	for state: String in ["embedded_border","embedded_unfocused_border"]:
		ui.set_stylebox(state,"Window",border)
	ui.set_constant("title_height","Window",72)
	ui.set_constant("close_h_offset","Window",40)
	ui.set_constant("close_v_offset","Window",44)
	ui.set_color("title_color","Window",Port.FROST)
	ui.set_font("title_font","Window",Port.Type.display())
	ui.set_font_size("title_font_size","Window",34)
	var body := StyleBoxFlat.new()
	body.bg_color = Port.DEEP
	body.set_content_margin_all(34)
	ui.set_stylebox("panel","AcceptDialog",body)
	ui.set_constant("buttons_separation","AcceptDialog",34)
	ui.set_constant("separation","HBoxContainer",10)
	ui.set_color("font_color","Label",Port.FROST)
	ui.set_constant("line_spacing","Label",9)
	ui.set_stylebox("focus","Button",StyleBoxEmpty.new())
	return ui

func _key(button: Button, width: int, tone: Color) -> void:
	# AcceptDialog resets custom_minimum_size on layout. Reserve the face
	# in the style itself, leaving the native caption for accessibility.
	button.clip_text = true
	var inset := StyleBoxEmpty.new()
	inset.set_content_margin_all(20)
	inset.content_margin_left = width*0.5
	inset.content_margin_right = width*0.5
	for state: String in ["normal","hover","pressed"]:
		button.add_theme_stylebox_override(state,inset)
	button.draw.connect(_paint.bind(button,tone))

func _paint(button: Button, tone: Color) -> void:
	var rect := Rect2(Vector2.ZERO,button.size).grow(-2)
	var hot := button.has_focus() or button.is_hovered()
	if button.get_draw_mode()==BaseButton.DRAW_PRESSED: rect.position.y += 2
	keys.c = button
	keys.command(rect,button.text,button==get_ok_button(),hot,tone,24)

func present(parent: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color("010712bb")
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tree_exiting.connect(dim.queue_free)
	parent.add_child(self)
	popup_centered()
