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
	check(not rescue.medal_earned(),"guarded hive alone is insufficient")
	rescue.brought = 3
	check(profile.record(rescue) == 15,"essence includes route bonus")
	profile.write(config)
	var restored := Profile.new()
	restored.read(config)
	restored.setup(raid)
	check(raid.unlocked(3) and restored.essence == 15 and restored.medals == 2,"restore medal and rescue")
	var skirmish := Colony.new(0,true)
	skirmish.result = 1
	check(restored.record(skirmish) == 0 and restored.essence == 15,"skirmish doesn't change profile")
	var defense := Colony.new(3)
	defense.result = 1
	restored.record(defense)
	var trial := Colony.new(5)
	restored.setup(trial)
	check(trial.hero and trial.trial,"trial after defense")
	trial.hatch(2)
	trial.result = -1
	restored.record(trial)
	check(restored.trial_ready(),"loss preserves trial")
	trial.result = 1
	restored.record(trial)
	restored.write(config)
	restored.read(config)
	check(not restored.trial_ready() and restored.trial_used,"trial consumed once")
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
	var old := ConfigFile.new()
	old.set_value("profile","missions",4095)
	old.set_value("profile","flawless",175)
	old.set_value("profile","essence",964)
	restored.read(old)
	var finale := Colony.new(12)
	restored.setup(finale)
	check(restored.medals == 175 and restored.essence == 964,"preserve existing 0.3 badges and progress")
	check(restored.open(12) and finale.unlocked(7),"existing late save reaches the stream")
	var legacy := ConfigFile.new()
	legacy.set_value("profile","cleared",12)
	restored.read(legacy)
	check(restored.done(12) and not restored.done(11),"old final victory retained")
	print("Progress checks finished with %s failures"%failures)
	quit(failures)
