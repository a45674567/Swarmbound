extends RefCounted

static func foil(wing:bool) -> ArrayMesh:
	# Folded, fluted petals and cambered membranes with a narrow root.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 19:
		var t := i/18.
		var width := (.09+pow(sin(PI*t),.48))*(.49+.88*t)
		for j in 13:
			var v := j/6.-1.
			var rise := .10*v*v + .16*sin(t*PI)+.018*cos(v*PI*3.)
			var xyz := Vector3(t*2.-1.,rise-t*t*.27,v*width)
			if wing:
				xyz = Vector3(t,rise*.26,v*width*.26+t*.08)
			tool.set_uv(Vector2(t,(v+1.)*.5))
			tool.add_vertex(xyz)
			_quad(tool,i,j,13)
	tool.generate_normals()
	return tool.commit()

static func _quad(tool:SurfaceTool,i:int,j:int,stride:int):
	if i==0 or j==0:
		return
	var n := i*stride+j
	for index in [n-stride-1,n-stride,n,n-stride-1,n,n-1]:
		tool.add_index(index)
