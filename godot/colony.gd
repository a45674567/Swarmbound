class_name Colony
extends RefCounted

# One unit equals the diameter of a hive opening. The field spans 32 by 20.
const BUGS = [
	# name, cost, hatch time, health, speed, damage, hive damage, behaviour
	["Ant", 0, 7, 12, 2.02, 3, 0, "Returns loose nectar to the nearest entrance."],
	["Bee", 3, 11, 15, 2.44, 3, 0, "Flies straight to a flower for nectar."],
	["Little Beetle", 3, 10, 32, 1.75, 7, 10, "Fights through ants and enters the enemy hive."],
	["Militant", 2, 5, 26, 2.18, 6, 5, "A fast soldier that chases nearby raiders."],
	["Wild Bee", 4, 9, 25, 2.54, 6, 10, "Flies over rocks and attacks from a distance."],
	["Rhino", 5, 12, 68, 1.35, 11, 20, "Heavy armour and a devastating hive charge."],
	["Ladybird", 3, 7, 45, 1.95, 8, 0, "Stays near the entrances to defend the hive."],
]
const LEVELS = [
	# name, objective, region, goal, unlock count, initial nectar, enemy interval
	["Hard Working","gather","dell",60,3,0,12.0],
	["A Friend in Need","rescue","dell",3,3,12,0.0],
	["New Paths","attack","meadow",30,4,6,9.0],
	["Dune Patrol","survive","sand",300,4,9,6.5],
	["Wild at Heart","rescue","sand",4,4,15,0.0],
	["Toadstool Trail","attack","grove",55,5,9,6.8],
	["The Sleeping Giant","rescue","grove",5,5,18,0.0],
	["Full to Bursting","gather","meadow",100,6,0,8.4],
	["Across the Water","survive","pond",360,6,12,6.4],
	["Spotted Wings","rescue","pond",6,6,18,0.0],
	["Last Light","attack","dusk",80,7,12,6.0],
	["Queen of Thorns","boss","sand",100,7,15,6.0]
]
const HOMES = [Vector2(2.4,4.6),Vector2(2.4,7.2),Vector2(2.4,13.1),Vector2(2.4,16.5)]
const FOES = [Vector2(30,5.0),Vector2(30,8.1),Vector2(30,12.5),Vector2(30,15.5)]
const LIMIT = 20
const RESCUE_LIMIT = 600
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
var cooldown := [0.0,0.0,0.0,0.0,0.0,0.0,0.0]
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
var paths := AStarGrid2D.new()
var difficulty:float
var queen_alive := false
var defeated := 0
var brought := 0
var skirmish:bool

func _init(index:int, free_play := false, strength := 1.0):
	level = index
	info = LEVELS[index]
	mode = "attack" if free_play else info[1]
	skirmish = free_play
	difficulty = strength if free_play else (1.0 + .012*index if mode != "rescue" else 1.0)
	region = info[2]
	available = 7 if free_play else info[4]
	nectar = 12 if free_play else info[5]
	enemy_hp = info[3] if not free_play and mode == "attack" else 100
	countdown = 24.0 if level == 0 and not free_play else 8.0
	rng.seed = 7300 + index
	_layout()
	_spawn(0,1, Vector2(10.5,10.0))
	if mode == "rescue":
		captive = {1:Vector2(24,10),4:Vector2(25,5.3),6:Vector2(26,14.2),9:Vector2(25,9.0)}[index]
		for i in range(9 + index):
			var a := float(i)*2.39
			var p := captive + Vector2.from_angle(a)*(1.4 + i%4*1.4)
			if i >= 6:
				p = Vector2(rng.randf_range(10,27),rng.randf_range(3,17))
			_spawn(2 if i%4 == 0 else 0,-1,walkable(p))
	if mode in ["attack","boss","survive"]:
		var defenders := 4 if free_play else (2+index/3)
		for i in defenders:
			var sentinel := _spawn(2 if i%3 == 0 else 3,-1,Vector2(27.5,4.2+i*2.5))
			sentinel.sentry = true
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
	if region in ["meadow","grove","dusk"]:
		plants.assign([Vector2(8.2,14),Vector2(11,18),Vector2(15.7,7.4),Vector2(19.3,13),Vector2(23,4)])
		stones.assign([Vector3(6,9,.7),Vector3(9,9.4,.94),Vector3(12,6,.83),Vector3(14,5,.65),Vector3(17,11.9,1.0),Vector3(14.3,15.7,.93),Vector3(21.4,9.2,.88),Vector3(23,7.7,.68),Vector3(25,15.9,1.0),Vector3(25,11.2,.9)])
	elif region == "sand":
		plants.assign([Vector2(8,5.3),Vector2(16,9.7),Vector2(10,16.8),Vector2(21.4,15.8),Vector2(22,4.6)])
		stones.assign([Vector3(7.7,10,1.1),Vector3(11.7,6.5,1.2),Vector3(15,4.6,.68),Vector3(12,13,1.26),Vector3(14.9,14.2,1.1),Vector3(22,9.6,1.25),Vector3(24,8.2,.75),Vector3(25.3,13.4,1.17)])
	elif region == "pond":
		plants.assign([Vector2(7,8),Vector2(13,11.5),Vector2(20,8),Vector2(24,14)])
		stones.assign([Vector3(9,12.5,.78),Vector3(15.9,8.4,.84),Vector3(20,12.7,.85),Vector3(26,6.8,.84)])
	if mode == "rescue":
		plants.clear()
	paths.region = Rect2i(4,4,58,33)
	paths.cell_size = Vector2(.5,.5)
	paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	paths.update()
	for x in range(4,62):
		for y in range(4,37):
			var p := Vector2(x,y)*.5
			var blocked := water(p,.45)
			for stone in stones:
				if p.distance_to(Vector2(stone.x,stone.y)) < stone.z+.22:
					blocked = true
			paths.set_point_solid(Vector2i(x,y),blocked)
	for p in plants:
		_drop(p)

func water(p:Vector2, margin := 0.0) -> bool:
	return region == "pond" and (p.y < 4.0+sin(p.x*.55)*1.5+margin or p.y > 16.0+cos(p.x*.52)*1.6-margin) and p.x > 4.0-margin and p.x < 28+margin

func walkable(p:Vector2) -> Vector2:
	return Vector2(_cell(p))*.5

func _drop(p:Vector2):
	var spot := walkable(p+Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(1.25,2.8))
	drops.append({"p":spot,"owner":-1})

func _spawn(k:int, side:int, spot:Vector2) -> Dictionary:
	spawn_id += 1
	var health:float = BUGS[k][3] * (1.0 if side == 1 else difficulty)
	var u := {"id":spawn_id,"k":k,"team":side,"p":spot,"anchor":spot,"hp":health,"max_hp":health,"queen":false,"sentry":false,
		"angle":0.0 if side == 1 else PI,"wait":0.0,"cargo":false,"claim":{},"dest":spot,"path":PackedVector2Array(),
		"route_end":Vector2.ZERO,"think":0.0,"flash":0.0,"step":0.0,"moving":false}
	units.append(u)
	return u

func population(side := 1) -> int:
	var total := 0
	for u in units:
		if u.team == side and u.hp > 0:
			total += 1
	return total

func hatch(k:int) -> String:
	if result != 0 or k < 0 or k >= available:
		return "Rescue this bug first"
	if cooldown[k] > 0:
		return "Hatching in %ds" % ceili(cooldown[k])
	if population() >= LIMIT:
		return "Hive full"
	if nectar < BUGS[k][1]:
		return "Need %d more nectar" % (BUGS[k][1]-nectar)
	if k == 1 and plants.is_empty():
		return "No flowers here"
	nectar -= BUGS[k][1]
	cooldown[k] = BUGS[k][2]
	var h:Vector2 = HOMES[spawn_id%4]
	_spawn(k,1,h)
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
	elif u.claim.is_empty():
		var dist := INF
		for d in drops:
			if d.owner < 0 and d.p.distance_to(u.p) < dist:
				u.claim = d
				dist = d.p.distance_to(u.p)
		if not u.claim.is_empty():
			u.claim.owner = u.id
			u.dest = u.claim.p
		else:
			if u.dest == u.p or u.dest.x < 4 or u.p.distance_to(u.dest) < .6:
				u.dest = plants[rng.randi_range(0,plants.size()-1)]
			return
	if u.p.distance_to(u.dest) < .46:
		if u.k == 0:
			drops.erase(u.claim)
			_release(u)
		u.cargo = true
		u.dest = _nearest(u.p,HOMES)
		effect.emit(u.p,"pickup","")

func _walk(u:Dictionary,dt:float):
	var p:Vector2 = u.p
	var aim:Vector2 = u.dest
	var flying:bool = u.k in [1,4]
	if not flying:
		if u.route_end.distance_to(aim) > .56 or (u.path.is_empty() and p.distance_to(aim) > 1.0):
			u.route_end = aim
			var a := _cell(p)
			var b := _cell(aim)
			u.path = paths.get_point_path(a,b)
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
		if dist > .00001 and dist < .45 and other.team == u.team:
			steer += (p-other.p).normalized()*(.67-sqrt(dist))
	delta = (delta+steer.limit_length(.8)).normalized()
	u.angle = lerp_angle(u.angle,delta.angle(),minf(1.0,dt*14))
	var speed:float = BUGS[u.k][4]
	u.p += delta*minf(p.distance_to(aim),speed*dt)
	u.step += speed*dt*11
	u.moving = true

func _brain(u:Dictionary,dt:float):
	u.moving = false
	u.flash = maxf(0,u.flash-dt)
	u.wait -= dt
	var ally:bool = u.team == 1
	var gatherer:bool = ally and u.k < 2 and not plants.is_empty()
	var guard:bool = not ally and (mode == "rescue" or u.queen or u.sentry)
	var reach := 3.0 if u.k == 4 else (.98 if u.queen else .72)
	var radius := .83 if gatherer else (3.65 if guard else (7.2 if u.k == 6 else 4.6))
	var rival:Dictionary = {}
	if u.k != 1 and not u.cargo:
		for b in units:
			if b.team != u.team and b.hp > 0 and not (b.k == 1 and u.k != 4):
				var d:float = u.p.distance_to(b.p)
				if d < radius:
					radius = d
					rival = b
	if not rival.is_empty():
		u.dest = rival.p
		if radius <= reach:
			u.angle = u.p.angle_to_point(rival.p)
			if u.wait <= 0:
				u.wait = .62
				rival.hp -= BUGS[u.k][5]
				rival.flash = .14
				effect.emit(rival.p,"hit","")
				if rival.hp <= 0:
					_release(rival)
					if ally:
						dew += 1
						defeated += 1
						if rival.queen:
							queen_alive = false
					effect.emit(rival.p,"dew" if ally else "lost","+1" if ally else "")
			return
	elif gatherer:
		_forage(u)
	elif guard:
		u.dest = u.anchor
	elif ally and order_time > 0:
		u.dest = rally
	elif ally and mode == "rescue":
		u.dest = captive
	elif ally and (u.k == 6 or (mode == "survive" and u.k == 3)):
		u.dest = Vector2(7.0+(u.id%4)*1.4,4.0+(u.id*5%13))
	else:
		if (u.dest.x > 3.0 and not ally) or (u.dest.x < 29.0 and ally):
			u.dest = (FOES if ally else HOMES)[(u.id*3+wave)%4]
		if u.dest.distance_to(u.p) < .55:
			if ally:
				enemy_hp = maxi(0,enemy_hp-BUGS[u.k][6])
			else:
				hp = maxi(0,hp-maxi(8,BUGS[u.k][6]))
			effect.emit(u.p,"breach","")
			u.hp = 0
			return
	_walk(u,dt)

func tick(dt:float):
	if result != 0:
		return
	elapsed += dt
	order_time = maxf(0,order_time-dt)
	for i in available:
		cooldown[i] = maxf(0,cooldown[i]-dt)
	next_drop -= dt
	if next_drop <= 0 and not plants.is_empty():
		next_drop = 4.15
		if drops.size() < plants.size()*3:
			_drop(plants[rng.randi_range(0,plants.size()-1)])
	if mode != "rescue":
		countdown -= dt
		if countdown <= 0 and population(-1) < LIMIT:
			countdown = (6.8 if skirmish else float(info[6]))/(difficulty*minf(1.42,1.0+elapsed/250))
			wave += 1
			var k:int = [0,0,2,0,3,2,0,4,2,5][(wave-1)%10]
			if level < 3 and not skirmish:
				k = 2 if wave%5==0 else 0
			_spawn(k,-1,FOES[(wave*3)%4])
			if (mode in ["survive","boss"] or skirmish or level >= 5) and wave%3 == 0:
				_spawn(3,-1,FOES[wave%4])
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
		if elapsed >= RESCUE_LIMIT:
			result = -1
	elif (mode == "gather" and nectar >= info[3]) or (mode == "survive" and elapsed >= info[3]) or (enemy_hp <= 0 and not queen_alive and mode in ["attack","boss","survive"]):
		result = 1


func _cell(p:Vector2) -> Vector2i:
	var center := Vector2i((p*2).round()).clamp(Vector2i(4,4),Vector2i(61,36))
	if not paths.is_point_solid(center):
		return center
	for r in range(1,14):
		var best := INF
		var nearest := center
		for x in range(-r,r+1):
			for y in range(-r,r+1):
				var c := center+Vector2i(x,y)
				if paths.is_in_boundsv(c) and not paths.is_point_solid(c) and c.distance_squared_to(center) < best:
					best = c.distance_squared_to(center)
					nearest = c
		if nearest != center:
			return nearest
	return Vector2i(5,9)
