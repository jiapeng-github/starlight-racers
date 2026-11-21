extends "res://src/experiments/garage_p0.gd"
func _ready() -> void:
	super._ready()
	car.visual.hide()
	var candidate: Node3D = load("res://assets/garage_v2/comet-p1.glb").instantiate()
	candidate.name = "CometP1"
	car.add_child(candidate)
	for name in ["ExhaustLeft", "ExhaustRight"]:
		candidate.get_node(name).hide()
	_hero_layers(candidate)
	_preview_glass(candidate)
	key_light.shadow_bias = 0.15
	key_light.shadow_normal_bias = 1.5
	car.position.y = 0.174
	for child in get_children():
		if child is Label:
			child.text = "P1 车辆候选 · Godot 实际预览（非离线效果）\n拖动旋转 / 空格自动展示 / R 复位 / B 切换背景"

func _preview_glass(node: Node) -> void:
	# Preview-only single-shell Fresnel approximation; not Cycles refraction.
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			var source: Material = node.get_active_material(i)
			if source is StandardMaterial3D and "Tinted glazing" in source.resource_name:
				var glass := ShaderMaterial.new()
				glass.shader = load("res://assets/shaders/comet_preview_glass.gdshader")
				node.set_surface_override_material(i, glass)
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children(): _preview_glass(child)
