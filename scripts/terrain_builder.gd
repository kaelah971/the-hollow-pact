class_name TerrainBuilder
## Builds a tiled terrain mesh (so lights and frustum culling only touch nearby tiles) plus one
## HeightMapShape3D collider. Normals come from the height function, so tiles have no seams.

static func build(parent: Node3D, ext: float, grid: float, tile_cells: int, height_fn: Callable, color_fn: Callable, material: Material) -> void:
	var n := int(ext * 2 / grid) + 1
	var heights := PackedFloat32Array(); heights.resize(n * n)
	var colors := PackedColorArray(); colors.resize(n * n)
	for iz in n:
		for ix in n:
			var x := -ext + ix * grid; var z := -ext + iz * grid
			heights[iz * n + ix] = height_fn.call(x, z)
			colors[iz * n + ix] = color_fn.call(x, z)
	var holder := Node3D.new(); holder.name = "Terrain"; parent.add_child(holder)
	var tiles := int(ceil(float(n - 1) / tile_cells))
	for tz in tiles:
		for tx in tiles:
			var x0 := tx * tile_cells; var z0 := tz * tile_cells
			var x1 := mini(x0 + tile_cells, n - 1); var z1 := mini(z0 + tile_cells, n - 1)
			var w := x1 - x0 + 1
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for iz in range(z0, z1 + 1):
				for ix in range(x0, x1 + 1):
					var x := -ext + ix * grid; var z := -ext + iz * grid
					var hl := heights[iz * n + maxi(ix - 1, 0)]; var hr := heights[iz * n + mini(ix + 1, n - 1)]
					var hd := heights[maxi(iz - 1, 0) * n + ix]; var hu := heights[mini(iz + 1, n - 1) * n + ix]
					st.set_normal(Vector3(hl - hr, 2.0 * grid, hd - hu).normalized())
					st.set_color(colors[iz * n + ix])
					st.set_uv(Vector2(x, z) * 0.25)
					st.add_vertex(Vector3(x, heights[iz * n + ix], z))
			for iz in z1 - z0:
				for ix in x1 - x0:
					var a := iz * w + ix
					st.add_index(a); st.add_index(a + 1); st.add_index(a + w)
					st.add_index(a + 1); st.add_index(a + w + 1); st.add_index(a + w)
			var mi := MeshInstance3D.new()
			mi.name = "Tile_%d_%d" % [tx, tz]
			mi.mesh = st.commit()
			mi.material_override = material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
	var body := StaticBody3D.new(); body.name = "TerrainBody"
	body.collision_layer = Layers.WORLD; body.collision_mask = 0
	var shape := HeightMapShape3D.new()
	shape.map_width = n; shape.map_depth = n; shape.map_data = heights
	var cs := CollisionShape3D.new(); cs.shape = shape
	cs.scale = Vector3(grid, 1, grid)
	body.add_child(cs); parent.add_child(body)
