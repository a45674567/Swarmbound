extends SceneTree
func _initialize():
	var profile := preload("res://profile.gd").new()
	var failures := 0
	for i in [0,2,3,5,7,8,10,12]:
		var s := Colony.new(i)
		profile.setup(s)
		if not profile.open(i) or s.rescued != 7:
			failures += 1
		for frame in 30*540:
			if frame%30 == 0:
				s.pulse()
				if s.population() < (13 if s.mode == "gather" else 8):
					s.hatch(0)
				if s.units.filter(func(u):return u.k == 1).size() < 5:
					s.hatch(1)
				if s.mode != "gather" or (s.population(-1) > 0 and s.units.filter(func(u):return u.team==1 and u.k==2).size()<6):
					s.exit_index = -1 if s.mode in ["survive","gather"] else 3
					s.hatch(2)
			s.tick(1./30)
			if s.result:
				break
		print(s.info[0]," => ",s.result," time ",int(s.elapsed)," hp ",s.hp," foe ",s.enemy_hp," income ",s.brought," kills ",s.defeated)
		if s.result != 1:
			failures += 1
		profile.record(s)
	quit(failures)
