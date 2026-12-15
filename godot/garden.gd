extends Node3D

# Static vegetation and animated insects use separate instance buffers.
const MID := Vector2(16,10)
const UP := Vector3.UP
const YELLOW := Color(1.55,.85,.12)
const SKY := Color(.50,.92,1.05)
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
var clock := 0.0
var zoom := 1.0
var target := MID
var orbit := 0.0
var intro := 0.0
var follow := false
var night := false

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

func _camera():
	var t := clampf(intro/2.4,0,1)
	var amount := smoothstep(.03,.76,t)
	var z := lerpf(zoom,4.05,amount)
	var focus := target.lerp(Vector2(10.5,10),amount)
	if follow and not game.units.is_empty():
		focus = game.units[0].p
	var center := Vector3(focus.x,lerpf(.0,.42,amount),focus.y)
	var pitch := lerpf(1.12,.49,clampf((z-1)/2.8,0,1))
	camera.size = 18/z
	var azimuth := orbit+amount*.41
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
	mat.roughness = .31 if shiny else .88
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
	_ball(key,(a+b)*.5,Vector3(w,axis.length()*.55,w),c,Basis(Quaternion(UP,axis.normalized())))

func _height(p:Vector2) -> float:
	var base := noise.get_noise_2dv(p)*.34 + noise.get_noise_2dv(p*4)*.04
	if game.region == "pond":
		var edge := minf(p.y-4.0-sin(p.x*.55)*1.5,16+cos(p.x*.52)*1.6-p.y)
		var side := maxf(4-p.x,p.x-28)
		var shore := maxf(edge,side)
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
	var base := Color("a0623c")
	if game.region == "sand":
		base = Color("c88549")
	if game.region == "grove":
		base = Color("985339")
	var entrances := Colony.HOMES + ([] if game.mode == "rescue" else Colony.FOES)
	var width := 174
	for j in 126:
		for i in width:
			var p := Vector2(i*.25-5.6,j*.25-5.6)
			var shade := .96 + noise.get_noise_2dv(p*.65)*.20 + noise.get_noise_2dv(p*5)*.075 + rng.randf_range(-.025,.025)
			var height := _height(p)
			for stone in game.stones:
				var d := p.distance_to(Vector2(stone.x,stone.y))/stone.z
				if d < 2.1:
					shade *= lerpf(.49,1,smoothstep(0,2.1,d))
					height += .42*(1-smoothstep(.1,1.5,d))
			for e in entrances:
				var d:float = ((p-e)*Vector2(.82,1)).length()
				if d < 1.65:
					shade *= lerpf(.055,1,smoothstep(.33,1.65,d))
					height -= .67*(1-smoothstep(.3,1.55,d))
			shade *= 1.0-.42*smoothstep(12,17,absf(p.x-16))
			dirt.set_color(base*shade)
			dirt.add_vertex(Vector3(p.x,height,p.y))
			if i > 0 and j > 0:
				var n := j*width+i
				for idx in [n-width-1,n-width,n,n-width-1,n,n-1]:
					dirt.add_index(idx)
	dirt.generate_normals()
	_surface(dirt.commit(),_material())

func _grass(p:Vector2, s:float, wide := false):
	var base := _at(p,-.08)
	var green := Color("9cbb25") if not wide else Color("71a328")
	if game.region == "sand":
		green = Color("c99838")
	for i in (7 if wide else 12):
		var angle := TAU*i/9 + rng.randf_range(-.4,.4)
		var dir := Vector3(cos(angle),0,sin(angle))
		var side := dir.cross(UP)
		var length := rng.randf_range(.98,1.84)*s
		var lean := rng.randf_range(.32,1.14) if not wide else 1.12
		var root := base + dir*rng.randf_range(.0,.36)*s
		var color := green.lerp(Color("dbcb52"),rng.randf_range(.0,.49))
		var last:Array[Vector3] = []
		for j in 6:
			var f := j/5.0
			var pt := root + (dir*(.26*f+.74*f*f)*lean+UP*f*(1.48-.62*f*lean))*length
			if wide:
				pt = root + (dir*(f*1.25)+UP*(sin(f*2.28)*.36))*length
			var w:float = length*(.088*(1.03-f) if not wide else [.024,.135,.13,.26,.17,.009][j])
			var row:Array[Vector3] = [pt-side*w,pt+UP*w*.51-dir*w*.34,pt+side*w]
			if j:
				for k in [0,1]:
					for vertex in [last[k],last[k+1],row[k],row[k],last[k+1],row[k+1]]:
						blades.set_color(color*(.53+f*.62)*(.87 if k else 1.0))
						blades.add_vertex(vertex)
			last = row

func _daisy(p:Vector2,s:float,petal:Color):
	var a := _at(p)
	var b := a+Vector3(.14,1.38,-.06)*s
	_rod("garden",a-UP*.16,b,.071*s,Color("82a420"))
	for i in 16:
		var angle := TAU*i/16
		var dir := Vector3(cos(angle),0,sin(angle))
		var radius := rng.randf_range(.57,.69)
		var center := b + dir*(.92+radius*.16)*s + UP*(i%2*.08-.13)*s
		var facing := Basis(UP,-angle)*Basis(Vector3.BACK,rng.randf_range(-.38,.07))
		_ball("garden",center,Vector3(radius,.088,.215)*s,petal,facing)
	_ball("garden",b,Vector3(.52,.31,.52)*s,Color("fcb31b"))
	if s > .4:
		for i in 65:
			var dir := Vector3(cos(i*2.4),0,sin(i*2.4))
			var pt := b+(dir*sqrt(i/65.0)*.48 + UP*sqrt(1-i/70.0)*.29)*s
			_ball("grit",pt,Vector3.ONE*rng.randf_range(.045,.079)*s,Color("ffce26") if i%3 else Color("f89c0f"))

func _mushroom(p:Vector2,s:float):
	var b := _at(p)
	_ball("garden",b+UP*.68*s,Vector3(.39,.92,.39)*s,CREAM)
	_ball("garden",b+UP*1.58*s,Vector3(1.32,.73,1.32)*s,Color("d32d15"))
	_ball("garden",b+UP*1.26*s,Vector3(1.17,.42,1.17)*s,Color("ffcc95"))
	for i in 22:
		var r := sqrt(i/23.0)
		var pt := Vector3(cos(i*2.4)*r*1.29,1.58+.73*sqrt(1-r*r),sin(i*2.4)*r*1.29)
		_ball("garden",b+pt*s,Vector3.ONE*rng.randf_range(.065,.17)*s,CREAM)

func _rock(p:Vector2, size3:Vector3):
	var color := Color("997354").lerp(Color("cc9b78"),rng.randf())
	_ball("grit",_at(p,-.02),size3,color,Basis(UP,rng.randf_range(-PI,PI))*Basis(Vector3.RIGHT,rng.randf_range(-.3,.3)))

func _pond():
	for j in 27:
		var x := rng.randf_range(4.2,27.8)
		var p := Vector2(x,4.1+sin(x*.55)*1.5 if j%2 else 15.9+cos(x*.52)*1.6)
		_rock(p,Vector3(.56,.29,.46))
		_grass(p,.79,j%3 == 0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(26,24)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/water.gdshader")
	_surface(plane,mat).position = Vector3(16,-.21,10)
	for i in 50:
		var p := Vector2(rng.randf_range(4.6,27.4),rng.randf_range(0,20))
		if game.water(p,-.7):
			_ball("garden",Vector3(p.x,-.155,p.y),Vector3(.83,.055,.78),Color("6d9932"))
			if i%2:
				_daisy(p,.46,Color("ff9dc3"))

func build(colony:Colony, animate:bool):
	if scene:
		scene.queue_free()
	scene = Node3D.new()
	add_child(scene)
	game = colony
	rng.seed = 310 + game.level
	night = game.mode == "rescue" or game.region == "dusk"
	sun.light_color = Color("c2b4ff") if night else Color("fff1d2")
	sun.light_energy = .51 if night else .72
	env.ambient_light_color = Color("c4b2ff") if night else Color("ffedde")
	env.ambient_light_energy = .32 if night else .42
	reset_camera()
	intro = 2.4 if animate else 0
	_batch("garden",2700,12)
	_batch("grit",2300,6)
	_batch("bugs",1200,14,true)
	_batch("feet",1400,7,true)
	_soil()
	blades = SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in game.plants:
		if game.region == "sand":
			_cactus(p,.52)
			_daisy(p,.76,Color("ffb22e"))
			continue
		_grass(p,.91,true)
		_daisy(p,1.1,Color(1.03,1.01,1.0))
	for i in game.stones.size():
		var st := game.stones[i]
		var p := Vector2(st.x,st.y)
		_rock(p,Vector3(.76,.39,.68)*st.z)
		if game.region == "sand":
			_cactus(p,st.z)
			for j in 5:
				var off := p+Vector2.from_angle(j*2.4)*st.z*.73
				_rock(off,Vector3(.45,.36,.38)*st.z)
			_grass(p+Vector2(.34,.2),st.z*.58)
			continue
		if game.region == "grove" and i%3 == 1:
			_mushroom(p,st.z)
		else:
			_grass(p,1.62*st.z,i%3 == 2)
		for j in 3:
			_grass(p+Vector2.from_angle(j*2.1)*st.z*.67,st.z*.76,j%2==1)
		if i%2 == 0:
			for j in 5:
				_daisy(p+Vector2.from_angle(j*2.4)*(.4+.17*j),rng.randf_range(.12,.23),Color("9dbeff"))
	if game.region != "sand":
		for p in [Vector2(9.2,7.6),Vector2(10.4,17.3),Vector2(24.5,13.1),Vector2(16.4,1.1),Vector2(6,1.6)]:
			if not game.water(p):
				_clover(p)
	else:
		for p in [Vector2(3,2),Vector2(26,18),Vector2(16,18),Vector2(28,2)]:
			_cactus(p,1.28)
	for side in [0,1]:
		for i in 19:
			var p := Vector2(rng.randf_range(-.3,1.38)+side*30.9,i*1.18)
			var size3 := Vector3(rng.randf_range(.6,1.4),rng.randf_range(.57,1.26),1.1)
			_rock(p,size3)
			if i%3 == 0 and game.region != "sand":
				_grass(p,2.22)
		for i in 18:
			var p := Vector2(rng.randf_range(.2,31.7),side*20.6-.35+rng.randf_range(-.95,.95))
			if not game.water(p):
				_grass(p,.58 if game.region == "sand" else rng.randf_range(1.1,2.0),i%3 == 1 and game.region != "sand")
				if i%3 == 0:
					_rock(p,Vector3(1.1,.86,1.2))
				if game.region == "grove" and i%4 == 1:
					_mushroom(p,1.42)
	for e in Colony.HOMES + ([] if game.mode == "rescue" else Colony.FOES):
		for i in 7:
			var p:Vector2 = e+Vector2.from_angle(i*TAU/7+rng.randf_range(-.4,.4))*rng.randf_range(1.26,1.83)
			_rock(p,Vector3(.27,.17,.3)*rng.randf_range(.36,1.1))
	for i in 195:
		var p := Vector2(rng.randf_range(1,31),rng.randf_range(0,20))
		_rock(p,Vector3(.14,.09,.12)*rng.randf_range(.18,.96))
	if game.region == "pond":
		_pond()
	blades.generate_normals()
	_surface(blades.commit(),_material())
	for key in batches:
		batches[key].visible_instance_count = counts[key]
	draw_game(0)


func _bug(u:Dictionary):
	var k:int = u.k
	var fly:bool = k in [1,4]
	var beetle:bool = k in [2,5,6]
	var size3:float = [1,1.12,1.24,1.19,1.22,1.55,1.27][k] * (1.72 if u.queen else 1.0)
	var shell:Color = [SKY,YELLOW,Color("fd9320"),Color("53b6ff"),Color("ffe258"),Color("57a5c2"),Color("69cf7b")][k] if u.team == 1 else RED
	if u.flash > 0:
		shell = Color(1.8,1.4,.95)
	var dark := shell.lerp(INK,.66)
	var facing := Basis(UP,-u.angle).scaled(Vector3.ONE*size3)
	var high := .82 + sin(clock*5.4+u.id)*.1 if fly else .0
	var o := _at(u.p,high+size3*(.205+.021*sin(u.step)))
	var abc := Transform3D(facing,o)
	_ball("bugs",abc*Vector3(.24,.042,0),Vector3(.176,.159,.18)*size3,shell,facing)
	_ball("bugs",o,Vector3(.164,.132,.122)*size3,dark,facing)
	_ball("bugs",abc*Vector3(-.23,.024,0),Vector3(.229,.174,.171)*size3,shell,facing)
	for sign_z in [-1.0,1.0]:
		var eye := Vector3(.331,.092,.121*sign_z)
		_ball("feet",abc*eye,Vector3.ONE*.074*size3,INK)
		_ball("feet",abc*(eye+Vector3(.038,.047,.033*sign_z)),Vector3.ONE*.029*size3,Color.WHITE)
		var antenna := Vector3(.515,.295,.188*sign_z)
		_rod("feet",abc*Vector3(.302,.138,.068*sign_z),abc*antenna,.016*size3,dark)
		_ball("feet",abc*antenna,Vector3.ONE*.034*size3,shell)
		for j in 3:
			var phase:float = u.step+j*PI+sign_z*PI*.5
			var dx:float = sin(phase)*.074 if u.moving else 0
			var dy:float = maxf(0,cos(phase))*.086 if u.moving else 0
			var knee := Vector3(.19*(j-1)+dx,.012,sign_z*.243)
			var toe := Vector3(.29*(j-1)+dx,dy-.203,sign_z*.33)
			_rod("feet",abc*Vector3(.11*(j-1),-.043,sign_z*.04),abc*knee,.026*size3,dark)
			_rod("feet",abc*knee,abc*toe,.021*size3,dark)
		if fly:
			var flap := .4+.38*sin(clock*48)
			var wing := Basis(Vector3.RIGHT,-sign_z*flap)*Basis(UP,-sign_z*.46)
			_ball("bugs",abc*Vector3(-.13,.2+flap*.2,sign_z*.26),Vector3(.12,.03,.27)*size3,Color("d7fbff"),facing*wing)
		if beetle:
			_ball("bugs",abc*Vector3(-.14,.068,.105*sign_z),Vector3(.33,.178,.133)*size3,shell,facing)
			if k == 6:
				for j in 3:
					_ball("feet",abc*Vector3(-.305+j*.151,.228,.133*sign_z),Vector3.ONE*.052*size3,INK)
	if fly:
		for x in [-.32,-.18]:
			_ball("bugs",abc*Vector3(x,.03,0),Vector3(.044,.174,.173)*size3,INK,facing)
	if k == 5 or k == 3:
		_rod("bugs",abc*Vector3(.24,.08,0),abc*Vector3(.51,.35,0),.059*size3,CREAM)
	if u.cargo:
		_ball("bugs",abc*Vector3(-.16,.308,0),Vector3.ONE*.151*size3,YELLOW)

func draw_game(dt:float):
	clock += dt
	intro = maxf(0,intro-dt)
	_camera()
	counts.bugs = 0
	counts.feet = 0
	for u in game.units:
		_bug(u)
	if game.mode == "rescue":
		_bug({"k":game.info[3],"team":1,"flash":0,"angle":PI+.23*sin(clock),"step":clock*3,"p":game.captive,"moving":false,"queen":false,"id":0})
	for d in game.drops:
		_ball("bugs",_at(d.p,.17+.06*sin(clock*4+d.p.x)),Vector3.ONE*.128,YELLOW)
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
	for i in 17:
		var spot := p + Vector2.from_angle(i*2.4)*rng.randf_range(.25,1.35)
		var s := rng.randf_range(.065,.171)
		var root := _at(spot,.072)
		for j in 3:
			var a := j*TAU/3+i
			var pos := root + Vector3(cos(a),.12,sin(a))*s
			_ball("grit",pos,Vector3(s,s*.24,s*.91),Color("6e973d") if i%2 else Color("8da137"),Basis(UP,-a)*Basis(Vector3.BACK,.31))
