extends Node3D

# The guide and orbit camera use the detailed set. The overhead camera draws
# lighter models using the same pivots and poses, including in Light mode.
const Forms = preload("res://forms.gd")
const DETAIL = preload("res://art/insects.glb")
const FIELD = preload("res://art/swarm.glb")
const SIZES = [.98,1.05,1.19,1.12,1.12,1.49,1.17,1.23]
const PALETTE = ["1caa9d","e09825","dd7226","2673cd","ffcd30","4674a1","78af24","24a3be"]
const PARTS = ["Body0","Body1","Body2","Body3","Body4","Body5","Body6","Body7",
	"Antenna","Femur","Shin","Claw","Crown"]
enum { ANTENNA=8, FEMUR, SHIN, CLAW, CROWN, WING, NECTAR }
var buffers:Array[MultiMesh] = []
var counts := PackedInt32Array()
var gallery := false
var detailed := false
var low:Array[Mesh] = []
var high:Array[Mesh] = []
var pose:Transform3D
var flags:Color

func _meshes(source:PackedScene) -> Array[Mesh]:
	var holder := source.instantiate()
	var result:Array[Mesh] = []
	for part in PARTS:
		result.append(holder.get_node(part).mesh)
	holder.free()
	return result

func _batch(mesh:Mesh,number:int,material:Material):
	var node := MultiMeshInstance3D.new()
	node.material_override = material
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.use_custom_data = true
	data.use_colors = true
	data.mesh = mesh
	data.instance_count = number
	data.visible_instance_count = 0
	node.multimesh = data
	add_child(node)
	buffers.append(data)
	counts.append(0)

func build(single := false):
	gallery = single
	var limit := 1 if single else 44
	high = _meshes(DETAIL)
	if not gallery:
		low = _meshes(FIELD)
	detailed = gallery
	var armor := ShaderMaterial.new()
	armor.shader = preload("res://art/chitin.gdshader")
	for i in PARTS.size():
		var per_bug := 1 if i<ANTENNA or i==CROWN else (2 if i==ANTENNA else 6)
		_batch(high[i] if gallery else low[i],limit*per_bug,armor)
	var film := ShaderMaterial.new()
	film.shader = preload("res://art/wing.gdshader")
	_batch(Forms.foil(true),limit*4,film)
	get_child(WING).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var nectar := SphereMesh.new()
	nectar.radial_segments = 18
	nectar.rings = 9
	var honey := StandardMaterial3D.new()
	honey.albedo_color = Color("ffab10")
	honey.roughness = .18
	honey.emission_enabled = true
	honey.emission = Color("ff8200")
	honey.emission_energy_multiplier = .68
	_batch(nectar,limit,honey)

func begin(close := false):
	counts.fill(0)
	if not gallery and detailed!=close:
		detailed = close
		for i in PARTS.size():
			buffers[i].mesh = high[i] if close else low[i]

func finish():
	for i in buffers.size():
		buffers[i].visible_instance_count = counts[i]

func _part(kind:int,p:Vector3,rot := Basis.IDENTITY,color := Color.WHITE):
	var n := counts[kind]
	var batch := buffers[kind]
	if n>=batch.instance_count:
		return
	batch.set_instance_transform(n,pose*Transform3D(rot,p))
	batch.set_instance_color(n,color)
	batch.set_instance_custom_data(n,flags)
	counts[kind] = n+1

func _limb(kind:int,a:Vector3,b:Vector3,width:float,tint:Color):
	var delta := b-a
	var rot := Basis(Quaternion(Vector3.RIGHT,delta.normalized()))
	_part(kind,a,rot.scaled_local(Vector3(delta.length(),width,width)),tint)

func insect(u:Dictionary,transform3:Transform3D,time:float):
	pose = transform3
	var k:int = u.k
	var fly := k in [1,4]
	var broad := k in [2,5,6,7]
	flags = Color(float(u.team<0),float(u.flash>0),float(u.queen))
	_part(k,Vector3.ZERO)
	if u.queen:
		_part(CROWN,Vector3.ZERO)
	var tint := Color(PALETTE[k]).srgb_to_linear()
	for s in [-1.,1.]:
		var flick := .12*sin(time*4.+u.id+s)
		var scale3 := Vector3.ONE*(.53 if broad else .92)
		var orientation := Basis(Vector3.UP,.045*s)*Basis(Vector3.BACK,flick)
		_part(ANTENNA,Vector3(.287,.171,.086*s),orientation.scaled_local(scale3*Vector3(1,1,s)))
		for j in 3:
			var phase:float = u.step+j*PI+s*PI*.5
			var dx:float = sin(phase)*.083 if u.moving else 0
			var dy:float = maxf(0,cos(phase))*.084 if u.moving else 0
			if u.get("swimming",false):
				dx = sin(phase)*.2
				dy = .075
			var hip := Vector3(.104*(j-1)+.024,.006,.097*s)
			var knee := Vector3(.233*(j-1)+dx*.56,.127,s*(.298 if broad else .259))
			var toe := Vector3(.33*(j-1)+dx,dy-.195,s*(.374 if broad else .332))
			if fly:
				knee += Vector3(-.052,-.09,0)
				toe += Vector3(-.17,.023,-.117*s)
			var paddle := k==7 and j==0
			if paddle:
				toe.z *= 1.31
			var claw := toe+Vector3((j-1)*.055,-.034,s*.047)
			_limb(FEMUR,hip,knee,1.28 if broad else 1.16,tint)
			_limb(SHIN,knee,toe,1.74 if paddle else 1.15,tint)
			_limb(CLAW,toe,claw,1.72 if paddle else 1.38,tint)
		if fly:
			var flap := .37+.28*sin(time*10.) if gallery else .64+.47*sin(time*48.+u.id)
			for j in 2:
				var axis := Vector3(-.49-.49*j,sin(flap),s*cos(flap)).normalized()
				var edge := axis.cross(Vector3.UP).normalized()
				_part(WING,Vector3(.022,.154,.085*s),Basis(axis,edge.cross(axis),edge).scaled(Vector3.ONE*(.604-.17*j)))
	if u.get("cargo",false):
		_part(NECTAR,Vector3(-.28,.392,0),Basis.IDENTITY.scaled(Vector3.ONE*.282))
