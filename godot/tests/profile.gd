extends SceneTree
const Profile = preload("res://profile.gd")
var failures := 0

func check(ok:bool, description:String):
	if not ok:
		printerr("Failed ",description)
		failures += 1

func _initialize():
	var config := ConfigFile.new()
	var profile := Profile.new()
	config.set_value("profile","cleared",1)
	profile.read(config)
	check(profile.done(0) and profile.open(1) and profile.open(2) and not profile.open(3),"branch from a legacy save")
	var raid := Colony.new(2)
	profile.setup(raid)
	check(not raid.unlocked(3),"skipping a rescue doesn't grant its unit")
	var rescue := Colony.new(1)
	rescue.result = 1
	rescue.defeated = 5
	check(profile.record(rescue) == 15,"essence includes flawless bonus")
	profile.write(config)
	var restored := Profile.new()
	restored.read(config)
	restored.setup(raid)
	check(raid.unlocked(3) and restored.essence == 15 and restored.medals == 2,"restore medal and rescue")
	var skirmish := Colony.new(0,true)
	skirmish.result = 1
	check(restored.record(skirmish) == 0 and restored.essence == 15,"skirmish doesn't change profile")
	restored.essence = 1000
	var pond := Colony.new(8)
	restored.setup(pond)
	pond.hatch(2)
	check(pond.units[-1].hp == 2*Colony.BUGS[2][3],"first hero hatch")
	var rescue_swimmer := Colony.new(11)
	check(rescue_swimmer.rescue_limit == 480,"eight minute rescue")
	rescue_swimmer.result = 1
	restored.record(rescue_swimmer)
	restored.setup(pond)
	check(pond.unlocked(7) and pond.hatch(7) == "","rescue available on previous missions")
	check(pond.paths.is_point_solid(Vector2i(28,4)) and not pond.swimmer_paths.is_point_solid(Vector2i(28,4)),"water only passable by swimmers")
	for d in pond.drops:
		check(not pond.water(d.p),"loose nectar stays on shore")
	var legacy := ConfigFile.new()
	legacy.set_value("profile","cleared",12)
	restored.read(legacy)
	check(restored.done(12) and not restored.done(11),"old final victory retained")
	print("Progress checks finished with %s failures"%failures)
	quit(failures)
