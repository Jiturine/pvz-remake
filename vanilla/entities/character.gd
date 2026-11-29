class_name Character extends Entity
## 持续存在于战场、拥有阵营的角色基类

enum Faction {
	Plant,
	Zombie,
}

const LEFT := -1
const RIGHT := 1

signal direction_changed(direction: int)

## 完成基础放置和组件启用后触发，读档不触发
signal placement_finished

## 所属阵营
var faction: Faction

## 是否完成放置
var placed: bool = false

@export var body: EffectLayer

## 可选阴影节点。原版投篮车、冰车和僵王等实体明确不绘制阴影。
@export var shadow: Sprite2D

@export var animation_player: AnimationPlayer

@export var animation_tree: AnimationTree

## 当前逻辑朝向。直接赋值会刷新身体镜像并发出 [signal direction_changed]。
var direction: int:
	get:
		return _direction
	set(value):
		set_direction(value)

## 场景资源绘制时的原始朝向，用于判断身体是否需要镜像。
var reference_direction := RIGHT

## 是否根据逻辑朝向镜像 [member body]；不会翻转阴影和其他功能节点。
var mirror_visual := true

var _direction := RIGHT
var _visual_base_scale_x := 1.0
var _visual_base_scale_resolved := false

var _animation_timescale: float = 1.0
var _animation_timescale_modifiers: Dictionary[StringName, float] = {}

var animation_timescale: float:
	set(value):
		_animation_timescale = value
		_apply_animation_timescale()
	get:
		return _animation_timescale

func save() -> Dictionary:
	var data := super.save()
	data["faction"] = faction
	data["placed"] = placed
	data["direction"] = direction
	data["reference_direction"] = reference_direction
	data["mirror_visual"] = mirror_visual
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	faction = data.get("faction", faction)
	placed = data.get("placed", placed)
	if shadow:
		shadow.visible = placed
	if animation_player:
		animation_player.active = placed
	if animation_tree:
		animation_tree.active = placed
	reference_direction = _normalize_direction(data.get("reference_direction", reference_direction))
	mirror_visual = data.get("mirror_visual", mirror_visual)
	_direction = _normalize_direction(data.get("direction", _direction))
	_apply_visual_direction()

## 设置逻辑朝向；任何非负值都会规范为 [constant RIGHT]。
func set_direction(value: int) -> void:
	var normalized := _normalize_direction(value)
	if _direction == normalized:
		return
	_direction = normalized
	_apply_visual_direction()
	direction_changed.emit(_direction)

## 将以素材原始朝向定义的局部偏移转换为当前朝向的偏移。
func transform_local_offset(offset: Vector3) -> Vector3:
	var transformed := offset
	transformed.x *= get_mirror_sign()
	return transformed

## 返回当前朝向相对素材原始朝向的 X 轴符号。
func get_mirror_sign() -> float:
	return float(_direction * reference_direction)

func set_animation_timescale_modifier(modifier_id: StringName, value: float) -> void:
	_animation_timescale_modifiers[modifier_id] = value
	_apply_animation_timescale()

func remove_animation_timescale_modifier(modifier_id: StringName) -> void:
	if _animation_timescale_modifiers.erase(modifier_id):
		_apply_animation_timescale()

func get_effective_animation_timescale() -> float:
	var result := _animation_timescale
	for modifier in _animation_timescale_modifiers.values():
		result *= modifier
	return result

## 配置拿在手上的角色预览。具体植物可覆写以选择专用动画状态/帧。
func setup_preview() -> void:
	_prepare_preview()
	animation_tree.active = true
	animation_tree.advance(0.0)
	animation_player.active = false
	animation_tree.active = false

## 图鉴展示保持动画播放，不使用手持预览的定格流程。
func setup_almanac_preview() -> void:
	_prepare_preview()
	if animation_player:
		animation_player.active = true
	if animation_tree:
		animation_tree.active = true
		animation_tree.advance(0.0)


func _prepare_preview() -> void:
	placed = false
	if shadow:
		shadow.hide()
	for child in get_children():
		if child is Component:
			(child as Component).set_blocked(&"preview", true)

func place() -> void:
	placed = true
	if shadow:
		shadow.show()
	if animation_player:
		animation_player.active = true
	if animation_tree:
		animation_tree.active = true
		animation_tree.advance(0.0)
	for child in get_children():
		if child is Component:
			(child as Component).set_blocked(&"preview", false)
	placement_finished.emit()

func _apply_animation_timescale() -> void:
	if animation_tree:
		animation_tree.set("parameters/TimeScale/scale", get_effective_animation_timescale())

func _apply_visual_direction() -> void:
	if not mirror_visual or body == null:
		return
	if not _visual_base_scale_resolved:
		_visual_base_scale_x = body.scale.x
		_visual_base_scale_resolved = true
	body.scale.x = _visual_base_scale_x * get_mirror_sign()

func _normalize_direction(value: int) -> int:
	return LEFT if value < 0 else RIGHT
