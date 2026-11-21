class_name NitroJet
extends Node3D
## Small, bounded plume; all animation uses the vehicle's pausable physics clock.
var strength := 0.0
var elapsed := 0.0
var jet_length := 1.1
var jet_width := 0.14
var tint := Color("259dff")
var phase_offset := 0.0
var shells: Array[MeshInstance3D] = []
var flecks: MultiMeshInstance3D

func _ready() -> void:
	for layer in 3:
		var node:=MeshInstance3D.new()
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://assets/shaders/nitro_jet.gdshader")
		mat.set_shader_parameter("tint",Color("eaffff") if layer==1 else tint)
		mat.render_priority=1 if layer==1 else 0
		if layer==2:
			var quad:=QuadMesh.new()
			quad.size=Vector2.ONE*jet_width*5.5
			node.mesh=quad
			node.position.z=.025
			mat.shader=preload("res://assets/shaders/nitro_glow.gdshader")
			mat.set_shader_parameter("tint",tint)
		else:
			node.mesh=_plume_mesh()
			if layer==1: node.scale=Vector3(.43,.43,.76)
		node.material_override=mat
		add_child(node)
		shells.append(node)
	flecks=MultiMeshInstance3D.new()
	flecks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var multi:=MultiMesh.new()
	multi.transform_format=MultiMesh.TRANSFORM_3D
	multi.use_colors=true
	var bead:=SphereMesh.new()
	bead.radius=.018
	bead.height=.036
	bead.radial_segments=6
	bead.rings=3
	multi.mesh=bead
	multi.instance_count=6
	var material_:=StandardMaterial3D.new()
	material_.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material_.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material_.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	material_.vertex_color_use_as_albedo=true
	material_.no_depth_test=false
	flecks.multimesh=multi
	flecks.material_override=material_
	add_child(flecks)
	reset()

func _plume_mesh() -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 8:
		for side in 12:
			for corner in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var t:=float(ring+corner.y)/8
				var a:=float(side+corner.x)/12*TAU
				var radius:=jet_width*.9*pow(1-t, .75)+.002
				st.set_uv(Vector2(float(side+corner.x)/12,t))
				st.add_vertex(Vector3(cos(a)*radius,sin(a)*radius,t*jet_length))
	st.generate_normals()
	return st.commit()

func advance(boosting: bool, speed: float, delta: float) -> void:
	if delta<=0:
		reset()
		return
	elapsed+=delta
	strength=move_toward(strength,1.0 if boosting else 0.0,delta*(10.0 if boosting else 5.0))
	visible=strength>.001
	if not visible: return
	var pulse:=1.0+.06*sin(elapsed*24.0+phase_offset)+.025*sin(elapsed*43.0+phase_offset)
	var length_scale:=lerpf(.55,1.0,clampf(speed/30.0,0,1))*strength*pulse
	for layer in shells.size():
		var mat:=shells[layer].material_override as ShaderMaterial
		mat.set_shader_parameter("strength",strength)
		mat.set_shader_parameter("phase",elapsed+phase_offset)
		if layer<2: shells[layer].scale.z=length_scale*(.76 if layer==1 else 1.0)
	for i in 6:
		var age:=fposmod(elapsed*2.7+float(i)/6+phase_offset,1.0)
		var angle:=i*2.4+phase_offset
		var at:=Vector3(sin(angle)*.10*age,cos(angle)*.06*age,jet_length*(.35+age*.9)*length_scale)
		var scale_:=Vector3(.8,.8,2.8)*sin(age*PI)*strength
		flecks.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(scale_),at))
		flecks.multimesh.set_instance_color(i,Color(.4,.9,1.0,(1-age)*strength))

func reset() -> void:
	strength=0
	elapsed=0
	visible=false
