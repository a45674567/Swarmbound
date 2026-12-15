extends SceneTree
const Game = preload("res://colony.gd")
func _initialize():
	var failures := 0
	var profile := preload("res://profile.gd").new()
	for level in Game.LEVELS.size():
		var s := Game.new(level)
		if not profile.open(level):
			failures += 1
		profile.setup(s)
		for frame in 30*540:
			if frame%30 == 0:
				s.pulse()
				if s.population() < 6 or s.mode == "rescue" or (s.mode == "gather" and s.population() < 13):
					s.hatch(0)
				if s.mode == "gather":
					if s.elapsed < (43 if level == 0 else 100):
						s.hatch(1)
					if level > 0 and s.population(-1) >= 2:
						s.hatch(5)
					if s.population(-1) >= 1:
						s.hatch(2)
				else:
					if s.elapsed < 100 or s.elapsed > 125 and s.population() < 13:
						s.hatch(1)
					for k in [5,2,4,3]:
						s.hatch(k)
			s.tick(1.0/30)
			if s.result:
				break
		print(s.info[0]," => ",s.result," at ",int(s.elapsed),"s  hp ",s.hp," foe ",s.enemy_hp," food ",s.nectar," population ",s.population()," kills ",s.defeated)
		profile.record(s)
		if s.result != 1:
			failures += 1
	quit(failures)
