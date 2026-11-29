class_name EffectLayer extends Node2D
## 对视觉子树应用颜色混合和画布底部裁剪，不判断实体类型、环境或玩法阶段。

const MAX_MIX_LAYERS := 8

## 默认为自身子树；也可以指向场景中不能改父节点的既有动画节点。
## 可用于共享动画层级中的独立视觉组。
@export var visual_root: Node2D

## 场景中的独立材质子资源，勾选 Local To Scene；由 Godot 隔离实体实例。
@export var effect_material: ShaderMaterial

## 不参与主体颜色效果的子树；与主体共用材质，通过贴图实例参数豁免颜色。
@export var color_excluded_roots: Array[Node] = []

## 不参与底部裁剪的子树；这些节点仍可继承主体颜色效果。
@export var clip_excluded_roots: Array[Node] = []

# multiply/add 可交换，合并为单值
var color_multiply: Dictionary[StringName, Color] = {}
var color_add: Dictionary[StringName, Color] = {}

## texture_add 模拟额外的 GL_SRC_ALPHA, GL_ONE 贴图加法通道：dest + texel * color。
var color_texture_add: Dictionary[StringName, Color] = {}

# mix 不可交换，每层独立 → color = mix(color, mix_color, mix_color.a)
var color_mix: Dictionary[StringName, Color] = {}
var _mix_keys: Array[StringName] = []

var _bottom_clip_enabled := false
var _bottom_clip_global_y := 0.0
var _washed_out_strength := 0.0
var _washed_out_less := false


func _ready() -> void:
	refresh_visuals()

## 更新视觉根节点、排除配置或动态添加子节点后，重新应用现有表现。
func refresh_visuals() -> void:
	assert(effect_material != null, "EffectLayer 需要在场景中配置 effect_material。")
	_apply_blend_material()
	_walk_set_bottom_clip(visual_root if visual_root else self, _bottom_clip_enabled, _bottom_clip_global_y)

## 使用画布全局 Y 坐标中的水平线裁掉主体下半部分。
## 调用方负责计算裁剪线；已有自定义材质的贴图需支持底部裁剪实例参数。
func set_bottom_clip(global_y: float) -> void:
	if _bottom_clip_enabled and _bottom_clip_global_y == global_y:
		return
	_bottom_clip_enabled = true
	_bottom_clip_global_y = global_y
	_walk_set_bottom_clip(visual_root if visual_root else self, true, global_y)

func clear_bottom_clip() -> void:
	if not _bottom_clip_enabled:
		return
	_bottom_clip_enabled = false
	_walk_set_bottom_clip(visual_root if visual_root else self, false, 0.0)


## 动态设置节点子树是否绕过底部裁剪。
func set_clip_excluded(root: Node, excluded: bool) -> void:
	if excluded == clip_excluded_roots.has(root):
		return
	if excluded:
		clip_excluded_roots.append(root)
	else:
		clip_excluded_roots.erase(root)
	# 从视觉根刷新，确保父节点的豁免仍覆盖整个子树。
	_walk_set_bottom_clip(visual_root if visual_root else self, _bottom_clip_enabled, _bottom_clip_global_y)


func set_blend_multiply(color_name: StringName, c: Color):
	if color_multiply.get(color_name) == c:
		return
	color_multiply[color_name] = c
	_rebuild_blend()


func set_blend_add(color_name: StringName, c: Color):
	if color_add.get(color_name) == c:
		return
	color_add[color_name] = c
	_rebuild_blend()


func set_blend_texture_add(color_name: StringName, c: Color):
	if color_texture_add.get(color_name) == c:
		return
	color_texture_add[color_name] = c
	_rebuild_blend()


func set_blend_mix(color_name: StringName, c: Color):
	if color_mix.get(color_name) == c:
		return
	if not color_mix.has(color_name):
		_mix_keys.append(color_name)
	color_mix[color_name] = c
	_rebuild_blend()


func remove_blend_multiply(color_name: StringName):
	if not color_multiply.has(color_name):
		return
	color_multiply.erase(color_name)
	_rebuild_blend()


func remove_blend_add(color_name: StringName):
	if not color_add.has(color_name):
		return
	color_add.erase(color_name)
	_rebuild_blend()


func remove_blend_texture_add(color_name: StringName):
	if not color_texture_add.has(color_name):
		return
	color_texture_add.erase(color_name)
	_rebuild_blend()


func remove_blend_mix(color_name: StringName):
	if not color_mix.has(color_name):
		return
	color_mix.erase(color_name)
	_mix_keys.erase(color_name)
	_rebuild_blend()


## 设置褪色滤镜强度；less 选择较轻的亮度和饱和度变化。
func set_washed_out(strength: float, less: bool = false) -> void:
	_washed_out_strength = clampf(strength, 0.0, 1.0)
	_washed_out_less = less
	_rebuild_blend()


func _apply_blend_material():
	var root := visual_root if visual_root else self
	_walk_apply_blend(root, visual_root != null, true)


func _walk_apply_blend(node: Node, force: bool, color_enabled: bool):
	color_enabled = color_enabled and node not in color_excluded_roots
	if node is Sprite2D:
		if force or node.material == null:
			node.material = effect_material
		node.set_instance_shader_parameter(&"color_effect_enabled", color_enabled)
	for child in node.get_children():
		_walk_apply_blend(child, force, color_enabled)


func _rebuild_blend():
	var mat := effect_material

	var mult := Color.WHITE
	for c in color_multiply.values():
		mult *= c

	var add := Color(0, 0, 0, 0)
	for c in color_add.values():
		add += c
	var texture_add := Color(0, 0, 0, 0)
	for c in color_texture_add.values():
		texture_add += c

	mat.set_shader_parameter("blend_multiply", mult)
	mat.set_shader_parameter("blend_add", add)
	mat.set_shader_parameter("blend_texture_add", texture_add)
	mat.set_shader_parameter("washed_out_strength", _washed_out_strength)
	mat.set_shader_parameter("washed_out_luminosity", 1.2 if _washed_out_less else 1.8)
	mat.set_shader_parameter("washed_out_saturation", 0.3 if _washed_out_less else 0.2)

	for i in range(MAX_MIX_LAYERS):
		if i < _mix_keys.size():
			mat.set_shader_parameter("blend_mix_%d" % i, color_mix[_mix_keys[i]])
		else:
			mat.set_shader_parameter("blend_mix_%d" % i, Color(0, 0, 0, 0))


func _walk_set_bottom_clip(node: Node, enabled: bool, global_y: float) -> void:
	enabled = enabled and node not in clip_excluded_roots
	if node is Sprite2D:
		node.set_instance_shader_parameter(&"bottom_clip_enabled", enabled)
		node.set_instance_shader_parameter(&"bottom_clip_global_y", global_y)
	for child in node.get_children():
		_walk_set_bottom_clip(child, enabled, global_y)
