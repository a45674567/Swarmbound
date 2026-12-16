extends SceneTree

var failures := 0

func check(ok:bool, label:String):
	if not ok:
		failures += 1
		push_error(label)

func _initialize():
	var colony := Colony.new(0)
	for light in [true,false]:
		var plants = preload("res://vegetation.gd").new(light)
		var scene = Node3D.new()
		for kind in ["Amanita","Prickly","Rush","Dock","Clover","Oak","Lotus","Daisy","Pad","Puff"]:
			for variant in 3:
				plants.plant(kind,variant,Vector3.ZERO,1.,Basis.IDENTITY)
		plants.build(scene)
		check(scene.get_child_count()==30,"Plant families and variants")
		check(plants.material.get_shader_parameter("tissue").get_width()==(1024 if light else 2048),"Texture size")
		for camera_size in [18.,4.,18.]:
			plants.animate(.1,camera_size,colony)
			check(plants.close==(camera_size==4.),"Macro LOD switching")
			for buffer in plants.mesh_sets:
				check(buffer.mesh==plants.mesh_sets[buffer][int(plants.close)],"Right LOD")
				check(buffer.use_colors and buffer.use_custom_data,"Shader attributes")
				check(buffer.mesh.get_surface_count()==1,"Single draw call")
				check(buffer.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]!=null,"Model vertex color")
		var unit:=Vector2i(colony.units[0].p*8.)
		check(plants.field.get_pixelv(unit).r>.99,"Unit occlusion")
		scene.free()
	print("Flora checks finished with ",failures," failures")
	quit(failures)
