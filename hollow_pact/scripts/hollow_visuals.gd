class_name HollowVisuals
extends RefCounted
## Phase 2 Asset Replacement Loader for The Hollow Pact.
## Mounts real 3D .glb/.scn/.res models inside an entity's child `VisualMesh` node,
## auto-fitting bounds to exact gameplay scale so colliders and logic stay untouched.

static var _scene_cache: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

static func _load_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var res := load(path)
	if res is PackedScene:
		_scene_cache[path] = res
		return res
	return null

static func compute_mesh_aabb(root: Node3D) -> AABB:
	var combined := AABB()
	var has_any := false
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			var local_aabb := mi.mesh.get_aabb()
			var xf := _relative_transform(root, mi)
			var transformed := _transform_aabb(local_aabb, xf)
			if not has_any:
				combined = transformed
				has_any = true
			else:
				combined = combined.merge(transformed)
	return combined

static func _relative_transform(ancestor: Node3D, node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

static func _transform_aabb(aabb: AABB, xf: Transform3D) -> AABB:
	var p := aabb.position
	var s := aabb.size
	var corners := [
		Vector3(p.x, p.y, p.z),
		Vector3(p.x + s.x, p.y, p.z),
		Vector3(p.x, p.y + s.y, p.z),
		Vector3(p.x, p.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z),
		Vector3(p.x + s.x, p.y, p.z + s.z),
		Vector3(p.x, p.y + s.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z + s.z),
	]
	var out := AABB(xf * corners[0], Vector3.ZERO)
	for i in range(1, corners.size()):
		out = out.expand(xf * corners[i])
	return out

## Mounts a PackedScene (.glb/.scn) inside `visual_mesh`, fitted along `fit_axis` (0=X, 1=Y, 2=Z, -1=max extent),
## centered in XZ and grounded at y = 0.0 + offset. Returns the wrapper Node3D or null if unavailable.
static func mount_scene(
	visual_mesh: Node3D,
	res_path: String,
	target_size: float,
	fit_axis: int = 1,
	yaw_deg: float = 0.0,
	offset: Vector3 = Vector3.ZERO
) -> Node3D:
	var packed := _load_scene(res_path)
	if packed == null or visual_mesh == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null

	var holder := Node3D.new()
	holder.name = "Model3D"
	holder.add_child(inst)
	visual_mesh.add_child(holder)

	var aabb := compute_mesh_aabb(inst)
	if aabb.size.length() > 0.0001:
		var ref_dim := aabb.size.y
		if fit_axis == 0:
			ref_dim = aabb.size.x
		elif fit_axis == 2:
			ref_dim = aabb.size.z
		elif fit_axis < 0:
			ref_dim = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		if ref_dim > 0.0001:
			var sc := target_size / ref_dim
			inst.scale *= sc
			var center_xz := aabb.position + aabb.size * 0.5
			inst.position = Vector3(-center_xz.x * sc, -aabb.position.y * sc, -center_xz.z * sc)

	holder.rotation_degrees.y = yaw_deg
	holder.position = offset
	return holder

## Mounts a PackedScene (.glb/.scn) stretched non-uniformly to fit exact `target_box` dimensions, grounded at y = 0.
static func mount_scene_box(
	visual_mesh: Node3D,
	res_path: String,
	target_box: Vector3,
	yaw_deg: float = 0.0,
	offset: Vector3 = Vector3.ZERO
) -> Node3D:
	var packed := _load_scene(res_path)
	if packed == null or visual_mesh == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null

	var holder := Node3D.new()
	holder.name = "Model3D"
	holder.add_child(inst)
	visual_mesh.add_child(holder)

	var aabb := compute_mesh_aabb(inst)
	if aabb.size.x > 0.0001 and aabb.size.y > 0.0001 and aabb.size.z > 0.0001:
		var want_x_wider := target_box.x >= target_box.z
		var mesh_x_wider := aabb.size.x >= aabb.size.z
		var auto_rot := 0.0
		var eff_w := target_box.x
		var eff_d := target_box.z
		if want_x_wider != mesh_x_wider:
			auto_rot = 90.0
			eff_w = target_box.z
			eff_d = target_box.x
		var sx := eff_w / aabb.size.x
		var sy := target_box.y / aabb.size.y
		var sz := eff_d / aabb.size.z
		inst.scale = Vector3(inst.scale.x * sx, inst.scale.y * sy, inst.scale.z * sz)
		var c := aabb.position + aabb.size * 0.5
		inst.position = Vector3(-c.x * sx, -aabb.position.y * sy, -c.z * sz)
		holder.rotation_degrees.y = yaw_deg + auto_rot
	else:
		holder.rotation_degrees.y = yaw_deg

	holder.position = offset
	return holder

## Mounts a Mesh resource (.res) fitted to exact `target_box` (auto-rotates 90 deg if thin axis is X instead of Z).
static func mount_mesh_res_box(
	visual_mesh: Node3D,
	mesh_path: String,
	tex_path: String,
	target_box: Vector3,
	offset: Vector3 = Vector3.ZERO,
	tint: Color = Color.WHITE
) -> Node3D:
	if visual_mesh == null or not ResourceLoader.exists(mesh_path):
		return null
	var mesh: Mesh = _mesh_cache.get(mesh_path, null)
	if mesh == null:
		var loaded := load(mesh_path)
		if not (loaded is Mesh):
			return null
		mesh = loaded
		_mesh_cache[mesh_path] = mesh

	var mi := MeshInstance3D.new()
	mi.name = "ResMesh"
	mi.mesh = mesh

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.85
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		var tex: Texture2D = _tex_cache.get(tex_path, null)
		if tex == null:
			var tl := load(tex_path)
			if tl is Texture2D:
				tex = tl
				_tex_cache[tex_path] = tex
		if tex != null:
			mat.albedo_texture = tex
	mi.material_override = mat

	var holder := Node3D.new()
	holder.name = "Model3D"
	holder.add_child(mi)
	visual_mesh.add_child(holder)

	var aabb := mesh.get_aabb()
	if aabb.size.x > 0.0001 and aabb.size.y > 0.0001 and aabb.size.z > 0.0001:
		var want_x_wider := target_box.x >= target_box.z
		var mesh_x_wider := aabb.size.x >= aabb.size.z
		var rot_y := 0.0
		var eff_w := target_box.x
		var eff_d := target_box.z
		if want_x_wider != mesh_x_wider:
			rot_y = 90.0
			eff_w = target_box.z
			eff_d = target_box.x
		var sx := eff_w / aabb.size.x
		var sy := target_box.y / aabb.size.y
		var sz := eff_d / aabb.size.z
		mi.scale = Vector3(sx, sy, sz)
		var c := aabb.position + aabb.size * 0.5
		mi.position = Vector3(-c.x * sx, -aabb.position.y * sy, -c.z * sz)
		holder.rotation_degrees.y = rot_y

	holder.position = offset
	return holder

## Adds emissive glow to all mesh materials under `root` while preserving albedo textures.
static func add_emissive_glow(root: Node, col: Color, energy: float = 0.85) -> void:
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var mat := mi.get_active_material(0)
			if mat is StandardMaterial3D:
				var dup := mat.duplicate() as StandardMaterial3D
				dup.emission_enabled = true
				dup.emission = col
				dup.emission_energy_multiplier = energy
				mi.material_override = dup
			else:
				var smat := StandardMaterial3D.new()
				smat.albedo_color = col
				smat.emission_enabled = true
				smat.emission = col
				smat.emission_energy_multiplier = energy
				mi.material_override = smat

## Mounts a Mesh resource (.res) with optional albedo texture inside `visual_mesh`.
static func mount_mesh_res(
	visual_mesh: Node3D,
	mesh_path: String,
	tex_path: String,
	target_size: float,
	fit_axis: int = 1,
	yaw_deg: float = 0.0,
	offset: Vector3 = Vector3.ZERO,
	tint: Color = Color.WHITE
) -> Node3D:
	if visual_mesh == null or not ResourceLoader.exists(mesh_path):
		return null
	var mesh: Mesh = _mesh_cache.get(mesh_path, null)
	if mesh == null:
		var loaded := load(mesh_path)
		if not (loaded is Mesh):
			return null
		mesh = loaded
		_mesh_cache[mesh_path] = mesh

	var mi := MeshInstance3D.new()
	mi.name = "ResMesh"
	mi.mesh = mesh

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.85
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		var tex: Texture2D = _tex_cache.get(tex_path, null)
		if tex == null:
			var tl := load(tex_path)
			if tl is Texture2D:
				tex = tl
				_tex_cache[tex_path] = tex
		if tex != null:
			mat.albedo_texture = tex
	mi.material_override = mat

	var holder := Node3D.new()
	holder.name = "Model3D"
	holder.add_child(mi)
	visual_mesh.add_child(holder)

	var aabb := mesh.get_aabb()
	if aabb.size.length() > 0.0001:
		var ref_dim := aabb.size[fit_axis] if fit_axis >= 0 and fit_axis <= 2 else maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		if ref_dim > 0.0001:
			var sc := target_size / ref_dim
			mi.scale = Vector3.ONE * sc
			var c := aabb.position + aabb.size * 0.5
			mi.position = Vector3(-c.x * sc, -aabb.position.y * sc, -c.z * sc)

	holder.rotation_degrees.y = yaw_deg
	holder.position = offset
	return holder

## Finds the first AnimationPlayer under a mounted 3D model and configures its main animation to loop.
static func setup_looping_anim(model_root: Node) -> AnimationPlayer:
	if model_root == null:
		return null
	var ap := model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return null
	var anims := ap.get_animation_list()
	if anims.is_empty():
		return ap
	var clip_name := anims[0]
	for a in anims:
		if String(a).to_lower().contains("walk") or String(a).to_lower().contains("mixamo"):
			clip_name = a
			break
	var anim := ap.get_animation(clip_name)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	ap.play(clip_name)
	return ap

## Applies a subtle color multiply tint to all mesh materials under `root` (allocation-free after first call).
static func tint_model(root: Node, col: Color) -> void:
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.has_meta("_hp_tint_mat") and mi.material_override is StandardMaterial3D:
				(mi.material_override as StandardMaterial3D).albedo_color = col
				continue
			var mat := mi.get_active_material(0)
			if mat is StandardMaterial3D:
				var dup := mat.duplicate() as StandardMaterial3D
				dup.albedo_color = col
				mi.material_override = dup
				mi.set_meta("_hp_tint_mat", true)

static func clear_primitive_meshes(visual_mesh: Node3D) -> void:
	if visual_mesh == null:
		return
	for c in visual_mesh.get_children():
		if c is MeshInstance3D and c.name != "HighlightOutline":
			c.visible = false

## Enables crisp Alpha Scissor + sunlit BotW translucent backlight on imported leaf-card foliage!
static func fix_foliage_alpha_scissor(root: Node) -> void:
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(si)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					if sm.resource_name.contains("Leaf") or mi.name.contains("Leaf") or mi.name.contains("Leaves"):
						var dup := sm.duplicate() as StandardMaterial3D
						dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						dup.alpha_scissor_threshold = 0.42
						dup.cull_mode = BaseMaterial3D.CULL_DISABLED
						dup.backlight_enabled = true
						dup.backlight = Color(0.55, 0.72, 0.18)
						dup.roughness = 0.80
						mi.set_surface_override_material(si, dup)
