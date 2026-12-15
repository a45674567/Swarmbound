extends SceneTree

var failures := 0

func check(ok:bool, message:String):
	if not ok:
		failures += 1
		push_error(message)

func interrupted(speed:int):
	var s := Colony.new(0)
	var ant := s.units[0]
	s._forage(ant)
	var drop:Vector2 = ant.claim.p
	var rival := s._spawn(0,-1,ant.p+Vector2(.3,0))
	rival.hp = 1
	s.tick(1./30)
	check(rival.hp == 1 and ant.strike == rival.id,"melee telegraphs before damage")
	for frame in 30*11/speed:
		for step in speed:
			s.tick(1./30)
			if ant.cargo:
				check(ant.p.distance_to(drop)<.51 and s.brought == 0,"pickup at real drop only")
				for i in 30*19:
					s.tick(1./30)
					if s.brought:
						break
				check(s.brought == 3 and s.nectar == 3,"deposit once at hive")
				return
	check(false,"worker resumes task")

func rescue(level:int,detour:bool):
	var s := Colony.new(level)
	s.available = 3 if level == 1 else 7
	s.select_exit(3 if detour else 2)
	s.hatch(0)
	check(s.units[-1].claim.is_empty() != detour,"outer exit reservation")
	for frame in 30*240:
		if frame%30 == 0:
			s.exit_index = 2
			s.hatch(0)
			for k in [5,2,3,4]:
				s.hatch(k)
			s.pulse()
		s.tick(1./30)
		if s.result:
			break
	print(s.info[0]," detour=",detour," nectar=",s.brought," time=",int(s.elapsed)," losses=",s.lost," result=",s.result)
	check(s.result == 1 and s.brought == (3 if detour else 0),"viable rescue routes")

func _initialize():
	for speed in [1,2]:
		interrupted(speed)
	var s := Colony.new(1)
	s.select_exit(3)
	s.hatch(0)
	var worker := s.units[-1]
	var drop:Dictionary = worker.claim
	var other := s._spawn(0,1,worker.p)
	s._forage(other)
	check(drop.owner == worker.id and other.claim != drop,"exclusive drop claim")
	s._release(worker)
	check(drop.owner == -1,"worker releases unused claim")
	for i in [1,11]:
		rescue(i,false)
		rescue(i,true)
	var finale := Colony.new(12)
	var short := finale.swimmer_paths.get_point_path(Vector2i(5,9),Vector2i(60,10))
	var dry := finale.paths.get_point_path(Vector2i(5,9),Vector2i(60,10))
	check(short.size() > 0 and dry.size() > short.size(),"stream shortcut and dry path")
	for p in dry:
		check(not finale.water(p),"dry path stays on soil")
	var crowd := Colony.new(2,true)
	crowd.units.clear()
	for side in [-1,1]:
		for i in 20:
			crowd._spawn(2,side,Colony.HOMES[i%4] if side == 1 else Colony.FOES[i%4])
	for i in 30*40:
		crowd.tick(1./30)
	check(crowd.defeated+crowd.lost > 0,"full armies make contact")
	print("Tactical checks finished with ",failures," failures")
	quit(failures)
