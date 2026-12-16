extends "res://tests/controls.gd"

func hold_portrait():
	var pos := center(app.actions[0])
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	root.push_input(motion,true)
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.device = InputEvent.DEVICE_ID_EMULATION
		event.position = pos
		event.pressed = pressed
		event.button_index = MOUSE_BUTTON_LEFT
		root.push_input(event,true)
		app.clock += .55
		await process_frame
		await process_frame
		check(is_instance_valid(app.held_hint)==pressed,"Touch descriptions follow the held portrait")
	check(app.pending==-1,"Touch description does not select or hatch")

func _initialize():
	await process_frame
	app = preload("res://main.tscn").instantiate()
	root.add_child(app)
	app.set_physics_process(false)
	app.reduced = true
	app.garden.light_mode = true
	for i in [2,8,12]:
		app._start(i,i!=12)
		for scale in [1.,1.3]:
			app.ui_scale = scale
			app._layout_hud()
			await process_frame
			var rects:Array = app.hud_rects.duplicate()
			for b in app.buttons:
				rects.append(b.get_global_rect())
			while not rects.is_empty():
				var panel:Rect2 = rects.pop_back()
				check(Rect2(0,0,1280,720).encloses(panel),"HUD respects viewport")
				for other in rects:
					check(not panel.intersects(other),"Panels and actions must not overlap")
			for panel in app.hud_rects:
				await click(roundi(panel.position.x+3),roundi(panel.position.y+3))
				check(app.game.order_time==0,"Labels and trays consume taps")
			for b in app.actions:
				check(app.dock.get_global_rect().encloses(b.get_global_rect().grow(-.1)),"Portrait in dock")
			for exit in 4:
				for panel in app.hud_rects:
					check(not panel.grow(24).has_point(app._exit_point(exit)),"Entrances stay exposed")
			check(app.game.lanes.size()==app.lane_geometry.size(),"Preview matches the current arena")
			check(app.game.lanes.size()>0,"Lane graph received")
		for edge in app.game.lanes:
			for pt in edge.points:
				var pos:Vector2 = app.garden.screen(Colony._point(pt),.89 if edge.kind==1 else .1)
				check(not app.hud_rects[3].has_point(pos),"Large dock does not cover lower lane")
		await hold_portrait()
		await key(KEY_F3)
		check(app.show_lanes,"Developer route view")
		await key(KEY_F3)
		check(not app.show_lanes,"Exit developer route view")
		await key(KEY_3)
		await click(640,360)
		check(app.game.order_time==6.,"One tap begins a six-second rally")
		check(not app.game.rally_edges.is_empty(),"Fighter has a projected course")
		for index in app.game.rally_edges:
			check(not app.lane_geometry[int(index)].is_empty(),"All highlighted arcs have geometry")
		await press_button("Speed")
		check(app.speed==2 and app.game.order_time==6.,"Speed control does not issue an order")
	print("HUD checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)
