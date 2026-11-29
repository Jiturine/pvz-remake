class_name SceneManager extends Node
## 用于场景切换的管理器

var scene_dict: Dictionary[StringName, PackedScene]

func register_scene(scene_name: StringName, scene: PackedScene):
	if scene_dict.has(scene_name):
		push_warning("Scene name %s already registered!" % scene_name)
	scene_dict[scene_name] = scene

## 更换场景
func change_scene(scene_name: StringName) -> bool:
	if not scene_dict.has(scene_name):
		push_error("SceneManager: 未注册场景 '%s'。" % scene_name)
		return false
	return get_tree().change_scene_to_packed(scene_dict[scene_name]) == OK


## 实例化带初始化数据的场景，并替换当前主场景。
## 数据会在节点入树前传给 setup()
func change_scene_with_data(scene_name: StringName, data: Dictionary) -> Node:
	if not scene_dict.has(scene_name):
		push_error("SceneManager: 未注册场景 '%s'。" % scene_name)
		return null
	var next_scene := scene_dict[scene_name].instantiate()
	if next_scene.has_method(&"setup"):
		next_scene.call(&"setup", data)
	var tree := get_tree()
	var previous_scene := tree.current_scene
	if previous_scene:
		tree.root.remove_child(previous_scene)
		previous_scene.queue_free()
	# 入树后、_ready 前指定主场景，使初始化时的全局查询立即有效。
	next_scene.tree_entered.connect(func(): tree.current_scene = next_scene, CONNECT_ONE_SHOT)
	tree.root.add_child(next_scene)
	return next_scene
	
