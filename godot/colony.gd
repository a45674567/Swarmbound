class_name Colony
extends RefCounted

# One unit equals the diameter of a hive opening. The field spans 32 by 20.
const BUGS = [
	# name, cost, hatch time, health, speed, damage, hive damage, behaviour
	["Ant", 0, 10, 12, 1.08, 3, 0, "Returns loose nectar to the nearest entrance."],
	["Bee", 2, 14, 15, 1.32, 3, 0, "Follows a flight lane, then branches off to a flower."],
	["Little Beetle", 3, 13, 32, .92, 7, 10, "Fights through ants and enters the enemy hive."],
	["Militant", 3, 9, 26, 1.21, 6, 5, "A fast soldier that fights along its lane."],
	["Wild Bee", 4, 12, 25, 1.44, 6, 10, "Flies over rocks and attacks from a distance."],
	["Rhino", 5, 16, 68, .78, 11, 20, "Heavy armour and a devastating hive charge."],
	["Ladybird", 3, 10, 45, 1.08, 8, 0, "Stays near the entrances to defend the hive."],
	["Water Beetle", 3, 11, 34, 1.28, 7, 10, "Walks on land and swims across ponds to cut corners."],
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
	["Full to Bursting","gather","meadow",100,6,0,13.5],
	["Across the Water","survive","pond",360,6,12,8.0],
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
var cooldown := [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0]
var plants:Array[Vector2] = []
var ponds:Array[Vector4] = [] # centre and radii from the navigation map
var stones:Array[Vector3] = [] # x, z, radius
var drops:Array[Dictionary] = []
var units:Array[Dictionary] = []
var captive := Vector2(24,10)
var lanes:Array = []
var rally := Vector2.ZERO
var order_time := 0.0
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
func unlocked(k:int) -> bool:
	return k >= 0 and k < available and (k < 3 or (rescued & (1 << k)) != 0)

func select_exit(index:int):
	exit_index = -1 if index == exit_index or index < 0 or index >= HOMES.size() else index

const WINDUP = [.10,.12,.22,.12,.32,.29,.20,.14]

# Matches the protocol in rust/src/bridge.rs. The renderer sees snapshots,
# never mutable references into a live simulation.
enum Command { START, TICK, HATCH, DIRECT, PULSE, ROUTE, ERROR, CONFIGURE, CELEBRATE, BLOCKED, CATALOG }
var core
static var web_factory

static func _web_core():
	if web_factory == null:
		var wasm := Marshalls.raw_to_base64(FileAccess.get_file_as_bytes("res://native/swarm.bin"))
		JavaScriptBridge.eval("""
			globalThis.SwarmFactory = (() => {
				const bytes = Uint8Array.from(atob('%s'), ch => ch.charCodeAt(0));
				const module = new WebAssembly.Module(bytes);
				const decoder = new TextDecoder();
				return {create() {
					const api = new WebAssembly.Instance(module, {}).exports;
					return {dispatch(op, a, b, c) {
						const ptr = api.dispatch(op, a, b, c);
						return decoder.decode(new Uint8Array(api.memory.buffer, ptr, api.output_len()));
					}};
				}};
			})();
		""" % wasm, true)
		web_factory = JavaScriptBridge.get_interface("SwarmFactory")
	return web_factory.create()

func _send(cmd:Command,a:float=0,b:float=0,c:float=0) -> String:
	return core.dispatch(cmd,a,b,c)

func _init(index:int, free_play := false, strength := 1.0):
	core = _web_core() if OS.has_feature("web") else ClassDB.instantiate("SwarmCore")
	var initial:Dictionary = JSON.parse_string(_send(Command.START,index,int(free_play),strength))
	lanes = initial.get("lanes",[])
	info = LEVELS[index]
	level = index
	skirmish = free_play
	mode = initial.game.mode
	region = initial.game.region
	rescue_limit = int(initial.game.rescue_limit)
	captive = _point(initial.game.captive)
	for v in initial.plants:
		plants.append(_point(v))
	for v in initial.ponds:
		ponds.append(Vector4(v[0],v[1],v[2],v[3]))
	for v in initial.stones:
		stones.append(Vector3(v[0],v[1],v[2]))
	_apply(initial.game)

static func _point(v:Array) -> Vector2:
	return Vector2(v[0],v[1])

func _apply(state:Dictionary):
	available = int(state.available)
	rescued = int(state.rescued)
	hero = state.hero
	trial = state.trial
	nectar = int(state.nectar)
	dew = int(state.dew)
	hp = int(state.hp)
	enemy_hp = int(state.enemy_hp)
	elapsed = state.elapsed
	result = int(state.result)
	cooldown = state.cooldown
	rally = _point(state.rally)
	order_time = state.order_time
	queen_alive = state.queen_alive
	defeated = int(state.defeated)
	brought = int(state.brought)
	spent = int(state.spent)
	lost = int(state.lost)
	created = int(state.created)
	pristine = state.pristine
	pressure = int(state.pressure)
	breach_times = state.breach_times
	units.assign(state.units)
	for u in units:
		u.p = _point(u.p)
		u.dest = _point(u.dest)
		u.aim = _point(u.aim)
		u.k = int(u.k)
		u.id = int(u.id)
		u.team = int(u.team)
		u.lane = int(u.lane)
		u.strike = int(u.strike)
	drops.assign(state.drops)
	for d in drops:
		d.p = _point(d.p)
		d.owner = int(d.owner)
	for e in state.effects:
		effect.emit(_point(e[0]),e[1],e[2])

func configure(cleared:int,essence:int,trial_used:bool):
	_apply(JSON.parse_string(_send(Command.CONFIGURE,cleared,essence,int(trial_used))))

func celebrate(mask:int):
	_apply(JSON.parse_string(_send(Command.CELEBRATE,mask)))

func tick(dt:float):
	_apply(JSON.parse_string(_send(Command.TICK,dt)))

func hatch_error(k:int) -> String:
	return _send(Command.ERROR,k) if k >= 0 else "Rescue this bug first"

func hatch(k:int) -> String:
	if k < 0:
		return "Rescue this bug first"
	var response := _send(Command.HATCH,k,exit_index)
	if not response.begins_with("{"):
		return response
	_apply(JSON.parse_string(response))
	return ""

func direct(p:Vector2):
	_apply(JSON.parse_string(_send(Command.DIRECT,p.x,p.y)))

func pulse() -> bool:
	var response := _send(Command.PULSE)
	if response.is_empty():
		return false
	_apply(JSON.parse_string(response))
	return true

func worker_route(lane:int) -> PackedVector2Array:
	var route := PackedVector2Array()
	for v in JSON.parse_string(_send(Command.ROUTE,lane)):
		route.append(_point(v))
	return route

func blocked(p:Vector2,swimmer:bool) -> bool:
	return _send(Command.BLOCKED,p.x,p.y,int(swimmer)) == "true"

# Local presentation queries avoid round trips when tessellating the terrain.
func shore(p:Vector2) -> float:
	var distance := 100.
	for pond in ponds:
		var delta := p-Vector2(pond.x,pond.y)
		var d := (delta/Vector2(pond.z,pond.w)).length()-1.
		distance = minf(distance,d*minf(pond.z,pond.w)+.13*sin(delta.x*1.44+delta.y*.8))
	return distance

func water(p:Vector2, margin := 0.0) -> bool:
	return shore(p) < margin

func population(side := 1) -> int:
	var total := 0
	for u in units:
		if u.team == side and u.hp > 0:
			total += 1
	return total

func _nearest(p:Vector2, points:Array) -> Vector2:
	var best:Vector2 = points[0]
	for spot in points:
		if p.distance_squared_to(spot) < p.distance_squared_to(best):
			best = spot
	return best

func _nearest_drop(p:Vector2) -> Dictionary:
	var nearest := {}
	var distance := INF
	for d in drops:
		if d.owner < 0 and d.p.distance_squared_to(p) < distance:
			nearest = d
			distance = d.p.distance_squared_to(p)
	return nearest
