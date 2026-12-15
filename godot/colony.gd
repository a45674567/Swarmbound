class_name Colony
extends RefCounted

# One unit equals the diameter of a hive opening. The field spans 32 by 20.
const BUGS = [
	# name, cost, hatch time, health, speed, damage, hive damage, behaviour
	["Ant", 0, 10, 12, 1.08, 3, 0, "Returns loose nectar to the nearest entrance."],
	["Bee", 2, 14, 15, 1.32, 3, 0, "Flies straight to a flower for nectar."],
	["Little Beetle", 3, 13, 32, .92, 7, 10, "Fights through ants and enters the enemy hive."],
	["Militant", 3, 9, 26, 1.21, 6, 5, "A fast soldier that chases nearby raiders."],
	["Wild Bee", 4, 12, 25, 1.44, 6, 10, "Flies over rocks and attacks from a distance."],
	["Rhino", 5, 16, 68, .78, 11, 20, "Heavy armour and a devastating hive charge."],
	["Ladybird", 3, 10, 45, 1.08, 8, 0, "Stays near the entrances to defend the hive."],
	["Water Beetle", 3, 11, 34, 1.28, 7, 10, "Swims through ponds and raids the red hive."],
]
const LEVELS = [
	# name, objective, region, goal, unlock count, initial nectar, enemy interval
	["Hard Working","gather","dell",60,3,0,18.0],
	["A Friend in Need","rescue","dell",3,3,12,0.0],
	["New Paths","attack","meadow",30,4,6,9.0],
	["Sunset Patrol","survive","dell",300,4,9,6.5],
	["Wild at Heart","rescue","sand",4,4,15,0.0],
	["Toadstool Trail","attack","grove",100,5,12,8.2],
	["The Sleeping Giant","rescue","grove",5,5,18,0.0],
	["Full to Bursting","gather","meadow",100,6,0,8.4],
	["Across the Water","survive","pond",360,6,12,6.4],
	["Spotted Wings","rescue","pond",6,6,18,0.0],
	["Last Light","attack","dusk",100,7,12,6.0],
	["Stranded","rescue","sand",7,7,20,0.0],
	["Queen of Thorns","boss","sand",100,8,18,7.3]
]
const HOMES = [Vector2(2.4,4.6),Vector2(2.4,7.2),Vector2(2.4,13.1),Vector2(2.4,16.5)]
const FOES = [Vector2(30,5.0),Vector2(30,8.1),Vector2(30,12.5),Vector2(30,15.5)]
const LIMIT = 20
var rescue_limit := 600
signal effect(at:Vector2, kind:String, words:String)
var level:int
var info:Array
var mode:String
var region:String
var available:int
var nectar:int
var dew := 0
var hp := 100
var enemy_hp:int
var elapsed := 0.0
var result := 0
var countdown := 0.0
var cooldown := [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0]
var plants:Array[Vector2] = []
var stones:Array[Vector3] = [] # x, z, radius
var drops:Array[Dictionary] = []
var units:Array[Dictionary] = []
var captive := Vector2(24,10)
var rng := RandomNumberGenerator.new()
var wave := 0
var spawn_id := 0
var rally := Vector2.ZERO
var order_time := 0.0
var next_drop := 3.0
var swimmer_paths := AStarGrid2D.new()
var paths := AStarGrid2D.new()
var difficulty:float
var queen_alive := false
var defeated := 0
var brought := 0
var skirmish:bool
var exit_index := -1
var spent := 0
var lost := 0
var created := 0
var pristine := true
var hero := false
var trial := false
var rescue_started := false
const MEDALS = {
	"rescue":["Provisioner","Bring nectar home before freeing your friend."],
	"attack":["Breakthrough","Send 3 bugs through one entrance in 8 seconds."],
	"boss":["Breakthrough","Send 3 bugs through one entrance in 8 seconds."],
	"gather":["Flawless","Keep your hive undamaged."],
	"survive":["Flawless","Keep your hive undamaged."]
}

func medal_earned() -> bool:
	if mode == "rescue":
		return brought > 0
	if mode in ["attack","boss"]:
		return pressure >= 3
	return pristine

var rescued := 255
var pressure := 0
var breach_times := [[],[],[],[]]
var chatter_at := 0.0

func unlocked(k:int) -> bool:
	return k >= 0 and k < available and (k < 3 or (rescued & (1 << k)) != 0)

func select_exit(index:int):
	exit_index = -1 if index == exit_index or index < 0 or index >= HOMES.size() else index

func _say(u:Dictionary, line:String):
	if elapsed >= chatter_at:
		chatter_at = elapsed + 6.5
		effect.emit(u.p,"speech",line)

func _init(index:int, free_play := false, strength := 1.0):
	level = index
	if level == 11:
		rescue_limit = 480
	info = LEVELS[index]
	mode = "attack" if free_play else info[1]
	skirmish = free_play
	difficulty = strength if free_play else (1.0 + .012*index if mode != "rescue" else 1.0)
	region = "sand" if free_play and index == 3 else info[2]
	available = BUGS.size() if free_play else info[4]
	nectar = 12 if free_play else info[5]
	enemy_hp = info[3] if not free_play and mode == "attack" else 100
	countdown = 32.0 if level == 0 and not free_play else 8.0
	rng.seed = 7300 + index
	_layout()
	_spawn(0,1,walkable(Vector2(10.5,10.0)))
	if mode == "rescue":
		# A finite supply. Only workers sent via an outer exit take the detour.
		for spot in [Vector2(7,17), Vector2(10,16), Vector2(11,3)]:
			drops.append({"p":walkable(spot),"owner":-1})
		captive = {1:Vector2(23.2,10.4),4:Vector2(25,5.3),6:Vector2(26,14.2),9:Vector2(25,9.0),11:Vector2(27.1,13.4)}[index]
		for i in range(12 + index):
			var a := float(i)*2.39
			var p := captive + Vector2.from_angle(a)*(1.4 + i%4*1.4)
			if i >= 6:
				p = Vector2(rng.randf_range(10,27),rng.randf_range(3,17))
			if i == 6:
				p = Vector2(13,3.5)
			elif p.x < 13 and p.y > 12:
				p.y = 10
			_spawn(2 if i%3 == 0 else 0,-1,walkable(p))
	if mode in ["attack","boss","survive"]:
		var defenders := 4 if free_play else (4+index/4)
		for i in defenders:
			var sentinel := _spawn(2 if i%3 == 0 else 3,-1,walkable(Vector2(27.5,3.6+i*2.2)))
			sentinel.sentry = true
			if not free_play:
				sentinel.hp *= 1.3
				sentinel.max_hp = sentinel.hp
	if mode == "boss":
		queen_alive = true
		var queen := _spawn(5,-1,Vector2(26,10))
		queen.queen = true
		queen.hp = 168
		queen.max_hp = 168
		queen.anchor = queen.p

func _layout():
	plants.assign([Vector2(9,12.8),Vector2(13,2.7),Vector2(22,8.4),Vector2(24,16.9)])
	stones.assign([Vector3(7.4,6.3,1.0),Vector3(10,6.9,.65),Vector3(14,12.7,.9),Vector3(16,11.9,.63),Vector3(19,3.0,1.1),Vector3(26.6,6.2,.84),Vector3(26.5,14,.86),Vector3(11.7,18.4,.83)])
	if region == "grove":
		plants.assign([Vector2(11.2,15.7),Vector2(25.8,5.3)])
		stones.assign([Vector3(5,6,.93),Vector3(11,5,1.15),Vector3(15.8,5.6,1.28),Vector3(19.6,6.1,1.64),Vector3(26.7,9,.96),Vector3(23.3,15.4,1.28),Vector3(15.7,16.4,1.8),Vector3(6.4,13.3,1.1),Vector3(20.3,11.6,.67)])
	elif region in ["meadow","dusk"]:
		plants.assign([Vector2(8.2,14),Vector2(11,18),Vector2(15.7,7.4),Vector2(19.3,13),Vector2(23,4)])
		stones.assign([Vector3(6,9,.7),Vector3(9,9.4,.94),Vector3(12,6,.83),Vector3(14,5,.65),Vector3(17,11.9,1.0),Vector3(14.3,15.7,.93),Vector3(21.4,9.2,.88),Vector3(23,7.7,.68),Vector3(25,15.9,1.0),Vector3(25,11.2,.9)])
	elif region == "sand":
		plants.assign([Vector2(8,5.3),Vector2(16,9.7),Vector2(10,16.8),Vector2(21.4,15.8),Vector2(22,4.6)])
		stones.assign([Vector3(7.7,10,1.1),Vector3(11.7,6.5,1.2),Vector3(15,4.6,.68),Vector3(12,13,1.26),Vector3(14.9,14.2,1.1),Vector3(22,9.6,1.25),Vector3(24,8.2,.75),Vector3(25.3,13.4,1.17)])
	elif region == "pond":
		plants.assign([Vector2(5.1,6.3),Vector2(5.2,11.4),Vector2(17.4,12.4),Vector2(21.8,11.5),Vector2(14.1,2.1),Vector2(22.8,18.9)])
		stones.assign([Vector3(7,10,1),Vector3(10,10,.9),Vector3(13,10.5,.85),Vector3(20,8.2,.86),Vector3(22,7,.77),Vector3(24,10,.7),Vector3(26,13.7,.86),Vector3(23,15.2,.72),Vector3(15,14.8,.9)])
	if level >= 11:
		plants.assign([Vector2(6,17.6),Vector2(26.8,7.1)])
		stones.assign([Vector3(6,4,1.1),Vector3(8,8,.77),Vector3(21,3,.85),Vector3(25,14,1.18),Vector3(13,13,1.3),Vector3(15,12,1.3),Vector3(17,11,1.4),Vector3(17.2,9,.77),Vector3(17.6,7,.77),Vector3(18,5,.77),Vector3(18.2,3,.92)])
	if mode == "boss":
		# The flooded northern channel replaces the upper end of the old bone.
		stones.resize(7)
		plants.append(Vector2(8.5,11.5))
	if mode == "rescue":
		plants.clear()
	paths.region = Rect2i(4,4,58,33)
	paths.cell_size = Vector2(.5,.5)
	paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	paths.update()
	swimmer_paths.region = paths.region
	swimmer_paths.cell_size = paths.cell_size
	swimmer_paths.diagonal_mode = paths.diagonal_mode
	swimmer_paths.update()
	for x in range(4,62):
		for y in range(4,37):
			var p := Vector2(x,y)*.5
			var blocked := false
			for stone in stones:
				if p.distance_to(Vector2(stone.x,stone.y)) < stone.z+.22:
					blocked = true
			swimmer_paths.set_point_solid(Vector2i(x,y),blocked)
			paths.set_point_solid(Vector2i(x,y),blocked or water(p,.45))
	for p in plants:
		_drop(p)

# Signed distance to shore shared by navigation and the rendered terrain.
func shore(p:Vector2) -> float:
	if mode == "boss":
		return maxf(absf(p.x-17.4-sin(p.y*.73)*.83)-2.2,p.y-10.45)
	if region == "pond":
		var edge := minf(p.y-4.0-sin(p.x*.55)*1.5,16+cos(p.x*.52)*1.6-p.y)
		return maxf(edge,maxf(4-p.x,p.x-28))
	return 100.0

func water(p:Vector2, margin := 0.0) -> bool:
	return shore(p) < margin

func walkable(p:Vector2) -> Vector2:
	return Vector2(_cell(p))*.5

func _drop(p:Vector2):
	if water(p):
		return
	var spot := walkable(p+Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(1.25,2.8))
	drops.append({"p":spot,"owner":-1})

func _spawn(k:int, side:int, spot:Vector2) -> Dictionary:
	spawn_id += 1
	var health:float = BUGS[k][3] * (1.0 if side == 1 else difficulty)
	var u := {"id":spawn_id,"k":k,"team":side,"p":spot,"anchor":spot,"hp":health,"max_hp":health,"queen":false,"sentry":false,
		"angle":0.0 if side == 1 else PI,"wait":0.0,"cargo":false,"claim":{},"dest":spot,"path":PackedVector2Array(),
		"velocity":0.0,"bank":0.0,"wind":0.0,"strike":0,"aim":spot,"recoil":0.0,
		"charge":0.0,"braced":false,"lane":-1,"raid":-1,"swimming":false,
		"route_end":Vector2.ZERO,"think":0.0,"flash":0.0,"step":0.0,"moving":false}
	units.append(u)
	return u

func population(side := 1) -> int:
	var total := 0
	for u in units:
		if u.team == side and u.hp > 0:
			total += 1
	return total

func hatch_error(k:int) -> String:
	if result != 0 or not unlocked(k):
		return "Rescue this bug first"
	if cooldown[k] > 0:
		return "Hatching in %ds" % ceili(cooldown[k])
	if population() >= LIMIT:
		return "Hive full"
	if nectar < BUGS[k][1]:
		return "Need %d more nectar" % (BUGS[k][1]-nectar)
	if k == 1 and plants.is_empty():
		return "No flowers here"
	return ""

func hatch(k:int) -> String:
	var error := hatch_error(k)
	if error:
		return error
	nectar -= BUGS[k][1]
	spent += BUGS[k][1]
	created += 1
	cooldown[k] = BUGS[k][2]
	# A stocked nursery lets even a small colony deploy a second beetle sooner.
	if not skirmish and level >= 5 and mode != "rescue" and k == 2 and nectar >= 6:
		cooldown[k] = 4.0
	var lane := exit_index if exit_index >= 0 else spawn_id%4
	var h:Vector2 = HOMES[lane]
	var new_bug := _spawn(k,1,h)
	new_bug.lane = lane
	if mode == "rescue" and k == 0 and lane in [0,3]:
		var cache := _nearest_drop(h)
		if not cache.is_empty():
			new_bug.claim = cache
			cache.owner = new_bug.id
	if hero and created == 1:
		new_bug.hero = true
		new_bug.max_hp *= 2
		new_bug.hp = new_bug.max_hp
	if k >= 2:
		_say(new_bug,["Forward!","For the hive!","Charge!"][created%3])
	effect.emit(h,"born","")
	return ""

func pulse() -> bool:
	if dew < 5 or result != 0:
		return false
	dew -= 5
	hp = mini(100,hp+8)
	for u in units:
		if u.team == 1:
			u.hp = minf(u.hp+20,u.max_hp)
			effect.emit(u.p,"dew","")
	return true

func direct(p:Vector2):
	rally = walkable(p)
	order_time = 6.0
	effect.emit(rally,"born","Rally!")

func _nearest(p:Vector2, points:Array) -> Vector2:
	var best:Vector2 = points[0]
	for spot in points:
		if p.distance_squared_to(spot) < p.distance_squared_to(best):
			best = spot
	return best

func _release(u:Dictionary):
	if not u.claim.is_empty():
		u.claim.owner = -1
		u.claim = {}

func _nearest_drop(p:Vector2) -> Dictionary:
	var nearest := {}
	var distance := INF
	for d in drops:
		if d.owner < 0 and d.p.distance_squared_to(p) < distance:
			nearest = d
			distance = d.p.distance_squared_to(p)
	return nearest

func worker_route(lane:int) -> PackedVector2Array:
	var start:Vector2 = HOMES[lane]
	var cache := _nearest_drop(start) if lane in [0,3] else {}
	return paths.get_point_path(_cell(start),_cell(cache.get("p",captive)))

func _forage(u:Dictionary):
	if u.cargo:
		u.dest = _nearest(u.p,HOMES)
		if u.p.distance_to(u.dest) < .48:
			u.cargo = false
			nectar += 3
			brought += 3
			effect.emit(u.p,"food","+3")
		return
	if u.k == 1:
		if u.dest not in plants:
			u.dest = plants[rng.randi_range(0,plants.size()-1)]
	else:
		if u.claim.is_empty():
			u.claim = _nearest_drop(u.p)
			if u.claim.is_empty():
				if not plants.is_empty() and (u.dest == u.p or u.dest.x < 4 or u.p.distance_to(u.dest) < .6):
					u.dest = walkable(plants[rng.randi_range(0,plants.size()-1)])
				return
			u.claim.owner = u.id
		# Combat may have overwritten dest. Only collect the reserved drop.
		u.dest = u.claim.p
	if u.p.distance_to(u.dest) < .46:
		if u.k == 0:
			drops.erase(u.claim)
			_release(u)
		u.cargo = true
		u.dest = _nearest(u.p,HOMES)
		effect.emit(u.p,"pickup","")
		_say(u,"Smells good!" if u.k == 1 else "Yummy!")

const RADII = [.27,.32,.39,.32,.35,.49,.39,.37]
const TURN = [13.,6.,7.,11.,7.,4.,7.,9.]
const WINDUP = [.10,.12,.22,.12,.32,.29,.20,.14]

func _blocked(grid:AStarGrid2D,p:Vector2) -> bool:
	var cell := Vector2i((p*2).round())
	return not grid.is_in_boundsv(cell) or grid.is_point_solid(cell)

func _walk(u:Dictionary,dt:float):
	var p:Vector2 = u.p
	var aim:Vector2 = u.dest
	var flying:bool = u.k in [1,4]
	if not flying:
		if u.route_end.distance_to(aim) > .56 or (u.path.is_empty() and p.distance_to(aim) > 1.0):
			u.route_end = aim
			var grid := swimmer_paths if u.k == 7 else paths
			var a := _cell(p,grid)
			var b := _cell(aim,grid)
			u.path = grid.get_point_path(a,b)
			if u.path.size() > 1:
				u.path.remove_at(0)
		while not u.path.is_empty() and p.distance_to(u.path[0]) < .34:
			u.path.remove_at(0)
		if not u.path.is_empty() and p.distance_to(aim) > .78:
			aim = u.path[0]
	if p.distance_to(aim) < .08:
		return
	var delta := p.direction_to(aim)
	var steer := Vector2.ZERO
	for other in units:
		var dist := p.distance_squared_to(other.p)
		if dist > 1.1 or other.team != u.team or flying != (other.k in [1,4]) or u.id == other.id:
			continue
		var gap:float = RADII[u.k]+RADII[other.k]
		if dist < gap*gap:
			if dist < .00001:
				steer.y += .55 if u.id > other.id else -.55
			else:
				steer += (p-other.p).normalized()*(gap-sqrt(dist))
	delta = (delta+steer.limit_length(.74)).normalized()
	var turn := angle_difference(u.angle,delta.angle())
	u.angle = rotate_toward(u.angle,delta.angle(),dt*TURN[u.k])
	u.bank = lerpf(u.bank,clampf(turn,-.7,.7),dt*8)
	var speed:float = BUGS[u.k][4] * (0.84 if mode == "gather" else 1.0)
	if u.k == 5 and u.charge > 0:
		speed *= 2.8
	# Brake before tight bends. Distance, rather than elapsed time, drives the feet.
	u.velocity = move_toward(u.velocity,speed*maxf(.0,cos(turn)),dt*(3 if u.k == 5 else 8))
	var step:Vector2 = Vector2.from_angle(u.angle)*minf(p.distance_to(aim),u.velocity*dt)
	if not flying:
		var grid := swimmer_paths if u.k == 7 else paths
		if _blocked(grid,p+step):
			step = p.direction_to(aim)*step.length()
			if _blocked(grid,p+step):
				u.path = PackedVector2Array()
				u.route_end = Vector2.ZERO
				return
	u.p += step
	u.step += step.length()*11
	u.moving = step.length_squared() > .000001
	if u.k == 7 and water(u.p) != u.swimming:
		u.swimming = not u.swimming
		effect.emit(u.p,"ripple","")

func _impact(u:Dictionary,reach:float):
	var target:int = u.strike
	u.strike = 0
	u.recoil = .17
	for rival in units:
		if rival.id != target or rival.hp <= 0 or u.p.distance_to(rival.p) > reach+.42:
			continue
		var hit:int = BUGS[u.k][5] * (2 if u.get("hero",false) else 1)
		rival.hp -= maxi(1,hit-2) if rival.braced else hit
		rival.flash = .14
		if u.k == 5 and u.charge > 0 and not rival.queen and not rival.braced and rival.k not in [1,4]:
			var pushed:Vector2 = rival.p+u.p.direction_to(rival.p)*.45
			if not _blocked(paths,pushed):
				rival.p = pushed
		u.charge = 0
		effect.emit(rival.p,"hit","")
		if rival.hp <= 0:
			_release(rival)
			if u.team == 1:
				dew += 1
				defeated += 1
				_say(u,"One down!")
				if rival.queen:
					queen_alive = false
			else:
				lost += 1
			effect.emit(rival.p,"dew" if u.team == 1 else "lost","+1" if u.team == 1 else "")
		return

func _brain(u:Dictionary,dt:float):
	u.moving = false
	u.flash = maxf(0,u.flash-dt)
	u.wait -= dt
	var ally:bool = u.team == 1
	var gatherer:bool = ally and u.k < 2 and (not plants.is_empty() or u.cargo or not u.claim.is_empty())
	var guard:bool = not ally and (mode == "rescue" or u.queen or u.sentry)
	var reach := 3.0 if u.k == 4 else (.98 if u.queen else .72)
	u.recoil = maxf(0,u.recoil-dt)
	u.charge = maxf(0,u.charge-dt)
	if u.strike:
		u.wind -= dt
		if u.wind <= 0:
			_impact(u,reach)
		return
	if mode == "rescue" and not rescue_started:
		return
	u.braced = false
	var radius := .83 if gatherer else (4.15 if guard else (7.2 if u.k == 6 else 4.6))
	var rival:Dictionary = {}
	if u.k != 1 and not u.cargo:
		for b in units:
			if b.team != u.team and b.hp > 0 and not (b.k == 1 and u.k != 4):
				var d:float = u.p.distance_to(b.p)
				if d < radius and (u.k in [1,4,7] or not water(b.p)):
					radius = d
					rival = b
	if not rival.is_empty() and (u.k in [1,4,7] or not water(rival.p)):
		u.dest = rival.p
		if u.k == 5 and u.charge <= 0 and radius > 1.25 and radius < 2.55 and u.wait <= 0:
			u.charge = 1.25
		if radius <= reach:
			u.angle = u.p.angle_to_point(rival.p)
			u.velocity = 0
			u.braced = u.k == 6
			if u.wait <= 0:
				u.wait = .94
				u.wind = WINDUP[u.k]
				u.strike = rival.id
				u.aim = rival.p
			return
	elif gatherer:
		_forage(u)
	elif guard:
		u.dest = u.anchor
	elif ally and order_time > 0:
		u.dest = rally
	elif ally and mode == "rescue":
		u.dest = captive
	elif ally and (u.k == 6 or mode in ["survive","gather"]):
		u.dest = walkable(Vector2(7.0+(u.id%4)*1.4,4.0+(u.id*5%13)))
	else:
		if u.raid < 0:
			u.raid = u.lane if ally and u.lane >= 0 else (u.id*3+wave)%4
		u.dest = (FOES if ally else HOMES)[u.raid]
		if u.dest.distance_to(u.p) < .55:
			if ally:
				enemy_hp = maxi(0,enemy_hp-BUGS[u.k][6])
				var times:Array = breach_times[u.raid]
				times.append(elapsed)
				while elapsed-times.front() > 8:
					times.pop_front()
				pressure = maxi(pressure,times.size())
			else:
				pristine = false
				hp = maxi(0,hp-maxi(8,BUGS[u.k][6]))
			effect.emit(u.p,"breach","")
			u.hp = 0
			return
	_walk(u,dt)

func tick(dt:float):
	if result != 0:
		return
	elapsed += dt
	if mode == "rescue" and (created > 0 or order_time > 0):
		rescue_started = true
	order_time = maxf(0,order_time-dt)
	for i in available:
		cooldown[i] = maxf(0,cooldown[i]-dt)
	next_drop -= dt
	if next_drop <= 0 and not plants.is_empty():
		next_drop = 7.3 if level == 0 and not skirmish else 4.7
		if drops.size() < plants.size()*3:
			_drop(plants[rng.randi_range(0,plants.size()-1)])
	if mode != "rescue":
		countdown -= dt
		if countdown <= 0 and population(-1) < LIMIT:
			countdown = (6.8 if skirmish else float(info[6])*(1.34 if level >= 3 else 1.0))/(difficulty*minf(1.21,1.0+elapsed/680))
			wave += 1
			var k:int = [0,0,2,0,3,2,0,4,2,5][(wave-1)%10]
			if level < 4 and not skirmish:
				k = 2 if wave%5==0 else (3 if level == 3 and wave%2==0 else 0)
			var lane := (wave*3)%4
			if mode in ["survive","boss"] and wave%5 == 0:
				# Pair a diversion with a push towards the least defended exit.
				var coverage := [0,0,0,0]
				for defender in units:
					if defender.team == 1 and defender.k >= 2:
						coverage[HOMES.find(_nearest(defender.p,HOMES))] += 1
				lane = coverage.find(coverage.min())
			var raider := _spawn(k,-1,FOES[lane])
			raider.raid = lane
			if (mode in ["survive","boss"] or skirmish or level >= 5) and wave%5 == 0 and population(-1) < LIMIT:
				_spawn(3,-1,FOES[wave%4])
	for times in breach_times:
		while times.size() and elapsed-times.front() > 8:
			times.pop_front()
	for u in units:
		if u.hp > 0:
			_brain(u,dt)
	units = units.filter(func(u): return u.hp > 0)
	if hp <= 0:
		result = -1
	elif mode == "rescue":
		for u in units:
			if u.team == 1 and u.p.distance_to(captive) < .96:
				result = 1
		if elapsed >= rescue_limit:
			result = -1
	elif (mode == "gather" and nectar >= info[3]) or (mode == "survive" and elapsed >= info[3]) or (enemy_hp <= 0 and not queen_alive and mode in ["attack","boss"]):
		result = 1


func _cell(p:Vector2,grid := paths) -> Vector2i:
	var center := Vector2i((p*2).round()).clamp(Vector2i(4,4),Vector2i(61,36))
	if not grid.is_point_solid(center):
		return center
	for r in range(1,14):
		var best := INF
		var nearest := center
		for x in range(-r,r+1):
			for y in range(-r,r+1):
				var c := center+Vector2i(x,y)
				if grid.is_in_boundsv(c) and not grid.is_point_solid(c) and c.distance_squared_to(center) < best:
					best = c.distance_squared_to(center)
					nearest = c
		if nearest != center:
			return nearest
	return Vector2i(5,9)
