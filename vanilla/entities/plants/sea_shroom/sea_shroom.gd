class_name SeaShroom extends Plant
## 海蘑菇

enum AnimationState {
    Idle,
    Shooting,
    IdleAquarium,
}

@export var animation_state: AnimationState = AnimationState.Idle

## 生成子弹的标记点
@export var projectile_marker: Marker2D

## 睡眠状态改变时通知攻击组件。

## Shooting动画播放到生成子弹的位置时触发
signal animation_shoot

var idle_time_scale := 0.0

var visual_offset := Vector2.ZERO


## 水族馆中使用不带水面遮挡的独立待机片段。
func show_aquarium_idle() -> void:
    animation_state = AnimationState.IdleAquarium
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    playback.start(&"IdleAquarium", true)
    animation_tree.advance(0.0)

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0 / 12.0, 15.0 / 12.0)
    if not is_restoring and visual_offset == Vector2.ZERO:
        visual_offset = Vector2(randi_range(-5, 4), randi_range(-3, 2))
    body.position = visual_offset
    animation_timescale = idle_time_scale
    _apply_sleep_animation()

func _apply_sleep_animation() -> void:
    animation_tree.set("parameters/StateMachine/Idle/Transition/transition_request",
        "sleep" if is_sleeping else "idle")

func play_shoot_animation() -> void:
    if animation_state == AnimationState.Idle:
        animation_state = AnimationState.Shooting

func start_wakeup_animation() -> void:
    play_wakeup_animation("parameters/StateMachine/Idle/Transition/transition_request",
        "parameters/StateMachine/Idle/WakeupOneShot/request")

func set_environment_sleeping(value: bool) -> void:
    is_sleeping = value
    _apply_sleep_animation()

func _on_animation_shoot() -> void:
    animation_shoot.emit()
    animation_state = AnimationState.Idle

func save() -> Dictionary:
    var data := super.save()
    data.merge({
        "animation_state": animation_state,
        "idle_time_scale": idle_time_scale,
        "visual_offset": visual_offset,
    })
    if animation_tree.active:
        var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
        data["animation_tree_state"] = playback.get_current_node()
        data["animation_position"] = playback.get_current_play_position()
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data["animation_state"]
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    visual_offset = data.get("visual_offset", visual_offset)
    body.position = visual_offset
    animation_timescale = idle_time_scale
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    var state_name: StringName = data.get("animation_tree_state", &"Idle")
    _apply_sleep_animation()
    playback.start(state_name, true)
    var seek_path := "parameters/StateMachine/Shooting/TimeSeek/seek_request" \
        if state_name == &"Shooting" \
        else "parameters/StateMachine/Idle/IdleTimeSeek/seek_request"
    if state_name == &"IdleAquarium":
        seek_path = "parameters/StateMachine/IdleAquarium/TimeSeek/seek_request"
    animation_tree.set(seek_path, data.get("animation_position", 0.0))
