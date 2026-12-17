@tool
class_name IconBaker
extends RefCounted
## Real transparent studio render; requires a graphics-backed viewport.
var error: String = ""

func bake(parent: Node, scene: PackedScene, output: String) -> bool:
	error = ""
	if DisplayServer.get_name() == "headless" or scene == null or not output.ends_with(".png"):
		error = "Icon baking requires a graphics display, scene and PNG output"
		return false
	var data: ItemRenderData = ItemRenderBaker.extract(scene)
	if data == null:
		error = "Unsupported visual for icon"
		return false
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(256, 256)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(viewport)
	var model: Node3D = scene.instantiate() as Node3D
	viewport.add_child(model)
	var bounds: AABB = ItemValidator.visual_bounds(data)
	model.position = -bounds.get_center()
	var camera: Camera3D = Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = bounds.size.length() * 1.15
	camera.position = Vector3(2, 1.5, 2.5) * maxf(0.1, bounds.size.length())
	camera.look_at(Vector3.ZERO)
	camera.current = true
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0, 0, 0, 0)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.85, 0.9)
	world.environment.ambient_light_energy = 0.4
	viewport.add_child(world)
	for index: int in range(3):
		var light: DirectionalLight3D = DirectionalLight3D.new()
		viewport.add_child(light)
		light.rotation_degrees = [Vector3(-40, -35, 0), Vector3(-20, 120, 0), Vector3(30, 160, 0)][index]
		light.light_energy = [1.0, 0.45, 0.6][index]
		light.light_color = Color(1.0, 0.9, 0.75) if index == 0 else Color(0.72, 0.85, 1.0)
	for frame: int in range(4):
		await parent.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	var saved: Error = image.save_png(output)
	viewport.queue_free()
	if saved != OK:
		error = "Could not save icon: " + error_string(saved)
	return saved == OK

func bake_and_assign(parent: Node, item: ItemDef, output: String) -> bool:
	if item == null or item.resource_path.is_empty():
		error = "Save the ItemDef before assigning an icon"
		return false
	if not await bake(parent, item.scene, output):
		return false
	var texture: ImageTexture = ImageTexture.create_from_image(Image.load_from_file(output))
	var texture_path: String = output.get_basename() + ".res"
	if ResourceSaver.save(texture, texture_path, ResourceSaver.FLAG_CHANGE_PATH | ResourceSaver.FLAG_COMPRESS) != OK:
		error = "Could not save generated icon Resource"
		return false
	texture.take_over_path(texture_path)
	item.icon = texture
	if ResourceSaver.save(item, item.resource_path) != OK:
		error = "Could not assign icon to ItemDef"
		return false
	return true
