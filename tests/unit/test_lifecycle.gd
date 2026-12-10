extends GutTest

func test_foundation_enters_tree_and_initializes() -> void:
	var scene: PackedScene = load("res://scenes/main/foundation.tscn")
	var instance: FoundationShell = scene.instantiate() as FoundationShell
	add_child_autofree(instance)
	assert_true(instance.is_node_ready())
	assert_true(instance.initialized)
