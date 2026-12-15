extends SceneTree

var app
var failed := false


func check(ok:bool, message:String):
	if not ok:
		failed = true
		push_error(message)

func capture(label:String):
	await process_frame
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("/tmp/godot-"+label+".jpg",.95)

func click(x:int,y:int,button := MOUSE_BUTTON_LEFT):
	var move := InputEventMouseMotion.new()
	move.position = Vector2(x,y)
	root.push_input(move,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = Vector2(x,y)
		event.button_index = button
		event.pressed = pressed
		root.push_input(event,true)
		await process_frame

func key(k:Key):
	for pressed in [true,false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = pressed
		root.push_input(e,true)
		await process_frame

func _initialize():
	await process_frame
	app = preload("res://main.tscn").instantiate()
	root.add_child(app)
	await capture("title")
	await click(990,225)
	check(app.view == "map","Story opens the map")
	await capture("map")
	await click(1190,97)
	check(app.view == "status","Open status")
	await capture("status")
	await click(639,565)
	await click(225,520)
	check(app.view == "brief","Mission briefing")
	await capture("brief")
	await click(747,597)
	check(app.view == "play","Start the first mission")
	if app.view != "play":
		quit(1)
		return
	await capture("intro")
	await click(640,356)
	check(app.garden.intro <= 0,"Skip intro")
	await click(45,93)
	check(app.pending == 0 and app.game.population() == 1,"Choose an ant before committing to the hatch")
	await capture("choose")
	var portal:Vector2 = app._exit_point(2)
	await click(roundi(portal.x),roundi(portal.y))
	check(app.game.units[1].p.distance_to(Colony.HOMES[2]) < 1,"Uses selected entrance")
	check(app.game.population() == 2,"Hatch from the left hand menu")
	await key(KEY_1)
	check(app.game.population() == 2,"Cooldown rejects a duplicate order")
	await click(608,373)
	check(app.game.order_time > 0,"Ground rally")
	check(app.game.exit_index == -1,"Clear entrance selection")
	await capture("field")
	await key(KEY_C)
	check(app.garden.follow,"Follow")
	await capture("macro")
	await key(KEY_C)
	await key(KEY_SPACE)
	check(app.view == "pause","Pause")
	var paused:float = app.game.elapsed
	await process_frame
	check(paused == app.game.elapsed,"Time freezes while paused")
	await key(KEY_SPACE)
	await click(642,685)
	check(app.view == "help","Help")
	await capture("help")
	await click(632,624)
	check(app.view == "play","Return from help")
	await key(KEY_ESCAPE)
	await click(626,307)
	check(app.game.population() == 1,"Restart")
	await key(KEY_ESCAPE)
	await click(625,519)
	check(app.view == "home","Main menu")
	await click(999,315)
	check(app.view == "skirmish","Skirmish")
	await capture("skirmish")
	for index in 6:
		await click(727,540)
		check(app.game.skirmish,"Start a skirmish")
		await click(625,386)
		await key(KEY_2)
		await key(KEY_3)
		await key(KEY_5)
		await capture("region"+str(index))
		await key(KEY_ESCAPE)
		await click(640,448)
		check(app.view == "skirmish","Return to skirmish")
		await click(858,296)
		check(app.selection == (index+1)%6,"Next arena")
	app.music.stop()
	for player in app.voices:
		player.stop()
	await create_timer(.12).timeout
	print("Input checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)
