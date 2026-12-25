extends Check
## Does anything between 0.4 and 2.6 m high stand on a road? Needs a window,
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
		if not mesh or (node.material_override is ShaderMaterial and node.material_override.shader.resource_path.ends_with("ground.gdshader")): continue
		if mesh.get_aabb().size.length() > 600.0: continue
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
				if w.y > 0.4 and w.y < 2.6 and plan.edge(Vector2(w.x, w.z)) < -0.35:
					var name := "%s %s" % [node.get_parent().name if node.name.begins_with("@") else node.name, (node.material_override if node.material_override else mesh.surface_get_material(0))]
					name = name.left(60) + " size " + str(mesh.get_aabb().size.snapped(Vector3.ONE * 0.1))
					bad[name] = bad.get(name, []) + [Vector2(w.x, w.z).round()] if bad.get(name, []).size() < 6 else bad[name]
					break
	for b in bad: print(b, " ", bad[b])
	check(bad.is_empty(), "nothing stands on a road %s" % [bad.keys() if bad else ""])
	town.queue_free()
	await process_frame
	done()
