extends SceneTree

# The ground mesh, travel wear, vegetation clearance and picking ray must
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
	for level in [2,8,5,12,0,4,11]:
		var game := Colony.new(level)
		garden.light_mode = level % 2 == 0 and level != 2
		garden.build(game,false)
		check(not game.lanes.is_empty(),"Missing lane data")
		check(garden._trail(Vector2(-2,-2)) == 0.,"Unexpected path beyond the hive")
		var bed := 0.
		var bank := 0.
		var beds := 0
		var banks := 0
		# Compare the actual mesh across the whole interior, away from the
		# sunken hive entrances and the transition to submerged soil.
		var surface:PackedVector3Array = garden.terrain.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in surface:
			var point := Vector2(v.x,v.z)
			if v.x < 5. or v.x > 27. or v.z < 2. or v.z > 18. or game.water(point,1.):
				continue
			var wear:float = garden._trail(point)
			if wear > .96:
				bed += v.y
				beds += 1
			elif wear > .06 and wear < .25:
				bank += v.y
				banks += 1
		check(beds > 0 and banks > 0 and bank/banks - bed/beds > .22,"Shallow or missing banks on %d"%level)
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
			check(game.ponds.size()==(1 if level==12 else 3),"Distinct side ponds")
			for pond in game.ponds:
				var centre := Vector2(pond.x,pond.y)
				check(game.water(centre) and not game.water(centre+Vector2(pond.z+.6,0)) and not game.water(centre-Vector2(pond.z+.6,0)),"Dry land on both sides")
			var p := Vector2(17.5,3.0) if level == 12 else Vector2(12.,2.)
			check(game.water(p) and garden._height(p)<-.21,"Surface should cover submerged ground")
			var crossing := Vector2(16,8) if level == 12 else Vector2(12.,3.78)
			check(garden.landscape.channel(crossing) > .9,"Missing swim channel")
			check(game.blocked(crossing,false) and not game.blocked(crossing,true),"Exclusive crossing")
			check(garden.ground(garden.screen(crossing)).distance_to(crossing)<.02,"Water surface selection mismatch")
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
