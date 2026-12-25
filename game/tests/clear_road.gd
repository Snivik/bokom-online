extends Check
## Does anything stand on a road between 0.4 and 2.6 m above it? Needs a window,
## because without one the engine forgets where scattered objects are:
##   godot --path game -s res://tests/clear_road.gd -- estate
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var plan := TownPlan.of(args[0] if args else GameMap.DEFAULT)
	await process_frame
	var town := Town.new(plan); root.add_child(town)
	await town.build(func(_s): pass)
	var bad := {}
	for node in town.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null; var places := []
		if node is MeshInstance3D: mesh = node.mesh; places = [node.global_transform]
		elif node is MultiMeshInstance3D:
			mesh = node.multimesh.mesh
			for i in node.multimesh.instance_count: places.append(node.global_transform * node.multimesh.get_instance_transform(i))
		var look: Material = node.material_override if node.material_override else mesh.surface_get_material(0) if mesh and mesh.get_surface_count() else null
		var shader: String = look.shader.resource_path.get_file().get_basename() if look is ShaderMaterial else ""
		if not mesh or shader.begins_with("ground") or shader == "halo": continue # a halo is only light
		if mesh.get_aabb().size.length() > 600.0: continue
		# Walls that hold up the land stand right beside a sunken lane; places_test measures those.
		var may := 0.75 if shader.begins_with("kit_edge") or shader.begins_with("kit_mark") else 0.35
		var points := PackedVector3Array()
		var faces := mesh.get_faces()
		var hop := maxi(3, int(faces.size() / 3 / 220) * 3)
		for i in range(0, faces.size(), hop):
			for k in 3:
				points.append(faces[i + k]); points.append(faces[i + k].lerp(faces[i + (k + 1) % 3], 0.5)); 
			points.append((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0)
		for place: Transform3D in places:
			for p in points:
				var w := place * p
				var above := w.y - plan.height(Vector2(w.x, w.z))
				if above > 0.4 and above < 2.6 and plan.edge(Vector2(w.x, w.z)) < -may:
					var name := "%s %s, size %s" % [node.name if not node.name.begins_with("@") else "", shader if shader else str(look), mesh.get_aabb().size.snapped(Vector3.ONE * 0.1)]
					bad[name] = bad.get(name, []) + ["%s, %.1f m from the edge, %.1f above" % [Vector2(w.x, w.z).round(), -plan.edge(Vector2(w.x, w.z)), above]] if bad.get(name, []).size() < 6 else bad[name]
					break
	for b in bad: print(b, " ", bad[b])
	check(bad.is_empty(), "nothing stands on a road %s" % [bad.keys() if bad else ""])
	town.queue_free()
	await process_frame
	done()
