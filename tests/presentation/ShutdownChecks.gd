extends "res://src/app/Game.gd"

# Run the actual root scene's desktop shutdown while both sound banks play.
# Propagate the engine's close notification without targeting any OS window.
var requests := 0
var issued_at := -1
var failed := 0
var checks := 0

func check_close(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(message)

func save_error(during_departure := false) -> void:
	# A settings file cannot be a directory. Keep this failed write
	# completely separate from the checkpoint used by the launch below.
	var previous := flow.session.archive
	var blocked := flow.session.Archive.new()
	blocked.prefix = "user://settings.cfg/blocked"
	blocked.dirty = true
	flow.session.archive = blocked
	check_close(Input.mouse_mode==Input.MOUSE_MODE_HIDDEN,"the bridge owns the menu pointer")
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	await get_tree().process_frame
	await get_tree().process_frame
	var dialog := flow.get_child(-1) as ConfirmationDialog
	check_close(dialog and dialog.visible and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE and not flow.bridge.sight.visible,
			"the native save dialog has one visible system pointer")
	if during_departure:
		# The flight can take over while the player is reading the warning.
		flow.bridge.finish_departure()
	if dialog: dialog.get_cancel_button().pressed.emit()
	await get_tree().process_frame
	var expected := Input.MOUSE_MODE_VISIBLE if during_departure else Input.MOUSE_MODE_HIDDEN
	check_close(not exiting and Input.mouse_mode==expected and is_processing_input(),
			"cancel restores input and the current screen's pointer")
	flow.session.archive = previous

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Desktop shutdown checks require a graphical display")
		get_tree().quit(1)
		return
	# Both launchers supply an isolated profile. Let Godot resolve user://
	# itself on each platform, and leave any pre-existing settings intact.
	var restore := OS.get_cmdline_user_args().has("restored-window")
	if restore and not FileAccess.file_exists("user://settings.cfg"):
		var config := ConfigFile.new()
		config.set_value("display","width",960)
		config.set_value("display","language","en")
		check_close(config.save("user://settings.cfg")==OK,"seed desktop preferences before startup")
	super._ready()
	if restore:
		check_close(preferences.english and preferences.resolution==0 and incoming.duel==duel,"restore window before first duel sync")
	# On a cold start the synchronized stems wait for the optical feed.
	if flow.bridge.cold:
		check_close(flow.bridge.silent and audio.music.current<0,"POST starts without music")
		preload("res://tests/presentation/BridgeDriver.gd").wake(self)
	await get_tree().create_timer(0.25).timeout
	# X11 applies the window manager's resize acknowledgement asynchronously.
	if restore:
		check_close(get_window().size.x<=960 and get_window().title.begins_with("Aegis Grid"),"apply saved window size and language at startup")
	check_close(get_tree().current_scene==self and not get_tree().auto_accept_quit,"root owns close request")
	check_close(audio.music.current>=0 and audio.music.active.playing,"title plays synchronized stems")
	if restore: await save_error()
	preload("res://tests/fixtures/BuildFixture.gd").launch(self,3,4)
	if restore:
		flow.bridge.depart(false)
		await save_error(true)
	await get_tree().create_timer(0.19).timeout
	audio.notify("phase")
	audio.cue("gun")
	audio.cue("invoke")
	audio.burn(1.0,0.9,1.0)
	check_close(audio.motors[1].playing and audio.voices[14].playing,"effects active before shutdown")
	issued_at = Time.get_ticks_msec()
	for i in 2:
		requests += 1
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	check_close(exiting and not is_processing() and not is_physics_processing(),"close freezes the simulation")
	check_close(audio.muted and audio.music.current<0,"shutdown cannot re-arm music")
	await get_tree().create_timer(1.0).timeout
	push_error("Desktop close timed out")
	get_tree().quit(1)

func _exit_tree() -> void:
	check_close(requests==2 and issued_at>=0 and Time.get_ticks_msec()-issued_at>=80,"waited for last mix after duplicate close")
	print("Shutdown checks: ",checks," failures: ",failed)
	super._exit_tree()
