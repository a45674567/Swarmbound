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
	for tick in 180:
		s.tick(1./30)
	check(s.units[0].hp == s.units[0].max_hp,"scout is safe while choosing a route")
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
	var raid := Colony.new(5)
	raid.units.clear()
	raid.countdown = 60
	for lane in [0,0,1,0]:
		var bug := raid._spawn(2,1,Colony.FOES[lane])
		bug.raid = lane
		raid.tick(1./30)
		check(raid.medal_earned() == (raid.enemy_hp == 60),"three breaches through one entrance")
	for i in 245:
		raid.tick(1./30)
	check(raid.breach_times[0].is_empty() and raid.medal_earned(),"breach timer expires but earned medal stays")
	var garden := Colony.new(1)
	garden.units.clear()
	var guard := garden._spawn(6,1,Vector2(11,10))
	var foe := garden._spawn(2,-1,Vector2(11.55,10))
	garden.created = 1
	for i in 15:
		garden.tick(1./30)
	check(guard.braced and guard.hp == guard.max_hp-5,"defender absorbs two points on a single hit")
	check(foe.hp == foe.max_hp-8,"wind-up deals damage only once")
	var swarm := Colony.new(11)
	swarm.units.clear()
	swarm.created = 1
	var wild := swarm._spawn(4,1,Vector2(5,10))
	var enemy := swarm._spawn(0,-1,Vector2(7,10))
	swarm.tick(1./30)
	check(wild.strike == enemy.id and enemy.hp == enemy.max_hp,"ranged hit has travel time")
	enemy.hp = 0
	var replacement := swarm._spawn(0,-1,Vector2(7,10))
	for i in 15:
		swarm.tick(1./30)
	check(replacement.hp == replacement.max_hp,"lost target cannot transfer a hit")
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
