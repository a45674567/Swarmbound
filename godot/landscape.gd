extends RefCounted

# One tile grid doubles as the travel-wear field. Bake sweeps once per board,
# then terrain, plants and camera picks can query them in constant time.
const WIDTH := 177
const HEIGHT := 129
const STEP := .25
const START := Vector2(-6.,-6.)
var wear := PackedFloat32Array()
var channels := PackedFloat32Array()
var sand := false
var rock_color := Color("94735d")
var moss := Color("788039")
var maps := {}

func _init(game:Colony, light:bool):
	sand = game.region == "sand"
	if sand:
		rock_color = Color("bc8b63")
	elif game.region == "grove":
		rock_color = Color("84635c")
		moss = Color("81802f")
	elif game.region == "pond":
		rock_color = Color("83807c")
		moss = Color("62903f")
	for channel in ["albedo","relief","weather"]:
		maps[channel] = load("res://art/soil/%s%d.webp" % [channel,1024 if light else 2048])
	wear.resize(WIDTH*HEIGHT)
	if game.region == "pond" or game.mode == "boss":
		channels.resize(WIDTH*HEIGHT)
	for lane in game.lanes:
		var swim := int(lane.kind) == 2
		if int(lane.kind) == 1 or (swim and channels.is_empty()):
			continue
		# Keep narrow parallel beds distinct where the valley closes in.
		var radius := clampf(lane.width*.5,.62 if lane.lane == lane.to else .76,1.19)
		var last := Vector2.INF
		for point in lane.points:
			var p := Vector2(point[0],point[1])
			if not last.is_finite() or last.distance_squared_to(p) >= .016:
				if last.is_finite():
					if not swim:
						_sweep(wear,last,p,radius)
					elif game.water(p,1.):
						_sweep(channels,last,p,.94)
				last = p

func _sweep(field:PackedFloat32Array,a:Vector2,b:Vector2,radius:float):
	var margin := Vector2.ONE*(radius*1.47)
	var lo := Vector2i(((a.min(b)-margin-START)/STEP).floor())
	var hi := Vector2i(((a.max(b)+margin-START)/STEP).ceil())
	for j in range(maxi(0,lo.y),mini(hi.y+1,HEIGHT)):
		for i in range(maxi(0,lo.x),mini(hi.x+1,WIDTH)):
			var p := START+Vector2(i,j)*STEP
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))/radius
			var n := i+j*WIDTH
			field[n] = maxf(field[n],1.-smoothstep(.36,1.47,d))

func trail(p:Vector2) -> float:
	return _sample(wear,p)

func channel(p:Vector2) -> float:
	return 0. if channels.is_empty() else _sample(channels,p)

func _sample(field:PackedFloat32Array,p:Vector2) -> float:
	var uv := (p-START)/STEP
	var node := Vector2i(uv.floor())
	if node.x < 0 or node.y < 0 or node.x >= WIDTH-1 or node.y >= HEIGHT-1:
		return 0.
	var n := node.x+node.y*WIDTH
	var lo := lerpf(field[n],field[n+1],uv.x-node.x)
	var hi := lerpf(field[n+WIDTH],field[n+WIDTH+1],uv.x-node.x)
	return lerpf(lo,hi,uv.y-node.y)

func material(shader:Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for channel in maps:
		mat.set_shader_parameter(channel,maps[channel])
	mat.set_shader_parameter("sand",float(sand))
	mat.set_shader_parameter("moss",moss)
	return mat

# Intersect softened planes with the rounded envelope, then add strata.
# Recomputed normals keep even the small pebbles from faceting at macro zoom.
static func granite(detail:int) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.
	sphere.height = 2.
	sphere.radial_segments = detail
	sphere.rings = detail/2
	var data := sphere.surface_get_arrays(0)
	var v:PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var index:PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i in v.size():
		var p := v[i]
		var a := p.abs()
		var s := pow(a.x,3.2)+pow(a.z,3.2)+pow(a.y,3.2)
		var r := .88/pow(s,.3125)
		r += .065*sin(p.x*3.+p.y*2.)*cos(p.z*5.-p.y)
		r += .035*sin(p.x*4.-p.z*3.+p.y*6.)
		p *= r
		p.y = minf(p.y,.78+.19*p.z-.09*p.x)
		p.x = maxf(p.x,-.83+.33*p.y-.26*p.z)
		p.z = minf(p.z,.84-.21*p.x-.25*p.y)
		v[i] = p
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in index:
		st.set_uv(uv[n])
		st.add_vertex(v[n])
	st.generate_normals()
	st.index()
	return st.commit()
