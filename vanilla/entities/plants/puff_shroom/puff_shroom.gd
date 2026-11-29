class_name PuffShroom extends Plant
## 小喷菇

## Shooting动画播放到生成子弹的位置时触发
signal animation_shoot

enum AnimationState {
    Idle,
    Shooting,
}

@export var animation_state: AnimationState = AnimationState.Idle

## 射击时生成子弹的位置
@export var projectile_marker: Marker2D

var idle_time_scale := 0.0

## 随机偏移
var visual_offset := Vector2.ZERO

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0 / 12.0, 15.0 / 12.0)
    if not is_restoring and visual_offset == Vector2.ZERO:
        visual_offset = Vector2(randi_range(-5, 4), randi_range(-5, 4))
    _apply_visual_offset()
    _apply_animation_state()

## 应用随机偏移
func setup_almanac_preview() -> void:
    visual_offset = Vector2.ZERO
    _apply_visual_offset()
    super.setup_almanac_preview()


func _apply_visual_offset() -> void:
    body.position = visual_offset
    var position_comp := Component.get_comp(self, Position3DComponent) as Position3DComponent
    if position_comp != null:
        position_comp.shadow_offset_2d = visual_offset
    elif shadow != null:
        shadow.position = visual_offset


func _apply_animation_state() -> void:
    if animation_tree == null:
        return
    animation_timescale = idle_time_scale
    animation_tree.set("parameters/StateMachine/Idle/Transition/transition_request",
        "sleep" if is_sleeping else "idle")


func play_shoot_animation() -> void:
    animation_state = AnimationState.Shooting


func start_wakeup_animation() -> void:
    play_wakeup_animation(
        "parameters/StateMachine/Idle/Transition/transition_request",
        "parameters/StateMachine/Idle/WakeupOneShot/request"
    )


func set_environment_sleeping(sleeping: bool) -> void:
    self.is_sleeping = sleeping
    _apply_animation_state()

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    data["idle_time_scale"] = idle_time_scale
    data["visual_offset"] = visual_offset
    if animation_tree and animation_tree.active:
        var idle_animation: StringName = &"Sleep" if is_sleeping else &"Idle"
        data["animation_position"] = animation_tree.get(
            "parameters/StateMachine/Idle/%s/current_position" % idle_animation)
        var shooting := animation_state == AnimationState.Shooting
        data["is_shooting"] = shooting
        if shooting:
            data["shooting_position"] = animation_tree.get(
                "parameters/StateMachine/Shooting/Shooting/current_position")
    return data


func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data["animation_state"]
    idle_time_scale = data.get("idle_time_scale", idle_time_scale)
    visual_offset = data.get("visual_offset", visual_offset)
    _apply_visual_offset()
    _apply_animation_state()
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    var restore_shooting: bool = data.get("is_shooting", false)
    var idle_animation: StringName = &"Sleep" if is_sleeping else &"Idle"
    animation_tree.set("parameters/StateMachine/Idle/%sTimeSeek/seek_request" % idle_animation,
        data.get("animation_position", 0.0))
    animation_tree.set("parameters/StateMachine/Idle/Transition/transition_request",
        "sleep" if is_sleeping else "idle")
    playback.start(&"Idle", true)
    if restore_shooting and animation_state == AnimationState.Idle:
        animation_tree.set("parameters/StateMachine/Shooting/TimeSeek/seek_request",
            data.get("shooting_position", 0.0))
        play_shoot_animation()


func _on_animation_shoot() -> void:
    animation_state = AnimationState.Idle
    animation_shoot.emit()
