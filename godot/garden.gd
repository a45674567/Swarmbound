extends Node3D

# Static vegetation and animated insects use separate instance buffers.
const MID := Vector2(16,10)
const UP := Vector3.UP
const YELLOW := Color(1.55,.85,.12)
const CREAM := Color("fff2bf")
@onready var camera:Camera3D = $Camera3D
@onready var sun:DirectionalLight3D = $Sun
var game:Colony
var env := Environment.new()
var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var scene:Node3D
var batches:Dictionary
var counts:Dictionary
const Swarm = preload("res://swarm.gd")
var insects:Swarm
const Vegetation = preload("res://vegetation.gd")
var flora:Vegetation
var light_mode := OS.has_feature("mobile") or OS.has_feature("web")
var clock := 0.0
var zoom := 1.0
var target := MID
var orbit := 0.0
var intro := 0.0
var follow := false
var night := false
const INTRO := 4.6
const Landscape = preload("res://landscape.gd")
var landscape:Landscape
var terrain:ArrayMesh
var water_material:ShaderMaterial
var entrances:Array

func _ready():
	$Environment.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("ffca91")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffeddd")
	env.ambient_light_energy = .56
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = .98
	noise.frequency = .3
	noise.fractal_octaves = 3
	reset_camera()

func reset_camera():
	target = MID
	orbit = 0
	zoom = 1
	follow = false
	intro = 0
	_camera()

func _fall() -> float:
	return smoothstep(.0,1.,clampf((INTRO-intro-.42)/1.3,0,1))

func opening_drop() -> Vector3:
	var end:Vector3 = _at(game.drops[0].p,.17)
	var t := _fall()
	var flower := _at(game.plants[0],1.72)
	var pos := flower.lerp(end,t)
	pos.y = lerpf(flower.y,end.y,t*t)+.25*sin(PI*t)
	return pos

func _camera():
	var t := clampf(intro/INTRO,0,1)
	var amount := smoothstep(.06,.69,t)
	var z := lerpf(zoom,4.05,amount)
	var focus := target.lerp(Vector2(10.5,10),amount)
	if follow and not game.units.is_empty():
		focus = game.units[0].p
	if intro > 0 and game.mode != "gather":
		var destination := game.captive if game.mode == "rescue" else Vector2(26,9)
		focus = MID.lerp(destination,amount)
		z = lerpf(zoom,2.8,amount)
	var center := Vector3(focus.x,(_height(focus)+.37)*amount if amount > 0.0 else 0.0,focus.y)
	if intro > 0 and game.level == 0 and not game.skirmish and not game.drops.is_empty():
		var glide := smoothstep(1.65,3.1,INTRO-intro)
		var closeup := opening_drop().lerp(_at(game.units[0].p,.48),glide)
		center = Vector3(MID.x,0,MID.y).lerp(closeup,smoothstep(.0,.39,t))
		z = lerpf(1.,4.45,smoothstep(.0,.44,t))
	center.z += .12*(1.-smoothstep(1.,1.8,z))
	var pitch := lerpf(1.04,.41,clampf((z-1)/2.8,0,1))
	camera.size = 18/z
	var azimuth := orbit+amount*(.21+.38*t)
	camera.position = center+Vector3(sin(azimuth)*cos(pitch),sin(pitch),cos(azimuth)*cos(pitch))*36
	camera.look_at(center)
	env.fog_enabled = z > 1.05
	env.fog_light_color = Color("a389dc") if night else Color("ffd6ac")
	env.fog_density = .012 if z > 1.05 else 0.0
	env.fog_depth_begin = 36
	env.fog_depth_end = 44
	env.fog_mode = Environment.FOG_MODE_DEPTH

func screen(p:Vector2,h := .0) -> Vector2:
	var pos := _at(p,h)
	if game.water(p):
		pos.y = -.21+h
	return camera.unproject_position(pos)

func ground(pos:Vector2) -> Vector2:
	var a := camera.project_ray_origin(pos)
	var v := camera.project_ray_normal(pos)
	# Intersect the same height field as the mesh. Bracket the first surface
	# along the ray so an elevated foreground bank wins over a distant hill.
	if v.y >= -.0001:
		return target
	var t := maxf(0., (-a.y+3.)/v.y)
	var stop := (-a.y-3.)/v.y
	var lo := t
	while t <= stop:
		var q := a+v*t
		var p := Vector2(q.x,q.z)
		if game != null and q.y <= (-.21 if game.water(p) else _height(p)):
			for i in 12:
				var m := (lo+t)*.5
				q = a+v*m
				p = Vector2(q.x,q.z)
				if q.y > (-.21 if game.water(p) else _height(p)):
					lo = m
				else:
					t = m
			return p
		lo = t
		t += .12
	return Vector2(a.x-a.y*v.x/v.y,a.z-a.y*v.z/v.y)

func inspect(p:Vector2, factor:float):
	if factor <= 1.01:
		reset_camera()
		return
	zoom = clampf(factor,1,5)
	target = p.clamp(Vector2(1,1), Vector2(31,19))
	follow = false
	intro = 0
	_camera()

func _material(shiny := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .31 if shiny else .79
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _batch(key:String, n:int, detail:int, shiny := false, custom:Mesh = null, material:Material = null):
	var sphere := SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	sphere.radial_segments = detail
	sphere.rings = detail/2
	var node := MultiMeshInstance3D.new()
	node.name = key
	node.material_override = material if material else _material(shiny)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = custom if custom else sphere
	mesh.instance_count = n
	node.multimesh = mesh
	scene.add_child(node)
	batches[key] = mesh
	counts[key] = 0

func _ball(key:String, pos:Vector3, scale3:Vector3, tint:Color, rot := Basis.IDENTITY):
	var buffer:MultiMesh = batches[key]
	var i:int = counts[key]
	if i >= buffer.instance_count:
		return
	buffer.set_instance_transform(i,Transform3D(rot.scaled_local(scale3),pos))
	buffer.set_instance_color(i,tint)
	counts[key] = i+1

func _rod(key:String,a:Vector3,b:Vector3,w:float,c:Color):
	var axis := b-a
	if axis.length_squared() < .0000001:
		return
	_ball(key,(a+b)*.5,Vector3(w,axis.length()*.55,w),c,Basis(Quaternion(UP,axis.normalized())))

func _trail(p:Vector2) -> float:
	return landscape.trail(p) if landscape else 0.

func _height(p:Vector2) -> float:
	var wear := _trail(p)
	var base := noise.get_noise_2dv(p*.56)*.53 + noise.get_noise_2dv(p*3)*.032
	base += sin(p.y*1.6+sin(p.x*.58))*.139
	for st in game.stones:
		var d := p.distance_squared_to(Vector2(st.x,st.y))/(st.z*st.z)
		if d < 3.61:
			base += .42*(1.0-smoothstep(.06,3.61,d))
	# Cut a shallow bed through the rolling ground, including rock skirts.
	# Leave a broken lip of displaced soil under the roots on either side.
	var tread := lerpf(wear,smoothstep(.04,.98,wear),.35)
	var lip := smoothstep(0.,.14,wear)*(1.-smoothstep(.14,.52,wear))
	base = lerpf(base+.16,base*.23-.17,tread) + lip*(.088+base*.04)
	# Keep the shader's wet line and the simulation's bank coincident.
	if game.region == "pond" or game.mode == "boss":
		var shore:float = game.shore(p)
		if shore <= 0.:
			# Scour the bed in open channels without moving the waterline.
			var current := landscape.channel(p)*smoothstep(0.,.78,-shore)
			return -.21+(-.43+.085*base)*smoothstep(0.,1.85,-shore)-.26*current
		base = lerpf(-.21,maxf(base,-.105),smoothstep(0.,.87,shore))
	for e in entrances:
		var d := p.distance_squared_to(e)
		if d < 2.86:
			base -= .56*(1.-smoothstep(.08,2.86,d))
	return base

func _at(p:Vector2,h := 0.0) -> Vector3:
	return Vector3(p.x,_height(p)+h,p.y)

func _surface(mesh:Mesh, material:Material):
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	scene.add_child(node)
	return node

func _soil():
	var dirt := SurfaceTool.new()
	dirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clay := Color("bc7948")
	if game.region == "sand":
		clay = Color("dab378")
	elif game.region == "grove":
		clay = Color("965933")
	elif game.level == 3 and not game.skirmish:
		clay = Color("a75a31")
	elif game.region == "pond":
		clay = Color("ba8a52")
	for j in Landscape.HEIGHT:
		for i in Landscape.WIDTH:
			var p := Landscape.START+Vector2(i,j)*Landscape.STEP
			var n := j*Landscape.WIDTH+i
			var height := _height(p)
			var shade := .94 + noise.get_noise_2dv(p*.73)*.072
			var soil := .42 + noise.get_noise_2dv(p*2.1)*.44
			for stone in game.stones:
				var d := p.distance_squared_to(Vector2(stone.x,stone.y))/(stone.z*stone.z)
				if d < 5.1:
					shade *= lerpf(.38,1.,smoothstep(.08,3.26,d))
					soil += .57*(1.-smoothstep(.72,5.1,d))
			for plant in game.plants:
				var d := p.distance_squared_to(plant)
				if d < 2.9:
					shade *= lerpf(.62,1.,smoothstep(.03,1.42,d))
					soil += .47*(1.-smoothstep(.2,2.9,d))
			shade = lerpf(shade,.94,landscape.wear[n]*.38)
			for e in entrances:
				var d := p.distance_squared_to(e)
				if d < 2.8:
					shade *= lerpf(.045,1.,smoothstep(.27,2.8,d))
			var edge := maxf(absf(p.x-16.)/16.,absf(p.y-10.)/10.)
			shade *= 1.-.32*smoothstep(.82,1.07,edge)
			soil += .38*smoothstep(.79,1.,edge)
			var canopy := smoothstep(-.42,.22,noise.get_noise_2dv(p*1.21)+noise.get_noise_2dv(p*4.31)*.24)
			if game.region == "sand":
				canopy = .89
			dirt.set_color(Color(shade,landscape.wear[n],clampf(soil,0.,1.),canopy))
			dirt.set_uv(Vector2(clampf(game.shore(p),-2.,2.),0.))
			dirt.add_vertex(Vector3(p.x,height,p.y))
			if i > 0 and j > 0:
				var w := Landscape.WIDTH
				for idx in [n-w-1,n-w,n,n-w-1,n,n-1]:
					dirt.add_index(idx)
	dirt.generate_normals()
	terrain = dirt.commit()
	var loam := landscape.material(preload("res://art/soil/trail.gdshader"))
	loam.set_shader_parameter("clay",clay)
	_surface(terrain,loam)

func _plant(kind:String,at:Vector3,size:float,tint := Color.WHITE,tilt := .093):
	var facing := Basis(UP,rng.randf_range(-PI,PI))*Basis(Vector3.RIGHT,rng.randf_range(-tilt,tilt))
	flora.plant(kind,rng.randi_range(0,2),at,size,facing,tint)

func _grass(p:Vector2,s:float,wide := false):
	var clearance := 1.-.86*smoothstep(.06,.88,_trail(p))
	var size := s*clearance
	if size<.22:
		return
	var tint := Color(1.46,.82,.86) if game.region=="sand" else Color.WHITE
	_plant("Dock" if wide else "Rush",_at(p),size,tint)
	# Small, irregular satellites soften the edge where the grass meets soil.
	for i in (1 if light_mode else 3):
		var at := p+Vector2.from_angle(rng.randf()*TAU)*size*rng.randf_range(.44,.89)
		if not game.water(at) and _trail(at)<.56:
			_plant("Rush",_at(at),size*rng.randf_range(.16,.42),tint.darkened(.1))

func _daisy(p:Vector2,s:float,petal:Color):
	_plant("Daisy",_at(p),s,petal,.13)

func _mushroom(p:Vector2,s:float):
	_plant("Amanita",_at(p),s,Color.WHITE,.16)

func _rock(p:Vector2, size3:Vector3):
	var tint := landscape.rock_color.lerp(Color("f3cf98"),rng.randf_range(-.17,.32))
	if game.water(p,.41):
		tint = tint.darkened(.21)
	var rotation := Basis(UP,rng.randf_range(-PI,PI))*Basis(Vector3.RIGHT,rng.randf_range(-.37,.37))
	var key := "boulders" if size3.x>.33 else "chips"
	_ball(key,_at(p,-.015),size3,tint,rotation)

func _pad(p:Vector2,s:float):
	_plant("Pad",Vector3(p.x,-.174,p.y),s,Color.WHITE,.016)

func _lily(p:Vector2,s:float):
	_plant("Lotus",Vector3(p.x,-.156,p.y),s,Color.WHITE,.012)

func _pond():
	if game.mode == "boss":
		for j in 14:
			var z := .7+j*.66
			var bank := Vector2(17.4+sin(z*.73)*.83+(-2.3 if j%2 else 2.3),z)
			if landscape.channel(bank) > .25:
				continue
			_rock(bank+Vector2(.0,.38),Vector3(.43,.24,.39))
			_grass(bank,.63,j%3 == 0)
		_lily(Vector2(17.6,2.4),.65)
	for j in (0 if game.mode == "boss" else 32):
		var x := rng.randf_range(4.2,27.8)
		var p := Vector2(x,4.1+sin(x*.55)*1.5 if j%2 else 15.9+cos(x*.52)*1.6)
		if landscape.channel(p) > .25:
			continue
		_rock(p+Vector2(.44,0.),Vector3(.4,.24,.41))
		_grass(p,.79,j%3 == 0)
	water_material = landscape.material(preload("res://art/soil/shallows.gdshader"))
	var surface:MeshInstance3D = _surface(terrain,water_material)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Stagger the ends of the mathematical shoreline with clusters of river rock.
	var ends := [Vector2(15.6,10.33),Vector2(19.23,10.48)] if game.mode == "boss" else [Vector2(4.,3.),Vector2(28.,2.65),Vector2(4.,17.7),Vector2(28.,16.65)]
	for p in ends:
		for i in 5:
			var pos:Vector2 = p+Vector2(rng.randf_range(-.33,.33),rng.randf_range(-1.,1.))
			if landscape.channel(pos) > .24:
				continue
			_rock(pos,Vector3(.52,.41,.55)*rng.randf_range(.23,1.))
		if landscape.channel(p)<.24:
			_grass(p,.72)
	for i in (15 if game.mode == "boss" else 68):
		var p := Vector2(rng.randf_range(4.6,27.4),rng.randf_range(0,20))
		if game.water(p,-.7) and landscape.channel(p)<.12 and (game.plants.is_empty() or game._nearest(p,game.plants).distance_to(p)>1.4):
			var mid := Vector3(p.x,-.145,p.y)
			var size := rng.randf_range(.6,1.13)
			_pad(p,size)
			if i%5 == 1:
				_ball("grit",mid+UP*.09,Vector3.ONE*.084,Color("a4f8e1"))

func _water_motion():
	var swimmers := PackedVector2Array()
	for u in game.units:
		if u.get("swimming",false) and swimmers.size() < 12:
			swimmers.append(u.p)
	water_material.set_shader_parameter("count",swimmers.size())
	if not swimmers.is_empty():
		swimmers.resize(12)
		water_material.set_shader_parameter("swimmers",swimmers)

# Interwoven roots shelter the hive mouth. The side facing the lane stays
# completely open. A fan of jade or vermilion scales marks the owner.
func _entrance(e:Vector2):
	var home := e.x < 16.
	var team := Color("2ac8a1") if home else Color("f45027")
	var axis := Basis(UP,0. if home else PI)
	var prev:Vector3
	for strand in 3:
		for i in 29:
			var t := i/28.
			var a := lerpf(-2.1,2.1,t)
			var twist := i*.57+strand*TAU/3.
			var r := .85+.115*cos(twist)
			var u := Vector3(-cos(a),0.,sin(a))
			var v := axis*u*r
			var p := e+Vector2(v.x,v.z)
			var crest := sin(PI*t)
			var foot := _height(p)-.12
			var h := lerpf(foot,_height(e)+.94,crest)+.088*sin(twist)
			var at := Vector3(p.x,h,p.y)
			if i > 0:
				var grain := Color("754335").lerp(Color("db9350"),.42+.28*sin(twist))
				_rod("roots",prev.lerp(at,-.25),at.lerp(prev,-.25),.074+.061*crest,grain)
			prev = at
	for i in range(-3,4):
		var a := .243*i
		var rot := axis*Basis(UP,a)*Basis(Vector3.BACK,-.16)
		var center := _at(e,1.08-.018*i*i)-rot.x*.88
		var scale3 := Vector3(.32,.086,.163)*(1.-.095*absi(i))
		_ball("roots",center,scale3*1.12,Color("eac782"),rot)
		_ball("roots",center+UP*.049+rot.x*.018,scale3,team.darkened(.116*absi(i)),rot)

func build(colony:Colony, animate:bool):
	if scene:
		scene.queue_free()
	scene = Node3D.new()
	add_child(scene)
	game = colony
	entrances = Colony.HOMES + ([] if game.mode == "rescue" else Colony.FOES)
	landscape = Landscape.new(game,light_mode)
	water_material = null
	rng.seed = 310 + game.level
	night = game.mode == "rescue" or game.region == "dusk"
	sun.light_color = Color("d5c3ff") if night else Color("ffeed3")
	sun.light_energy = .59 if night else .665
	sun.shadow_blur = 1.46
	sun.shadow_opacity = .58
	sun.shadow_enabled = not light_mode
	sun.rotation_degrees = Vector3(-42,147,0)
	env.ambient_light_color = Color("a8afff") if night else Color("faecdf")
	env.ambient_light_energy = .37 if night else .41
	if game.level == 3 or game.region == "dusk":
		sun.rotation_degrees = Vector3(-26,128,0)
		sun.light_color = Color("ffb370")
		env.ambient_light_color = Color("c4bbff")
	if game.mode == "boss":
		sun.light_color = Color("ffce96")
		sun.rotation_degrees = Vector3(-32,103,0)
	reset_camera()
	intro = INTRO if animate else 0
	_batch("garden",32,10 if light_mode else 16)
	var roots := landscape.material(preload("res://art/soil/granite.gdshader"))
	roots.set_shader_parameter("sand",1.)
	roots.set_shader_parameter("bark",true)
	_batch("roots",800,8 if light_mode else 12,false,null,roots)
	_batch("grit",24,7)
	insects = Swarm.new()
	scene.add_child(insects)
	insects.build()
	_batch("bugs",240,16,true)
	_batch("feet",60,10)
	var stone := landscape.material(preload("res://art/soil/granite.gdshader"))
	_batch("boulders",320,8,false,Landscape.granite(13 if light_mode else 22),stone)
	_batch("chips",1400,8,false,Landscape.granite(7 if light_mode else 9),stone)
	_soil()
	flora = Vegetation.new(light_mode)
	for p in game.plants:
		if game.water(p):
			_lily(p,1.)
			continue
		if game.region == "sand":
			_cactus(p,.52)
			_daisy(p,.76,Color("ffb22e"))
			continue
		_grass(p,.85,true)
		if game.region == "pond" and not is_equal_approx(p.x,17.4) or game.region == "meadow" and is_equal_approx(p.x,8.2):
			_seed_head(p)
		else:
			_daisy(p,1.12 if game.region == "dell" else .87,Color(.91,.90,.89))
	for i in game.stones.size():
		var st := game.stones[i]
		var p := Vector2(st.x,st.y)
		if game.region != "grove" or not i in [3,6]:
			_rock(p+Vector2.from_angle(i*2.4)*st.z*.53,Vector3(.52,.31,.5)*st.z)
		if game.level >= 11 and i >= 4:
			if i == 6 and game.mode != "boss":
				var a := _at(Vector2(17,11),.25)
				var b := _at(Vector2(18.2,3),.27)
				_rod("garden",a,b,.54,Color("c79565"))
				for end in [a,b]:
					for offset in [-.37,.37]:
						_ball("garden",end+Vector3(offset,0,0),Vector3(.64,.53,.88),Color("d2a371"))
			if i < 7:
				_rock(p,Vector3(1.38,.95,1.27))
				_grass(p+Vector2(-1,.64),1.04)
			continue
		if game.region == "sand":
			_cactus(p,st.z)
			for j in 5:
				var off := p+Vector2.from_angle(j*2.4)*st.z*.73
				_rock(off,Vector3(.45,.36,.38)*st.z)
			_grass(p+Vector2(.34,.2),st.z*.58)
			continue
		if game.region == "grove":
			if i in [3,6]:
				_mushroom(p,st.z)
				_mushroom(p+Vector2(-1.91,-.87),.78)
			else:
				_grass(p,st.z*1.14,true)
			continue
		else:
			_grass(p,1.46*st.z,i%3 == 2)
		for j in 2:
			_grass(p+Vector2.from_angle(j*2.1)*st.z*.77,st.z*.75,j%2==1)
		if game.region in ["meadow","pond","dusk"]:
			for j in [1,2]:
				_grass(p+Vector2(.73,-.4)*j,st.z*1.06)
		if i%2 == 0:
			for j in 5:
				_daisy(p+Vector2.from_angle(j*2.4)*(.4+.17*j),rng.randf_range(.17,.31),Color("9dbeff"))
	if game.region == "grove":
		for i in 18:
			_oak_leaf(Vector2(rng.randf_range(3.2,28.7),rng.randf_range(.3,19.5)),rng.randf_range(.47,1.27))
	elif game.region != "sand":
		for p in [Vector2(9.2,7.6),Vector2(10.4,17.3),Vector2(24.5,13.1),Vector2(16.4,1.1),Vector2(6,1.6)]:
			if not game.water(p):
				_clover(p)
	else:
		for p in [Vector2(3,2),Vector2(26,18),Vector2(16,18),Vector2(28,2)]:
			_cactus(p,1.28)
	for side in [0,1]:
		for i in 19:
			var p := Vector2(rng.randf_range(-.4,1.65)+side*30.65,i*1.18)
			var size3 := Vector3(rng.randf_range(.6,1.4),rng.randf_range(.57,1.26),1.1)
			var at_gate := false
			for gate in entrances:
				if absf(gate.y-p.y)<1.81 and absf(gate.x-p.x)<4.:
					var clearance := 1.2+.85*size3.x
					p.x = minf(p.x,gate.x-clearance) if side==0 else maxf(p.x,gate.x+clearance)
					at_gate = true
			_rock(p,size3)
			if i%3 == 0 and game.region != "sand":
				_grass(p,.83 if at_gate else 1.92)
			if i%4 == 2:
				_rock(p+Vector2(1.4-side*2.8,.4)*(.12 if at_gate else 1.),size3*.79)
		for i in 18:
			var p := Vector2(rng.randf_range(.2,31.7),side*20.6-.35+rng.randf_range(-.95,.95))
			if not game.water(p):
				_grass(p,.58 if game.region == "sand" else rng.randf_range(1.1,2.0),i%3 == 1 and game.region != "sand")
				if i%3 == 0:
					_rock(p,Vector3(1.1,.86,1.2))
				if game.region == "grove" and i%4 == 1:
					_mushroom(p,.78)
	for e in entrances:
		_entrance(e)
		for i in 13:
			var p:Vector2 = e+Vector2.from_angle(i*TAU/13+rng.randf_range(-.16,.16))*rng.randf_range(1.01,1.57)
			if _trail(p)>.55:
				continue
			_rock(p,Vector3(.27,.17,.3)*rng.randf_range(.36,1.1))
	# Low grasses grow in patches between the main stands, with open sightlines.
	if game.region not in ["sand","pond"]:
		for i in (22 if light_mode else 41):
			var p := Vector2(rng.randf_range(3.3,28.7),rng.randf_range(.4,19.6))
			if _trail(p) < .07:
				_grass(p,rng.randf_range(.27,.61),i%3==0)
	# Broken clusters along the banks leave the compacted tread open.
	for i in (300 if light_mode else 620):
		var bank := Vector2(rng.randf_range(3.7,28.6),rng.randf_range(.5,19.5))
		var wear := _trail(bank)
		if wear < .025 or wear > .32 or game.water(bank,.25):
			continue
		if not landscape.sand and rng.randf() < .48:
			_grass(bank,rng.randf_range(.33,.66))
		else:
			for j in rng.randi_range(2,4):
				var chip := bank+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.04,.31)
				if _trail(chip) < .5:
					_rock(chip,Vector3(.15,.095,.11)*rng.randf_range(.4,1.23))
	# Loose grains and gravel between the paths.
	for i in (78 if light_mode else 152):
		var p := Vector2(rng.randf_range(1,31),rng.randf_range(0,20))
		if _trail(p) > .6:
			continue
		for j in rng.randi_range(2,6):
			var at := p+Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(.03,.45)
			var size := rng.randf_range(.23,.88) if j else rng.randf_range(.7,1.26)
			_rock(at,Vector3(.14,.085,.11)*size)
	if game.region == "pond" or game.mode == "boss":
		_pond()
	flora.build(scene)
	for key in batches:
		batches[key].visible_instance_count = counts[key]
	draw_game(0)


func _bug(u:Dictionary):
	var k:int = u.k
	var fly:bool = k in [1,4]
	var size3:float = Swarm.SIZES[k] * (1.72 if u.queen else 1.0)
	if not fly and not u.get("swimming",false):
		_ball("feet",_at(u.p,.012),Vector3(.4,.031,.235)*size3,Color("64412b").darkened(.27 if night else 0.),Basis(UP,-u.angle))
	var facing := Basis(UP,-u.angle)
	if not fly:
		facing *= Basis(Vector3.RIGHT,u.get("bank",0.0)*(.095 if k == 5 else .17))
	var high := .82 + sin(clock*5.4+u.id)*.1 if fly else .0
	var o := _at(u.p,high+size3*((.271 if k in [0,3] else .205)+.021*sin(u.step)))
	if game.water(u.p) and k in [1,4,7]:
		o.y = -.12+high
	var strike:float = u.get("wind",0.0)/Colony.WINDUP[k]
	var recoil:float = u.get("recoil",0.0)/.17
	var lean:float = sin(strike*PI)*.12
	if fly:
		facing *= Basis(Vector3.RIGHT,u.get("bank",0.0)*.65)
		if k == 1:
			o.y += .48*smoothstep(.3,2.3,u.p.distance_to(u.get("dest",u.p)))
	elif u.get("swimming",false):
		o.y += sin(u.step)*.04
	else:
		var axis := Vector2.from_angle(u.angle)*.21
		var slope := (_height(u.p+axis)-_height(u.p-axis))/.42
		facing *= Basis(Vector3.BACK,clampf(slope,-.36,.36)+lean-.22*recoil)
		if u.get("charge",0.0)>0:
			facing *= Basis(Vector3.BACK,-.19)
		if u.get("braced",false):
			o.y -= .065
	o += facing.x*(.17*recoil-lean)
	if not u.get("moving",false) and not fly:
		o.y += .006*sin(clock*3.1+u.id)
	var abc := Transform3D(facing.scaled(Vector3.ONE*size3),o)
	insects.insect(u,abc,clock)
	if u.get("strike",0) and k == 4:
		var progress := 1.0-strike
		var shot := o.lerp(_at(u.aim,.26),progress)+UP*sin(progress*PI)*.39
		_rod("bugs",shot,shot.lerp(o,.24),.052,YELLOW)
		_ball("bugs",shot,Vector3.ONE*.105,CREAM)

func draw_game(dt:float):
	clock += dt
	intro = maxf(0,intro-dt)
	_camera()
	insects.begin(zoom>1.3 or intro>0.)
	counts.bugs = 0
	counts.feet = 0
	flora.animate(dt,camera.size,game)
	for u in game.units:
		_bug(u)
	if game.mode == "rescue":
		_bug({"k":game.info[3],"team":1,"flash":0,"angle":PI+.23*sin(clock),"step":clock*3,"p":game.captive,"moving":false,"queen":false,"id":0})
	insects.finish()
	for d in game.drops:
		var pos := _at(d.p,.17+.06*sin(clock*4+d.p.x))
		if game.level == 0 and intro > 0 and not game.skirmish and d == game.drops[0]:
			pos = opening_drop()
		_ball("bugs",pos,Vector3(.128,.162,.128),YELLOW)
	for key in ["bugs","feet"]:
		batches[key].visible_instance_count = counts[key]
	if water_material:
		_water_motion()

func _cactus(p:Vector2,s:float):
	_plant("Prickly",_at(p),s)

func _clover(p:Vector2):
	for i in 18:
		var spot := p + Vector2.from_angle(i*2.4)*rng.randf_range(.25,1.35)
		if _trail(spot)<.72:
			_plant("Clover",_at(spot),rng.randf_range(.074,.174))

func _seed_head(p:Vector2):
	_plant("Puff",_at(p),1.)

func _oak_leaf(p:Vector2,s:float):
	var angle := rng.randf_range(0,TAU)
	var axis := Vector2.from_angle(angle)
	var slope := (_height(p+axis*1.9*s)-_height(p))/(1.9*s)
	var facing := Basis(UP,-angle)*Basis(Vector3.BACK,atan(slope))
	flora.plant("Oak",rng.randi_range(0,2),_at(p,.035),s,facing)
