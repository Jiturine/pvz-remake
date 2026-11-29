class_name StarFruit extends Plant
## 杨桃

enum AnimationState { Idle, Shooting }

@export var animation_state := AnimationState.Idle

## 上方子弹的发射位置
@export var up_marker: Marker2D

## 下方子弹的发射位置
@export var down_marker: Marker2D

## 右上方子弹的发射位置
@export var up_right_marker: Marker2D

## 右下方子弹的发射位置
@export var down_right_marker: Marker2D

## 左侧子弹的发射位置
@export var left_marker: Marker2D

## Shooting动画应当生成子弹时触发
signal animation_shoot

var idle_time_scale := 0.0

func _ready() -> void:
    if idle_time_scale <= 0.0:
        idle_time_scale = randf_range(10.0, 15.0) / 12.0
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)

func save() -> Dictionary:
    var data := super.save()
    data["animation_state"] = animation_state
    data["idle_time_scale"] = idle_time_scale
    if animation_tree.active:
        var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
        data["animation_tree_state"] = playback.get_current_node()
        data["animation_position"] = playback.get_current_play_position()
    return data

func restore(data: Dictionary) -> void:
    super.restore(data)
    animation_state = data.get("animation_state", AnimationState.Idle)
    idle_time_scale = data.get("idle_time_scale", 1.0)
    animation_tree.set("parameters/StateMachine/Idle/IdleTimeScale/scale", idle_time_scale)
    var playback := animation_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
    var state: StringName = data.get("animation_tree_state", &"Idle")
    playback.start(state, true)
    var seek_path := &"parameters/StateMachine/Shoot/TimeSeek/seek_request" if state == &"Shoot" else &"parameters/StateMachine/Idle/IdleTimeSeek/seek_request"
    animation_tree.set(seek_path, data.get("animation_position", 0.0))

func play_shoot_animation() -> void:
    animation_state = AnimationState.Shooting

func _on_animation_shoot() -> void:
    animation_shoot.emit()
    animation_state = AnimationState.Idle
