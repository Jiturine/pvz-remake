class_name ScaredyShroom extends Plant
## 胆小菇

enum AnimationState { Idle, Scared, ScaredIdle, Grow, Shooting }

@export var animation_state: AnimationState = AnimationState.Idle

## 生成子弹的标记点
@export var projectile_marker: Marker2D

## Shooting动画播放到生成子弹的位置时触发
signal animation_shoot

## 缩头动画结束时触发
signal scared_animation_end

## 起身动画结束时触发
signal grow_animation_end

var idle_time_scale := 0.0

var grow_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    if grow_time_scale <= 0.0:
        grow_time_scale = randf_range(7.0 / 12.0, 1.0)
    _apply_time_scales()
    _apply_sleep_animation()

func save() -> Dictionary:
    var data := super.save()
    data.merge({
        "animation_state": animation_state, 
        "idle_time_scale": idle_time_scale,
        "grow_time_scale": grow_time_scale
    })
    if animation_tree.active:
        var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
        var shooting := playback.get_current_node() == &"Shooting"
        var idle_animation := &"Sleep" if is_sleeping else &"Idle"
        data["animation_position"] = animation_tree.get(
            "parameters/StateMachine/Idle/%s/current_position" % idle_animation)
        data["is_shooting"] = shooting
        if data["is_shooting"]:
            data["shooting_position"] = animation_tree.get(
                "parameters/StateMachine/Shooting/Shooting/current_position")
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data["animation_state"]
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    grow_time_scale = data.get("grow_time_scale", grow_time_scale)
    _apply_time_scales()
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    _apply_sleep_animation()
    playback.start(&"Idle", true)
    var idle_animation := &"Sleep" if is_sleeping else &"Idle"
    animation_tree.set("parameters/StateMachine/Idle/%sTimeSeek/seek_request" % idle_animation,
        data.get("animation_position", 0.0))
    if data.get("is_shooting", false) and animation_state == AnimationState.Idle:
        animation_tree.set("parameters/StateMachine/Shooting/TimeSeek/seek_request",
            data.get("shooting_position", 0.0))
        play_shoot_animation()
        
func play_shoot_animation() -> void:
    if animation_state == AnimationState.Idle:
        animation_state = AnimationState.Shooting

func is_shooting() -> bool:
    var playback := animation_tree.get(
        "parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    return playback != null and playback.get_current_node() == &"Shooting"

func start_wakeup_animation() -> void:
    play_wakeup_animation("parameters/StateMachine/Idle/Transition/transition_request",
        "parameters/StateMachine/Idle/WakeupOneShot/request")

func set_environment_sleeping(value: bool) -> void:
    is_sleeping = value
    _apply_sleep_animation()

func get_sleeping_zzz_offset() -> Vector2:
    return Vector2(10.0, -60.0)

func _apply_time_scales() -> void:
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
    animation_tree.set("parameters/StateMachine/Grow/TimeScale/scale", grow_time_scale)

func _apply_sleep_animation() -> void:
    animation_tree.set("parameters/StateMachine/Idle/Transition/transition_request",
        "sleep" if is_sleeping else "idle")

func _on_animation_shoot() -> void:
    animation_state = AnimationState.Idle
    animation_shoot.emit()
    
func _on_scared_animation_end() -> void: scared_animation_end.emit()

func _on_grow_animation_end() -> void: grow_animation_end.emit()
