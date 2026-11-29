class_name Spikerock extends Plant
## 地刺王

enum AnimationState { 
    Idle, Attack 
}

signal attack_animation_trigger
    
signal attack_animation_end

## 当前主动画状态，供 AnimationTree 的状态转换表达式读取。
var animation_state := AnimationState.Idle

var idle_time_scale := 0.0

## 第二根大尖刺，用于第一损伤阶段。
@export var damage_spike_two: CanvasItem

## 第三根大尖刺，用于第二损伤阶段。
@export var damage_spike_three: CanvasItem


func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()


func save() -> Dictionary:
    var result := super.save()
    result["idle_time_scale"] = idle_time_scale
    result["animation_state"] = animation_state
    if animation_tree and animation_tree.active:
        result["idle_position"] = animation_tree.get("parameters/StateMachine/Idle/Idle/current_position")
        result["attack_position"] = animation_tree.get("parameters/StateMachine/Attack/Attack/current_position")
    return result

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()
    animation_state = data.get("animation_state", AnimationState.Idle)
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeSeek/seek_request", data.get("idle_position", 0.0))
    if animation_state == AnimationState.Attack:
        animation_tree.set("parameters/StateMachine/Attack/TimeSeek/seek_request", data.get("attack_position", 0.0))

## 进入攻击状态并从攻击动画开头播放。
func play_attack_animation() -> void:
    animation_tree.set("parameters/StateMachine/Attack/TimeSeek/seek_request", 0.0)
    animation_state = AnimationState.Attack

## 返回待机状态。
func play_idle_animation() -> void:
    animation_state = AnimationState.Idle
    
func _on_attack_animation_trigger():
    attack_animation_trigger.emit()
    
func _on_attack_animation_end():
    play_idle_animation()
    attack_animation_end.emit()

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
