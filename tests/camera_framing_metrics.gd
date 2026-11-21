extends RefCounted
## Conservative screen bounds from visible model mesh AABBs (not a pixel mask).
static func measure(car: ArcadeVehicle, camera: Camera3D) -> Rect2:
	var low:=Vector2(INF,INF)
	var high:=Vector2(-INF,-INF)
	var size:=camera.get_viewport().get_visible_rect().size
	for node in car.visual.find_children("*","MeshInstance3D",true,false):
		var mesh:=node as MeshInstance3D
		if not mesh.is_visible_in_tree(): continue
		var box:=mesh.get_aabb()
		for i in 8:
			var point:=mesh.global_transform*box.get_endpoint(i)
			var screen:=camera.unproject_position(point)/size
			low=low.min(screen)
			high=high.max(screen)
	return Rect2(low,high-low)
