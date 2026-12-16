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

# Resolve by label and use the actual bounds, including touch scaling.
func center(button:Control) -> Vector2:
	return button.get_global_rect().get_center()

func target(label:String) -> Vector2:
	for b in app.buttons + app.portraits:
		if b.text == label or b.tooltip_text.get_slice("  ·  ",0) == label:
			return center(b)
	check(false,"Missing button %s on %s"%[label,app.view])
	return Vector2(-1,-1)

func press_button(label:String):
	var pos := target(label)
	await click(roundi(pos.x),roundi(pos.y))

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
	await press_button("Options")
	check(app.view=="options","Open options")
	await capture("options")
	await press_button("Main menu")
	await press_button("Play Story")
	check(app.view == "map","Story opens the map")
	await capture("map")
	await press_button("Colony")
	check(app.view == "status","Open status")
	await capture("status")
	await press_button("Mission map")
	await press_button("Hard Working")
	check(app.view == "brief","Mission briefing")
	await capture("brief")
	await press_button("Begin mission")
	check(app.view == "play","Start the first mission")
	if app.view != "play":
		quit(1)
		return
	await capture("intro")
	await click(640,356)
	check(app.garden.intro <= 0,"Skip intro")
	var ant := center(app.actions[0])
	await click(roundi(ant.x),roundi(ant.y))
	check(app.pending == 0 and app.game.population() == 1,"Choose an ant before committing to the hatch")
	await capture("choose")
	var portal:Vector2 = app._exit_point(2)
	await click(roundi(portal.x),roundi(portal.y))
	check(app.game.units[1].p.distance_to(Colony.HOMES[2]) < 1,"Uses selected entrance")
	check(app.game.population() == 2,"Hatch from the species bar")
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
	await press_button("Settings")
	check(app.view=="options" and paused==app.game.elapsed,"Options pause the battle")
	await key(KEY_ESCAPE)
	check(app.view=="pause","Back from battle options returns to pause")
	await key(KEY_SPACE)
	await press_button("Field Guide")
	check(app.view == "help","Help")
	await capture("help")
	await press_button("Return to battle")
	check(app.view == "play","Return from help")
	await key(KEY_ESCAPE)
	await press_button("Restart")
	check(app.game.population() == 1,"Restart")
	await key(KEY_ESCAPE)
	await press_button("Main Menu")
	check(app.view == "home","Main menu")
	await press_button("Skirmish")
	check(app.view == "skirmish","Skirmish")
	await capture("skirmish")
	for index in 6:
		await press_button("Play")
		check(app.game.skirmish and app.game.region==app.REGIONS[index],"Start skirmish in "+app.GARDENS[index])
		await click(625,386)
		await key(KEY_2)
		await key(KEY_3)
		await key(KEY_5)
		await capture("region"+str(index))
		await key(KEY_ESCAPE)
		await press_button("Skirmish")
		check(app.view == "skirmish","Return to skirmish")
		await press_button(app.GARDENS[(index+1)%6])
		check(app.selection == (index+1)%6,"Next arena")
	app.music.stop()
	for player in app.voices:
		player.stop()
	await create_timer(.12).timeout
	print("Input checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)
