extends Node3D

# Static vegetation and animated insects use separate instance buffers.
const MID := Vector2(16,10)
const UP := Vector3.UP
const YELLOW := Color(1.55,.85,.12)
const SKY := Color(.68,.99,1.18)
const RED := Color("ed3726")
const INK := Color("291831")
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
var blades:SurfaceTool
var grass_material:ShaderMaterial
var light_mode := OS.has_feature("mobile") or OS.has_feature("web")
var clock := 0.0
var zoom := 1.0
var target := MID
var orbit := 0.0
var intro := 0.0
var follow := false
var night := false
const INTRO := 4.6

func _ready():
	$Environment.environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("ffca91")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffeddd")
	env.ambient_light_energy = .56
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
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
	var pitch := lerpf(1.12,.49,clampf((z-1)/2.8,0,1))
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
	return camera.unproject_position(_at(p,h))

func ground(pos:Vector2) -> Vector2:
	var a := camera.project_ray_origin(pos)
	var v := camera.project_ray_normal(pos)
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

func _batch(key:String, n:int, detail:int, shiny := false):
	var sphere := SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	sphere.radial_segments = detail
	sphere.rings = detail/2
	var node := MultiMeshInstance3D.new()
	node.name = key
	node.material_override = _material(shiny)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.mesh = sphere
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

func _height(p:Vector2) -> float:
	var base := noise.get_noise_2dv(p*.56)*.67 + noise.get_noise_2dv(p*3)*.037
	# Broad furrows and slightly raised shoulders where plants take root.
	base += sin(p.y*1.6+sin(p.x*.58))*.17
	for st in game.stones:
		var d := p.distance_squared_to(Vector2(st.x,st.y))/(st.z*st.z)
		if d < 3.61:
			base += .5*(1.0-smoothstep(.06,3.61,d))
	if game.region == "pond" or game.mode == "boss":
		var shore:float = game.shore(p)
		return lerpf(-.56,maxf(base,-.105),smoothstep(-.54,.21,shore))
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
	var base := Color("945e35")
	if game.region == "sand":
		base = Color("b0885e")
	if game.region == "grove":
		base = Color("623720")
	if game.level == 3 and not game.skirmish:
		base = Color("904023")
	var entrances := Colony.HOMES + ([] if game.mode == "rescue" else Colony.FOES)
	var width := 174
	for j in 126:
		for i in width:
			var p := Vector2(i*.25-5.6,j*.25-5.6)
			var shade := .96 + noise.get_noise_2dv(p*.57)*.17 + noise.get_noise_2dv(p*5)*.047 + rng.randf_range(-.013,.013)
			var height := _height(p)
			if game.region == "sand":
				shade = lerpf(shade,.93,.45)
			for stone in game.stones:
				var d := p.distance_to(Vector2(stone.x,stone.y))/stone.z
				if d < 2.6:
					shade *= lerpf(.45,1,smoothstep(.28,2.6,d))
			shade *= .85+.15*smoothstep(-.44,.27,height)
			for e in entrances:
				var d:float = ((p-e)*Vector2(.82,1)).length()
				if d < 1.65:
					shade *= lerpf(.055,1,smoothstep(.33,1.65,d))
					height -= .72*(1-smoothstep(.3,1.55,d))
			shade *= 1.0-.37*smoothstep(11,17,absf(p.x-16))
			dirt.set_color(base*shade)
			dirt.add_vertex(Vector3(p.x,height,p.y))
			if i > 0 and j > 0:
				var n := j*width+i
				for idx in [n-width-1,n-width,n,n-width-1,n,n-1]:
					dirt.add_index(idx)
	dirt.generate_normals()
	var loam := ShaderMaterial.new()
	loam.shader = preload("res://art/loam.gdshader")
	_surface(dirt.commit(),loam)

func _grass(p:Vector2, s:float, wide := false):
	var base := _at(p,-.08)
	var green := Color("919c30") if not wide else Color("638636")
	if game.region == "sand":
		green = Color("c99838")
	for i in (5 if wide else 9):
		var angle := TAU*i/9 + rng.randf_range(-.4,.4)
		var dir := Vector3(cos(angle),0,sin(angle))
		var side := dir.cross(UP)
		var length := rng.randf_range(1.1,1.84)*s
		var lean := rng.randf_range(.76,1.52) if not wide else 1.12
		var root := base + dir*rng.randf_range(.0,.36)*s
		var color := green.lerp(Color("c5bf66"),rng.randf_range(.0,.44))
		var last:Array[Vector3] = []
		var bend := rng.randf_range(-.46,.46)
		var count := 16 if wide else 6
		for j in count:
			var f := j/float(count-1)
			var pt := root + (dir*(.26*f+.74*f*f)*lean+UP*f*(1.48-.62*f*lean))*length
			if wide:
				pt = root + (dir*(f*1.25)+UP*(sin(f*2.28)*.36))*length
			pt += side*bend*f*f*length
			var w:float = length*(.093*(1.03-f*f) if not wide else [.014,.022,.039,.102,.054,.137,.065,.171,.085,.2,.119,.252,.214,.142,.07,.002][j])
			var tip := dir*w*.56 if wide and j < 11 and j%2 else Vector3.ZERO
			var row:Array[Vector3] = [pt-side*w-tip,pt+UP*w*.29-dir*w*.16,pt+side*w-tip]
			if j:
				for k in [0,1]:
					for vertex in [last[k],last[k+1],row[k],row[k],last[k+1],row[k+1]]:
						blades.set_uv(Vector2(f,0))
						blades.set_color(color*(.45+f*.64)*(.86 if k else 1.0))
						blades.add_vertex(vertex)
			last = row

func _daisy(p:Vector2,s:float,petal:Color):
	var a := _at(p)
	var b := a+Vector3(.14,1.38,-.06)*s
	_rod("garden",a-UP*.16,b,.071*s,Color("82a420"))
	for i in 13:
		var angle := TAU*i/13
		var dir := Vector3(cos(angle),0,sin(angle))
		var radius := rng.randf_range(.57,.69)
		var center := b + dir*(.88+radius*.16)*s + UP*(i%2*.08-.13)*s
		var facing := Basis(UP,-angle)*Basis(Vector3.BACK,rng.randf_range(-.38,.07))
		_ball("garden",center,Vector3(radius,.102,.237)*s,petal,facing)
	_ball("garden",b,Vector3(.52,.31,.52)*s,Color("ffbd1b"))
	if s > .4:
		for i in 46:
			var dir := Vector3(cos(i*2.4),0,sin(i*2.4))
			var pt := b+(dir*sqrt(i/46.0)*.48 + UP*sqrt(1-i/49.0)*.29)*s
			_ball("grit",pt,Vector3.ONE*rng.randf_range(.045,.079)*s,Color("ffce26") if i%3 else Color("f89c0f"))

func _mushroom(p:Vector2,s:float):
	var b := _at(p)
	_ball("garden",b+UP*.68*s,Vector3(.39,.92,.39)*s,CREAM)
	_ball("garden",b+UP*1.58*s,Vector3(1.32,.73,1.32)*s,Color("cd2d0c"))
	_ball("garden",b+UP*1.26*s,Vector3(1.17,.42,1.17)*s,Color("ffcc95"))
	for i in 22:
		var r := sqrt(i/23.0)
		var pt := Vector3(cos(i*2.4)*r*1.29,1.58+.73*sqrt(1-r*r),sin(i*2.4)*r*1.29)
		_ball("garden",b+pt*s,Vector3.ONE*rng.randf_range(.044,.112)*s,CREAM)

func _rock(p:Vector2, size3:Vector3):
	var color := Color("997354").lerp(Color("cc9b78"),rng.randf())
	_ball("grit",_at(p,-.02),size3,color,Basis(UP,rng.randf_range(-PI,PI))*Basis(Vector3.RIGHT,rng.randf_range(-.3,.3)))

func _lily(p:Vector2,s:float):
	var center := Vector3(p.x,-.14,p.y)
	for j in 18:
		var angle := j*TAU/20
		var radial := Vector3(cos(angle),0,sin(angle))
		_ball("garden",center+radial*.55*s,Vector3(.58,.053,.2)*s,Color("49884a") if j%2 else Color("67a24d"),Basis(UP,-angle))
	for j in 17:
		var angle := j*2.4
		var radial := Vector3(cos(angle),0,sin(angle))
		var fold := .25+j*.047
		var rot := Basis(UP,-angle)*Basis(Vector3.BACK,fold)
		var petal := Color("ed6d9f").lerp(Color("fff3de"),j/17.)
		_ball("garden",center+(radial*.39*cos(fold)+UP*(.19+.22*sin(fold)))*s,Vector3(.45,.096,.158)*s,petal,rot)
	_ball("garden",center+UP*.45*s,Vector3(.17,.12,.17)*s,YELLOW)

func _pond():
	if game.mode == "boss":
		for j in 14:
			var z := .7+j*.66
			var bank := Vector2(17.4+sin(z*.73)*.83+(-2.3 if j%2 else 2.3),z)
			_rock(bank,Vector3(.51,.25,.39))
			_grass(bank,.63,j%3 == 0)
		_lily(Vector2(16.7,5.2),.65)
	for j in (0 if game.mode == "boss" else 32):
		var x := rng.randf_range(4.2,27.8)
		var p := Vector2(x,4.1+sin(x*.55)*1.5 if j%2 else 15.9+cos(x*.52)*1.6)
		_rock(p,Vector3(.56,.29,.46))
		_grass(p,.79,j%3 == 0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(24,24)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/water.gdshader")
	_surface(plane,mat).position = Vector3(16,-.21,10)
	for i in (15 if game.mode == "boss" else 68):
		var p := Vector2(rng.randf_range(4.6,27.4),rng.randf_range(0,20))
		if game.water(p,-.7) and (game.plants.is_empty() or game._nearest(p,game.plants).distance_to(p)>1.4):
			var mid := Vector3(p.x,-.145,p.y)
			var size := rng.randf_range(.6,1.13)
			for j in 15:
				var a := j*TAU/16.0+i
				var pos := mid+Vector3(cos(a),.0,sin(a))*size*.46
				_ball("garden",pos,Vector3(.52,.055,.21)*size,Color("5e9d43") if j%2 else Color("65a849"),Basis(UP,-a))
			if i%5 == 1:
				_ball("grit",mid+UP*.09,Vector3.ONE*.084,Color("a4f8e1"))

func build(colony:Colony, animate:bool):
	if scene:
		scene.queue_free()
	scene = Node3D.new()
	add_child(scene)
	game = colony
	rng.seed = 310 + game.level
	night = game.mode == "rescue" or game.region == "dusk"
	sun.light_color = Color("c2b4ff") if night else Color("fff1d2")
	if game.region == "sand" and night:
		sun.light_color = Color("8b90e3")
	sun.light_energy = .57 if night else .73
	sun.shadow_blur = 1.8
	sun.shadow_opacity = .62
	sun.shadow_enabled = not light_mode
	sun.rotation_degrees = Vector3(-39,147,0)
	env.ambient_light_color = Color("c4b2ff") if night else Color("ffedde")
	env.ambient_light_energy = .32 if night else .36
	reset_camera()
	intro = INTRO if animate else 0
	_batch("garden",3500,10 if light_mode else 16)
	_batch("grit",2900,7)
	_batch("bugs",1200,12 if light_mode else 18,true)
	_batch("feet",1400,7,true)
	_soil()
	blades = SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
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
			_daisy(p,1.12 if game.region == "dell" else .87,Color(1.08,1.04,1.0))
	for i in game.stones.size():
		var st := game.stones[i]
		var p := Vector2(st.x,st.y)
		_rock(p,Vector3(.76,.39,.68)*st.z)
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
			_rock(p,size3)
			if i%3 == 0 and game.region != "sand":
				_grass(p,1.92)
			if i%4 == 2:
				_rock(p+Vector2(1.4-side*2.8,.4),size3*.79)
		for i in 18:
			var p := Vector2(rng.randf_range(.2,31.7),side*20.6-.35+rng.randf_range(-.95,.95))
			if not game.water(p):
				_grass(p,.58 if game.region == "sand" else rng.randf_range(1.1,2.0),i%3 == 1 and game.region != "sand")
				if i%3 == 0:
					_rock(p,Vector3(1.1,.86,1.2))
				if game.region == "grove" and i%4 == 1:
					_mushroom(p,.78)
	for e in Colony.HOMES + ([] if game.mode == "rescue" else Colony.FOES):
		for i in 7:
			var p:Vector2 = e+Vector2.from_angle(i*TAU/7+rng.randf_range(-.4,.4))*rng.randf_range(1.26,1.83)
			_rock(p,Vector3(.27,.17,.3)*rng.randf_range(.36,1.1))
	for i in 86:
		var p := Vector2(rng.randf_range(1,31),rng.randf_range(0,20))
		_rock(p,Vector3(.14,.09,.12)*rng.randf_range(.18,.96))
	if game.region == "pond" or game.mode == "boss":
		_pond()
	blades.generate_normals()
	grass_material = ShaderMaterial.new()
	grass_material.shader = preload("res://art/meadow.gdshader")
	grass_material.set_shader_parameter("breeze",.38 if light_mode else 1.)
	_surface(blades.commit(),grass_material)
	for key in batches:
		batches[key].visible_instance_count = counts[key]
	draw_game(0)


func _bug(u:Dictionary):
	var k:int = u.k
	var fly:bool = k in [1,4]
	var beetle:bool = k in [2,5,6,7]
	var size3:float = [1,1.12,1.24,1.19,1.22,1.55,1.27,1.3][k] * (1.72 if u.queen else 1.0)
	var shell:Color = [SKY,YELLOW,Color("fd9320"),Color("53b6ff"),Color("ffe258"),Color("57a5c2"),Color("69cf7b"),Color("4ebdd4")][k] if u.team == 1 else RED
	if u.queen:
		shell = Color("ba2231")
	if u.flash > 0:
		shell = Color(1.8,1.4,.95)
	var dark := shell.lerp(INK,.66)
	if not fly and not u.get("swimming",false):
		_ball("feet",_at(u.p,.012),Vector3(.4,.031,.235)*size3,Color("64412b").darkened(.27 if night else 0.),Basis(UP,-u.angle))
	var facing := Basis(UP,-u.angle)
	var high := .82 + sin(clock*5.4+u.id)*.1 if fly else .0
	var o := _at(u.p,high+size3*(.205+.021*sin(u.step)))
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
	var abc := Transform3D(facing.scaled(Vector3.ONE*size3),o)
	_ball("bugs",abc*Vector3(.24,.042,0),Vector3(.176,.159,.18)*size3,shell,facing)
	_ball("bugs",o,Vector3(.164,.132,.122)*size3,dark,facing)
	_ball("bugs",abc*Vector3(-.23,.024,0),Vector3(.229,.174,.171)*size3,shell,facing)
	for sign_z in [-1.0,1.0]:
		var eye := Vector3(.331,.092,.121*sign_z)
		_ball("feet",abc*eye,Vector3.ONE*.074*size3,INK)
		_ball("feet",abc*(eye+Vector3(.038,.047,.033*sign_z)),Vector3.ONE*.029*size3,Color.WHITE)
		var antenna := Vector3(.515,.295+.045*sin(clock*5+u.id+sign_z),.188*sign_z)
		_rod("feet",abc*Vector3(.302,.138,.068*sign_z),abc*antenna,.016*size3,dark)
		_ball("feet",abc*antenna,Vector3.ONE*.034*size3,shell)
		for j in 3:
			var phase:float = u.step+j*PI+sign_z*PI*.5
			var dx:float = sin(phase)*.074 if u.moving else 0
			var dy:float = maxf(0,cos(phase))*.086 if u.moving else 0
			if u.get("swimming",false):
				dx = sin(phase)*.2
				dy = .075
			var knee := Vector3(.19*(j-1)+dx,.012,sign_z*.243)
			var toe := Vector3(.29*(j-1)+dx,dy-.203,sign_z*.33)
			_rod("feet",abc*Vector3(.11*(j-1),-.043,sign_z*.04),abc*knee,.026*size3,dark)
			_rod("feet",abc*knee,abc*toe,.021*size3,dark)
		if fly:
			var flap := .4+.38*sin(clock*48+u.id)
			var wing := Basis(Vector3.RIGHT,-sign_z*flap)*Basis(UP,-sign_z*.46)
			_ball("bugs",abc*Vector3(-.13,.2+flap*.2,sign_z*.26),Vector3(.12,.03,.27)*size3,Color("d7fbff"),facing*wing)
		if beetle:
			_ball("bugs",abc*Vector3(-.14,.068,.105*sign_z),Vector3(.33,.178,.133)*size3,shell,facing)
			_rod("bugs",abc*Vector3(-.38,.17,sign_z*.024),abc*Vector3(.08,.212,sign_z*.024),.014*size3,dark)
			if k == 6:
				for j in 3:
					_ball("feet",abc*Vector3(-.305+j*.151,.228,.133*sign_z),Vector3.ONE*.052*size3,INK)
	if u.queen:
		for j in [-1,0,1]:
			var root := abc*Vector3(.22,.13,j*.08)
			var tip := abc*Vector3(.26,.32-absf(j)*.06,j*.13)
			_rod("bugs",root,tip,.076,YELLOW)
			_ball("bugs",tip,Vector3.ONE*.068,CREAM)
			for side in [-1,1]:
				_ball("bugs",abc*Vector3(-.13+.13*j,.23,.14*side),Vector3.ONE*.084,YELLOW)
	if u.get("strike",0) and k == 4:
		var progress := 1.0-strike
		var shot := o.lerp(_at(u.aim,.26),progress)+UP*sin(progress*PI)*.39
		_rod("bugs",shot,shot.lerp(o,.24),.052,YELLOW)
		_ball("bugs",shot,Vector3.ONE*.105,CREAM)
	if fly:
		for x in [-.32,-.18]:
			_ball("bugs",abc*Vector3(x,.03,0),Vector3(.044,.174,.173)*size3,INK,facing)
	if k == 5:
		_rod("bugs",abc*Vector3(.36,.05,0),abc*Vector3(.59,.12,0),.076*size3,INK)
		_rod("bugs",abc*Vector3(.59,.12,0),abc*Vector3(.68,.31,0),.058*size3,CREAM)
	if k == 3:
		_rod("bugs",abc*Vector3(.24,.08,0),abc*Vector3(.51,.35,0),.059*size3,CREAM)
	if u.get("cargo",false):
		_ball("bugs",abc*Vector3(-.16,.308,0),Vector3.ONE*.151*size3,YELLOW)

func draw_game(dt:float):
	clock += dt
	intro = maxf(0,intro-dt)
	_camera()
	counts.bugs = 0
	counts.feet = 0
	var swarm := PackedVector2Array()
	for u in game.units:
		_bug(u)
		swarm.append(u.p)
	if game.mode == "rescue":
		swarm.append(game.captive)
	grass_material.set_shader_parameter("swarm_count",mini(swarm.size(),42))
	swarm.resize(42)
	grass_material.set_shader_parameter("swarm",swarm)
	if game.mode == "rescue":
		_bug({"k":game.info[3],"team":1,"flash":0,"angle":PI+.23*sin(clock),"step":clock*3,"p":game.captive,"moving":false,"queen":false,"id":0})
	for d in game.drops:
		var pos := _at(d.p,.17+.06*sin(clock*4+d.p.x))
		if game.level == 0 and intro > 0 and not game.skirmish and d == game.drops[0]:
			pos = opening_drop()
		_ball("bugs",pos,Vector3(.128,.162,.128),YELLOW)
	for key in ["bugs","feet"]:
		batches[key].visible_instance_count = counts[key]

func _cactus(p:Vector2,s:float):
	var base := _at(p,-.09)
	var turn := rng.randf_range(-1.42,1.42)
	for i in 4:
		var angle:float = [0,.97,-.87,-.21][i]
		var dir := Vector3(sin(angle),cos(angle),.08).rotated(UP,turn)
		var root:Vector3 = base+UP*[.51,.93,.72,1.68][i]*s
		var pos := root+dir*.39*s
		var rot := Basis(UP,turn)*Basis(Vector3.BACK,-angle)
		var color := Color("7d9f39") if i%2 else Color("95af4b")
		_ball("garden",pos,Vector3(.38,.63,.27)*s,color,rot)
		for j in 16:
			var a := j*2.4
			var y := j/8.0-.94
			var w := sqrt(1-y*y)
			var tip := rot*Vector3(w*cos(a)*.38,y*.63,w*sin(a)*.27)
			_rod("grit",pos+tip*s,pos+tip*1.27*s,.025*s,Color("f4d886"))
		if i == 3:
			_ball("garden",pos+dir*.63*s,Vector3(.18,.15,.15)*s,Color("ff7022"))
			_ball("garden",pos+dir*.74*s,Vector3.ONE*.10*s,YELLOW)

func _clover(p:Vector2):
	for i in 18:
		var spot := p + Vector2.from_angle(i*2.4)*rng.randf_range(.25,1.35)
		var s := rng.randf_range(.065,.171)
		var root := _at(spot,.072)
		for j in 3:
			var a := j*TAU/3+i
			var pos := root + Vector3(cos(a),.12,sin(a))*s
			_ball("grit",pos,Vector3(s,s*.24,s*.91),Color("6e973d") if i%2 else Color("8da137"),Basis(UP,-a)*Basis(Vector3.BACK,.31))

func _seed_head(p:Vector2):
	var center := _at(p,1.8)
	_rod("garden",_at(p),center,.05,Color("89a837"))
	for i in 51:
		var y := i/25.0-1
		var xz := sqrt(1-y*y)
		var tip := center+Vector3(cos(i*2.4)*xz,y,sin(i*2.4)*xz)*.73
		_rod("grit",center,tip,.016,CREAM)
		_ball("grit",tip,Vector3.ONE*.094,Color("fffadc"))

func _oak_leaf(p:Vector2, s:float):
	var angle := rng.randf_range(0,TAU)
	var axis := Vector2.from_angle(angle)
	var tint := Color("c98d28").lerp(Color("934715"),rng.randf())
	var prev := _at(p,.065)
	for i in 7:
		var next := _at(p+axis*i*.31*s,.07)
		_rod("grit",prev,next,.036*s,Color("7c421a"))
		if i > 0:
			for side in [-1,1]:
				var a:float = angle+.99*side
				var length := (.19+.24*sin(i*.55))*s
				var point := next+Vector3(cos(a),.08,sin(a))*length*.84
				_ball("garden",point,Vector3(length,.033,.19*s),tint,Basis(UP,-a))
		prev = next
