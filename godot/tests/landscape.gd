extends SceneTree

# The road mesh, route indicator, vegetation clearance and picking ray must
# agree when the board is rebuilt or the graphics level changes.
const Garden = preload("res://garden.gd")
var failed := false

func check(ok:bool,message:String):
	if not ok:
		failed = true
		push_error(message)

func _initialize():
	await process_frame
	var garden := Garden.new()
	for node in [Camera3D.new(),DirectionalLight3D.new(),WorldEnvironment.new()]:
		if node is Camera3D:
			node.projection = Camera3D.PROJECTION_ORTHOGONAL
			node.name = "Camera3D"
		elif node is DirectionalLight3D:
			node.name = "Sun"
		else:
			node.name = "Environment"
		garden.add_child(node)
	root.add_child(garden)
	for level in [2,8,5,12,0]:
		var game := Colony.new(level)
		garden.light_mode = level % 2 == 0 and level != 2
		garden.build(game,false)
		check(not game.lanes.is_empty(),"Missing lane data")
		check(garden._trail(Vector2(-2,-2)) == 0.,"Unexpected path beyond the hive")
		for lane in game.lanes:
			if int(lane.kind) != 0:
				continue
			for at in lane.points:
				check(garden._trail(Vector2(at[0],at[1])) > .80,"Lane missing from wear mask at %s on %d" % [at,level])
		for texture in garden.landscape.maps.values():
			check(texture.get_width() == (1024 if garden.light_mode else 2048),"Wrong ground detail level")
		var wet:bool = level in [8,12]
		check((garden.water_material != null) == wet,"Unexpected water state")
		if wet:
			var p := Vector2(17.5,3.0) if level == 12 else Vector2(12.,2.)
			check(game.water(p) and garden._height(p)<-.21,"Surface should cover submerged ground")
			game.units[0].swimming = true
			garden._water_motion()
			check(garden.water_material.get_shader_parameter("count")==1,"Missing ripple")
		for p in [Vector2(12,10), Vector2(9,12), Vector2(22,13)]:
			check(garden.ground(garden.screen(p)).distance_to(p)<.02,"Terrain selection mismatch")
		await process_frame
	garden.queue_free()
	await process_frame
	if not failed:
		print("Landscape checks passed")
	quit(int(failed))
