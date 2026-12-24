class_name MeshKit
## Small helpers for building smooth meshes from code.


## Skins a grid of rows (equal-length arrays of points) with smooth normals.
## UVs are in metres along the rows and columns, so textures keep their scale.
static func skin(rows: Array, uvs: Array = []) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: int = rows[0].size()
	var down := PackedFloat32Array()
	down.resize(cols)
	for r in rows.size():
		var across := 0.0
		for c in cols:
			var p: Vector3 = rows[r][c]
			if c > 0:
				across += p.distance_to(rows[r][c - 1])
			if r > 0:
				down[c] += p.distance_to(rows[r - 1][c])
			st.set_uv(uvs[r][c] if uvs else Vector2(across, down[c]))
			st.add_vertex(p)
	for r in rows.size() - 1:
		for c in cols - 1:
			var i := r * cols + c
			for k: int in [i, i + cols, i + 1, i + 1, i + cols, i + cols + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


## A box with rounded edges.
static func rounded_box(size: Vector3, radius: float, segments := 4) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner := size * 0.5 - Vector3.ONE * radius
	var steps := PackedFloat32Array()
	for i in segments + 1:
		steps.append(-1.0 + float(i) / segments)
	for i in segments + 1:
		steps.append(float(i) / segments)
	var n := steps.size()
	var base := 0
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			for v in n:
				for u in n:
					var dir := Vector3.ZERO
					dir[axis] = side
					dir[(axis + 1) % 3] = tan(steps[u] * PI / 4.0)
					dir[(axis + 2) % 3] = tan(steps[v] * PI / 4.0)
					var centre := Vector3.ZERO
					centre[axis] = side * inner[axis]
					centre[(axis + 1) % 3] = inner[(axis + 1) % 3] * (-1.0 if u <= segments else 1.0)
					centre[(axis + 2) % 3] = inner[(axis + 2) % 3] * (-1.0 if v <= segments else 1.0)
					var normal := dir.normalized()
					var p := centre + normal * radius
					st.set_normal(normal)
					st.set_uv(Vector2(p[(axis + 1) % 3], p[(axis + 2) % 3]))
					st.add_vertex(p)
			for v in n - 1:
				for u in n - 1:
					var i := base + v * n + u
					var quad: Array = [i, i + n, i + 1, i + 1, i + n, i + n + 1]
					if side < 0.0:
						quad = [i, i + 1, i + n, i + 1, i + n + 1, i + n]
					for k: int in quad:
						st.add_index(k)
			base += n * n
	st.generate_tangents()
	return st.commit()


## A tube that follows a list of points. `radii` may hold one value or one per point.
## The cross-section is carried along from point to point, so the tube never twists.
static func tube(path: PackedVector3Array, radii: PackedFloat32Array, sides := 8) -> ArrayMesh:
	var rows := []
	var across := Vector3.ZERO
	for i in path.size():
		var ahead := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if i == 0:
			across = ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT)
		across = (across - ahead * across.dot(ahead)).normalized()
		var up := across.cross(ahead)
		var radius := radii[mini(i, radii.size() - 1)]
		var ring := PackedVector3Array()
		for k in sides + 1:
			var a := TAU * k / sides
			ring.append(path[i] + (across * cos(a) + up * sin(a)) * radius)
		rows.append(ring)
	return skin(rows)


static func flat(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> ArrayMesh:
	return skin([PackedVector3Array([a, b]), PackedVector3Array([d, c])],
			[PackedVector2Array([Vector2(0, 0), Vector2(1, 0)]), PackedVector2Array([Vector2(0, 1), Vector2(1, 1)])])


static func add(parent: Node3D, mesh: Mesh, material: Material, at := Transform3D.IDENTITY, layer := 1, shadows := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transform = at
	node.layers = layer
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func scatter(parent: Node3D, mesh: Mesh, material: Material, places: Array, shadows := true) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
