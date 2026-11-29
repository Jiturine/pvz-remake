class_name Imitater extends Plant
## 模仿者

enum AnimationState {
	Idle,
	Explode
}

const LESS_WASHED_OUT_PLANTS: Array[StringName] = [
	&"hypno_shroom", &"squash", &"potato_mine", &"garlic", &"lilypad",
]

## 变身动画结束时触发，通知玩法组件替换植物。
signal animation_explode_end

## 变身动画播放到生成烟雾的位置时触发。
signal animation_morph_effect

## 模仿烟雾的生成位置，由场景中的 Marker2D 提供。
@export var morph_effect_marker: Marker2D

var animation_state := AnimationState.Idle

## 原版待机速率为 25～30 帧/秒；当前待机资源每帧间隔为 1/48 秒。
var idle_time_scale := 0.0

func _ready() -> void:
	if idle_time_scale <= 0.0:
		idle_time_scale = randf_range(25.0, 30.0) / 48.0
	_apply_idle_time_scale()

func save() -> Dictionary:
	var data := super.save()
	data["animation_state"] = animation_state
	data["idle_time_scale"] = idle_time_scale
	data["idle_position"] = animation_tree.get("parameters/StateMachine/Idle/Idle/current_position")
	if animation_state == AnimationState.Explode:
		data["morph_position"] = animation_tree.get("parameters/StateMachine/Explode/Explode/current_position")
	return data

func restore(data: Dictionary) -> void:
	super.restore(data)
	idle_time_scale = data.get("idle_time_scale", idle_time_scale)
	animation_state = data.get("animation_state", AnimationState.Idle)
	_apply_idle_time_scale()
	animation_tree.set(
		"parameters/StateMachine/Idle/IdleTimeSeek/seek_request",
		data.get("idle_position", 0.0)
	)
	if animation_state == AnimationState.Explode:
		animation_tree.set(
			"parameters/StateMachine/Explode/TimeSeek/seek_request",
			data.get("morph_position", 0.0)
		)

## 返回原版中使用较弱褪色滤镜的特殊植物。
static func uses_less_washed_out(entity_id: StringName) -> bool:
	return entity_id in LESS_WASHED_OUT_PLANTS

## 开始播放变身动画。
func play_morph_animation() -> void:
	animation_state = AnimationState.Explode
	animation_tree.set("parameters/StateMachine/Explode/TimeSeek/seek_request", 0.0)

## 由 Explode 动画结尾的方法轨道调用。
func _on_animation_explode_end() -> void:
	animation_explode_end.emit()

## 由 Explode 动画的方法轨道在变身烟雾出现时调用。
func _on_animation_morph_effect() -> void:
	animation_morph_effect.emit()

func _apply_idle_time_scale() -> void:
	animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
