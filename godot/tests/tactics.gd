extends SceneTree

var failures := 0

func check(ok:bool, message:String):
	if not ok:
		failures += 1
		push_error(message)

func rescue(level:int,detour:bool):
	var s := Colony.new(level)
	for tick in 180:
		s.tick(1./30)
	check(s.units[0].hp == s.units[0].max_hp,"scout is safe while choosing a route")
	s.select_exit(3 if detour else 2)
	s.hatch(0)
	check(s.drops.any(func(d): return d.owner == s.units[-1].id) == detour,"outer exit reservation")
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
	# Private combat fixtures live with the Rust behavior and movement code.
	# Verify snapshots, HUD data, previews and effects across the engine boundary.
	var s := Colony.new(1)
	var data:Dictionary = JSON.parse_string(s._send(Colony.Command.CATALOG))
	for i in Colony.LEVELS.size():
		for j in 6:
			check(is_equal_approx(Colony.LEVELS[i][j+1],data.levels[i][j]) if j == 5 else Colony.LEVELS[i][j+1] == data.levels[i][j],"level %d value %d"%[i,j])
		check(preload("res://profile.gd").PREVIOUS[i] == data.previous[i],"story branch")
	for k in Colony.BUGS.size():
		for j in 6:
			var key:String = ["cost","hatch","health","speed","damage","hive"][j]
			check(is_equal_approx(Colony.BUGS[k][j+1],data[key][k]),"bug %d %s"%[k,key])
		check(is_equal_approx(Colony.WINDUP[k],data.windup[k]),"animation timing")
	check(Colony.LIMIT == data.limit,"population limit")
	for i in 4:
		check(Colony.HOMES[i] == Colony._point(data.homes[i]),"home position")
		check(Colony.FOES[i] == Colony._point(data.foes[i]),"enemy position")
		var path := s.worker_route(i)
		check(not path.is_empty() and path[0].distance_to(Colony.HOMES[i]) < .5,"preview begins at selected exit")
		if i in [1,2]:
			check(path[-1].distance_to(s.captive) < .5,"direct rescue preview")
	var events := []
	s.effect.connect(func(at,kind,words): events.append([at,kind,words]))
	s.select_exit(3)
	check(s.hatch(0) == "" and s.units[-1].lane == 3,"selected exit")
	check(events == [[Colony.HOMES[3],"born",""]],"hatch effect")
	s.direct(Vector2(8,10))
	s.tick(1./30)
	check(s.order_time > 5.9 and events.size() == 2 and events[1][2] == "Rally!","effects consumed once")
	var home := Colony.new(0)
	home.celebrate(7)
	check(home.units.size() == 3 and home.units[0].cargo and s.created == 1,"independent ending tableau")
	for i in [1,11]:
		rescue(i,false)
		rescue(i,true)
	print("Tactical checks finished with ",failures," failures")
	quit(failures)
