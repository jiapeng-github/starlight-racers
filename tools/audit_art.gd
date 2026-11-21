extends SceneTree

var failures: Array[String] = []
var assets := []
var checking_kit := false
var checking_aurora := false
var checking_mountains := false
const AURORA_FOLDER := "res://assets/models/aurora_snowland/"
const AURORA_MANIFEST := AURORA_FOLDER+"manifest.json"
var aurora_manifest: Dictionary = {}
var aurora_entries: Dictionary = {}
var aurora_triangles := 0
const MOUNTAIN_FOLDER := "res://assets/models/aurora_refined/"
const MOUNTAIN_MANIFEST := MOUNTAIN_FOLDER+"mountain-manifest.json"
var mountain_entries: Dictionary = {}
var mountain_triangles := 0

func inspect_mountain_material(mesh: Mesh, surface: int, report: Dictionary) -> void:
	var material := mesh.surface_get_material(surface) as StandardMaterial3D
	if material == null or material.resource_name != "AuroraMountainAtlas":
		failures.append(report.path+" missing AuroraMountainAtlas StandardMaterial3D")
		return
	var texture := material.albedo_texture
	if texture == null or texture.get_size() != Vector2(2048,2048):
		failures.append(report.path+" missing or invalid 2048px mountain albedo atlas")
	if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		failures.append(report.path+" mountain atlas must be opaque")
	if material.roughness_texture != null or material.metallic_texture != null or material.emission_texture != null:
		failures.append(report.path+" exceeds its single-texture mountain material budget")
	report.materials.append({"name":material.resource_name,"textures":{"albedo":texture.resource_path if texture else ""},"opaque":material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED})

func read_mountain_manifest(paths: Array) -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOUNTAIN_MANIFEST)) if FileAccess.file_exists(MOUNTAIN_MANIFEST) else null
	if not raw is Dictionary or not raw.get("assets") is Array:
		failures.append("Refined mountain manifest is missing or malformed")
		return
	if raw.assets.size() != 3: failures.append("Refined mountain manifest must list three original massifs")
	var discovered: Array[String] = []
	for file in DirAccess.get_files_at(MOUNTAIN_FOLDER):
		if file.ends_with(".glb"): discovered.append(MOUNTAIN_FOLDER+file)
	if discovered.size() != 3: failures.append("Refined mountain folder must contain three GLBs")
	for entry: Variant in raw.assets:
		if not entry is Dictionary:
			failures.append("Invalid refined mountain manifest entry")
			continue
		var id := str(entry.get("id",""))
		if id.is_empty() or id.get_file() != id:
			failures.append("Invalid mountain asset id: "+id)
			continue
		var path := MOUNTAIN_FOLDER+id+".glb"
		if mountain_entries.has(path): failures.append("Duplicate mountain manifest path: "+path)
		mountain_entries[path] = entry
		if path not in discovered: failures.append("Mountain manifest GLB is missing: "+path)
	for path in discovered:
		if not mountain_entries.has(path): failures.append("Unlisted mountain GLB: "+path)
		paths.append(path)
	var atlas_path := MOUNTAIN_FOLDER+"textures/mountain-albedo.png"
	if not FileAccess.file_exists(atlas_path) or not ResourceLoader.exists(atlas_path):
		failures.append("Missing mountain source atlas: "+atlas_path)
	else:
		var texture := load(atlas_path) as Texture2D
		if texture == null or texture.get_size() != Vector2(2048,2048): failures.append("Invalid mountain source atlas dimensions")

func inspect_aurora_material(mesh: Mesh, surface: int, report: Dictionary) -> void:
	var material := mesh.surface_get_material(surface)
	if material == null or not material.resource_name.begins_with("AuroraSharedAtlas"):
		failures.append(report.path+" missing AuroraSharedAtlas material")
		return
	var textures: Dictionary = {}
	if material is StandardMaterial3D:
		textures = {"albedo":material.albedo_texture,"orm":material.roughness_texture,"emission":material.emission_texture}
		if material.metallic_texture == null: failures.append(report.path+" missing metallic channel from ORM atlas")
	elif material is ORMMaterial3D:
		textures = {"albedo":material.albedo_texture,"orm":material.orm_texture,"emission":material.emission_texture}
	else:
		failures.append(report.path+" has an unsupported atlas material type")
		return
	var bindings: Dictionary = {}
	for channel: String in textures:
		var texture := textures[channel] as Texture2D
		if texture == null or texture.get_width() != 1024 or texture.get_height() != 1024:
			failures.append(report.path+" missing or invalid 1024px "+channel+" atlas")
		else:
			bindings[channel] = texture.resource_path
	report.materials.append({"name":material.resource_name,"textures":bindings})

func read_aurora_manifest(paths: Array) -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(AURORA_MANIFEST)) if FileAccess.file_exists(AURORA_MANIFEST) else null
	if not raw is Dictionary or not raw.get("assets") is Array:
		failures.append("Aurora manifest is missing or malformed")
		return
	aurora_manifest = raw
	var entries: Array = aurora_manifest.assets
	if entries.size() != 18: failures.append("Aurora manifest must list exactly 18 assets")
	var discovered: Array[String] = []
	for file in DirAccess.get_files_at(AURORA_FOLDER):
		if file.ends_with(".glb"): discovered.append(AURORA_FOLDER+file)
	if discovered.size() != 18: failures.append("Aurora model directory must contain exactly 18 GLBs")
	for entry: Variant in entries:
		if not entry is Dictionary:
			failures.append("Invalid Aurora manifest entry")
			continue
		var id := str(entry.get("id",""))
		if id.is_empty() or id.get_file() != id:
			failures.append("Invalid Aurora asset id: "+id)
			continue
		var path := AURORA_FOLDER+id+".glb"
		if aurora_entries.has(path): failures.append("Duplicate Aurora manifest path: "+path)
		aurora_entries[path] = entry
		if path not in discovered: failures.append("Aurora manifest GLB is missing: "+path)
	for path in discovered:
		if not aurora_entries.has(path): failures.append("Unlisted Aurora GLB: "+path)
		paths.append(path)
	for channel: String in ["albedo","orm","emission"]:
		var path := AURORA_FOLDER+"textures/aurora-"+channel+".png"
		if not FileAccess.file_exists(path) or not ResourceLoader.exists(path):
			failures.append("Missing Aurora source atlas: "+path)
		else:
			var texture := load(path) as Texture2D
			if texture == null or texture.get_size() != Vector2(1024,1024): failures.append("Invalid Aurora source atlas dimensions: "+path)

func _initialize() -> void:
	call_deferred("run")

func inspect_meshes(node: Node, report: Dictionary) -> void:
	if checking_mountains and node is CollisionObject3D: failures.append(report.path+" contains unintended decoration collision")
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		report.meshes += 1
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			if uv.size() != vertices.size(): failures.append(node.name + " missing UV")
			if checking_kit:
				var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
				if colors.size()!=vertices.size(): failures.append(node.name+" missing baked vertex shading")
			if checking_kit or checking_aurora or checking_mountains:
				for point in uv:
					if not point.is_finite() or point.x<0 or point.x>1 or point.y<0 or point.y>1:
						failures.append(node.name + " invalid atlas UV")
			for v in vertices:
				if not v.is_finite(): failures.append(node.name + " non-finite vertex")
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			report.triangles += (indices.size() if not indices.is_empty() else vertices.size()) / 3
			report.surfaces += 1
			if checking_aurora:
				if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES: failures.append(report.path+" must use triangle surfaces")
				inspect_aurora_material(mesh,surface,report)
			if checking_mountains:
				if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES: failures.append(report.path+" must use triangle surfaces")
				inspect_mountain_material(mesh,surface,report)
			if RenderingServer.has_method("mesh_get_surface"):
				var data: Dictionary = RenderingServer.call("mesh_get_surface", mesh.get_rid(), surface)
				if data.has("lods") and not data.lods.is_empty(): report.surfaces_with_lod += 1
	for child in node.get_children(): inspect_meshes(child, report)

func run() -> void:
	var paths := ["res://assets/garage_v2/comet-p1.glb", "res://assets/garage_v2/rover-a.glb", "res://assets/models/garage/workshop_v1.glb", "res://assets/models/garage/rover_v1.glb", "res://assets/models/comet_v04.glb", "res://assets/models/cloud_carnival/observatory_v04.glb", "res://assets/models/cloud_carnival/floating_island_v04.glb", "res://assets/models/cloud_carnival/cloud_v04.glb", "res://assets/models/cloud_carnival/bridge_arch_v04.glb"]
	for file in DirAccess.get_files_at("res://assets/models/cloud_refined"):
		if file.ends_with(".glb"): paths.append("res://assets/models/cloud_refined/"+file)
	read_aurora_manifest(paths)
	read_mountain_manifest(paths)
	for path in paths:
		checking_kit = "/cloud_refined/" in path
		checking_aurora = "/aurora_snowland/" in path
		checking_mountains = "/aurora_refined/" in path
		if not FileAccess.file_exists(path) or not ResourceLoader.exists(path):
			failures.append("Missing art asset: "+path)
			continue
		var scene := load(path) as PackedScene
		if scene == null:
			failures.append("Art asset failed to import: "+path)
			continue
		var instance: Node3D = scene.instantiate()
		root.add_child(instance)
		var report := {"path": path, "meshes": 0, "surfaces": 0, "triangles": 0, "surfaces_with_lod": 0, "source_bytes": FileAccess.open(path,FileAccess.READ).get_length(), "materials":[]}
		inspect_meshes(instance, report)
		if checking_kit:
			if report.meshes!=1 or report.surfaces!=1: failures.append(path+" must share one atlas surface")
			if report.triangles>32000 or report.source_bytes>2*1024*1024: failures.append(path+" exceeds cloud kit budget")
		if checking_aurora:
			if report.meshes != 1 or report.surfaces != 1: failures.append(path+" must be one mesh and one atlas surface")
			if report.triangles > 32000 or report.source_bytes > 2*1024*1024: failures.append(path+" exceeds Aurora kit budget")
			aurora_triangles += int(report.triangles)
			var entry: Dictionary = aurora_entries.get(path,{})
			if int(entry.get("triangles",-1)) != int(report.triangles): failures.append(path+" triangle count differs from manifest")
			if int(entry.get("surfaces",-1)) != int(report.surfaces): failures.append(path+" surface count differs from manifest")
			if int(entry.get("bytes",-1)) != int(report.source_bytes): failures.append(path+" file size differs from manifest")
		if checking_mountains:
			if report.meshes != 1 or report.surfaces != 1: failures.append(path+" must be one mesh and one atlas surface")
			if report.triangles > 32000 or report.source_bytes > 2*1024*1024: failures.append(path+" exceeds the refined mountain budget")
			mountain_triangles += int(report.triangles)
			var entry: Dictionary = mountain_entries.get(path,{})
			if int(entry.get("triangles",-1)) != int(report.triangles): failures.append(path+" triangle count differs from manifest")
			if int(entry.get("surfaces",-1)) != int(report.surfaces): failures.append(path+" surface count differs from manifest")
			if int(entry.get("bytes",-1)) != int(report.source_bytes): failures.append(path+" file size differs from manifest")
		if path.ends_with("rover-a.glb"):
			if report.surfaces > 14: failures.append("Rover A material surface budget exceeded (14)")
			if report.triangles > 70000: failures.append("Rover A geometry budget exceeded (70000)")
			if report.source_bytes > 3*1024*1024: failures.append("Rover A GLB budget exceeded (3 MiB)")
		if path.ends_with("comet_v04.glb") or path.ends_with("rover_v1.glb") or path.ends_with("rover-a.glb"):
			for name in ["Body", "FrontLeft", "FrontRight", "RearLeft", "RearRight", "ExhaustLeft", "ExhaustRight", "BoostSocket"]:
				if not instance.has_node(name): failures.append("Missing car node " + name)
			for name in ["FrontLeft", "FrontRight", "RearLeft", "RearRight"]:
				var axle := instance.get_node(name) as Node3D
				if axle.get_child_count() != 1 or not axle.get_child(0) is MeshInstance3D: failures.append("Wheel hierarchy " + name)
				if absf(axle.position.x) < 0.8 or absf(axle.position.z) < 0.8: failures.append("Wheel pivot " + name)
				if (name.begins_with("Front") and axle.position.z >= 0) or (name.ends_with("Left") and axle.position.x >= 0): failures.append("Wheel axes " + name)
		assets.append(report)
		instance.queue_free()
	await process_frame
	var file := FileAccess.open("res://docs/design/art-audit-v04.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"engine": Engine.get_version_info().string, "assets": assets, "failures": failures,"aurora_manifest":AURORA_MANIFEST,"aurora_assets":aurora_entries.size(),"aurora_triangles":aurora_triangles,"mountain_manifest":MOUNTAIN_MANIFEST,"mountain_assets":mountain_entries.size(),"mountain_triangles":mountain_triangles, "scope": "Imported geometry, UV, atlas bindings, manifest consistency and controller interface; not a mobile benchmark. Aurora keeps its original 1024px albedo/ORM/emission atlas family and adds one opaque 2048px albedo atlas for refined mountains."}, "\t"))
	file.close()
	print("ART AUDIT: %d assets, %d failures" % [assets.size(), failures.size()])
	for failure in failures: push_error(failure)
	quit(0 if failures.is_empty() else 1)
