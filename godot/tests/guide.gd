extends "res://tests/controls.gd"

func _initialize():
	await process_frame
	app = preload("res://main.tscn").instantiate()
	root.add_child(app)
	app.reduced = true
	await press_button("Field Guide")
	check(app.view=="guide","Open guide from title")
	var model = app.specimen.model
	for i in 8:
		await press_button(Colony.BUGS[i][0])
		check(app.specimen.k==i and app.portraits[i].selected,"Select species %d"%i)
		check(app.species_name.text==Colony.BUGS[i][0],"Species name")
		check(app.stats[2].text==str(Colony.BUGS[i][3]),"Health from simulation")
		check(model.counts[i]==1 and model.counts[model.FEMUR]==6,"Body and all six legs")
		check(model.counts[model.WING]==(4 if i in [1,4] else 0),"Wing count")
		await capture("spec"+str(i))
	await press_button("Enlarge")
	check(app.enlarged and app.specimen.k==7,"Enlarge keeps species")
	await press_button(Colony.BUGS[0][0])
	check(app.specimen.k==0,"Choose worker in detail")
	await capture("worker")
	await press_button(Colony.BUGS[5][0])
	check(app.specimen.k==5,"Choose Rhino in detail")
	await capture("horn")
	await key(KEY_ESCAPE)
	check(app.view=="guide" and app.specimen.k==5 and not app.enlarged,"Back to species stats")
	await key(KEY_1)
	check(app.specimen.k==0,"Keyboard selects ant")
	var before:float = app.specimen.angle
	await key(KEY_RIGHT)
	check(app.specimen.angle>before,"Rotate with keyboard")
	await press_button("Main menu")
	check(app.view=="home","Back to title")
	app._start(12,true)
	var scene = app.garden.insects
	check(not scene.detailed,"Overview uses field meshes")
	app.garden.inspect(Vector2(10,10),3.)
	app.garden.draw_game(0.)
	check(scene.detailed and scene.buffers[0].mesh==scene.high[0],"Zoom swaps models")
	app.garden.reset_camera()
	app.garden.draw_game(0.)
	check(scene.buffers[0].mesh==scene.low[0],"Return to light meshes")
	await press_button("Field Guide")
	var elapsed:float=app.game.elapsed
	await press_button(Colony.BUGS[5][0])
	check(app.view=="help" and app.game.elapsed==elapsed,"Guide pauses battle")
	await key(KEY_ESCAPE)
	check(app.view=="play","Escape resumes")
	app.music.stop()
	for player in app.voices:
		player.stop()
	await create_timer(.25).timeout
	print("Guide checks ","failed" if failed else "passed")
	quit(1 if failed else 0)
