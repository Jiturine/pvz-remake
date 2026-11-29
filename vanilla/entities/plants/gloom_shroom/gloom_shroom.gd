class_name GloomShroom extends Plant
## 忧郁菇

enum AnimationState { 
    Idle,
    Shooting 
}

## 攻击动画产生烟雾的时刻
signal animation_shoot_cloud

## 攻击动画造成伤害的时刻
signal animation_shoot_damage

## 云雾粒子的生成锚点。
@export var gloom_cloud_marker: Marker2D

var idle_time_scale := 0.0

var animation_state := AnimationState.Idle

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    _apply_idle_time_scale()
    _apply_sleep_state()
    
func save() -> Dictionary:
    var data := super.save()
    data["idle_time_scale"] = idle_time_scale
    data["animation_state"] = animation_state
    if animation_tree.active:
        var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
        data["is_shooting"] = playback.get_current_node() == &"Shooting"
        var idle_name := &"Sleep" if is_sleeping else &"Idle"
        data["idle_position"] = animation_tree.get(
            "parameters/StateMachine/Idle/%s/current_position" % idle_name)
        if data["is_shooting"]:
            data["shooting_position"] = animation_tree.get(
                "parameters/StateMachine/Shooting/Shooting/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    _apply_idle_time_scale()
    animation_state = data.get("animation_state", AnimationState.Idle)
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    playback.start(&"Idle", true)
    var idle_name := &"Sleep" if is_sleeping else &"Idle"
    animation_tree.set("parameters/StateMachine/Idle/%sTimeSeek/seek_request" % idle_name,
        data.get("idle_position", 0.0))
    if data.get("is_shooting", false):
        animation_tree.set("parameters/StateMachine/Shooting/TimeSeek/seek_request",
            data.get("shooting_position", 0.0))
        animation_state = AnimationState.Shooting

func play_shoot_animation() -> void:
    if not is_sleeping:
        animation_tree.set("parameters/StateMachine/Shooting/TimeSeek/seek_request", 0.0)
        animation_state = AnimationState.Shooting

func start_wakeup_animation() -> void:
    play_wakeup_animation("parameters/StateMachine/Idle/Transition/transition_request",
        "parameters/StateMachine/Idle/WakeupOneShot/request")

func set_environment_sleeping(value: bool) -> void:
    is_sleeping = value
    _apply_sleep_state()

func _apply_sleep_state() -> void:
    animation_tree.set("parameters/StateMachine/Idle/Transition/transition_request",
        "sleep" if is_sleeping else "idle")

func _apply_idle_time_scale() -> void:
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)

func _on_animation_shoot_cloud() -> void:
    animation_shoot_cloud.emit()

func _on_animation_shoot_damage() -> void:
    animation_shoot_damage.emit()

func _on_animation_shoot_end() -> void:
    animation_state = AnimationState.Idle
