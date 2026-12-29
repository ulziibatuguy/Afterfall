class_name Build
extends RefCounted
## Helpers for textured 3D structures at a fixed 64 texels per metre.

static var mats := {}

static func mat(tex: String, tint := Color.WHITE, world := true) -> StandardMaterial3D:
	var key := "%s %s %s" % [tex, tint, world]
	if not mats.has(key):
		var m := StandardMaterial3D.new()
		if tex != "":
			m.albedo_texture = load("res://assets/textures/%s.png" % tex)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = world
			m.uv1_scale = Vector3.ONE * 0.5
		m.albedo_color = tint
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		mats[key] = m
	return mats[key]

static func box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, solid := false, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
	return mi

static func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	mesh.material = material
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

## Fuses the static primitive meshes under a node by material to save draw calls.
## Collision bodies stay where they are.
static func merge(root: Node3D) -> void:
	var groups := {}
	var doomed: Array[MeshInstance3D] = []
	for child in root.get_children():
		# quads are glows that face the camera and may be removed later: leave them alone
		if not child is MeshInstance3D or not child.mesh is PrimitiveMesh or child.mesh is QuadMesh:
			continue
		var m: Material = child.mesh.material
		if m == null:
			continue
		if not groups.has(m):
			groups[m] = SurfaceTool.new()
		groups[m].append_from(child.mesh, 0, child.transform)
		doomed.append(child)
	for m in groups:
		var mi := MeshInstance3D.new()
		mi.mesh = groups[m].commit()
		mi.mesh.surface_set_material(0, m)
		root.add_child(mi)
	for d in doomed:
		if d.get_child_count() == 0:
			root.remove_child(d)
			d.free()
		else:
			d.mesh = null
