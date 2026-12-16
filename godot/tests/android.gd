extends "res://tests/controls.gd"

func tap(pos:Vector2):
	for pressed in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = pos
		event.index = 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
		await process_frame

func back():
	app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await process_frame

func _initialize():
	if DisplayServer.get_name() == "headless":
		printerr("Touch emulation needs a display. Run godot --script tests/android.gd in a graphical session.")
		quit(2)
		return
	await process_frame
	Input.emulate_mouse_from_touch = true
	app = preload("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await tap(Vector2(974,417))
	check(app.view=="guide","Touch opens the guide")
	await tap(Vector2(471,483))
	check(app.enlarged,"Touch enlarges specimen")
	await tap(Vector2(1090,283))
	check(app.specimen.k==5,"Select the Rhino")
	await back()
	check(not app.enlarged and app.specimen.k==5,"Back preserves the species")
	await back()
	check(app.view=="home","Back closes guide")
	await tap(Vector2(990,225))
	check(app.view == "map","Touch opens mission map")
	await tap(Vector2(225,520))
	check(app.view == "brief","Touch opens briefing")
	await tap(Vector2(747,597))
	check(app.view == "play","Touch starts a mission")
	if app.view != "play":
		quit(1)
		return
	await tap(Vector2(640,356))
	await tap(Vector2(46,95))
	check(app.pending == 0,"Touch selects a worker")
	await back()
	check(app.pending == -1 and app.view == "play","Back cancels pending worker")
	await tap(Vector2(46,95))
	await tap(app._exit_point(2))
	check(app.game.population() == 2,"Touch selects an entrance and hatches")
	await tap(Vector2(1000,35))
	check(app.garden.follow,"Touch follows a bug")
	await tap(Vector2(1000,35))
	await tap(Vector2(1100,36))
	check(app.speed == 2,"Touch changes simulation speed")
	await back()
	check(app.view == "pause","Back pauses")
	await back()
	check(app.view == "play","Back resumes")
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(app.view == "pause","Backgrounding pauses the game")
	await tap(Vector2(644,522))
	check(app.view == "home","Touch returns to title")
	app.music.stop()
	for player in app.voices:
		player.stop()
	await create_timer(.25).timeout
	print("Android input checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)
