class_name FumeShroom extends Plant
## 大喷菇

enum AnimationState { Idle, Shooting }

@export var animation_state: AnimationState = AnimationState.Idle

## 生成烟雾的位置
@export var fume_cloud_marker: Marker2D

## 射击动画生成烟雾时触发
signal animation_cloud

## 射击动画触发伤害判定时触发
signal animation_shoot

var idle_time_scale := 0.0
var _cloud_emitted := false

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0 / 12.0, 15.0 / 12.0)
    _apply_animation_state()

func play_shoot_animation() -> void:
    if animation_state == AnimationState.Idle:
        _cloud_emitted = false
        animation_state = AnimationState.Shooting

func start_wakeup_animation() -> void:
    play_wakeup_animation("parameters/StateMachine/Idle/Transition/transition_request",
        "parameters/StateMachine/Idle/WakeupOneShot/request")

func set_environment_sleeping(value: bool) -> void:
    is_sleeping = value
    _apply_animation_state()

func get_sleeping_zzz_offset() -> Vector2:
    return Vector2(22.0, -40.0)

func save() -> Dictionary:
    var data := super.save()
    data.merge({"animation_state": animation_state,
        "idle_time_scale": idle_time_scale,
        "cloud_emitted": _cloud_emitted})
    if animation_tree.active:
        var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
        var shooting := playback.get_current_node() == &"Shooting"
        var idle_animation := &"Sleep" if is_sleeping else &"Idle"
        data["animation_position"] = animation_tree.get(
            "parameters/StateMachine/Idle/%s/current_position" % idle_animation)
        data["is_shooting"] = shooting
        if shooting:
            data["shooting_position"] = animation_tree.get(
                "parameters/StateMachine/Shooting/Shooting/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data.get("animation_state", AnimationState.Idle)
    _cloud_emitted = data["cloud_emitted"]
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    _apply_animation_state()
    var is_shooting: bool = data.get("is_shooting", false)
    playback.start(&"Shooting" if is_shooting else &"Idle", true)
    var idle_animation := &"Sleep" if is_sleeping else &"Idle"
    animation_tree.set("parameters/StateMachine/Idle/%sTimeSeek/seek_request" % idle_animation,
        data.get("animation_position", 0.0))
    if is_shooting:
        animation_tree.set("parameters/StateMachine/Shooting/TimeSeek/seek_request",
            data.get("shooting_position", 0.0))

func _apply_animation_state() -> void:
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
    animation_tree.set("parameters/StateMachine/Idle/Transition/transition_request",
        "sleep" if is_sleeping else "idle")

func _on_animation_cloud() -> void:
    if _cloud_emitted:
        return
    _cloud_emitted = true
    animation_cloud.emit()

func _on_animation_shoot() -> void:
    if animation_state != AnimationState.Shooting:
        return
    animation_state = AnimationState.Idle
    animation_shoot.emit()
