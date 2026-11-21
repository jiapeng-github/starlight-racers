extends Node3D

var palette := MeshPalette.new()
var wheels: Array[Node3D] = []
var front_axles: Array[Node3D] = []
var exhausts: Array[MeshInstance3D] = []
var wheel_angle := 0.0

func _ready() -> void:
	var blue := palette.material(Color("146ccc"), 0.48, 0.25)
	var aqua := palette.material(Color("24c6d7"), 0.32, 0.3)
	var orange := palette.material(Color("ffb249"), 0.3, 0.3)
	var glass := palette.material(Color("193d59"), 0.55, 0.14)
	var rubber := palette.material(Color("152031"), 0, 0.92)
	var chrome := palette.material(Color("b8d7df"), 0.75, 0.25)
	var dark := palette.material(Color("17293b"), 0.25, 0.45)
	# z, half-width, center height, half-height; -Z is the nose.
	_body("Body", [Vector4(-1.6, 0.52, 0.01, 0.12), Vector4(-1.45, 0.84, 0.04, 0.23), Vector4(-1.05, 0.97, 0.12, 0.32), Vector4(-0.5, 0.86, 0.13, 0.33), Vector4(0.3, 0.84, 0.12, 0.32), Vector4(0.95, 1.0, 0.14, 0.33), Vector4(1.4, 0.91, 0.09, 0.25), Vector4(1.58, 0.65, 0.05, 0.17)], blue)
	_body("Canopy", [Vector4(-0.72, 0.58, 0.37, 0.07), Vector4(-0.25, 0.62, 0.49, 0.34), Vector4(0.33, 0.59, 0.51, 0.34), Vector4(0.81, 0.54, 0.39, 0.12)], glass)
	palette.add(self, "sphere", Vector3(0, 0.82, 0.1), Vector3(1.17, 0.12, 0.8), blue)
	palette.add(self, "box", Vector3(0, 0.889, 0.1), Vector3(0.2, 0.014, 0.56), orange)
	for side in [-1.0, 1.0]:
		palette.add(self, "sphere", Vector3(side * 0.84, 0.32, 0.9), Vector3(0.41, 0.31, 1.0), aqua)
		palette.add(self, "sphere", Vector3(side * 0.94, 0.39, -0.42), Vector3(0.29, 0.19, 0.33), blue)
		palette.add(self, "box", Vector3(side * 0.87, -0.06, 0.1), Vector3(0.12, 0.17, 1.16), aqua)
		palette.add(self, "sphere", Vector3(side * 0.57, 0.21, -1.44), Vector3(0.39, 0.23, 0.13), palette.material(Color("fff3c9"), 0.1, 0.25, 0.5))
		palette.add(self, "sphere", Vector3(side * 0.6, 0.21, 1.48), Vector3(0.36, 0.26, 0.13), orange)
		palette.add(self, "sphere", Vector3(side * 0.6, 0.21, 1.54), Vector3(0.24, 0.16, 0.08), palette.material(Color("ff543c"), 0, 0.4, 0.5))
		palette.add(self, "box", Vector3(side * 0.58, 0.44, 1.12), Vector3(0.09, 0.36, 0.09), dark)
		palette.add(self, "cylinder", Vector3(side * 0.34, -0.08, 1.51), Vector3(0.23, 0.27, 0.23), chrome, Vector3(PI / 2, 0, 0))
		var flame := palette.add(self, "sphere", Vector3(side * 0.34, -0.08, 1.85), Vector3(0.17, 0.17, 0.8), palette.material(Color("61e5fa"), 0, 0.4, 1.0))
		flame.name = "ExhaustLeft" if side < 0 else "ExhaustRight"
		flame.visible = false
		exhausts.append(flame)
		for z in [-0.96, 0.99]:
			_wheel_arch(side, z, aqua)
			var axle := Node3D.new()
			axle.name = ("Front" if z < 0 else "Rear") + ("Left" if side < 0 else "Right")
			axle.position = Vector3(side * 0.89, -0.03, z)
			add_child(axle)
			if z < 0: front_axles.append(axle)
			var wheel := Node3D.new()
			wheel.name = "Wheel"
			axle.add_child(wheel)
			wheels.append(wheel)
			palette.add(wheel, "cylinder", Vector3.ZERO, Vector3(0.73, 0.32, 0.73), rubber, Vector3(0, 0, PI / 2))
			palette.add(wheel, "cylinder", Vector3(side * 0.17, 0, 0), Vector3(0.52, 0.025, 0.52), orange, Vector3(0, 0, PI / 2))
			palette.add(wheel, "cylinder", Vector3(side * 0.19, 0, 0), Vector3(0.43, 0.03, 0.43), dark, Vector3(0, 0, PI / 2))
			for i in 5:
				var angle := TAU * i / 5.0
				palette.add(wheel, "box", Vector3(side * 0.21, sin(angle) * 0.12, cos(angle) * 0.12), Vector3(0.025, 0.065, 0.22), chrome, Vector3(-angle, 0, 0))
			palette.add(wheel, "sphere", Vector3(side * 0.23, 0, 0), Vector3(0.06, 0.13, 0.13), orange)
	palette.add(self, "box", Vector3(0, 0.63, 1.15), Vector3(1.99, 0.09, 0.32), blue)
	palette.add(self, "box", Vector3(0, 0.63, 1.32), Vector3(1.99, 0.1, 0.045), orange)
	palette.add(self, "box", Vector3(0, -0.15, 1.37), Vector3(1.3, 0.19, 0.18), dark)
	palette.add(self, "box", Vector3(0, -0.12, -1.5), Vector3(1.34, 0.11, 0.18), dark)
	palette.add(self, "box", Vector3(0, 0.01, -1.595), Vector3(0.65, 0.12, 0.025), dark)
	var socket := Marker3D.new()
	socket.name = "BoostSocket"
	socket.position = Vector3(0, 0, 1.6)
	add_child(socket)

func _wheel_arch(side: float, z: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 24:
		var a := PI * i / 24.0
		var b := PI * (i + 1) / 24.0
		var ring_a: Array[Vector3] = []
		var ring_b: Array[Vector3] = []
		for pair in [Vector2(0.74, 0.405), Vector2(1.1, 0.405), Vector2(1.1, 0.475), Vector2(0.74, 0.475)]:
			ring_a.append(Vector3(side * pair.x, -0.03 + sin(a) * pair.y, z + cos(a) * pair.y))
			ring_b.append(Vector3(side * pair.x, -0.03 + sin(b) * pair.y, z + cos(b) * pair.y))
		for j in 4:
			var n := (j + 1) % 4
			var indices := [ring_a[j], ring_b[j], ring_a[n], ring_a[n], ring_b[j], ring_b[n]]
			if side < 0: indices.reverse()
			for vertex in indices: st.add_vertex(vertex)
	st.generate_normals()
	var arch := MeshInstance3D.new()
	arch.mesh = st.commit()
	arch.material_override = mat
	add_child(arch)

func _body(node_name: String, rings: Array, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 24
	for r in range(rings.size() - 1):
		for i in segments:
			var a := _ring(rings[r], TAU * i / segments)
			var b := _ring(rings[r], TAU * (i + 1) / segments)
			var c := _ring(rings[r + 1], TAU * i / segments)
			var d := _ring(rings[r + 1], TAU * (i + 1) / segments)
			for v in [a, c, b, b, c, d]: st.add_vertex(v)
	for r in [0, rings.size() - 1]:
		var ring: Vector4 = rings[r]
		for i in segments:
			var a := _ring(ring, TAU * i / segments)
			var b := _ring(ring, TAU * (i + 1) / segments)
			for v in [Vector3(0, ring.z, ring.x), a if r == 0 else b, b if r == 0 else a]: st.add_vertex(v)
	st.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = st.commit()
	instance.material_override = mat
	add_child(instance)
	if node_name == "Body":
		_stripe(rings)

func _stripe(rings: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(rings.size() - 1):
		var corners: Array[Vector3] = []
		for r: Vector4 in [rings[i], rings[i + 1]]:
			for side in [-1.0, 1.0]:
				var x: float = side * 0.105
				corners.append(Vector3(x, r.z + sqrt(1.0 - pow(x / r.y, 2)) * r.w + 0.006, r.x))
		for index in [0, 1, 2, 1, 3, 2]: st.add_vertex(corners[index])
	st.generate_normals()
	var stripe := MeshInstance3D.new()
	stripe.mesh = st.commit()
	stripe.material_override = palette.material(Color("ffb249"), 0.3, 0.3)
	add_child(stripe)

func _ring(r: Vector4, angle: float) -> Vector3:
	return Vector3(cos(angle) * r.y, r.z + sin(angle) * r.w, r.x)

func update_motion(speed: float, steering: float, boosting: bool, delta: float) -> void:
	wheel_angle = fmod(wheel_angle - speed * delta / 0.365, TAU)
	for wheel in wheels: wheel.rotation.x = wheel_angle
	for axle in front_axles: axle.rotation.y = -steering * 0.3
	for flame in exhausts: flame.visible = boosting
