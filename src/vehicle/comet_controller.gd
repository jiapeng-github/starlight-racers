extends Node3D

var wheels: Array[Node3D] = []
var front_axles: Array[Node3D] = []
var exhausts: Array[NitroJet] = []
@export var nitro_length := 0.72
@export var nitro_width := 0.14
@export var nitro_tint := Color("218dff")
@export var add_nitro_nozzles := false
@export var wheel_radius := 0.365
var wheel_angle := 0.0

func _ready() -> void:
	for name in ["FrontLeft", "FrontRight", "RearLeft", "RearRight"]:
		var axle := get_node("Model/" + name) as Node3D
		wheels.append(axle.get_child(0) as Node3D)
		if name.begins_with("Front"): front_axles.append(axle)
	for name in ["ExhaustLeft", "ExhaustRight"]:
		var flame := get_node("Model/" + name) as MeshInstance3D
		flame.visible = false
		var bounds:=flame.get_aabb()
		var nozzle:=flame.transform*Vector3(bounds.get_center().x,bounds.get_center().y,bounds.position.z)
		# The shared centre socket is authored at the exhaust mouth, not the old flame centre.
		nozzle.z=get_node("Model/BoostSocket").position.z
		var jet:=NitroJet.new()
		jet.name=name+"Nitro"
		jet.position=nozzle
		jet.jet_length=nitro_length
		jet.jet_width=nitro_width
		jet.tint=nitro_tint
		jet.phase_offset=exhausts.size()*.37
		get_node("Model").add_child(jet)
		exhausts.append(jet)
		if add_nitro_nozzles:
			var rim:=MeshInstance3D.new()
			var torus:=TorusMesh.new()
			torus.inner_radius=.08
			torus.outer_radius=.115
			torus.rings=16
			torus.ring_segments=8
			rim.mesh=torus
			rim.position=nozzle
			rim.rotation.x=PI/2
			var metal:=StandardMaterial3D.new()
			metal.albedo_color=Color("8097a1")
			metal.metallic=.65
			metal.roughness=.3
			rim.material_override=metal
			get_node("Model").add_child(rim)

func update_motion(speed: float, steering: float, boosting: bool, delta: float) -> void:
	wheel_angle = fmod(wheel_angle - speed * delta / wheel_radius, TAU)
	for wheel in wheels: wheel.rotation.x = wheel_angle
	for axle in front_axles: axle.rotation.y = -steering * 0.3
	for jet in exhausts: jet.advance(boosting, speed, delta)
