@tool
class_name ItemRenderBaker
extends RefCounted

static func extract(scene: PackedScene) -> ItemRenderData:
	var root: Node = scene.instantiate()
	var data: ItemRenderData = ItemRenderData.new()
	data.source_scene = scene.resource_path
	var supported: bool = _visit(root, Transform3D.IDENTITY, data)
	root.free()
	return data if supported and data.valid() else null

static func _visit(node: Node, parent: Transform3D, data: ItemRenderData) -> bool:
	# Static visuals only: no hidden live viewports, skeletons, scripts or animations.
	if node.get_script() != null or not node is Node3D or node is CollisionObject3D or node is Skeleton3D:
		return false
	var pose: Transform3D = parent * (node as Node3D).transform
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh == null or instance.skin != null:
			return false
		var mesh: Mesh = instance.mesh.duplicate() as Mesh
		for surface: int in range(mesh.get_surface_count()):
			mesh.surface_set_material(surface, instance.get_active_material(surface))
		data.meshes.append(mesh)
		data.transforms.append(pose)
		data.materials.append(instance.material_override)
	for child: Node in node.get_children():
		if not _visit(child, pose, data):
			return false
	return true
