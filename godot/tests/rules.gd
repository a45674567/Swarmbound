extends SceneTree

var failures := 0

func check(ok:bool, description:String):
	if not ok:
		printerr("Failed ",description)
		failures += 1

func _initialize():
	var game := Colony.new(0)
	check(game.hatch(2) != "" and game.population() == 1, "can't afford a beetle")
	check(game.hatch(0) == "" and game.hatch(0) != "", "free worker has cooldown")
	check(game.hatch(3) != "", "locked soldier")
	for frame in 30*20:
		game.tick(1.0/30)
		if game.nectar > 0:
			break
	check(game.nectar == 3 and game.brought == 3,"delivery worth three")
	check(game.hatch(1) == "" and game.nectar == 1 and game.brought == 3,"spending nectar")
	check(not game.pulse(),"no heal without dew")
	var rescue := Colony.new(1)
	check(rescue.hatch(1) != "" and rescue.nectar == 12, "no bees without flowers")
	for frame in 10*60*30+2:
		rescue.tick(1.0/30)
	check(rescue.hp == 100 and rescue.result == -1,"guards stay home and rescue expires")
	for index in [2,3,8,12]:
		var s := Colony.new(index)
		for frame in 30*200:
			s.tick(1.0/30)
			if s.result != 0:
				break
		check(s.result == -1 and s.hp == 0,"unattended loss on "+s.info[0])
		var when := s.elapsed
		s.tick(1)
		check(s.elapsed == when and s.hatch(0) != "","final state frozen")
	print("Rules checks finished with %s failures"%failures)
	quit(failures)
